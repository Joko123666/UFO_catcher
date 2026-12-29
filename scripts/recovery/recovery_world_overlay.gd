extends Node2D

const LabelLayout := preload("res://scripts/recovery/recovery_label_layout.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const RecoveryViewState := preload("res://scripts/recovery/recovery_view_state.gd")
const RecoveryVisuals := preload("res://scripts/recovery/recovery_visuals.gd")
const FlightDisplay := preload("res://scripts/recovery/recovery_flight_display.gd")
const Observation := preload("res://scripts/recovery/recovery_observation_controller.gd")
const BeamFx := preload("res://scripts/recovery/recovery_beam_fx.gd")
const CargoGuidance := preload("res://scripts/recovery/recovery_cargo_guidance.gd")
const IntakeDisplay := preload("res://scripts/recovery/recovery_intake_display.gd")

const MODE_PLAYING := RecoveryData.MODE_PLAYING
const PHASE_RECOVERY := RecoveryData.PHASE_RECOVERY
const PHASE_ESCAPE := RecoveryData.PHASE_ESCAPE
const DAMAGE_FEEDBACK_DURATION := RecoveryData.DAMAGE_FEEDBACK_DURATION
const INFO_OFFSET := Vector2(-60, -95)
const SLOW_FIELD_INDEX := RecoveryData.SLOW_FIELD_INDEX
const BEAMS := RecoveryData.BEAMS
const RECOVERY_OBJECTS := RecoveryData.RECOVERY_OBJECTS

var ufo: Node2D
var target_states: Array[RecoveryTargetState] = []
var capture_controller: Node
var intake := IntakeDisplay.new()
var play_size := Vector2.ZERO
var ground_y := 0.0
var hint_style: StyleBoxFlat
var ui_mode := RecoveryData.MODE_TITLE
var view_state: RecoveryViewState = RecoveryViewState.new()


func setup(
	next_ufo: Node2D,
	next_target_states: Array[RecoveryTargetState],
	next_capture_controller: Node,
	next_recovery_box_texture: Texture2D,
	next_play_size: Vector2,
	next_ground_y: float
) -> void:
	# Readable guides above targets (z=5), below the UFO and live beam effects.
	z_index = 6
	ufo = next_ufo
	target_states = next_target_states
	capture_controller = next_capture_controller
	intake.texture = next_recovery_box_texture
	intake.z_index = -2 # Global 4, between the obstacles and the cargo.
	intake.visible = false
	add_child(intake)
	play_size = next_play_size
	ground_y = next_ground_y


func set_ui_mode(next_mode: int) -> void:
	ui_mode = next_mode
	_update_intake()
	queue_redraw()


func update_view(next_view_state: RecoveryViewState) -> void:
	view_state = next_view_state
	_update_intake()
	queue_redraw()


func _update_intake() -> void:
	intake.visible = ui_mode == MODE_PLAYING and view_state.phase == PHASE_RECOVERY and is_instance_valid(ufo)
	if not intake.visible: return
	var zone: Rect2 = capture_controller.get_recovery_zone_rect()
	intake.present(zone, capture_controller.get_recovery_module_rect(zone),
		view_state.intake_status, view_state.stable_progress, view_state.sandbox_mode)


func _draw() -> void:
	if ui_mode != MODE_PLAYING:
		return
	if view_state.phase != PHASE_RECOVERY:
		_draw_flight()
		return
	if ufo != null:
		_draw_approach_lane()
		var zone_rect: Rect2 = capture_controller.get_recovery_zone_rect()
		var ship_anchor := ufo.global_position + Vector2(0.0, 122.0)
		draw_line(ship_anchor, zone_rect.get_center() - Vector2(0, zone_rect.size.y*0.5), Color(0.24, 0.78, 0.88, 0.62), 9.0)
		var attract_rect: Rect2 = capture_controller.get_recovery_attract_rect(zone_rect)
		draw_arc(attract_rect.get_center(), maxf(attract_rect.size.x, attract_rect.size.y) * 0.35, 0.0, TAU, 48, Color(0.35, 0.95, 1.0, 0.18), 3.0)
		_draw_arrival_frame()
	_draw_route_choice()
	var field_layout := field_label_layout()
	_draw_field_guides(field_layout)
	_draw_aim_preview()
	_draw_target_health_bars()
	if not view_state.transfer_support.is_empty():
		var support_pos: Vector2 = view_state.transfer_support.position
		draw_arc(support_pos, 55.0, 0.0, TAU * clampf(float(view_state.transfer_support.seconds) / float(view_state.transfer_support.duration), 0.0, 1.0), 32, Color(0.6, 0.95, 1.0, 0.9), 3.0)
		var support_label := "좌우 제동" if view_state.transfer_support.get("lateral_braking", false) else "전환 여유"
		draw_string(ThemeDB.fallback_font, support_pos + Vector2(-70, -68), "%s %.1f초" % [support_label, view_state.transfer_support.seconds], HORIZONTAL_ALIGNMENT_LEFT, 180, 21, Color(0.75, 1.0, 1.0))
	_draw_field_exposure(field_layout)
	_draw_observation()


func _draw_aim_preview() -> void:
	var preview := view_state.aim_preview
	if preview.is_empty():
		return
	var origin: Vector2 = preview["origin"]
	var end: Vector2 = RecoveryVisuals.clip_to_ground(origin, preview["position"], ground_y)
	var index := int(preview["index"])
	var guide_color := Color(0.75, 0.92, 1.0, 0.65)
	if not view_state.beam_firing:
		draw_dashed_line(origin, end, guide_color, 2.0, 12.0)
		draw_line(end - Vector2(7, 0), end + Vector2(7, 0), guide_color, 2.0)
		draw_line(end - Vector2(0, 7), end + Vector2(0, 7), guide_color, 2.0)
	if preview.get("blocked", false):
		var x := end.x + 38 if end.x < play_size.x - 126 else end.x - 116
		var notice := Rect2(Vector2(x, clampf(end.y - 19, 40, ground_y - 40)), Vector2(78, 38))
		draw_style_box(_hint_style(), notice)
		draw_string(ThemeDB.fallback_font, notice.position + Vector2(0, 26), "차단", HORIZONTAL_ALIGNMENT_CENTER, 78, 22, BeamFx.STOP)
	if preview.has("prop_label"):
		_draw_prop_notice(preview)
		return
	if index < 0 or view_state.beam_firing:
		return
	if index == view_state.intake_index and view_state.stable_progress > 0:
		return
	var center: Vector2 = preview["center"]
	var beam := int(preview["beam"])
	var color: Color = BEAMS[beam]["color"]
	color.a = 0.9
	draw_arc(center, 70, 0, TAU, 48, guide_color, 2.0)
	var effect_name := "현재 · " + str(BEAMS[beam].short)
	if beam in [2, 3]:
		var turn := -1.0 if beam == 2 else 1.0
		var start := -PI * 0.5
		var finish := start + turn * PI * 1.35
		draw_arc(center, 57, minf(start, finish), maxf(start, finish), 36, color, 4.0)
		var radial := Vector2.from_angle(finish)
		_draw_arrow_head(center + radial * 57, radial.rotated(turn * PI * 0.5), color)
		effect_name = "반시계 회전" if beam == 2 else "시계 회전"
	else:
		var direction: Vector2 = preview["force_direction"]
		var tip := center + direction * 100
		draw_line(center, tip, color, 4.0)
		_draw_arrow_head(tip, direction, color)
	if int(view_state.observation_target.get("index", -1)) == index:
		return
	var label_rect := aim_label_rect(center)
	var label_pos := label_rect.position
	draw_style_box(_hint_style(), label_rect)
	draw_string(ThemeDB.fallback_font, label_pos + Vector2(10, 25), "명중 예상 · 대상 %d" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, 198, 20, Color.WHITE)
	draw_string(ThemeDB.fallback_font, label_pos + Vector2(10, 51), effect_name, HORIZONTAL_ALIGNMENT_LEFT, 198, 20, color)


func _draw_arrow_head(tip: Vector2, direction: Vector2, color: Color) -> void:
	var side := direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip, tip - direction * 18 + side * 9, tip - direction * 18 - side * 9]), color)


