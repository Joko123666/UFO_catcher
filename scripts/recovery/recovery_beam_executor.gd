extends Node

signal fuel_spend_requested(amount: float)

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")

const BEAMS := RecoveryData.BEAMS

var beam_controller: Node2D
var beam_loadout: Node
var target_controller: Node
var target_states: Array[RecoveryTargetState] = []
var object_data: Array = []
var beam_range := 980.0
var target_margin := 16.0
var fx_time := 0.0
var last_hit_index := -1
var last_hit_beam := -1
var last_prop_id := 0
var prop_query: Callable

# Residual lift gives time to release, select equipment and resume firing.
# Only an actual sustained translation hit replenishes this finite reserve.
const TRANSFER_DURATION := 2.4
const HANDOFF_DURATION := 6.0
const TRANSFER_ARM_DURATION := 0.35
const TRANSFER_LATERAL_BRAKE := 6.0
const TRANSFER_MAX_BRAKE_ACCELERATION := 1800.0
var transfer_target := -1
var transfer_beam := -1
var transfer_remaining := 0.0
var translation_hit_hold := 0.0
var translation_target := -1
var translation_beam := -1
var transfer_active := false
var lateral_braking := false
var handoff_used := false
var support_duration := TRANSFER_DURATION
const ROTATION_SUPPORT_DURATION := 2.4
const ROTATION_ARM_DURATION := 0.2
var rotation_target := -1
var rotation_beam := -1
var rotation_hold := 0.0
var rotation_remaining := 0.0
var rotation_active := false


func clear_transfer_support() -> void:
	_clear_rotation_support()
	_clear_translation_support()


func _clear_rotation_support() -> void:
	if _is_transfer_target_valid(rotation_target): target_states[rotation_target].body.sleeping = false
	rotation_target = -1
	rotation_beam = -1
	rotation_hold = 0.0
	rotation_remaining = 0.0
	rotation_active = false


func _clear_translation_support() -> void:
	# Gravity alone does not wake a body that fell asleep while being supported.
	if transfer_target >= 0 and transfer_target < target_states.size() and target_states[transfer_target].is_available():
		target_states[transfer_target].body.sleeping = false
	transfer_target = -1
	transfer_beam = -1
	transfer_remaining = 0.0
	translation_hit_hold = 0.0
	translation_target = -1
	translation_beam = -1
	transfer_active = false
	lateral_braking = false
	handoff_used = false
	support_duration = TRANSFER_DURATION


func begin_handoff(index: int) -> bool:
	# One explicit reaim/equipment action per qualified reserve. Repeated F or
	# equipment taps cannot keep cargo aloft; only sustained force recharges it.
	if handoff_used or transfer_remaining <= 0.0 or index != transfer_target or not _is_transfer_target_valid(index):
		return false
	handoff_used = true
	support_duration = HANDOFF_DURATION
	transfer_remaining = HANDOFF_DURATION
	return true


func _is_transfer_target_valid(index: int) -> bool:
	if index < 0 or index >= target_states.size() or beam_controller == null:
		return false
	var state: RecoveryTargetState = target_states[index]
	if not state.is_available() or state.health <= 0.0 or state.body.freeze:
		return false
	var pivot: Vector2 = beam_controller.beam_emitter_pivot.global_position
	return pivot.distance_to(state.body.global_position) <= beam_range and (not beam_controller.obstruction_query.is_valid() or beam_controller.obstruction_query.call(pivot, state.body.global_position).is_empty())


func update_transfer_support(delta: float, primary_held := false) -> void:
	if delta <= 0.0:
		return
	transfer_active = false
	lateral_braking = false
	rotation_active = false
	if last_hit_index >= 0 and last_hit_beam in [2, 3] and _is_transfer_target_valid(last_hit_index) and bool(target_states[last_hit_index].body.get_meta("rotation_support", false)):
		# Rotation cancels the old translation reserve and qualifies separately.
		_clear_translation_support()
		_update_rotation_support(delta)
		return
	if last_hit_index >= 0:
		_clear_rotation_support()
	elif rotation_target >= 0:
		_update_rotation_support(delta)
		return
	if last_hit_index >= 0:
		# A single valid target and beam must qualify together. Rotation,
		# frozen cargo and intermittent touches cannot pool charging time.
		if last_hit_beam not in [0, 1, 4, 5] or not _is_transfer_target_valid(last_hit_index):
			clear_transfer_support()
			return
		if translation_target != last_hit_index or translation_beam != last_hit_beam:
			# A stray ray can briefly graze the next cargo behind the intended
			# target. Keep only the old target's decaying earned reserve until
			# the new cargo qualifies; never move or refresh it on a short touch.
			if transfer_target == last_hit_index or transfer_remaining <= 0.0 or not _is_transfer_target_valid(transfer_target):
				clear_transfer_support()
			else:
				translation_hit_hold = 0.0
			translation_target = last_hit_index
			translation_beam = last_hit_beam
		translation_hit_hold += delta
		if translation_hit_hold + 0.000001 >= TRANSFER_ARM_DURATION:
			transfer_target = last_hit_index
			transfer_beam = last_hit_beam
			transfer_remaining = TRANSFER_DURATION
			handoff_used = false
			support_duration = TRANSFER_DURATION
		elif transfer_remaining > 0.0:
			_apply_transfer_reserve(delta, primary_held)
		return
	translation_hit_hold = 0.0
	translation_target = -1
	translation_beam = -1
	_apply_transfer_reserve(delta, primary_held)


