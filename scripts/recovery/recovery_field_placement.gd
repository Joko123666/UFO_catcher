extends RefCounted

const Data := preload("res://scripts/recovery/recovery_data.gd")

var target_index := -1
var beam_loadout: Node
var target_controller: Node
var target_states: Array
var field_controller: Node
var obstacles: RefCounted
var emitter: Node2D
var crosswinds: Array = []
var prepared_targets := {}


func setup(loadout: Node, targets: Node, states: Array, fields: Node, blockers: RefCounted, pivot: Node2D) -> void:
	beam_loadout = loadout
	target_controller = targets
	target_states = states
	field_controller = fields
	obstacles = blockers
	emitter = pivot


func configure_stage(stage: Dictionary) -> void:
	prepared_targets.clear()
	crosswinds.clear()
	if not stage.get("field_planning", false): return
	for wind in stage.get("winds", []):
		if absf(wind.force.x) >= 500:
			crosswinds.append(Rect2(wind.pos - wind.size * 0.5, wind.size))


# Cover both the resting cargo and the leading edge of a strong crosswind.
# Once the cargo starts moving, normal tracking and approach advice take over.
func wind_intercept(index: int) -> Vector2:
	return _wind_entry(index, false)


func _wind_entry(index: int, preview_approach: bool) -> Vector2:
	if crosswinds.is_empty() or index < 0 or index >= target_states.size(): return Vector2.INF
	if prepared_targets.has(index) or field_controller.fields.has(Data.SLOW_FIELD_INDEX): return Vector2.INF
	var state = target_states[index]
	if not state.is_available() or state.health <= 0 or state.body.freeze: return Vector2.INF
	var point: Vector2 = state.body.global_position
	var velocity: Vector2 = state.body.linear_velocity
	var moving := velocity.length() > 40
	if moving and (not preview_approach or absf(velocity.y) > 40): return Vector2.INF
	var radius: float = field_controller.field_config(Data.SLOW_FIELD_INDEX).radius
	for zone: Rect2 in crosswinds:
		var gap := point.y - zone.end.y
		if gap <= 0 or gap >= radius: continue
		var center := Vector2(point.x, zone.end.y)
		if point.x < zone.position.x or point.x >= zone.end.x: continue
		if moving and (zone.get_center().x - point.x) * velocity.x <= 0: continue
		if obstacles.is_clear(emitter.global_position, center) and obstacles.is_clear(center, point):
			return center
	return Vector2.INF


func aim_point(index: int) -> Vector2:
	if beam_loadout.selected_beam == Data.SLOW_FIELD_INDEX:
		var intercept := wind_intercept(index)
		if intercept.is_finite(): return intercept
	return target_states[index].body.global_position


func wind_hint(index: int, fuel: float) -> String:
	if beam_loadout.is_field() and (beam_loadout.selected_beam != Data.SLOW_FIELD_INDEX or target_index != index):
		return ""
	# Mention the next tool while coasting into a strong crosswind. Aim,
	# duration and deployment still require a nearly stationary target.
	if not _wind_entry(index, not beam_loadout.is_field()).is_finite() or not beam_loadout.is_beam_available(Data.SLOW_FIELD_INDEX): return ""
	if field_controller.effective_cost(Data.SLOW_FIELD_INDEX) > fuel: return ""
	if target_states[index].body.linear_velocity.length() > 40:
		return "횡풍 흔들림 · 7 준비 · 정지 후 Space"
	return "Space · 횡풍 입구에 설치" if beam_loadout.is_field() else "횡풍 흔들림 · 7 → Space 미리 설치"


func deploy(preview: Dictionary, fuel: float) -> void:
	if field_controller.deploy(preview.kind, preview.center, fuel, preview.wind_setup) and preview.wind_setup:
		prepared_targets[target_index] = field_controller.fields[preview.kind].get_instance_id()


func _has_prepared_field(index: int) -> bool:
	var field = field_controller.fields.get(Data.SLOW_FIELD_INDEX)
	return is_instance_valid(field) and prepared_targets.get(index) == field.get_instance_id()


# Preserve the original ray only while it still points at this exact setup.
# F, free placement, a replacement field or a moving target ends the hold.
func at_prepared_entry(index: int) -> bool:
	if index < 0 or target_index != index or beam_loadout.selected_beam != Data.SLOW_FIELD_INDEX: return false
	if not _has_prepared_field(index) or not target_error().is_empty(): return false
	var field = field_controller.fields[Data.SLOW_FIELD_INDEX]
	var body: RigidBody2D = target_states[index].body
	if body.freeze or body.linear_velocity.length() > 40 or get_center().distance_to(field.global_position) >= 1.0: return false
	return field_controller.get_strength(Data.SLOW_FIELD_INDEX, body.global_position) > 0