func _draw_prop_notice(hit: Dictionary) -> void:
	var center: Vector2 = to_local(hit.center)
	var notice := observation_label_rect(Vector2(center.x, minf(center.y, ground_y - 153.0)))
	notice.size.y = 62
	var accent := Color("ffc579") if hit.fragile else Color("9dc0d3")
	var detail := "파손 가능" if hit.fragile else "이동 가능"
	if hit.has("mass"):
		detail += " · 질량 %.2f" % hit.mass
	draw_style_box(_hint_style(), notice)
	draw_string(ThemeDB.fallback_font, notice.position + Vector2(12,25), hit.prop_label + " · 회수 제외", HORIZONTAL_ALIGNMENT_LEFT, 236, 20, Color.WHITE)
	draw_string(ThemeDB.fallback_font, notice.position + Vector2(12,50), detail, HORIZONTAL_ALIGNMENT_LEFT, 236, 18, accent)


func _draw_observation() -> void:
	var ray := view_state.observation_ray
	if not ray.is_empty():
		var start: Vector2 = to_local(ray["origin"])
		var end: Vector2 = RecoveryVisuals.clip_to_ground(start, to_local(ray["position"]), ground_y)
		draw_line(start, end, Color(Observation.BEAM_COLOR, 0.16), 9.0, true)
		draw_line(start, end, Observation.BEAM_COLOR, 2.5, true)
		var axis := start.direction_to(end)
		var span := start.distance_to(end)
		for i in 3:
			var t := fposmod(view_state.beam_fx_time * 0.9 + i / 3.0, 1.0)
			var point := start.lerp(end, t)
			var gate := axis.orthogonal() * minf(11.0, span * minf(t, 1.0 - t))
			draw_line(point - gate, point + gate, Color.WHITE, 2.5, true)
		if ray.get("blocked", false):
			BeamFx.draw_stop(self, end, axis, view_state.beam_fx_time)
		else:
			draw_circle(end, 5, Observation.BEAM_COLOR)
	if ray.has("prop_label"):
		_draw_prop_notice(ray)
		return
	var observed := view_state.observation_target
	if observed.is_empty():
		return
	var center: Vector2 = to_local(observed["center"])
	var known := bool(observed["known"])
	if not ray.is_empty():
		var radius_px := 64.0 + (2.0 * sin(view_state.beam_fx_time * 6.0) if known else 20.0 * (1.0 - float(observed["progress"])))
		for corner in [Vector2.ONE, -Vector2.ONE, Vector2(1, -1), Vector2(-1, 1)]:
			var p: Vector2 = center + corner * radius_px
			draw_polyline(PackedVector2Array([p - Vector2(corner.x * 18, 0), p, p - Vector2(0, corner.y * 18)]), Observation.BEAM_COLOR, 3.5, true)
	var index := int(observed["index"])
	var label_rect := observation_label_rect(center)
	draw_style_box(_hint_style(), label_rect)
	var label_pos := label_rect.position + Vector2(12, 27)
	if not known:
		draw_arc(center, 70, -PI * 0.5, -PI * 0.5 + TAU * float(observed["progress"]), 48, Observation.BEAM_COLOR, 3.0)
		draw_string(ThemeDB.fallback_font, label_pos, "대상 %d · 관찰 중 %.0f%%" % [index + 1, float(observed["progress"]) * 100], HORIZONTAL_ALIGNMENT_LEFT, 236, 22, Color.WHITE)
		draw_string(ThemeDB.fallback_font, label_pos + Vector2(0, 29), "V 유지 · 연료 소모 없음", HORIZONTAL_ALIGNMENT_LEFT, 236, 20, Observation.BEAM_COLOR)
		return
	var mass := float(observed["mass"])
	var mass_center: Vector2 = to_local(observed["mass_center"])
	var color := Observation.mass_color(mass)
	var radius := clampf(8 + sqrt(mass) * 5, 10, 26)
	var parts: Array = observed.get("parts", [])
	if parts.is_empty():
		draw_circle(mass_center, radius + 3, Color(0.02, 0.05, 0.08, 0.95))
		draw_circle(mass_center, radius, color)
	else:
		for part in parts:
			var point: Vector2 = to_local(part["position"])
			var part_mass := float(part["mass"])
			var part_color := Observation.mass_color(part_mass)
			draw_line(point, mass_center, Color.WHITE, 1.5, true)
			draw_circle(point, 9 + sqrt(part_mass) * 3, Color(0.02, 0.05, 0.08, 0.95))
			draw_circle(point, 6 + sqrt(part_mass) * 3, part_color)
			draw_string(ThemeDB.fallback_font, point + Vector2(-21, -22), "%.2f" % part_mass, HORIZONTAL_ALIGNMENT_CENTER, 42, 16, part_color)
	var diamond := PackedVector2Array([mass_center + Vector2(0, -8), mass_center + Vector2(8, 0), mass_center + Vector2(0, 8), mass_center + Vector2(-8, 0), mass_center + Vector2(0, -8)])
	draw_colored_polygon(diamond, Color(0.025, 0.065, 0.09))
	draw_polyline(diamond, Color.WHITE, 2.0, true)
	draw_string(ThemeDB.fallback_font, label_pos, "대상 %d · 질량 %.2f · %s" % [index + 1, mass, Observation.mass_label(mass)], HORIZONTAL_ALIGNMENT_LEFT, 236, 20, color)
	draw_string(ThemeDB.fallback_font, label_pos + Vector2(0, 28), "◇ 무게중심 · 원 = " + ("총질량" if parts.is_empty() else "부위 질량"), HORIZONTAL_ALIGNMENT_LEFT, 236, 18, Color.WHITE)
	var detail := "관찰 완료 · 장비 전환 후 유지"
	if int(view_state.aim_preview.get("index", -1)) == index:
		detail = ("명중 · " if view_state.beam_firing else "명중 예상 · ") + str(BEAMS[view_state.selected_beam]["short"])
	if view_state.stage.get("id") == "horizontal_wind" and not view_state.field_mode:
		detail = "현재 출력 · " + RecoveryData.BEAM_POWER_LABELS[view_state.beam_power_index]
	draw_string(ThemeDB.fallback_font, label_pos + Vector2(0, 53), detail, HORIZONTAL_ALIGNMENT_LEFT, 236, 17, Color(0.75, 0.88, 0.95))


