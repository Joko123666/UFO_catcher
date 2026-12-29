extends Node

signal target_selected(index: int, body: RigidBody2D, health: float, max_health: float)
signal target_selection_cleared()

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")

const TARGET_MAX_FALL_SPEED := RecoveryData.TARGET_MAX_FALL_SPEED
const GRAVITY_SPEED_FALLOFF_START := RecoveryData.GRAVITY_SPEED_FALLOFF_START
const WIND_MAX_SPEED := RecoveryData.WIND_MAX_SPEED
const RECOVERY_OBJECTS := RecoveryData.RECOVERY_OBJECTS

var target_states: Array[RecoveryTargetState] = []
var wind_areas: Array[Area2D] = []
var force_controller: Node2D
var collision_controller: Node2D
var field_controller: Node
var selected_index := 0


func setup(
	next_target_states: Array[RecoveryTargetState],
	next_wind_areas: Array[Area2D],
	next_force_controller: Node2D,
	next_collision_controller: Node2D
) -> void:
	target_states = next_target_states
	wind_areas = next_wind_areas
	force_controller = next_force_controller
	collision_controller = next_collision_controller


func select_index(index: int) -> bool:
	if index < 0 or index >= target_states.size() or not target_states[index].is_available():
		return false

	var state: RecoveryTargetState = target_states[index]
	selected_index = index
	target_selected.emit(index, state.body, state.health, state.max_health)
	return true


func clear_selection(emit_change := true) -> void:
	var had_selection := selected_index >= 0
	selected_index = -1
	if emit_change and had_selection:
		target_selection_cleared.emit()


func select_next_available() -> bool:
	var start_index := selected_index if selected_index >= 0 else 0
	for offset in range(target_states.size()):
		var index := wrapi(start_index + offset, 0, target_states.size())
		if select_index(index):
			return true
	clear_selection()
	return false


func select_next() -> bool:
	if target_states.is_empty():
		clear_selection()
		return false
	selected_index = wrapi(selected_index + 1, 0, target_states.size())
	return select_next_available()


func get_selected_state() -> RecoveryTargetState:
	if selected_index < 0 or selected_index >= target_states.size():
		return null
	return target_states[selected_index]


func get_selected_body() -> RigidBody2D:
	var state := get_selected_state()
	return state.body if state != null else null


func get_selected_health() -> float:
	var state := get_selected_state()
	return state.health if state != null else 0.0


func get_selected_max_health() -> float:
	var state := get_selected_state()
	return state.max_health if state != null else 0.0


func get_target_index(body: Node) -> int:
	return RecoveryTargetState.current_index(body, target_states)


func is_available_target(body: Node) -> bool:
	var index := get_target_index(body)
	return index >= 0 and index < target_states.size() and target_states[index].is_available()


func get_target_count() -> int:
	return target_states.size()


func get_target_data(index: int) -> Dictionary:
	if index >= 0 and index < target_states.size():
		return RECOVERY_OBJECTS[target_states[index].type_index]
	return RECOVERY_OBJECTS[0]


func get_selected_type_index(index := selected_index) -> int:
	if index >= 0 and index < target_states.size():
		return target_states[index].type_index
	return 1


func get_target_bodies() -> Array[RigidBody2D]:
	var bodies: Array[RigidBody2D] = []
	for state in target_states:
		bodies.append(state.body)
	return bodies


func get_type_indices() -> Array[int]:
	var type_indices: Array[int] = []
	for state in target_states:
		type_indices.append(state.type_index)
	return type_indices


func get_health_values() -> Array[float]:
	var health_values: Array[float] = []
	for state in target_states:
		health_values.append(state.health)
	return health_values


func get_max_health_values() -> Array[float]:
	var max_health_values: Array[float] = []
	for state in target_states:
		max_health_values.append(state.max_health)
	return max_health_values


func get_recovered_flags() -> Array[bool]:
	var recovered_flags: Array[bool] = []
	for state in target_states:
		recovered_flags.append(state.recovered)
	return recovered_flags


func apply_environment(delta: float) -> void:
	for index in range(target_states.size()):
		var state: RecoveryTargetState = target_states[index]
		if not state.is_available():
			continue

		_apply_cargo_motion(state, delta)
		for area in wind_areas:
			if area.overlaps_body(state.body):
				var force: Vector2 = area.get_meta("force")
				force_controller.apply_speed_limited_force(state.body, force, WIND_MAX_SPEED, delta)
				collision_controller.damage_target(index, float(area.get_meta("damage_per_second", 0.8)) * delta, "바람 압력")


