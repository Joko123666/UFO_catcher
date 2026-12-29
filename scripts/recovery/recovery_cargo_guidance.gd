extends RefCounted

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Target := preload("res://scripts/recovery/recovery_target_state.gd")
const View := preload("res://scripts/recovery/recovery_view_state.gd")
const LEVEL_TOLERANCE := deg_to_rad(5.0)

# One instruction drives the cockpit and the marker beside the selected cargo.
# It is recomputed from the visible situation, never a gate or an input action.
static func resolve(view: View, cargo: Target, bounds: Rect2, zone: Rect2, ground: float, firing: bool, anti_cost: float) -> Dictionary:
	if view.intake_index >= 0 or view.observation_active or view.stage_finished: return {}
	if view.aim_preview.get("blocked",false) or not view.input_release_hint.is_empty(): return {}
	if cargo == null or not cargo.is_available() or cargo.health <= 0 or cargo.body.freeze: return {}
	var aimed: bool = view.aim_preview.get("index",-1) == view.selected_target
	if view.stage.get("id") == "anti_practice":
		if view.selected_target != 0: return {}
		var body := cargo.body
		# Allow vertical settling of the wheel and foot. The common ramp check bounds height.
		var on_ramp := absf(body.global_position.x - view.stage.target_spawns[0].x) < 20 and body.rotation > deg_to_rad(20)
		if not firing and on_ramp and body.linear_velocity.length() < 40 and view.selected_beam in [1,7]:
			var guide := _ramp(view, body, zone, aimed, anti_cost, 5)
			if not guide.is_empty(): return guide
		if view.field_mode: return {}
		return _side_step(view,body,zone,aimed,firing)
	if view.stage.get("id") == "anti_intro":
		if firing or view.selected_target != 0 or cargo.body.linear_velocity.length() > 40: return {}
		return _ramp(view, cargo.body, zone, aimed, anti_cost)
	if view.field_mode: return {}
	if cargo.on_turntable:
		return _turn_step(view, cargo.body.rotation, aimed, firing)
	match view.stage.get("id",""):
		"screen_lift_practice", "observatory":
			return _side_step(view,cargo.body,zone,aimed,firing)
		"horizontal_intro":
			return _dock_step(view, cargo.body.global_position, bounds, zone, aimed, firing)
		"horizontal_wind":
			var support := ground
			for surface in view.stage.obstacles:
				if surface.get("device") == "belt" and absf(bounds.get_center().x - surface.pos.x) <= surface.size.x * 0.5:
					support = surface.pos.y - surface.size.y * 0.5
			if firing or bounds.end.y < support-16 or cargo.body.linear_velocity.length() > 40: return {}
			if not aimed: return _step("F", "조준", "F 조준 · Tab 대상 변경")
			if not cargo.observed or not cargo.mass_snapshot_valid:
				return _step("V", "관찰", "V 유지 · 질량 확인")
			var light := cargo.observed_mass <= 1.5
			var recommended := 0 if light else 1
			var power: String = Data.BEAM_POWER_LABELS[recommended]
			if view.beam_power_index != recommended:
				var key := "S" if view.beam_power_index > recommended else "W"
				return _step(key, power, "%s · 출력 %s 권장" % [key,power])
			if view.selected_beam in [0,1]:
				return _step("Space", "유지", "출력 %s · Space 유지" % power)
		"screen_lift_intro":
			if firing or cargo.body.linear_velocity.length() > 40 or not view.available_beams.has(0): return {}
			if cargo.body.global_position.y < zone.get_center().y + 430: return {}
			if not aimed: return _step("F", "조준", "F 조준 · 상승 방향 확인")
			if view.selected_beam not in [0,1]: return {}
			var local_up := -cargo.body.global_transform.y.normalized()
			if local_up.dot(Vector2.UP) < cos(deg_to_rad(12)):
				var slot := str(view.beam_key_slots.find(0)+1)
				var guide := _step(slot, "상승", slot + " 상승 · 화면 수직")
				if view.selected_beam == 0:
					guide = _step("Space", "유지", "수직 상승 · Space 유지")
				guide["local_up"] = local_up
				return guide
			var cheap := 1 if view.local_lift_cost <= view.screen_lift_cost else 0
			var rates := "초당 연료 · 위로 %.2f / 상승 %.2f" % [view.local_lift_cost,view.screen_lift_cost]
			if view.selected_beam == cheap: return _step("Space","유지",rates)
			return _step(str(view.beam_key_slots.find(cheap)+1),Data.BEAMS[cheap].short,rates)
	return {}