func _label_obstacles() -> Array[Rect2]:
	var blocked: Array[Rect2] = []
	if intake.visible:
		blocked.append(intake.panel)
		blocked.append(intake.zone)
	for index in range(target_states.size()):
		var state: RecoveryTargetState = target_states[index]
		if not state.is_available(): continue
		var size: Vector2 = RECOVERY_OBJECTS[state.type_index].size
		blocked.append(state.body.global_transform * Rect2(-size*0.5,size))
		if view_state.sandbox_mode:
			# Reserve the selected label and its damage readout so aim hints stay put on impact.
			if index == view_state.selected_target:
				blocked.append(Rect2(state.body.global_position + INFO_OFFSET - Vector2(0, 24), Vector2(180, 32)))
			if index == view_state.selected_target or state.damage_timer > 0:
				blocked.append(_damage_bar_rect(state).grow_individual(3, 32, 100, 8))
	for obstacle in view_state.stage.get("obstacles",[]):
		var size: Vector2 = obstacle.size
		blocked.append(Transform2D(obstacle.get("rotation",0.0),obstacle.pos) * Rect2(-size*0.5,size))
	return blocked


func observation_label_rect(center: Vector2) -> Rect2:
	var x := center.x + 118
	if x + 260 > play_size.x - 20:
		x = center.x - 378
	var rect := Rect2(Vector2(clampf(x, 20, play_size.x - 280), clampf(center.y - 35, 95, ground_y - 115)), Vector2(260, 94))
	var blocked := _label_obstacles()
	var aim := view_state.aim_preview
	if not aim.is_empty() and int(aim.get("index", -1)) >= 0 and int(aim["index"]) != int(view_state.observation_target.get("index", -1)):
		blocked.append(aim_label_rect(aim["center"]))
	blocked.append(Rect2(center - Vector2(92,92),Vector2(184,184)))
	return LabelLayout.place(rect,Rect2(20,205,play_size.x-40,ground_y-225),blocked)


