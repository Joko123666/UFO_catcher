extends Node2D

const MassProfile := preload("res://scripts/recovery/recovery_mass_profile.gd")
const BeamFx := preload("res://scripts/recovery/recovery_beam_fx.gd")

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryVisuals := preload("res://scripts/recovery/recovery_visuals.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")

const BEAMS := RecoveryData.BEAMS
const FORCE_SPEED_FALLOFF_START := RecoveryData.FORCE_SPEED_FALLOFF_START
const FORCE_REVERSE_BOOST := RecoveryData.FORCE_REVERSE_BOOST
const BEAM_FORCE_SCREEN_UP := RecoveryData.BEAM_FORCE_SCREEN_UP
const BEAM_FORCE_SCREEN_UP_MASS_ASSIST := RecoveryData.BEAM_FORCE_SCREEN_UP_MASS_ASSIST
const BEAM_FORCE_SCREEN_UP_MAX_SPEED := RecoveryData.BEAM_FORCE_SCREEN_UP_MAX_SPEED
const BEAM_FORCE_LOCAL_UP := RecoveryData.BEAM_FORCE_LOCAL_UP
const BEAM_FORCE_LOCAL_UP_MASS_ASSIST := RecoveryData.BEAM_FORCE_LOCAL_UP_MASS_ASSIST
const BEAM_FORCE_LOCAL_UP_MAX_SPEED := RecoveryData.BEAM_FORCE_LOCAL_UP_MAX_SPEED
const BEAM_FORCE_HORIZONTAL := RecoveryData.BEAM_FORCE_HORIZONTAL
const BEAM_FORCE_HORIZONTAL_MASS_ASSIST := RecoveryData.BEAM_FORCE_HORIZONTAL_MASS_ASSIST
const BEAM_FORCE_HORIZONTAL_MAX_SPEED := RecoveryData.BEAM_FORCE_HORIZONTAL_MAX_SPEED
const BEAM_FORCE_MAX_ANGULAR_SPEED := RecoveryData.BEAM_FORCE_MAX_ANGULAR_SPEED
const BEAM_ROTATION_TORQUE := RecoveryData.BEAM_ROTATION_TORQUE
const BEAM_ROTATION_MAX_SPEED := RecoveryData.BEAM_ROTATION_MAX_SPEED
const EMITTER_TIP_DISTANCE := RecoveryData.EMITTER_TIP_DISTANCE

var ufo: Node2D
var beam_emitter_pivot: Node2D
var ground_y := 1000.0
var beam_line: Line2D
var beam_fx: BeamFx
var beam_fx_lines: Array[Line2D] = []
var force_fx_ring: Line2D
var force_fx_arrow: Line2D
var force_fx_sparks: Array[Line2D] = []
var obstruction_query: Callable
var lift_clearance_query: Callable
const LIFT_HULL_MARGIN := 70.0
const LIFT_HULL_BRAKE := 600.0


func setup(next_ufo: Node2D, next_emitter_pivot: Node2D, next_ground_y: float, beam_width: float) -> void:
	ufo = next_ufo
	beam_emitter_pivot = next_emitter_pivot
	ground_y = next_ground_y
	_create_beam_lines(beam_width)
	_create_force_effects()


func _create_beam_lines(beam_width: float) -> void:
	beam_line = Line2D.new()
	beam_line.name = "BeamLine"
	beam_line.width = beam_width
	beam_line.default_color = Color(0.45, 0.9, 1.0, 0.65)
	beam_line.visible = false
	beam_line.z_index = 20
	beam_line.antialiased = true
	add_child(beam_line)
	beam_fx = BeamFx.new()
	beam_fx.z_index = 4
	beam_line.add_child(beam_fx)

	for i in range(3):
		var fx_line := Line2D.new()
		fx_line.name = "BeamFxLine%d" % i
		fx_line.visible = false
		fx_line.z_index = 21 + i
		fx_line.width = 3.0
		fx_line.antialiased = true
		add_child(fx_line)
		beam_fx_lines.append(fx_line)

	var glow := GradientTexture2D.new()
	glow.width = 4
	glow.height = 64
	glow.fill_from = Vector2(0.5, 0)
	glow.fill_to = Vector2(0.5, 1)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0, 0.25, 0.5, 0.75, 1])
	glow.gradient.colors = PackedColorArray([Color(Color.WHITE, 0), Color(Color.WHITE, 0.36), Color.WHITE, Color(Color.WHITE, 0.36), Color(Color.WHITE, 0)])
	beam_fx_lines[0].texture = glow
	beam_fx_lines[0].texture_mode = Line2D.LINE_TEXTURE_STRETCH


