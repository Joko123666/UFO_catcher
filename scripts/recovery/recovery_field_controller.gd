extends Node2D

signal fuel_spend_requested(amount: float)
signal field_deployed(kind: int)
signal slow_applied(state: RecoveryTargetState, delta: float, speed_before: float, spin_before: float)

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Field := preload("res://scripts/recovery/recovery_field.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")

var target_states: Array[RecoveryTargetState] = []
var fields: Dictionary = {}
var cooldowns: Dictionary = {}
var validate_position: Callable
var visibility_query: Callable
var feedback := ""
var feedback_remaining := 0.0
var upgrades: RefCounted

func field_config(kind: int) -> Dictionary:
	return upgrades.field_config(kind) if upgrades != null else Data.FIELDS[kind].duplicate()

func effective_cost(kind: int) -> float:
	return float(field_config(kind).cost) * (upgrades.global_fuel() if upgrades != null else 1.0)


func setup(states: Array[RecoveryTargetState], validator: Callable) -> void:
	target_states = states
	validate_position = validator


func placement_error(kind: int, center: Vector2, fuel: float) -> String:
	if not Data.FIELDS.has(kind):
		return "설치형 장비를 선택하세요"
	var invalid: String = validate_position.call(center) if validate_position.is_valid() else ""
	if not invalid.is_empty():
		return invalid
	if float(cooldowns.get(kind, 0.0)) > 0.00001:
		return "재설치 대기 %.1f초" % float(cooldowns[kind])
	if fuel < effective_cost(kind):
		return "연료 부족 · 필요 %.2f" % effective_cost(kind)
	return ""


func deploy(kind: int, center: Vector2, fuel: float, wind_setup := false) -> bool:
	var error := placement_error(kind, center, fuel)
	feedback_remaining = 1.4
	if not error.is_empty():
		feedback = error
		return false
	# Validate every precondition before replacing the existing field or paying.
	_remove_field(kind)
	var field := Field.new()
	add_child(field)
	var config := field_config(kind)
	if wind_setup and kind == Data.SLOW_FIELD_INDEX:
		config.duration += Data.WIND_SETUP_SECONDS
	field.configure(kind, center, config)
	if upgrades != null:
		field.visual_effect_rank = upgrades.level("beam_%d_effect" % kind)
		field.visual_efficiency_rank = upgrades.level("beam_%d_efficiency" % kind)
	fields[kind] = field
	cooldowns[kind] = float(Data.FIELDS[kind]["cooldown"])
	fuel_spend_requested.emit(float(field_config(kind)["cost"]))
	feedback = "%s 설치 완료" % Data.BEAMS[kind]["short"]
	field_deployed.emit(kind)
	return true


func get_strength(kind: int, point: Vector2) -> float:
	if not fields.has(kind):
		return 0.0
	if visibility_query.is_valid() and not visibility_query.call(fields[kind].global_position, point):
		return 0.0
	return fields[kind].strength_at(point)


func get_gravity_multiplier(point: Vector2, delta := 0.0) -> float:
	var kind := Data.ANTIGRAVITY_FIELD_INDEX
	var strength := get_strength(kind, point)
	if strength <= 0.0:
		return 1.0
	# Integrate the final partial tick consistently at different physics rates.
	var active_fraction := minf(1.0, float(fields[kind].remaining) / delta) if delta > 0 else 1.0
	return lerpf(1.0, fields[kind].gravity_scale, strength * active_fraction)


func apply_slow(delta: float) -> void:
	if not fields.has(Data.SLOW_FIELD_INDEX):
		return
	for state in target_states:
		if not state.is_available() or state.health <= 0.0 or state.body.freeze:
			continue
		var speed := state.body.linear_velocity.length()
		var spin := absf(state.body.angular_velocity)
		var active_delta := brake_body(state.body, delta)
		if active_delta > 0.0:
			state.end_settling()
			slow_applied.emit(state, active_delta, speed, spin)


func brake_body(body: RigidBody2D, delta: float) -> float:
	var field: Field = fields.get(Data.SLOW_FIELD_INDEX)
	if field == null:
		return 0.0
	var active_delta := minf(delta, field.remaining) * get_strength(Data.SLOW_FIELD_INDEX, body.global_position)
	if active_delta <= 0.0:
		return 0.0
	# Brake drift, spin and falls without fighting an upward transport beam.
	var desired_velocity := body.linear_velocity * pow(Data.FIELD_LINEAR_RETAIN, active_delta * field.slow_multiplier)
	desired_velocity.y = minf(desired_velocity.y, body.linear_velocity.y)
	body.linear_velocity = body.linear_velocity.move_toward(desired_velocity, Data.FIELD_MAX_BRAKE_ACCELERATION * active_delta)
	body.angular_velocity *= pow(Data.FIELD_ANGULAR_RETAIN, active_delta * field.slow_multiplier)
	return active_delta


func advance(delta: float) -> void:
	for kind in cooldowns.keys():
		cooldowns[kind] = maxf(0.0, float(cooldowns[kind]) - delta)
	feedback_remaining = maxf(0.0, feedback_remaining - delta)
	if feedback_remaining <= 0.0:
		feedback = ""
	for kind in fields.keys():
		var field: Field = fields[kind]
		field.remaining = maxf(0.0, field.remaining - delta)
		if field.remaining <= 0.00001:
			_remove_field(kind)
		else:
			field.queue_redraw()


func clear() -> void:
	for kind in fields.keys():
		_remove_field(kind)
	cooldowns.clear()
	feedback = ""
	feedback_remaining = 0.0


func _remove_field(kind: int) -> void:
	if fields.has(kind):
		var field: Field = fields[kind]
		remove_child(field)
		field.queue_free()
		fields.erase(kind)


func get_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for kind in fields:
		var field: Field = fields[kind]
		result.append({"kind": kind, "center": field.global_position, "remaining": field.remaining, "radius": field.radius})
	return result