func aim_label_rect(center: Vector2) -> Rect2:
	var blocked := _label_obstacles()
	blocked.append(Rect2(center - Vector2(80,80),Vector2(160,160)))
	var preferred := Rect2(center + Vector2(90,-32), Vector2(218,65))
	return LabelLayout.place(preferred,Rect2(20,205,play_size.x-40,ground_y-213),blocked)


func _draw_route_choice() -> void:
	if view_state.phase != PHASE_RECOVERY or not view_state.stage.has("route_choice"):
		return
	var route: Dictionary = view_state.stage["route_choice"]
	var index := int(route["target"])
	if index >= target_states.size() or not target_states[index].is_available():
		return
	var wind: Dictionary = view_state.stage["winds"].back()
	var area := Rect2(Vector2(wind["pos"]) - Vector2(wind["size"]) * 0.5, wind["size"])
	draw_rect(area, Color(0.4, 0.8, 1.0, 0.06))
	draw_rect(area, Color(0.45, 0.85, 1.0, 0.8), false, 2.0)
	var label := Rect2(area.position + Vector2(-28, -70), Vector2(320, 36))
	draw_style_box(_hint_style(), label)
	draw_string(ThemeDB.fallback_font, label.position + Vector2(10, 25), "우회 경로", HORIZONTAL_ALIGNMENT_LEFT, 300, 20, Color.WHITE)
	if view_state.selected_target == index:
		var start: Vector2 = route["bypass"]
		var end := Vector2(start.x, area.position.y - 55)
		var safe_color := Color(0.45, 1.0, 0.75, 0.55)
		draw_dashed_line(start, end, safe_color, 2.0, 14)
		_draw_arrow_head(end, Vector2.UP, safe_color)