func _create_force_effects() -> void:
	force_fx_ring = Line2D.new()
	force_fx_ring.name = "ForceImpactRing"
	force_fx_ring.visible = false
	force_fx_ring.z_index = 35
	force_fx_ring.width = 3.0
	add_child(force_fx_ring)

	force_fx_arrow = Line2D.new()
	force_fx_arrow.name = "ForceImpactArrow"
	force_fx_arrow.visible = false
	force_fx_arrow.z_index = 36
	force_fx_arrow.width = 5.0
	add_child(force_fx_arrow)

	for i in range(3):
		var spark := Line2D.new()
		spark.name = "ForceImpactSpark%d" % i
		spark.visible = false
		spark.z_index = 37 + i
		spark.width = 2.0
		add_child(spark)
		force_fx_sparks.append(spark)


func get_beam_origin(direction: Vector2) -> Vector2:
	if beam_emitter_pivot != null:
		return beam_emitter_pivot.global_position + direction * EMITTER_TIP_DISTANCE
	if ufo != null:
		return ufo.global_position + Vector2(0.0, 92.0)
	return Vector2.ZERO


func update_emitter(angle_degrees: float) -> void:
	if beam_emitter_pivot == null:
		return
	beam_emitter_pivot.visible = true
	beam_emitter_pivot.rotation = deg_to_rad(angle_degrees)


func find_target(origin: Vector2, direction: Vector2, target_states: Array[RecoveryTargetState], object_data: Array, beam_range: float, target_margin: float) -> Dictionary:
	var best_index := -1
	var best_distance_along := INF
	var best_hit_position := origin + direction * beam_range
	var normalized_direction := direction.normalized()
	var block: Dictionary = obstruction_query.call(origin, best_hit_position) if obstruction_query.is_valid() else {}
	if beam_emitter_pivot != null and obstruction_query.is_valid():
		var nozzle_block: Dictionary = obstruction_query.call(beam_emitter_pivot.global_position, origin)
		if not nozzle_block.is_empty():
			return {"index": -1, "position": nozzle_block["position"], "blocked": true, "blocker": nozzle_block.get("name", "")}
	var blocked_distance: float = origin.distance_to(block["position"]) if not block.is_empty() else INF

	for i in range(target_states.size()):
		var state: RecoveryTargetState = target_states[i]
		if not state.is_available():
			continue

		var target_body := state.body
		var to_target := target_body.global_position - origin
		var distance_along := to_target.dot(normalized_direction)
		if distance_along < 0.0 or distance_along > beam_range:
			continue
		if distance_along >= blocked_distance:
			continue
		# Assisted aiming cannot acquire a target across a wall beside the ray.
		if obstruction_query.is_valid() and not obstruction_query.call(origin, target_body.global_position).is_empty():
			continue

		var closest_point := origin + normalized_direction * distance_along
		var distance_to_beam := target_body.global_position.distance_to(closest_point)
		var type_index := state.type_index
		var data: Dictionary = object_data[type_index]
		var size: Vector2 = data["size"]
		var target_radius := maxf(size.x, size.y) * 0.68 + target_margin
		if distance_to_beam <= target_radius and distance_along < best_distance_along:
			best_index = i
			best_distance_along = distance_along
			best_hit_position = closest_point

	var clipped := best_index < 0 and not block.is_empty()
	# Terrain ends a missed ray quietly, only a shield needs a detour warning.
	var blocked: bool = clipped and not block.get("surface",false)
	return {
		"index": best_index,
		"position": block["position"] if clipped else best_hit_position,
		"blocked": blocked,
		"blocker": block.get("name", "") if blocked else "",
	}