func _apply_transfer_reserve(delta: float, primary_held: bool) -> void:
	transfer_remaining = maxf(0.0, transfer_remaining - delta)
	if transfer_remaining <= 0.0 or not _is_transfer_target_valid(transfer_target):
		clear_transfer_support()
		return
	var body: RigidBody2D = target_states[transfer_target].body
	var direct := PhysicsServer2D.body_get_direct_state(body.get_rid())
	if direct == null:
		return
	# A released lateral beam brakes its residual horizontal momentum during
	# the same finite handoff reserve. Held Space and reaiming misses preserve
	# transport momentum. No steering, extra lift duration or spin correction.
	var horizontal_brake := 0.0
	if transfer_beam in [4, 5] and not primary_held:
		horizontal_brake = clampf(-body.linear_velocity.x * minf(TRANSFER_LATERAL_BRAKE, 1.0 / maxf(delta, 0.0001)),
			-TRANSFER_MAX_BRAKE_ACCELERATION, TRANSFER_MAX_BRAKE_ACCELERATION)
		lateral_braking = true
	var vertical_brake := -body.linear_velocity.y * minf(5.0, 1.0 / maxf(delta, 0.0001))
	body.apply_central_force(Vector2(horizontal_brake, vertical_brake - direct.total_gravity.y) * body.mass)
	transfer_active = true


func _update_rotation_support(delta: float) -> void:
	if last_hit_index >= 0:
		if not _is_transfer_target_valid(last_hit_index):
			_clear_rotation_support(); return
		if rotation_target != last_hit_index or rotation_beam != last_hit_beam or rotation_hold <= 0.0:
			_clear_rotation_support()
			rotation_target = last_hit_index; rotation_beam = last_hit_beam
		rotation_hold += delta
		if rotation_hold + 0.000001 >= ROTATION_ARM_DURATION:
			rotation_remaining = ROTATION_SUPPORT_DURATION
		return
	rotation_hold = 0.0
	rotation_remaining = maxf(0.0, rotation_remaining - delta)
	if rotation_remaining <= 0.0 or not _is_transfer_target_valid(rotation_target):
		_clear_rotation_support(); return
	var body: RigidBody2D = target_states[rotation_target].body
	var direct := PhysicsServer2D.body_get_direct_state(body.get_rid())
	if direct == null: return
	# Only vertical braking. No extra torque, lateral steering or stored altitude.
	body.apply_central_force(Vector2(0, -direct.total_gravity.y - body.linear_velocity.y * minf(5.0, 1.0 / delta)) * body.mass)
	rotation_active = true


func invalidate_target(index: int) -> void:
	# A capture can concern a different body from the current beam target.
	if transfer_target == index or translation_target == index:
		_clear_translation_support()
	if rotation_target == index:
		_clear_rotation_support()
	if last_hit_index == index:
		last_hit_index = -1
		last_hit_beam = -1


func _snapshot_target_valid(index: int) -> bool:
	return index >= 0 and index < target_states.size() and target_states[index].is_available() and target_states[index].health > 0.0


# A held lateral beam can lose contact while the same cargo still has its
# earned transfer reserve. This read-only check never extends that reserve.
func is_lateral_transfer(index: int) -> bool:
	if index < 0: return false
	if last_hit_index == index: return last_hit_beam in [4,5]
	return transfer_target == index and transfer_beam in [4,5] and transfer_remaining > 0.0


func get_transfer_snapshot() -> Dictionary:
	# Presentation is read-only, including between queue_free and the next tick.
	if rotation_active and _snapshot_target_valid(rotation_target):
		return {"index":rotation_target, "seconds":rotation_remaining, "duration":ROTATION_SUPPORT_DURATION, "rotation":true, "lateral_braking":false, "position":target_states[rotation_target].body.global_position}
	if not transfer_active or not _snapshot_target_valid(transfer_target):
		return {}
	return {"index": transfer_target, "seconds": transfer_remaining, "duration": support_duration, "handoff": handoff_used, "lateral_braking": lateral_braking,
		"position": target_states[transfer_target].body.global_position}


func setup(
	next_beam_controller: Node2D,
	next_beam_loadout: Node,
	next_target_controller: Node,
	next_target_states: Array[RecoveryTargetState],
	next_object_data: Array,
	next_beam_range: float,
	next_target_margin: float
) -> void:
	beam_controller = next_beam_controller
	beam_loadout = next_beam_loadout
	target_controller = next_target_controller
	target_states = next_target_states
	object_data = next_object_data
	beam_range = next_beam_range
	target_margin = next_target_margin