func _draw_approach_lane() -> void:
	var rect: Rect2 = capture_controller.get_approach_rect()
	if not rect.has_area(): return
	var color := Color(0.45, 1.0, 0.75, 0.3)
	draw_rect(rect, Color(color, 0.025))
	draw_dashed_line(Vector2(rect.position.x, rect.position.y), Vector2(rect.position.x, rect.end.y), color, 2.0, 12)
	draw_dashed_line(Vector2(rect.end.x, rect.position.y), rect.end, color, 2.0, 12)
	draw_dashed_line(Vector2(rect.position.x, rect.end.y), rect.end, color, 2.0, 12)
	# These ramps occupy the label's corner throughout the mission.
	if view_state.stage.get("id") in ["observatory","anti_practice"]: return
	var label_pos := Vector2(rect.position.x + 12, rect.end.y + 25)
	if view_state.stage.get("id") == "horizontal_intro":
		if not view_state.cargo_guide.is_empty(): return
		label_pos = Vector2(rect.position.x - 94, rect.end.y - 6)
	draw_string(ThemeDB.fallback_font, label_pos, "접근 구간", HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24, 18, Color(0.7, 1.0, 0.85))


func _draw_arrival_frame() -> void:
	if view_state.arrival_notice:
		var zone: Rect2 = capture_controller.get_recovery_zone_rect()
		var frame := zone.grow(12)
		draw_rect(frame, Color(UI.ACCENT, 0.035))
		draw_rect(frame, Color(UI.ACCENT, 0.25), false, 1.5)
		for corner in [Vector2.ZERO, Vector2(1,0), Vector2(0,1), Vector2.ONE]:
			var point: Vector2 = frame.position + frame.size*corner
			var inward: Vector2 = Vector2(1,1) - corner*2
			draw_line(point, point+Vector2(inward.x*30,0), UI.ACCENT, 4, true)
			draw_line(point, point+Vector2(0,inward.y*30), UI.ACCENT, 4, true)


func cargo_key_rect(pos: Vector2) -> Rect2:
	var width := 170.0 if view_state.cargo_guide.get("key","") == "Space" else 126.0
	var preferred := Rect2(pos - Vector2(width + 108, 24), Vector2(width,48))
	if view_state.cargo_guide.has("local_up"):
		preferred = Rect2(pos - Vector2(302,58),Vector2(194,116))
	var blocked := _label_obstacles()
	blocked.append(Rect2(pos - Vector2(90,90),Vector2(180,180)))
	if not view_state.observation_target.is_empty():
		blocked.append(observation_label_rect(view_state.observation_target.center))
	elif view_state.aim_preview.get("index",-1) >= 0:
		blocked.append(aim_label_rect(view_state.aim_preview.center))
	return LabelLayout.place(preferred,Rect2(20,210,play_size.x-40,ground_y-212),blocked)


func _draw_cargo_key(pos: Vector2) -> void:
	var guide := view_state.cargo_guide
	var rect := cargo_key_rect(pos)
	if guide.has("local_up"):
		_draw_lift_comparison(rect,guide.local_up)
		return
	var color := UI.WARNING if guide.action == "놓기" else UI.ACCENT
	var keycap := Rect2(rect.position+Vector2(9,7),Vector2(rect.size.x-86,34))
	draw_style_box(_hint_style(),rect)
	draw_rect(keycap,color)
	draw_string(ThemeDB.fallback_font,keycap.position+Vector2(0,25),guide.key,HORIZONTAL_ALIGNMENT_CENTER,keycap.size.x,22,Color("071c29"))
	draw_string(ThemeDB.fallback_font,Vector2(keycap.end.x,rect.position.y+32),guide.action,HORIZONTAL_ALIGNMENT_CENTER,72,22,color)


