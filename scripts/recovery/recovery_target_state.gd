extends RefCounted

const CargoBody := preload("res://scripts/recovery/recovery_cargo_body.gd")

var body: RigidBody2D
var type_index: int
var health: float
var max_health: float
var recovered := false
# A training stand supports the center of mass until the first transport hit.
var on_turntable := false
var damage_timer := 0.0
var last_damage := 0.0
var damage_sources: Array[String] = []
var hull_hit_cooldown := 0.0
var observed := false
var mass_snapshot_valid := false
var observed_mass := 0.0
var center_of_mass_local := Vector2.ZERO


func refresh_mass_snapshot() -> bool:
	# Read during a physics update; AUTO does not update body.center_of_mass.
	if not is_available() or health <= 0.0:
		clear_observation()
		return false
	var physics_state := PhysicsServer2D.body_get_direct_state(body.get_rid())
	if physics_state == null:
		mass_snapshot_valid = false
		return false
	center_of_mass_local = physics_state.center_of_mass_local
	observed_mass = body.mass
	mass_snapshot_valid = true
	return true


func clear_observation() -> void:
	observed = false
	mass_snapshot_valid = false


func _init(target_body: RigidBody2D, target_type_index: int, target_max_health: float) -> void:
	body = target_body
	type_index = target_type_index
	max_health = target_max_health
	health = target_max_health


func is_body_valid() -> bool:
	return is_instance_valid(body) and not body.is_queued_for_deletion()


func is_available() -> bool:
	return not recovered and is_body_valid()


func end_settling() -> void:
	if body is CargoBody:
		body.settling_left = 0.0


func apply_damage(amount: float, feedback_duration: float, reason := "") -> bool:
	if recovered or amount <= 0.0:
		return false
	var was_alive := health > 0.0
	health = maxf(0.0, health - amount)
	damage_timer = feedback_duration
	last_damage = amount
	if was_alive and not reason.is_empty() and not damage_sources.has(reason):
		damage_sources.append(reason)
	return was_alive and health <= 0.0


func tick_feedback(delta: float) -> void:
	damage_timer = maxf(0.0, damage_timer - delta)
	hull_hit_cooldown = maxf(0.0, hull_hit_cooldown - delta)


func start_hull_cooldown(duration: float) -> void:
	hull_hit_cooldown = maxf(hull_hit_cooldown, duration)


func mark_recovered() -> void:
	recovered = true
	clear_observation()


func set_frozen(frozen: bool) -> void:
	if not is_body_valid():
		return
	body.freeze = frozen
	if frozen:
		body.linear_velocity = Vector2.ZERO
		body.angular_velocity = 0.0

# Metadata identifies a slot, not the lifetime of its occupant.
static func current_index(candidate: Node, states: Array) -> int:
	if not is_instance_valid(candidate) or candidate.is_queued_for_deletion() or not candidate.has_meta("target_index"):
		return -1
	var index := int(candidate.get_meta("target_index"))
	if index < 0 or index >= states.size() or not states[index].is_available() or states[index].body != candidate:
		return -1
	return index