# The placement preview owns the intercept and cost checks. Never suggest
# a second charge or replace manual aiming and in-flight recovery advice.
static func slow_step(view: View, cargo: Target, zone: Rect2, firing: bool, wind_hint: String, slowed: bool) -> Dictionary:
	if view.intake_index >= 0 or view.observation_active or view.stage_finished or firing: return {}
	if view.aim_preview.get("blocked",false) or not view.input_release_hint.is_empty(): return {}
	if cargo == null or not cargo.is_available() or cargo.health <= 0 or cargo.body.freeze: return {}
	var preview := view.field_preview
	if view.field_mode:
		if view.selected_beam != 6 or not preview.get("target_armed",false): return {}
		if preview.get("lift_slot",0) > 0:
			var guide := _step(str(preview.lift_slot),"상승","감속 중 · %d → Space 상승" % preview.lift_slot)
			guide["field_applied"] = true
			return guide
		if not preview.get("valid",false): return {}
	var body := cargo.body
	if body.linear_velocity.length() > 40 or absf(body.angular_velocity) > 0.2: return {}
	if not wind_hint.is_empty():
		if view.field_mode:
			if not preview.get("wind_setup",false): return {}
			return _step("Space","설치",wind_hint)
		return _step(str(view.beam_key_slots.find(6)+1),"감속장",wind_hint)
	if absf(wrapf(body.rotation,-PI,PI)) > deg_to_rad(12): return {}
	var spawn: Vector2 = view.stage.target_spawns[view.selected_target]
	var aimed: bool = view.aim_preview.get("index",-1) == view.selected_target
	var at_start := body.global_position.distance_to(spawn) <= 32
	if view.stage.id == "anti_combo" and view.selected_target == 1:
		if absf(body.global_position.y - spawn.y) > 32: return {}
		if view.field_mode and not at_start: return {}
		# Once a quarter of this upright load is under the intake, finish
		# the lift instead of alternating side and lift on the lane edge.
		var width: float = Data.RECOVERY_OBJECTS[cargo.type_index].size.x
		var under_intake := absf(body.global_position.x - zone.get_center().x) <= zone.size.x * 0.5 + width * 0.25
		if under_intake and view.available_beams.has(0):
			if view.selected_beam != 0:
				var lift := str(view.beam_key_slots.find(0)+1)
				return _step(lift,"상승",lift + " 상승 · " + ("Space 유지" if aimed else "F 조준"))
			if not aimed: return _step("F","조준","F 조준 → 높이 확보 · Space 유지")
			return _step("Space","유지","높이 확보 · Space 유지")
		var step := _side_step(view,body,zone,aimed,false)
		if view.field_mode:
			var left := str(view.beam_key_slots.find(4)+1)
			step = _step(left,"좌로",left + " 좌로")
		if at_start and not slowed and not step.is_empty(): step.text = "설치 생략 · " + step.text
		return step
	# A missing prompt can also mean low fuel or an existing field elsewhere.
	if not slowed and view.stage.id != "relay" and view.selected_target != 1: return {}
	if not at_start or not view.available_beams.has(0): return {}
	var slot := str(view.beam_key_slots.find(0)+1)
	var prefix := "감속 중 · " if slowed else "안정 · 설치 생략 · "
	if not aimed and not view.field_mode: return _step("F","조준",prefix + "F 조준")
	if view.selected_beam != 0: return _step(slot,"상승",prefix + slot + " 상승")
	return _step("Space","유지",prefix + "Space 유지")


# Slide off the upper ledge, then lift vertically. A load below the ledge rises first.
static func _side_step(view: View, body: RigidBody2D, zone: Rect2, aimed: bool, firing: bool) -> Dictionary:
	var pos := body.global_position
	if pos.y < zone.end.y + Data.RECOVERY_ATTRACT_MARGIN: return {}
	# A rotation key can remain selected after the previous load was taken in.
	if view.selected_beam in [2,3] and (firing or absf(body.angular_velocity) > 0.2): return {}
	var beam := 0
	if pos.y < zone.get_center().y + 430 or view.stage.id == "screen_lift_practice":
		if pos.x < zone.position.x - 6: beam = 5
		elif pos.x > zone.end.x + 6: beam = 4
	if not view.available_beams.has(beam): return {}
	var key := str(view.beam_key_slots.find(beam)+1)
	var name: String = Data.BEAMS[beam].short
	if firing:
		if not aimed or view.selected_beam != beam: return _step("Space","놓기","Space 놓기")
		return {}
	if not aimed: return _step("F","조준","F 조준 · "+name)
	var step := _step(key,name,key+" "+name+" · Space 유지")
	if view.selected_beam == beam:
		step = _step("Space","유지",name+" · Space 유지")
	if beam == 0 and view.stage.id == "observatory" and absf(body.rotation) > deg_to_rad(12):
		step["local_up"] = -body.global_transform.y.normalized()
	return step