func _draw_lift_comparison(rect: Rect2, local_up: Vector2) -> void:
	draw_style_box(_hint_style(),rect)
	for beam: int in [1,0]:
		var origin := rect.position + Vector2(6,6 if beam == 1 else 60)
		var color: Color = BEAMS[beam].color
		var selected := beam == view_state.selected_beam
		var row := Rect2(origin,Vector2(rect.size.x-12,50))
		if selected:
			draw_rect(row,Color(color,0.15))
			draw_rect(row,color,false,2)
		var key := str(view_state.beam_key_slots.find(beam)+1)
		var cap := Rect2(origin+Vector2(9,9),Vector2(34,32))
		draw_rect(cap,color,selected,-1 if selected else 2)
		draw_string(ThemeDB.fallback_font,cap.position+Vector2(0,24),key,HORIZONTAL_ALIGNMENT_CENTER,34,22,Color("071c29") if selected else color)
		draw_string(ThemeDB.fallback_font,origin+Vector2(52,32),BEAMS[beam].short,HORIZONTAL_ALIGNMENT_CENTER,57,22,color)
		var axis := local_up if beam == 1 else Vector2.UP
		var center := origin + Vector2(144,25)
		var tip := center + axis * 18
		draw_line(center - axis * 16,tip,color,4,true)
		_draw_arrow_head(tip,axis,color)


func _draw_dock_turn(pos: Vector2, corner: Vector2) -> void:
	var start := pos + Vector2.UP * 105
	if start.y > corner.y:
		draw_dashed_line(start,corner,Color(BEAMS[1].color,0.8),4,12)
	var tip := corner + Vector2.LEFT * 132
	draw_line(corner,tip+Vector2.RIGHT*10,Color("162441"),9,true)
	draw_line(corner,tip+Vector2.RIGHT*10,BEAMS[4].color,4,true)
	_draw_arrow_head(tip,Vector2.LEFT,BEAMS[4].color)


func _draw_turntable(body: RigidBody2D) -> void:
	var center := body.global_position
	var ink := Color("153545")
	var axis := -body.global_transform.y.normalized()
	var ready := axis.dot(Vector2.UP) >= cos(CargoGuidance.LEVEL_TOLERANCE)
	var tone := UI.ACCENT if ready else UI.WARNING
	var base := center + Vector2(0,106)
	draw_rect(Rect2(base-Vector2(74,8),Vector2(148,18)),ink)
	draw_line(base-Vector2(68,3),base+Vector2(68,-3),tone,4)
	for x in [-42,0,42]:
		draw_line(base+Vector2(x,-7),base+Vector2(x,-24),Color(tone,0.5),3)
	if view_state.observation_active: return
	# Fixed notch marks screen up. The pointer follows the actual local lift axis.
	draw_arc(center,85,-PI/2-CargoGuidance.LEVEL_TOLERANCE,-PI/2+CargoGuidance.LEVEL_TOLERANCE,12,UI.ACCENT,10,true)
	draw_line(center+axis*68,center+axis*106,ink,10,true)
	draw_line(center+axis*68,center+axis*106,tone,5,true)
	_draw_arrow_head(center+axis*116,axis,tone)


func _damage_bar_rect(state: RecoveryTargetState) -> Rect2:
	var size: Vector2 = RECOVERY_OBJECTS[state.type_index].size
	var width := clampf(size.x * 1.7, 58.0, 110.0)
	return Rect2(state.body.global_position + Vector2(-width * 0.5, -size.y * 0.95 - 30.0), Vector2(width, 8))


func _show_target_info(selected: RecoveryTargetState) -> bool:
	if view_state.sandbox_mode and selected.damage_timer > 0.0:
		return false
	var index := view_state.selected_target
	var illuminated: bool = (view_state.beam_firing and view_state.aim_preview.get("index", -1) == index
		or view_state.observation_active and view_state.observation_target.get("index", -1) == index)
	return not illuminated and selected.body.global_position.y > 190 and not view_state.affected_fields.any(
		func(effect): return effect.index == index and effect.get("wind", false))