# Unloading a long, low handle lets it rise as the wheel leaves the ramp.
# Only an actual lateral hit in a field can help. Never oppose manual rotation.
func relieve_handle(body: RigidBody2D, delta: float) -> void:
	if field_controller == null or body.freeze or body.inertia <= 0: return
	var tilt := wrapf(body.rotation, -PI, PI)
	if tilt <= deg_to_rad(5) or tilt >= deg_to_rad(60) or absf(body.angular_velocity) >= 0.7: return
	var relief: float = 1.0 - field_controller.get_gravity_multiplier(body.global_position, delta)
	if relief <= 0: return
	var travel := smoothstep(12.0, 35.0, absf(body.linear_velocity.x))
	var lever := smoothstep(deg_to_rad(5), deg_to_rad(20), tilt)
	body.apply_torque(-body.inertia * 3.2 * relief * travel * lever)


# A rising load can rock without changing the lift vector. Taper the torque
# before the intake and while the pilot deliberately turns the load.
func _apply_cargo_motion(state: RecoveryTargetState, delta: float) -> void:
	var body := state.body
	if body.freeze or body.linear_velocity.y > -35 or state.health <= 0: return
	var id: String = RECOVERY_OBJECTS[state.type_index].get("id", "")
	var y := body.global_position.y
	var travel := smoothstep(370.0, 490.0, y) * (1.0 - smoothstep(820.0, 920.0, y))
	if travel <= 0: return
	var acceleration := 0.0
	match id:
		"cow":
			# A gentle shift in still air, stronger when carried across a gust.
			acceleration = sin((900.0 - y) / 59.0) * (0.30 + 2.5 * smoothstep(55, 165, absf(body.linear_velocity.x)))
		"car", "tractor":
			# The engine and the tractor's rear wheel load opposite ends.
			acceleration = clampf(body.center_of_mass.x * 0.17, -1.8, 1.8)
			if field_controller != null:
				acceleration *= field_controller.get_gravity_multiplier(body.global_position, delta)
		"floor_lamp":
			acceleration = -clampf(body.linear_velocity.x / 70.0, -2.1, 2.1)
		"statue", "ceramic_vase":
			acceleration = -sin(body.rotation) * 2.0
		_:
			return
	# Ease out before a 37 degree lean. Never fight a large
	# intentional rotation or introduce a new source of motion on the ground.
	var turn := absf(wrapf(body.rotation, -PI, PI))
	if acceleration * wrapf(body.rotation, -PI, PI) > 0:
		travel *= 1.0 - smoothstep(0.42, 0.64, turn)
	travel *= 1.0 - smoothstep(0.55, 0.95, absf(body.angular_velocity))
	if field_controller != null:
		travel *= 1.0 - field_controller.get_strength(6, body.global_position)
	if body.inertia > 0:
		body.apply_torque(body.inertia * acceleration * travel)


func update_gravity_response(delta := 0.0) -> void:
	for state in target_states:
		if not state.is_available() or state.on_turntable:
			continue
		var body: RigidBody2D = state.body
		if body.linear_velocity.y > TARGET_MAX_FALL_SPEED:
			body.linear_velocity.y = TARGET_MAX_FALL_SPEED
		body.gravity_scale = force_controller.get_force_speed_multiplier(
			body.linear_velocity.y,
			TARGET_MAX_FALL_SPEED,
			GRAVITY_SPEED_FALLOFF_START,
			1.0
		)
		if field_controller != null and state.health > 0.0 and not body.freeze:
			var multiplier: float = field_controller.get_gravity_multiplier(body.global_position, delta)
			if multiplier < 1.0:
				state.end_settling()
			body.gravity_scale *= multiplier


func apply_upright_assist() -> void:
	for state in target_states:
		if not state.is_available():
			continue
		var body: RigidBody2D = state.body
		var assist_torque := get_upright_assist_torque(body, state.on_turntable)
		if not is_zero_approx(assist_torque):
			body.apply_torque(assist_torque)


func get_upright_assist_torque(body: RigidBody2D, on_turntable := false) -> float:
	# Brake residual spin instead of forcing a deliberately chosen pose upright.
	var direct := PhysicsServer2D.body_get_direct_state(body.get_rid())
	if direct == null or direct.inverse_inertia <= 0.0:
		return 0.0
	# A damped bearing stops at the player's angle, with no preferred orientation.
	var damping := 20.0 if on_turntable else RecoveryData.ROTATION_RELEASE_DAMPING
	return -body.angular_velocity * damping / direct.inverse_inertia


func set_targets_frozen(frozen: bool) -> void:
	for state in target_states:
		state.set_frozen(frozen)


func freeze_remaining_targets() -> void:
	for state in target_states:
		if not state.recovered:
			state.set_frozen(true)
