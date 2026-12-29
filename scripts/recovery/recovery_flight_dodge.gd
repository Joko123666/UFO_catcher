extends RefCounted

const Obstacles := preload("res://scripts/recovery/recovery_obstacles.gd")
const FIELD_SIZE := Vector2(1120, 634)
const SHIP_HALF_SIZE := Vector2(38, 17)
const STEER_SPEED := Vector2(360, 245)
const SCROLL_SPEED := 96.0
const START_INSET := 104.0
const SHUTTER_INSET := 76.0
const WARNING_SECONDS := 2.8
const FINISH_DELAY := 0.2
const FIELD := Rect2(Vector2.ZERO, FIELD_SIZE)

var elapsed := 0.0
var position := Vector2.ZERO
var launch_position := Vector2.ZERO
var hits := 0
var complete := false
var duration := 0.0
var last_hit_time := -INF
var impact_position := Vector2.ZERO
var animation_time := 0.0
var movement := Vector2.ZERO
var label := ""
var motif := ""
var scroll_velocity := Vector2.ZERO
var drift := 0.0
var obstacles: Array = []
var hit_obstacles: Dictionary = {}


func reset(route: Dictionary, escaping: bool) -> void:
	elapsed = 0.0
	# Leave the leading edge of the later, slower-to-arrive shutters visible at launch.
	var inset := START_INSET if route.get("intro", false) else SHUTTER_INSET
	launch_position = Vector2(FIELD_SIZE.x * 0.5, FIELD_SIZE.y - inset if escaping else inset)
	position = launch_position
	scroll_velocity = Vector2.DOWN * SCROLL_SPEED if escaping else Vector2.UP * SCROLL_SPEED
	hits = 0
	complete = false
	last_hit_time = -INF
	impact_position = Vector2.ZERO
	animation_time = 0.0
	movement = Vector2.ZERO
	hit_obstacles.clear()
	label = route.label
	motif = route.motif
	drift = route.get("drift", 0.0)
	obstacles = route.exit if escaping else route.entry
	duration = 0.0
	for obstacle: Vector4 in obstacles:
		duration = maxf(duration, obstacle.x + (inset + obstacle.w * 0.5) / SCROLL_SPEED + FINISH_DELAY)


func update(delta: float, steer: Vector2, speed_multiplier: float, steering_only := false) -> int:
	if delta <= 0.0 or complete:
		return 0
	var time := elapsed
	var end_time := elapsed + delta if steering_only else minf(duration, elapsed + delta)
	var start_position := position
	var velocity := steer.limit_length() * STEER_SPEED * speed_multiplier
	var previous_hits := hits
	var lower := SHIP_HALF_SIZE
	var upper := FIELD_SIZE - SHIP_HALF_SIZE
	while end_time - time > 0.000001:
		var step := end_time - time
		# Split a long tick where an axis reaches a wall, preserving its actual path.
		for axis in range(2):
			if is_zero_approx(velocity[axis]):
				continue
			var boundary: float = upper[axis] if velocity[axis] > 0.0 else lower[axis]
			var time_to_wall: float = (boundary - position[axis]) / velocity[axis]
			if time_to_wall <= 0.000001:
				velocity[axis] = 0.0
			else:
				step = minf(step, time_to_wall)
		var destination := (position + velocity * step).clamp(lower, upper)
		if not steering_only:
			_check_contacts(destination, time, step)
		position = destination
		time += step
	var travel_time := end_time - elapsed
	if travel_time > 0.0:
		animation_time += travel_time
		movement = movement.lerp((position - start_position) / travel_time, 1.0 - exp(-14.0 * travel_time))
	if not steering_only:
		elapsed = end_time
		# A duration that is a whole number of ticks can land just below the limit.
		complete = duration - elapsed <= 0.000001
		if complete: elapsed = duration
	return hits - previous_hits


func obstacle_rect(obstacle: Vector4, time: float) -> Rect2:
	var start := Vector2(obstacle.y, launch_position.y - obstacle.w * 0.5)
	return Rect2(start + _velocity(obstacle) * (time - obstacle.x), Vector2(obstacle.z, obstacle.w))


func _velocity(obstacle: Vector4) -> Vector2:
	# Retract the two shutters outwards. Vector4.y is the edge at pass time.
	return Vector2(-drift if obstacle.y < 0 else drift, scroll_velocity.y)


func _check_contacts(destination: Vector2, time: float, step: float) -> void:
	for index in range(obstacles.size()):
		if hit_obstacles.has(index):
			continue
		var rect := obstacle_rect(obstacles[index], time)
		var expanded := Rect2(rect.position - SHIP_HALF_SIZE, rect.size + SHIP_HALF_SIZE * 2.0)
		# Subtract the obstacle's movement, then sweep against its starting bounds.
		var contact := Obstacles.segment_entry_fraction(position, destination - _velocity(obstacles[index]) * step, expanded)
		if contact >= 0.0:
			hit_obstacles[index] = true
			hits += 1
			var contact_time := time + step * contact
			if contact_time >= last_hit_time:
				last_hit_time = contact_time
				impact_position = position.lerp(destination, contact)


func snapshot() -> Dictionary:
	var visible: Array[Rect2] = []
	var warnings: Array[Vector2] = []
	for obstacle: Vector4 in obstacles:
		var bounds := obstacle_rect(obstacle, elapsed)
		var clipped := bounds.intersection(FIELD)
		if clipped.has_area():
			visible.append(clipped)
		else:
			var distance := -bounds.end.y if scroll_velocity.y > 0.0 else bounds.position.y - FIELD_SIZE.y
			if distance >= 0.0 and distance <= SCROLL_SPEED * WARNING_SECONDS:
				var arriving := obstacle_rect(obstacle, elapsed + distance / SCROLL_SPEED)
				warnings.append(Vector2(maxf(0, arriving.position.x), minf(FIELD_SIZE.x, arriving.end.x)))
	return {
		"label": label, "motif": motif, "position": position,
		"obstacles": visible, "warnings": warnings,
		"progress": elapsed / duration if duration > 0.0 else 0.0,
		"impact": elapsed - last_hit_time < 0.65,
		"impact_age": minf(0.65, elapsed - last_hit_time), "impact_position": impact_position,
		"animation_time": animation_time, "movement": movement,
	}