func _draw_target_health_bars() -> void:
	if view_state.phase == PHASE_RECOVERY and view_state.selected_target >= 0 and view_state.selected_target < target_states.size():
		var selected: RecoveryTargetState = target_states[view_state.selected_target]
		if selected.is_available() and view_state.intake_index != view_state.selected_target:
			var pos := selected.body.global_position
			if view_state.cargo_guide.has("turn_point"):
				_draw_dock_turn(pos, view_state.cargo_guide.turn_point)
			draw_arc(pos, 85.0, 0, TAU, 48, Color(0.5, 1.0, 0.8, 0.75), 2.0)
			if selected.on_turntable: _draw_turntable(selected.body)
			if not view_state.cargo_guide.get("key","").is_empty() and selected.damage_timer <= 0:
				_draw_cargo_key(pos)
			elif _show_target_info(selected):
				draw_string(ThemeDB.fallback_font, pos + INFO_OFFSET, "정보 대상 %d" % (view_state.selected_target + 1), HORIZONTAL_ALIGNMENT_LEFT, 180, 22, Color.WHITE)
	for index in range(target_states.size()):
		var state: RecoveryTargetState = target_states[index]
		if not state.is_available() or state.damage_timer <= 0.0:
			continue

		var bar := _damage_bar_rect(state)
		var bar_width := bar.size.x
		var bar_height := bar.size.y
		var bar_pos := bar.position
		var health_ratio := clampf(state.health / state.max_health, 0.0, 1.0)
		var alpha := clampf(state.damage_timer / DAMAGE_FEEDBACK_DURATION, 0.0, 1.0)
		var fill_color := Color(0.34, 1.0, 0.55)
		if health_ratio < 0.35:
			fill_color = Color(1.0, 0.25, 0.2)
		elif health_ratio < 0.65:
			fill_color = Color(1.0, 0.72, 0.18)
		fill_color.a = alpha

		draw_rect(bar.grow(2.0), Color(0.02, 0.03, 0.04, 0.82 * alpha), true)
		draw_rect(bar, Color(0.12, 0.12, 0.13, 0.9 * alpha), true)
		draw_rect(Rect2(bar_pos, Vector2(bar_width * health_ratio, bar_height)), fill_color, true)
		if index == view_state.selected_target:
			draw_rect(bar.grow(3.0), Color(0.4, 0.95, 1.0, 0.95 * alpha), false, 2.0)

		var text_pos := bar_pos + Vector2(bar_width + 10.0, 6.0 - (1.0 - alpha) * 18.0)
		var damage_text := "미세 손상" if state.last_damage < 0.05 else "-%.1f" % state.last_damage
		draw_string(ThemeDB.fallback_font, text_pos, damage_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(1.0, 0.34, 0.22, alpha))


func stability_label_rect() -> Rect2:
	return intake.panel if intake.visible else Rect2()


func field_label_layout() -> Dictionary:
	if view_state.field_preview.is_empty() and view_state.active_fields.is_empty() and view_state.affected_fields.is_empty():
		return {"preview":Rect2(), "active":[], "exposure":[]}
	var occupied := _label_obstacles()
	var observation := view_state.observation_target
	if not observation.is_empty(): occupied.append(observation_label_rect(to_local(observation.center)))
	var aim := view_state.aim_preview
	if not aim.is_empty() and int(aim.get("index", -1)) >= 0:
		occupied.append(aim_label_rect(aim.center))
	if view_state.selected_target >= 0 and view_state.selected_target < target_states.size():
		var selected: RecoveryTargetState = target_states[view_state.selected_target]
		if selected.is_available():
			occupied.append(Rect2(selected.body.global_position - Vector2(85, 123), Vector2(205, 208)))
			if not view_state.cargo_guide.get("key","").is_empty():
				occupied.append(cargo_key_rect(selected.body.global_position))
	if view_state.stage.get("field_planning", false):
		for wind in view_state.stage.get("winds", []):
			occupied.append(Rect2(wind.pos - wind.size * 0.5, wind.size))
	var bounds := Rect2(20, 240, play_size.x - 40, ground_y - 260)
	var exposure: Array[Rect2] = []
	for effect in view_state.affected_fields:
		var preferred := Rect2(effect.center + Vector2(-76,96),Vector2(152,34))
		var rect := LabelLayout.place(preferred,bounds,occupied)
		exposure.append(rect)
		occupied.append(rect)
	var preview_rect := Rect2()
	if not view_state.field_preview.is_empty() and not view_state.cargo_guide.get("field_applied",false):
		var center: Vector2 = view_state.field_preview.center
		var preferred := Rect2(Vector2(clampf(center.x + 28, 20, play_size.x - 290), clampf(center.y - 68, 270, ground_y - 108)), Vector2(270, 64))
		preview_rect = LabelLayout.place(preferred, bounds, occupied)
		occupied.append(preview_rect)
	var active: Array[Rect2] = []
	for field in view_state.active_fields:
		var center: Vector2 = field.center
		var preferred := Rect2(Vector2(clampf(center.x - 108, 20, play_size.x - 236), clampf(center.y + float(field.radius) + 10, 240, ground_y - 54)), Vector2(216, 34))
		var rect := LabelLayout.place(preferred, bounds, occupied)
		active.append(rect)
		occupied.append(rect)
	return {"preview": preview_rect, "active": active, "exposure":exposure}