# Follow the actual angle, including reversals after a long or wrong-way pulse.
static func _turn_step(view: View, angle: float, aimed: bool, firing: bool) -> Dictionary:
	var tilt := wrapf(angle,-PI,PI)
	var beam := 1 if absf(tilt) <= LEVEL_TOLERANCE else (2 if tilt > 0 else 3)
	var key := str(view.beam_key_slots.find(beam)+1)
	var action: String = Data.BEAMS[beam].short
	if firing:
		if beam == 1 or view.selected_beam != beam or not aimed:
			return _step("Space","놓기","Space 놓기")
		return _step("Space","짧게","짧게 돌리고 놓기")
	if not aimed: return _step("F","조준","F 조준 · 윗면 확인")
	if view.selected_beam != beam:
		return _step(key,action,key+" "+action+(" · Space 유지" if beam == 1 else " · Space 짧게"))
	if beam == 1: return _step("Space","유지","정렬 완료 · Space 유지")
	return _step("Space","짧게",action+" · Space 짧게")


# The car lifts directly. The wheelbarrow slides sideways first.
# Do not interrupt manual placement, an existing lift or the second cargo.
static func _ramp(view: View, body: RigidBody2D, zone: Rect2, aimed: bool, cost: float, next_beam := 0) -> Dictionary:
	if not view.available_beams.has(7) or not view.available_beams.has(next_beam): return {}
	if next_beam == 0 and (body.global_position.x < zone.position.x or body.global_position.x > zone.end.x): return {}
	if absf(body.global_position.y - view.stage.target_spawns[0].y) > 40: return {}
	if view.field_mode and (view.selected_beam != 7 or not view.field_preview.get("target_armed",false)): return {}
	for exposure in view.affected_fields:
		if exposure.kind != 7 or exposure.index != view.selected_target: continue
		var slot := str(view.beam_key_slots.find(next_beam)+1)
		if view.selected_beam != next_beam:
			var action: String = Data.BEAMS[next_beam].short
			var guide := _step(slot,action,"반중력 적용 · "+slot+" "+action)
			guide["field_applied"] = true
			return guide
		if not aimed: return _step("F", "조준", "F 조준 · 반중력 적용 중")
		return _step("Space", "유지", "반중력 적용 · Space 유지")
	if cost > view.fuel or view.active_fields.any(func(field): return field.kind == 7): return {}
	if view.field_mode:
		if not view.field_preview.get("valid",false) or not view.field_preview.get("target_in_range",false): return {}
		return _step("Space", "설치", "Space 한 번 · 반중력 설치")
	var key := str(view.beam_key_slots.find(7)+1)
	return _step(key, "반중력", key + " 반중력 · 기울기 완화")


static func _step(key: String, action: String, text: String) -> Dictionary:
	return {"key":key, "action":action, "text":text}


static func _dock_step(view: View, pos: Vector2, bounds: Rect2, zone: Rect2, aimed: bool, firing: bool) -> Dictionary:
	# The turn marker and key change share the same rotated silhouette clearance.
	var top := INF
	for obstacle in view.stage.obstacles:
		var x: float = obstacle.pos.x
		if x > minf(pos.x,zone.get_center().x) and x < maxf(pos.x,zone.get_center().x):
			top = minf(top, obstacle.pos.y - obstacle.size.y * 0.5)
	var beam := 1
	if bounds.end.y <= top + 1.0:
		if pos.x < zone.position.x: beam = 5
		elif pos.x > zone.end.x: beam = 4
	var slot := view.beam_key_slots.find(beam)+1
	if slot <= 0 or not view.available_beams.has(beam): return {}
	var tool := "%d %s" % [slot, Data.BEAMS[beam].short]
	var sign_next := view.selected_target == 1 and view.recovered_count > 0
	var subject := "표지판 · " if sign_next else ""
	if firing and (not aimed or view.selected_beam != beam):
		return _step("Space", "놓기", "Space 놓기 → " + (tool if aimed else "F 조준"))
	var guide: Dictionary
	if not aimed:
		guide = _step("F", "조준", subject + "F 조준 → " + tool)
	else:
		var lift := beam == 1
		var text := subject + tool + (" · Space 유지" if lift else " · Space 짧게")
		if view.selected_beam != beam:
			guide = _step(str(slot), Data.BEAMS[beam].short, text)
		else:
			guide = _step("" if firing else "Space", "유지" if lift else "짧게", text)
	if sign_next and pos.x > zone.end.x and bounds.end.y > top + 1.0:
		guide["turn_point"] = Vector2(pos.x, top - (bounds.end.y - pos.y))
	return guide
