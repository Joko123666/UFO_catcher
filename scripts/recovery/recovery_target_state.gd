extends RefCounted

var body: RigidBody2D
var type_index: int
var health: float
var max_health: float
var recovered := false
var damage_timer := 0.0
var last_damage := 0.0
var hull_hit_cooldown := 0.0
var slow_timer := 0.0


func _init(target_body: RigidBody2D, target_type_index: int, target_max_health: float) -> void:
	body = target_body
	type_index = target_type_index
	max_health = target_max_health
	health = target_max_health


func is_body_valid() -> bool:
	return is_instance_valid(body)


func is_available() -> bool:
	return not recovered and is_body_valid()


func apply_damage(amount: float, feedback_duration: float) -> bool:
	if recovered or amount <= 0.0:
		return false
	var was_alive := health > 0.0
	health = maxf(0.0, health - amount)
	damage_timer = feedback_duration
	last_damage = amount
	return was_alive and health <= 0.0


func tick_feedback(delta: float) -> void:
	damage_timer = maxf(0.0, damage_timer - delta)
	hull_hit_cooldown = maxf(0.0, hull_hit_cooldown - delta)


func start_hull_cooldown(duration: float) -> void:
	hull_hit_cooldown = maxf(hull_hit_cooldown, duration)


func apply_slow(duration: float) -> void:
	if recovered:
		return
	slow_timer = maxf(slow_timer, duration)


func update_slow(delta: float, linear_damp: float, angular_damp: float) -> void:
	if slow_timer <= 0.0:
		return
	var active_delta := minf(delta, slow_timer)
	slow_timer = maxf(0.0, slow_timer - active_delta)
	if not is_available():
		return
	body.linear_velocity *= pow(linear_damp, active_delta)
	body.angular_velocity *= pow(angular_damp, active_delta)


func mark_recovered() -> void:
	recovered = true
	slow_timer = 0.0


func set_frozen(frozen: bool) -> void:
	if not is_body_valid():
		return
	body.freeze = frozen
	if frozen:
		body.linear_velocity = Vector2.ZERO
		body.angular_velocity = 0.0