func _draw_field_guides(layout: Dictionary) -> void:
	for i in range(view_state.active_fields.size()):
		var field: Dictionary = view_state.active_fields[i]
		var color: Color = BEAMS[int(field["kind"])]["color"]
		var label_rect: Rect2 = layout.active[i]
		draw_style_box(_hint_style(), label_rect)
		draw_string(ThemeDB.fallback_font, label_rect.position + Vector2(10, 24), "%s · %.1f초" % [BEAMS[int(field["kind"])]["short"], field["remaining"]], HORIZONTAL_ALIGNMENT_LEFT, 196, 20, color)
	var preview := view_state.field_preview
	if not layout.preview.has_area():
		# The field already covers the load. Do not invite a second payment.
		# Free aim still shows its normal placement and validation feedback.
		return
	var center: Vector2 = preview["center"]
	var radius := float(preview["radius"])
	var color: Color = BEAMS[int(preview["kind"])]["color"] if bool(preview["valid"]) else Color(1.0, 0.36, 0.28)
	draw_dashed_line(preview["origin"], center, Color(color, 0.7), 2.0, 12.0)
	for segment in range(32):
		var start := TAU * segment / 32.0
		draw_arc(center, radius, start, start + TAU / 48, 5, Color(color, 0.8), 2.0)
	draw_line(center - Vector2(14, 0), center + Vector2(14, 0), color, 3.0)
	draw_line(center - Vector2(0, 14), center + Vector2(0, 14), color, 3.0)
	var label_pos: Vector2 = layout.preview.position
	draw_style_box(_hint_style(), layout.preview)
	draw_string(ThemeDB.fallback_font, label_pos + Vector2(10, 25), "설치 예상 · 연료 %.0f" % float(preview["cost"]), HORIZONTAL_ALIGNMENT_LEFT, 250, 20, color)
	draw_string(ThemeDB.fallback_font, label_pos + Vector2(10, 51), str(preview.get("target_hint", "")), HORIZONTAL_ALIGNMENT_LEFT, 250, 21, Color.WHITE)



func _draw_field_exposure(layout: Dictionary) -> void:
	for i in view_state.affected_fields.size():
		var exposure := view_state.affected_fields[i]
		var kind := int(exposure["kind"])
		var color: Color = BEAMS[kind]["color"]
		var center: Vector2 = exposure["center"]
		var radius := 65.0 if kind == SLOW_FIELD_INDEX else 74.0
		draw_arc(center, radius, 0, TAU, 48, Color(color, 0.75), 2.0)
		var tag: Rect2 = layout.exposure[i]
		var text := "감속 적용" if kind == SLOW_FIELD_INDEX else "중력 %.0f%%" % (100.0 * float(exposure.gravity))
		if exposure.get("wind",false): text = "횡풍 제동"
		draw_style_box(_hint_style(),tag)
		draw_string(ThemeDB.fallback_font,tag.position+Vector2(0,24),text,HORIZONTAL_ALIGNMENT_CENTER,tag.size.x,20,color)


func _hint_style() -> StyleBoxFlat:
	if hint_style == null:
		hint_style = UI.panel_style(0)
		hint_style.bg_color.a = 0.96
	return hint_style


func _draw_flight() -> void:
	if view_state.flight.is_empty():
		return
	FlightDisplay.draw(self, view_state.flight, view_state.stage.get("id", ""),
		view_state.phase == PHASE_ESCAPE, view_state.tutorial_hint.contains("Enter"),
		view_state.deployment_label, play_size)
