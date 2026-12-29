extends RigidBody2D

signal impact(collider: Node, speed: float, normal: Vector2, point: Vector2)

# The solver can remove almost all of the closing speed before reporting a
# contact. Sample after pilot controls but before the next physics step.
var incoming_velocity := Vector2.ZERO
var incoming_spin := 0.0
var incoming_center := Vector2.ZERO
var last_impact := {}
const Ground := preload("res://scripts/recovery/recovery_ground.gd")
const CONTACT_GAP := 4
const SAFE_SPEED := 95.0


# Rotated silhouettes can rock onto a second foot after placement.
# Only the original patch of ground is eligible, before the first control hit.
@onready var spawn_point := global_position
var settling_left := 1.0


func _physics_process(delta: float) -> void:
	if freeze:
		incoming_velocity = Vector2.ZERO
		incoming_spin = 0.0
		last_impact.clear()
		return
	if settling_left > 0.0:
		settling_left = maxf(0.0, settling_left - delta)
		if global_position.distance_to(spawn_point) > 60.0:
			settling_left = 0.0
	incoming_velocity = linear_velocity
	incoming_spin = angular_velocity
	incoming_center = to_global(center_of_mass)


func incoming_at(point: Vector2) -> Vector2:
	return incoming_velocity + (point - incoming_center).orthogonal() * -incoming_spin


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if state.get_contact_count() == 0 or freeze or is_queued_for_deletion():
		return
	var tick := Engine.get_physics_frames()
	var strongest := {}
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i) as Node
		if not is_instance_valid(other) or other.is_queued_for_deletion():
			continue
		var id := other.get_instance_id()
		if tick - int(last_impact.get(id, -CONTACT_GAP)) < CONTACT_GAP:
			continue
		var normal := state.get_contact_local_normal(i)
		var point := state.get_contact_local_position(i)
		var other_velocity := state.get_contact_collider_velocity_at_position(i)
		if other.get_script() == get_script():
			other_velocity = other.incoming_at(point)
		var closing := -(incoming_at(point) - other_velocity).dot(normal)
		var impulse_speed := absf(state.get_contact_impulse(i).dot(normal)) * state.inverse_mass
		var speed := maxf(closing, impulse_speed)
		if speed <= SAFE_SPEED or (strongest.has(id) and speed <= strongest[id].speed):
			continue
		if settling_left > 0.0 and other is Ground and normal.y < -0.9 and speed <= 250.0:
			continue
		strongest[id] = {"other":other, "speed":speed, "normal":normal, "point":point}
	# Multiple hulls and adjacent floor triangles often touch in the same step.
	for id in strongest:
		var hit: Dictionary = strongest[id]
		last_impact[id] = tick
		impact.emit(hit.other, hit.speed, hit.normal, hit.point)
