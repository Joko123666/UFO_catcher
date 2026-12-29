extends Node

var beam_index_by_slot: Array = [1,2,3,4,5,0,6,7]
var primary_needs_release := false
var primary_press_consumed := false
var observation_enabled := false
var observation_needs_release := false
var blocked_steer_actions: Array[StringName] = []
var _discarded_presses: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	# Catch release/repress pairs even when both arrive between physics ticks.
	if not _discarded_presses.is_empty() and event.is_pressed() and not event.is_echo():
		for action in _discarded_presses.duplicate():
			if event.is_action_pressed(action):
				_discarded_presses.erase(action)
	if event.is_action_released(&"beam_observe"):
		observation_needs_release = false
	if observation_enabled and Input.is_action_pressed(&"beam_observe") and (event.is_action_pressed(&"beam_observe") or event.is_action_pressed(&"beam_fire")):
		require_primary_release()
	if event.is_action_released(&"beam_fire"):
		primary_needs_release = false
		primary_press_consumed = false
	for action in blocked_steer_actions.duplicate():
		if event.is_action_released(action):
			blocked_steer_actions.erase(action)

signal reset_requested
signal target_next_requested
signal beam_cycle_requested(direction: int)
signal beam_power_step_requested(direction: int)
signal beam_selected(index: int)

const DIRECT_BEAM_ACTIONS: Array[StringName] = [
	&"beam_1",
	&"beam_2",
	&"beam_3",
	&"beam_4",
	&"beam_5",
	&"beam_6",
	&"beam_7",
	&"beam_8",
]
const RECOVERY_ACTIONS: Array[StringName] = [
	&"target_next",
	&"beam_select_next",
	&"beam_select_previous",
]
const POWER_ACTIONS: Array[StringName] = [&"beam_power_up", &"beam_power_down"]
const POLLED_ACTIONS := RECOVERY_ACTIONS + DIRECT_BEAM_ACTIONS + POWER_ACTIONS


func poll_global_actions() -> bool:
	if Input.is_action_just_pressed(&"reset_stage"):
		return route_action(&"reset_stage")
	return false


func discard_pending_recovery_presses() -> void:
	# Consuming a key event does not clear Godot's next physics-tick action.
	_discarded_presses.clear()
	for action in POLLED_ACTIONS:
		if Input.is_action_just_pressed(action) or Input.is_action_pressed(action):
			_discarded_presses.append(action)


func poll_recovery_actions() -> void:
	for action in POLLED_ACTIONS:
		if Input.is_action_just_pressed(action) and action not in _discarded_presses and action not in blocked_steer_actions:
			route_action(action)
	_discarded_presses.clear()


func route_action(action: StringName) -> bool:
	match action:
		&"reset_stage":
			reset_requested.emit()
			return true
		&"target_next":
			target_next_requested.emit()
			return true
		&"beam_select_next":
			beam_cycle_requested.emit(1)
			return true
		&"beam_select_previous":
			beam_cycle_requested.emit(-1)
			return true
		&"beam_power_up":
			beam_power_step_requested.emit(1)
			return true
		&"beam_power_down":
			beam_power_step_requested.emit(-1)
			return true

	var beam_index := DIRECT_BEAM_ACTIONS.find(action)
	if beam_index >= 0:
		beam_selected.emit(int(beam_index_by_slot[beam_index]))
		return true
	return false


func get_steer_axis() -> float:
	_refresh_released_controls()
	return _steer_strength(&"beam_angle_right") - _steer_strength(&"beam_angle_left")


func get_flight_axis() -> Vector2:
	return Vector2(get_steer_axis(), _steer_strength(&"beam_power_down") - _steer_strength(&"beam_power_up"))


func _steer_strength(action: StringName) -> float:
	return 0.0 if action in blocked_steer_actions else Input.get_action_strength(action)


func is_primary_action_pressed() -> bool:
	if observation_enabled and Input.is_action_pressed(&"beam_observe"):
		require_primary_release()
		return false
	if primary_needs_release:
		if not Input.is_action_pressed(&"beam_fire"):
			primary_needs_release = false
		return false
	return Input.is_action_pressed(&"beam_fire")


func require_primary_release() -> void:
	primary_needs_release = Input.is_action_pressed(&"beam_fire")


func require_controls_release() -> void:
	require_primary_release()
	observation_needs_release = Input.is_action_pressed(&"beam_observe")
	blocked_steer_actions.clear()
	for action in [&"beam_angle_left", &"beam_angle_right", &"beam_power_up", &"beam_power_down"]:
		if Input.is_action_pressed(action):
			blocked_steer_actions.append(action)


func _refresh_released_controls() -> void:
	if not Input.is_action_pressed(&"beam_observe"):
		observation_needs_release = false
	if not Input.is_action_pressed(&"beam_fire"):
		primary_needs_release = false
	for action in blocked_steer_actions.duplicate():
		if not Input.is_action_pressed(action):
			blocked_steer_actions.erase(action)


func get_release_hint() -> String:
	_refresh_released_controls()
	var keys: Array[String] = []
	if &"beam_angle_left" in blocked_steer_actions:
		keys.append("A")
	if &"beam_angle_right" in blocked_steer_actions:
		keys.append("D")
	if &"beam_power_up" in blocked_steer_actions:
		keys.append("W")
	if &"beam_power_down" in blocked_steer_actions:
		keys.append("S")
	if primary_needs_release:
		keys.append("Space")
	if observation_needs_release:
		keys.append("V")
	return " / ".join(keys) + "를 놓은 뒤 다시 조작하세요" if not keys.is_empty() else ""


func is_precision_aim_pressed() -> bool:
	return Input.is_action_pressed(&"beam_precision_aim")


func is_observation_pressed() -> bool:
	_refresh_released_controls()
	return observation_enabled and not observation_needs_release and Input.is_action_pressed(&"beam_observe")


func is_primary_action_just_pressed() -> bool:
	if not is_primary_action_pressed() or primary_press_consumed or not Input.is_action_just_pressed(&"beam_fire"):
		return false
	primary_press_consumed = true
	return true


func get_distance_axis() -> float:
	_refresh_released_controls()
	var farther := 0.0 if &"beam_power_up" in blocked_steer_actions else Input.get_action_strength(&"beam_power_up")
	var nearer := 0.0 if &"beam_power_down" in blocked_steer_actions else Input.get_action_strength(&"beam_power_down")
	return farther - nearer


func require_distance_release() -> void:
	for action in [&"beam_power_up", &"beam_power_down"]:
		if Input.is_action_pressed(action) and action not in blocked_steer_actions:
			blocked_steer_actions.append(action)