func update_fire(delta: float, firing: bool, available_fuel: float) -> bool:
	last_prop_id = 0
	last_hit_index = -1
	last_hit_beam = -1
	fx_time += delta
	if not firing or beam_controller == null or beam_loadout == null:
		stop()
		return false

	beam_loadout.ensure_selected_available()
	var beam_index: int = beam_loadout.selected_beam
	if beam_index < 0 or beam_index >= BEAMS.size() or RecoveryData.FIELDS.has(beam_index):
		stop()
		return false

	var beam: Dictionary = BEAMS[beam_index]
	var fuel_cost: float = float(beam["fuel"]) * float(beam_loadout.get_power_fuel()) * delta
	if available_fuel <= 0.0:
		stop()
		return false
	fuel_spend_requested.emit(fuel_cost)
	if maxf(0.0, available_fuel - fuel_cost * beam_loadout.global_fuel()) <= 0.0:
		stop()
		return false

	var beam_target := get_aim_preview()
	var direction: Vector2 = beam_target["direction"]
	var origin: Vector2 = beam_target["origin"]
	var hit_index := int(beam_target["index"])
	var effect_position: Vector2 = beam_target["position"]
	var target_body: RigidBody2D = beam_target.get("prop")

	if hit_index >= 0 and hit_index < target_states.size():
		target_body = target_states[hit_index].body

	set_beam_visual(beam_index, origin, effect_position, target_body != null, beam_target.get("blocked", false))
	if target_body == null:
		beam_controller.hide_force_effects()
		return true

	if hit_index >= 0:
		apply_effect(beam_index, hit_index, effect_position, direction, delta)
		last_hit_index = hit_index
		last_hit_beam = beam_index
	else:
		# Props receive the equipped force but never arm cargo handoff support.
		last_prop_id = target_body.get_instance_id()
		_apply_force(beam_index, target_body, effect_position, direction, delta)
	update_force_effect(beam_index, effect_position, direction, target_body)
	return true


func find_target(origin: Vector2, direction: Vector2) -> Dictionary:
	return beam_controller.find_target(
		origin,
		direction,
		target_states,
		object_data,
		beam_range,
		target_margin
	)


func get_aim_preview(scanning := false) -> Dictionary:
	# Pure query shared by preview and firing: no fuel, force, or selection writes.
	var direction := Vector2.DOWN.rotated(deg_to_rad(beam_loadout.angle))
	var origin := get_beam_origin(direction)
	var result := find_target(origin, direction)
	if prop_query.is_valid() and (scanning or not beam_loadout.is_field()) and direction.dot(result.position - origin) > 0.0:
		var prop_hit: Dictionary = prop_query.call(origin, result.position)
		if not prop_hit.is_empty():
			result = prop_hit
	result["origin"] = origin
	result["direction"] = direction
	result["beam"] = beam_loadout.selected_beam
	result["force_direction"] = Vector2.ZERO
	var index := int(result["index"])
	if index >= 0:
		result["center"] = beam_controller.MassProfile.world_center(target_states[index].body)
		result["force_direction"] = beam_controller.get_beam_force_direction(beam_loadout.selected_beam, target_states[index].body, result["position"], direction)
	return result


func apply_effect(index: int, target_index: int, hit_position: Vector2, beam_direction: Vector2, delta: float) -> void:
	if target_index < 0 or target_index >= target_states.size() or RecoveryData.FIELDS.has(index):
		return
	var target_body: RigidBody2D = target_states[target_index].body
	target_states[target_index].end_settling()
	if index in [4, 5] and object_data[target_states[target_index].type_index].get("id") == "wheelbarrow":
		target_controller.relieve_handle(target_body, delta)
	if target_states[target_index].on_turntable and index in [0, 1, 4, 5]:
		target_states[target_index].on_turntable = false
		target_body.gravity_scale = 1.0
	_apply_force(index, target_body, hit_position, beam_direction, delta)


func _apply_force(index: int, target_body: RigidBody2D, hit_position: Vector2, beam_direction: Vector2, delta: float) -> void:
	beam_controller.apply_beam_effect(
		index,
		target_body,
		hit_position,
		beam_direction,
		beam_loadout.get_power_force(),
		beam_loadout.get_power_max_speed(),
		delta
	)


func get_beam_origin(direction: Vector2) -> Vector2:
	return beam_controller.get_beam_origin(direction)


func set_beam_visual(index: int, origin: Vector2, hit_position: Vector2, hit_target: bool, blocked := false) -> void:
	beam_controller.set_beam_visual(
		index,
		origin,
		hit_position,
		hit_target,
		beam_loadout.get_power_force(),
		beam_loadout.power_index,
		fx_time,
		blocked
	)


func update_force_effect(index: int, contact_position: Vector2, beam_direction: Vector2, target_body: RigidBody2D) -> void:
	beam_controller.update_force_effect(index, contact_position, beam_direction, target_body, fx_time)


func stop() -> void:
	last_prop_id = 0
	last_hit_index = -1
	last_hit_beam = -1
	if beam_controller != null:
		beam_controller.hide_beam_lines()