func arm() -> void:
	var state = target_controller.get_selected_state()
	target_index = target_controller.selected_index if state != null and state.is_available() and state.health > 0 else -1
	if target_index >= 0: aim_at(aim_point(target_index))


func target_error() -> String:
	if target_index < 0: return ""
	if target_index >= target_states.size() or not target_states[target_index].is_available() or target_states[target_index].health <= 0:
		return "대상 없음 · Tab 새 대상 / A/D 자유 배치"
	return ""


func sync_aim() -> bool:
	if beam_loadout.is_field() and target_index >= 0 and target_error().is_empty():
		aim_at(aim_point(target_index))
		return true
	return false


func aim_at(point: Vector2) -> bool:
	var offset := point - emitter.global_position
	var desired := rad_to_deg(Vector2.DOWN.angle_to(offset))
	beam_loadout.angle = clampf(desired, -beam_loadout.MAX_BEAM_ANGLE, beam_loadout.MAX_BEAM_ANGLE)
	beam_loadout.field_distance = clampf(offset.length(), Data.FIELD_MIN_DISTANCE, Data.FIELD_MAX_DISTANCE)
	return absf(desired) > beam_loadout.MAX_BEAM_ANGLE or not is_equal_approx(offset.length(), beam_loadout.field_distance)


func get_center() -> Vector2:
	return emitter.global_position + Vector2.DOWN.rotated(deg_to_rad(beam_loadout.angle)) * beam_loadout.field_distance


func get_preview(fuel: float) -> Dictionary:
	var center := get_center()
	var error := target_error()
	if error.is_empty(): error = field_controller.placement_error(beam_loadout.selected_beam, center, fuel)
	var selected: RigidBody2D = null
	if target_index < 0:
		selected = target_controller.get_selected_body()
	elif target_index < target_states.size() and target_states[target_index].is_available():
		selected = target_states[target_index].body
	var config: Dictionary = field_controller.field_config(beam_loadout.selected_beam)
	var radius: float = config.radius
	# The outer edge has zero field strength; only the interior affects a body.
	var in_range := is_instance_valid(selected) and not selected.is_queued_for_deletion() and center.distance_to(selected.global_position) < radius
	var shielded: bool = is_instance_valid(selected) and not selected.is_queued_for_deletion() and not obstacles.is_clear(center, selected.global_position)
	in_range = in_range and not shielded
	var target_hint := "자유 배치 · F 대상 맞춤"
	if is_instance_valid(selected) and not selected.is_queued_for_deletion():
		target_hint = "정보 대상 %d · 범위 %s" % [target_controller.selected_index + 1, "안" if in_range else "밖"]
		if shielded:
			target_hint = "정보 대상 %d · 차단판 뒤" % (target_controller.selected_index + 1)
	if target_index >= 0 and error.is_empty():
		if not in_range: error = "대상 범위 밖 · A/D·W/S 자유 배치"
		target_hint = "대상 맞춤 · A/D·W/S 조절"
	var intercept := wind_intercept(target_index) if beam_loadout.selected_beam == Data.SLOW_FIELD_INDEX else Vector2.INF
	var wind_setup := intercept.is_finite() and center.distance_to(intercept) < 1.0
	if wind_setup: target_hint = "횡풍 대비 +%.1f초" % Data.WIND_SETUP_SECONDS
	var lift_slot := 0
	if beam_loadout.selected_beam == Data.SLOW_FIELD_INDEX and _has_prepared_field(target_index) and in_range:
		if field_controller.get_strength(Data.SLOW_FIELD_INDEX, selected.global_position) > 0 and beam_loadout.is_beam_available(0):
			lift_slot = beam_loadout.key_slots().find(0) + 1
	return {"center": center, "origin": emitter.global_position, "kind": beam_loadout.selected_beam,
		"radius": radius, "duration": config.duration + (Data.WIND_SETUP_SECONDS if wind_setup else 0.0),
		"wind_setup": wind_setup, "lift_slot": lift_slot, "cost": field_controller.effective_cost(beam_loadout.selected_beam),
		"target_armed": target_index >= 0, "valid": error.is_empty(), "reason": error, "target_hint": target_hint, "target_in_range": in_range}
