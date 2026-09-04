extends Node2D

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
const SLOW_BEAM_INDEX := RecoveryData.SLOW_BEAM_INDEX
const EMITTER_TIP_DISTANCE := RecoveryData.EMITTER_TIP_DISTANCE

var ufo: Node2D
var beam_emitter_pivot: Node2D
var ground_y := 1000.0
var beam_line: Line2D
var beam_fx_lines: Array[Line2D] = []
var force_fx_ring: Line2D
var force_fx_arrow: Line2D
var force_fx_sparks: Array[Line2D] = []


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
	add_child(beam_line)

	for i in range(3):
		var fx_line := Line2D.new()
		fx_line.name = "BeamFxLine%d" % i
		fx_line.visible = false
		fx_line.z_index = 21 + i
		fx_line.width = 3.0
		add_child(fx_line)
		beam_fx_lines.append(fx_line)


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

	for i in range(target_states.size()):
		var state: RecoveryTargetState = target_states[i]
		if not state.is_available():
			continue

		var target_body := state.body
		var to_target := target_body.global_position - origin
		var distance_along := to_target.dot(normalized_direction)
		if distance_along < 0.0 or distance_along > beam_range:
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

	return {
		"index": best_index,
		"position": best_hit_position,
	}


func apply_beam_effect(index: int, target_body: RigidBody2D, hit_position: Vector2, beam_direction: Vector2, power_force: float, power_speed: float, delta: float) -> bool:
	if target_body == null:
		return false

	if index == SLOW_BEAM_INDEX:
		return true

	var force_offset := hit_position - target_body.global_position
	match index:
		0:
			apply_speed_limited_force(target_body, Vector2.UP * get_mass_assisted_force(target_body, BEAM_FORCE_SCREEN_UP, BEAM_FORCE_SCREEN_UP_MASS_ASSIST) * power_force, BEAM_FORCE_SCREEN_UP_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		1:
			var local_up := -target_body.global_transform.y.normalized()
			apply_speed_limited_force(target_body, local_up * get_mass_assisted_force(target_body, BEAM_FORCE_LOCAL_UP, BEAM_FORCE_LOCAL_UP_MASS_ASSIST) * power_force, BEAM_FORCE_LOCAL_UP_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		2:
			apply_speed_limited_torque(target_body, -BEAM_ROTATION_TORQUE * power_force, BEAM_ROTATION_MAX_SPEED * power_speed)
			apply_speed_limited_force(target_body, get_beam_force_direction(index, target_body, hit_position, beam_direction) * get_mass_assisted_force(target_body, BEAM_FORCE_HORIZONTAL, BEAM_FORCE_HORIZONTAL_MASS_ASSIST) * 0.45 * power_force, BEAM_FORCE_HORIZONTAL_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		3:
			apply_speed_limited_torque(target_body, BEAM_ROTATION_TORQUE * power_force, BEAM_ROTATION_MAX_SPEED * power_speed)
			apply_speed_limited_force(target_body, get_beam_force_direction(index, target_body, hit_position, beam_direction) * get_mass_assisted_force(target_body, BEAM_FORCE_HORIZONTAL, BEAM_FORCE_HORIZONTAL_MASS_ASSIST) * 0.45 * power_force, BEAM_FORCE_HORIZONTAL_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		4:
			apply_speed_limited_force(target_body, Vector2.LEFT * get_mass_assisted_force(target_body, BEAM_FORCE_HORIZONTAL, BEAM_FORCE_HORIZONTAL_MASS_ASSIST) * power_force, BEAM_FORCE_HORIZONTAL_MAX_SPEED * power_speed, delta, force_offset, BEAM_FORCE_MAX_ANGULAR_SPEED)
		5:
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


func apply_speed_limited_torque(body: RigidBody2D, torque: float, max_angular_speed: float) -> float:
	if is_zero_approx(torque) or max_angular_speed <= 0.0:
		return 0.0
	var torque_direction := signf(torque)
	body.angular_velocity = clampf(body.angular_velocity, -max_angular_speed, max_angular_speed)
	var directional_speed := body.angular_velocity * torque_direction
	var adjusted_torque := torque * get_force_speed_multiplier(directional_speed, max_angular_speed)
	body.apply_torque(adjusted_torque)
	return adjusted_torque


func set_beam_visual(index: int, origin: Vector2, hit_position: Vector2, hit_target: bool, power_force: float, power_index: int, fx_time: float) -> void:
	var beam: Dictionary = BEAMS[index]
	var base_color: Color = beam["color"]
	var alpha := (0.78 if hit_target else 0.38) * lerpf(0.82, 1.12, float(power_index) / 2.0)
	base_color.a = alpha
	var visual_end := RecoveryVisuals.clip_to_ground(origin, hit_position, ground_y)

	beam_line.clear_points()
	beam_line.add_point(origin)
	beam_line.add_point(visual_end)
	beam_line.default_color = base_color
	beam_line.width = [14.0, 12.0, 10.0, 10.0, 11.0, 11.0, 13.0][index] * lerpf(0.75, 1.22, (power_force - 0.55) / 1.0)
	beam_line.visible = true

	var effect_color := base_color.lightened(0.25)
	effect_color.a = minf(1.0, alpha + 0.12)
	var secondary_color := Color.WHITE
	secondary_color.a = 0.58 if hit_target else 0.22

	for fx_line in beam_fx_lines:
		fx_line.visible = false

	match index:
		0:
			_config_fx_line(0, RecoveryVisuals.make_wavy_points(origin, visual_end, 8.0, fx_time * 8.0), effect_color, 5.0)
			_config_fx_line(1, [origin, visual_end], secondary_color, 2.0)
		1:
			_config_fx_line(0, RecoveryVisuals.make_wavy_points(origin, visual_end, 11.0, fx_time * 7.0), effect_color, 4.0)
			_config_fx_line(1, RecoveryVisuals.make_wavy_points(origin, visual_end, -8.0, fx_time * 6.0), Color(0.58, 1.0, 0.7, alpha), 3.0)
		2:
			_config_fx_line(0, RecoveryVisuals.make_wavy_points(origin, visual_end, 15.0, fx_time * 9.0), effect_color, 4.0)
			_config_fx_line(1, RecoveryVisuals.make_wavy_points(origin, visual_end, -15.0, fx_time * 9.0 + PI), secondary_color, 2.0)
		3:
			_config_fx_line(0, RecoveryVisuals.make_wavy_points(origin, visual_end, -15.0, fx_time * 9.0), effect_color, 4.0)
			_config_fx_line(1, RecoveryVisuals.make_wavy_points(origin, visual_end, 15.0, fx_time * 9.0 + PI), secondary_color, 2.0)
		4:
			_config_fx_line(0, RecoveryVisuals.make_offset_points(origin, visual_end, Vector2.LEFT * 12.0), effect_color, 4.0)
			_config_fx_line(1, RecoveryVisuals.make_offset_points(origin, visual_end, Vector2.LEFT * 24.0), Color(0.82, 0.68, 1.0, alpha), 3.0)
		5:
			_config_fx_line(0, RecoveryVisuals.make_offset_points(origin, visual_end, Vector2.RIGHT * 12.0), effect_color, 4.0)
			_config_fx_line(1, RecoveryVisuals.make_offset_points(origin, visual_end, Vector2.RIGHT * 24.0), Color(1.0, 0.62, 0.82, alpha), 3.0)
		SLOW_BEAM_INDEX:
			_config_fx_line(0, RecoveryVisuals.make_wavy_points(origin, visual_end, 6.0, -fx_time * 5.0), effect_color, 4.0)
			_config_fx_line(1, [origin, visual_end], Color(0.9, 0.98, 1.0, alpha), 2.0)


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

	var radius := 16.0 + sin(fx_time * 18.0) * 3.0
	var ring_points := []
	for i in range(25):
		var angle := TAU * float(i) / 24.0
		ring_points.append(contact_position + Vector2(cos(angle), sin(angle)) * radius)
	_config_fx_line_node(force_fx_ring, ring_points, color.lightened(0.2), 3.0)

	var normal := force_direction.orthogonal()
	var arrow_points := []
	if index == 2 or index == 3:
		arrow_points = _make_circular_arrow_points(contact_position, index == 3, target_body)
	else:
		arrow_points = [
			contact_position - force_direction * 32.0,
			contact_position + force_direction * 24.0,
			contact_position + force_direction * 8.0 + normal * 9.0,
			contact_position + force_direction * 24.0,
			contact_position + force_direction * 8.0 - normal * 9.0,
		]
	_config_fx_line_node(force_fx_arrow, arrow_points, Color.WHITE, 4.0)

	for i in range(force_fx_sparks.size()):
		var offset := (float(i) - 1.0) * 12.0
		var spark_start := contact_position + normal * offset - force_direction * 8.0
		var spark_end := spark_start - force_direction * (18.0 + sin(fx_time * 15.0 + float(i)) * 5.0)
		_config_fx_line_node(force_fx_sparks[i], [spark_start, spark_end], color, 2.0)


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
				var radial := (contact_position - target_body.global_position).normalized()
				if radial != Vector2.ZERO:
					return radial.rotated(-PI * 0.5)
			return beam_direction.orthogonal()
		3:
			if target_body != null:
				var radial := (contact_position - target_body.global_position).normalized()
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


func _make_circular_arrow_points(contact_position: Vector2, clockwise: bool, target_body: RigidBody2D) -> Array:
	var center := contact_position
	if target_body != null:
		center = target_body.global_position

	var radial := contact_position - center
	if radial.length() < 8.0:
		radial = Vector2.RIGHT * 32.0
	var radius := clampf(radial.length(), 26.0, 46.0)
	var base_angle := radial.angle()
	var direction_sign := 1.0 if clockwise else -1.0
	var start_angle := base_angle - direction_sign * 1.05
	var arc_angle := direction_sign * 1.85
	var points := []
	var segment_count := 14

	for i in range(segment_count + 1):
		var t := float(i) / float(segment_count)
		var angle := start_angle + arc_angle * t
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)

	var end_angle := start_angle + arc_angle
	var end_point: Vector2 = points[points.size() - 1]
	var tangent := Vector2(-sin(end_angle), cos(end_angle)) * direction_sign
	var side := tangent.orthogonal()
	points.append(end_point - tangent * 14.0 + side * 8.0)
	points.append(end_point)
	points.append(end_point - tangent * 14.0 - side * 8.0)
	return points


func _config_fx_line_node(line: Line2D, points: Array, color: Color, width: float) -> void:
	line.clear_points()
	for point in points:
		line.add_point(point)
	line.default_color = color
	line.width = width
	line.visible = true


func _config_fx_line(index: int, points: Array, color: Color, width: float) -> void:
	_config_fx_line_node(beam_fx_lines[index], points, color, width)