func apply_beam_effect(index: int, target_body: RigidBody2D, hit_position: Vector2, beam_direction: Vector2, power_force: float, power_speed: float, delta: float) -> bool:
	if target_body == null:
		return false

	if RecoveryData.FIELDS.has(index):
		return false

	var center := MassProfile.world_center(target_body)
	# Translation acts at the actual COM, independent of assisted ray contact.
	var force_offset := center - target_body.global_position
	match index:
		0:
			if _brake_lift_near_hull(target_body, delta): return false
			apply_speed_limited_force(target_body, Vector2.UP * get_mass_assisted_force(target_body, BEAM_FORCE_SCREEN_UP, BEAM_FORCE_SCREEN_UP_MASS_ASSIST) * power_force, BEAM_FORCE_SCREEN_UP_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		1:
			var local_up := -target_body.global_transform.y.normalized()
			if local_up.y < 0.0 and _brake_lift_near_hull(target_body, delta):
				# A tilted local beam must retain its lateral transport component.
				var lateral_force := Vector2(local_up.x, 0.0) * get_mass_assisted_force(target_body, BEAM_FORCE_LOCAL_UP, BEAM_FORCE_LOCAL_UP_MASS_ASSIST) * power_force
				apply_speed_limited_force(target_body, lateral_force, BEAM_FORCE_LOCAL_UP_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
				return false
			apply_speed_limited_force(target_body, local_up * get_mass_assisted_force(target_body, BEAM_FORCE_LOCAL_UP, BEAM_FORCE_LOCAL_UP_MASS_ASSIST) * power_force, BEAM_FORCE_LOCAL_UP_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		2:
			if target_body.get_meta("rotation_support", false): _support_horizontal_transport(target_body, delta)
			apply_speed_limited_torque(target_body, -BEAM_ROTATION_TORQUE * power_force, BEAM_ROTATION_MAX_SPEED * power_speed, delta)
		3:
			if target_body.get_meta("rotation_support", false): _support_horizontal_transport(target_body, delta)
			apply_speed_limited_torque(target_body, BEAM_ROTATION_TORQUE * power_force, BEAM_ROTATION_MAX_SPEED * power_speed, delta)
		4:
			_support_horizontal_transport(target_body, delta)
			apply_speed_limited_force(target_body, Vector2.LEFT * get_mass_assisted_force(target_body, BEAM_FORCE_HORIZONTAL, BEAM_FORCE_HORIZONTAL_MASS_ASSIST) * power_force, BEAM_FORCE_HORIZONTAL_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		5:
			_support_horizontal_transport(target_body, delta)
			apply_speed_limited_force(target_body, Vector2.RIGHT * get_mass_assisted_force(target_body, BEAM_FORCE_HORIZONTAL, BEAM_FORCE_HORIZONTAL_MASS_ASSIST) * power_force, BEAM_FORCE_HORIZONTAL_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
	return false


func get_mass_assisted_force(target_body: RigidBody2D, base_force: float, mass_assist: float) -> float:
	if target_body == null:
		return base_force
	return base_force + target_body.mass * mass_assist


func get_force_speed_multiplier(directional_speed: float, max_speed: float, falloff_start := FORCE_SPEED_FALLOFF_START, reverse_boost := FORCE_REVERSE_BOOST) -> float:
	if max_speed <= 0.0:
		return 0.0
	if directional_speed < 0.0:
		var reverse_ratio := clampf(-directional_speed / max_speed, 0.0, 1.0)
		return lerpf(1.0, reverse_boost, reverse_ratio)

	var speed_ratio := clampf(directional_speed / max_speed, 0.0, 1.0)
	if speed_ratio <= falloff_start:
		return 1.0
	var taper := clampf((speed_ratio - falloff_start) / maxf(0.001, 1.0 - falloff_start), 0.0, 1.0)
	var smooth_taper := taper * taper * (3.0 - 2.0 * taper)
	return 1.0 - smooth_taper


func apply_speed_limited_force(body: RigidBody2D, force: Vector2, max_speed: float, delta: float, offset := Vector2.ZERO, max_angular_speed := INF) -> Vector2:
	if force.is_zero_approx() or max_speed <= 0.0:
		return Vector2.ZERO

	var direction := force.normalized()
	var directional_speed := body.linear_velocity.dot(direction)
	if directional_speed > max_speed:
		body.linear_velocity -= direction * (directional_speed - max_speed)
		directional_speed = max_speed
	if max_angular_speed < INF:
		body.angular_velocity = clampf(body.angular_velocity, -max_angular_speed, max_angular_speed)

	var adjusted_force := force * get_force_speed_multiplier(directional_speed, max_speed)
	if adjusted_force.is_zero_approx():
		return Vector2.ZERO

	var safe_delta := maxf(delta, 0.0001)
	var remaining_speed := maxf(0.0, max_speed - directional_speed)
	var maximum_step_force := remaining_speed * body.mass / safe_delta
	if directional_speed >= 0.0 and adjusted_force.length() > maximum_step_force:
		adjusted_force = direction * maximum_step_force
	body.apply_force(adjusted_force, offset)
	return adjusted_force


func apply_speed_limited_torque(body: RigidBody2D, torque: float, max_angular_speed: float, delta := 1.0 / 60.0) -> float:
	if is_zero_approx(torque) or max_angular_speed <= 0.0:
		return 0.0
	# Servo toward a readable spin rate; opposite input first brakes the spin.
	# Torque remains bounded, so large rotational inertia still takes longer.
	var desired_speed := signf(torque) * max_angular_speed
	var error := desired_speed - body.angular_velocity
	var adjusted_torque := clampf(error / max_angular_speed, -1.0, 1.0) * absf(torque)
	var direct := PhysicsServer2D.body_get_direct_state(body.get_rid())
	if direct != null and direct.inverse_inertia > 0.0:
		var step_limit := absf(error) / (direct.inverse_inertia * maxf(delta, 0.0001))
		adjusted_torque = clampf(adjusted_torque, -step_limit, step_limit)
	body.apply_torque(adjusted_torque)
	return adjusted_torque


func set_beam_visual(index: int, origin: Vector2, hit_position: Vector2, hit_target: bool, power_force: float, power_index: int, fx_time: float, blocked := false) -> void:
	if RecoveryData.FIELDS.has(index):
		hide_beam_lines()
		return
	var color: Color = BEAMS[index].color
	var alpha := (0.78 if hit_target else 0.32) * lerpf(0.82, 1.12, float(power_index) / 2.0)
	var visual_end := RecoveryVisuals.clip_to_ground(origin, hit_position, ground_y)
	beam_fx.present(index, origin, visual_end, hit_target, blocked, fx_time)
	beam_line.points = PackedVector2Array([origin, visual_end])
	beam_line.default_color = Color(color, alpha)
	beam_line.width = [14.0, 12.0, 10.0, 10.0, 11.0, 11.0][index] * lerpf(0.75, 1.22, power_force - 0.55)
	beam_line.visible = true

	_config_fx_line_node(beam_fx_lines[0], beam_line.points, Color(color, alpha * 0.67), beam_line.width * 5.0)
	_config_fx_line_node(beam_fx_lines[1], beam_fx.rail(1.0), Color(color, alpha), 3.5)
	_config_fx_line_node(beam_fx_lines[2], beam_fx.rail(-1.0), Color(color.lightened(0.6), alpha), 2.0)



func clip_beam_to_ground(origin: Vector2, target_position: Vector2) -> Vector2:
	return RecoveryVisuals.clip_to_ground(origin, target_position, ground_y)


func make_wavy_points(origin: Vector2, target_position: Vector2, amplitude: float, phase: float) -> Array:
	return RecoveryVisuals.make_wavy_points(origin, target_position, amplitude, phase)


func make_offset_points(origin: Vector2, target_position: Vector2, offset: Vector2) -> Array:
	return RecoveryVisuals.make_offset_points(origin, target_position, offset)


func update_force_effect(index: int, contact_position: Vector2, beam_direction: Vector2, target_body: RigidBody2D, fx_time: float) -> void:
	if force_fx_ring == null or force_fx_arrow == null:
		return

	var beam: Dictionary = BEAMS[index]
	var color: Color = beam["color"]
	color.a = 0.92
	var force_direction := get_beam_force_direction(index, target_body, contact_position, beam_direction).normalized()
	if force_direction == Vector2.ZERO:
		force_direction = -beam_direction.normalized()

	var radius := 15.0 + sin(fx_time * 9.0) * 2.0
	var ring_points := PackedVector2Array()
	for i in 33:
		ring_points.append(contact_position + Vector2.from_angle(TAU * i / 32.0) * radius)
	_config_fx_line_node(force_fx_ring, ring_points, color.lightened(0.2), 3.0)

	beam_fx.force = force_direction
	var normal := force_direction.orthogonal()
	var turning := index in [2, 3]
	var center := MassProfile.world_center(target_body) if target_body != null else contact_position
	var turn := 1.0 if index == 3 else -1.0
	var angle := turn * fx_time * 2.8 - PI / 2
	var points := PackedVector2Array()
	var tip := contact_position + force_direction * (72.0 + 4.0 * sin(fx_time * 6.0))
	var heading := force_direction
	if turning:
		for i in 33:
			points.append(center + Vector2.from_angle(angle - turn * (32 - i) * 0.115) * 54.0)
		tip = points[-1]
		heading = Vector2.from_angle(angle + turn * PI / 2)
	else:
		points.append(contact_position + force_direction * 17.0)
		points.append(tip)
	points.append(tip - heading * 16 + heading.orthogonal() * 10)
	points.append(tip)
	points.append(tip - heading * 16 - heading.orthogonal() * 10)
	beam_fx.arrow = points
	_config_fx_line_node(force_fx_arrow, points, Color.WHITE, 4.5)

	for i in force_fx_sparks.size():
		var phase := fposmod(fx_time * 2.0 + float(i) / 3, 1.0)
		var start := contact_position + normal * (i - 1) * 15.0 - force_direction * (18.0 + phase * 25.0)
		var end := start - force_direction * 12.0
		if turning:
			var a := angle + turn * (0.4 + i * 0.36)
			start = center + Vector2.from_angle(a) * 54.0
			end = center + Vector2.from_angle(a + turn * 0.2) * 54.0
		_config_fx_line_node(force_fx_sparks[i], [start, end], Color(color, 0.95 - 0.65 * (i * 0.5 if turning else phase)), 3.0)


func get_beam_force_direction(index: int, target_body: RigidBody2D, contact_position: Vector2, beam_direction: Vector2) -> Vector2:
	match index:
		0:
			return Vector2.UP
		1:
			if target_body != null:
				return -target_body.global_transform.y.normalized()
			return Vector2.UP
		2:
			if target_body != null:
				var radial := (contact_position - MassProfile.world_center(target_body)).normalized()
				if radial != Vector2.ZERO:
					return radial.rotated(-PI * 0.5)
			return beam_direction.orthogonal()
		3:
			if target_body != null:
				var radial := (contact_position - MassProfile.world_center(target_body)).normalized()
				if radial != Vector2.ZERO:
					return radial.rotated(PI * 0.5)
			return -beam_direction.orthogonal()
		4:
			return Vector2.LEFT
		5:
			return Vector2.RIGHT
	return -beam_direction


func hide_beam_lines() -> void:
	if beam_line != null:
		beam_line.visible = false
	for fx_line in beam_fx_lines:
		fx_line.visible = false
	hide_force_effects()


func hide_force_effects() -> void:
	if force_fx_ring != null:
		force_fx_ring.visible = false
	if force_fx_arrow != null:
		force_fx_arrow.visible = false
	for spark in force_fx_sparks:
		spark.visible = false


func _config_fx_line_node(line: Line2D, points: PackedVector2Array, color: Color, width: float) -> void:
	line.points = points
	line.default_color = color
	line.width = width
	line.visible = true


func _support_horizontal_transport(body: RigidBody2D, delta: float) -> void:
	# While lateral/rotation beams hit (or lift brakes): cancel gravity and brake vertical drift.
	# No stored altitude, position lock or effect after release.
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	body.apply_central_force(Vector2.UP * gravity * body.gravity_scale * body.mass)
	body.linear_velocity.y = move_toward(body.linear_velocity.y, body.linear_velocity.y * exp(-4.0 * delta), 900.0 * delta)


func _brake_lift_near_hull(body: RigidBody2D, delta: float) -> bool:
	if not lift_clearance_query.is_valid(): return false
	var clearance: float = lift_clearance_query.call(body)
	var braking_distance := LIFT_HULL_MARGIN + BEAM_FORCE_SCREEN_UP_MAX_SPEED * BEAM_FORCE_SCREEN_UP_MAX_SPEED / (2.0 * LIFT_HULL_BRAKE)
	if clearance >= braking_distance: return false
	var safe_speed := sqrt(2.0 * LIFT_HULL_BRAKE * maxf(0.0, clearance - LIFT_HULL_MARGIN))
	body.linear_velocity.y = maxf(body.linear_velocity.y, -safe_speed)
	_support_horizontal_transport(body, delta)
	return true
