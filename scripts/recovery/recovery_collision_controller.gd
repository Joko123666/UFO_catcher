extends Node2D

const ShapeBounds := preload("res://scripts/recovery/recovery_shape_bounds.gd")

signal target_damaged(index: int, health: float, message: String)
signal ufo_damage_requested(amount: float)

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")

const DAMAGE_FEEDBACK_DURATION := RecoveryData.DAMAGE_FEEDBACK_DURATION
const DAMAGE_DEBRIS_GRAVITY := RecoveryData.DAMAGE_DEBRIS_GRAVITY
const DAMAGE_EFFECT_PARTICLE_LIMIT := RecoveryData.DAMAGE_EFFECT_PARTICLE_LIMIT
const DAMAGE_SCREEN_FLASH_DURATION := RecoveryData.DAMAGE_SCREEN_FLASH_DURATION
const UFO_HULL_HIT_COOLDOWN := RecoveryData.UFO_HULL_HIT_COOLDOWN
const UFO_HULL_DAMAGE_SPEED := RecoveryData.UFO_HULL_DAMAGE_SPEED
const UFO_HULL_BOUNCE_FORCE := RecoveryData.UFO_HULL_BOUNCE_FORCE
const UFO_HULL_BOUNCE_MAX_SPEED := RecoveryData.UFO_HULL_BOUNCE_MAX_SPEED
const UFO_HULL_BOUNCE_ANGULAR_SPEED := RecoveryData.UFO_HULL_BOUNCE_ANGULAR_SPEED
const UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED := RecoveryData.UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED
const EMITTER_PIVOT_OFFSET := RecoveryData.EMITTER_PIVOT_OFFSET
const RECOVERY_OBJECTS := RecoveryData.RECOVERY_OBJECTS

var ufo: Node2D
var target_states: Array[RecoveryTargetState] = []
var play_size := Vector2.ZERO
var damage_debris: Array[Dictionary] = []
var damage_ripples: Array[Dictionary] = []
var damage_screen_flash := 0.0
var damage_screen_flash_color := Color(1.0, 0.42, 0.18, 0.0)
var hull_probe := RectangleShape2D.new()


func setup(next_ufo: Node2D, next_target_states: Array[RecoveryTargetState], next_play_size: Vector2) -> void:
	ufo = next_ufo
	target_states = next_target_states
	play_size = next_play_size


func clear_feedback() -> void:
	damage_debris.clear()
	damage_ripples.clear()
	damage_screen_flash = 0.0
	damage_screen_flash_color = Color(1.0, 0.42, 0.18, 0.0)
	queue_redraw()


func update_feedback(delta: float) -> void:
	damage_screen_flash = maxf(0.0, damage_screen_flash - delta)
	for state in target_states:
		state.tick_feedback(delta)

	for i in range(damage_debris.size() - 1, -1, -1):
		var debris := damage_debris[i]
		debris["life"] = float(debris["life"]) - delta
		if float(debris["life"]) <= 0.0:
			damage_debris.remove_at(i)
			continue
		var velocity: Vector2 = debris["velocity"]
		var particle_kind := str(debris.get("kind", "shard"))
		var gravity_scale := 0.18 if particle_kind == "spark" else (0.0 if particle_kind == "smoke" else 1.0)
		velocity.y += DAMAGE_DEBRIS_GRAVITY * gravity_scale * delta
		velocity *= pow(float(debris.get("drag", 0.985)), delta * 60.0)
		debris["velocity"] = velocity
		var position: Vector2 = debris["position"]
		debris["position"] = position + velocity * delta
		debris["rotation"] = float(debris.get("rotation", 0.0)) + float(debris.get("angular_velocity", 0.0)) * delta
		damage_debris[i] = debris

	for i in range(damage_ripples.size() - 1, -1, -1):
		var ripple := damage_ripples[i]
		ripple["life"] = float(ripple["life"]) - delta
		if float(ripple["life"]) <= 0.0:
			damage_ripples.remove_at(i)
			continue
		damage_ripples[i] = ripple
	queue_redraw()


func damage_target(index: int, amount: float, reason: String, effect_kind := "impact", impact_direction := Vector2.ZERO, effect_position := Vector2.ZERO) -> void:
	if index < 0 or index >= target_states.size() or target_states[index].recovered or amount <= 0.0:
		return

	var state: RecoveryTargetState = target_states[index]
	var destroyed := state.apply_damage(amount, DAMAGE_FEEDBACK_DURATION, reason)
	var data: Dictionary = RECOVERY_OBJECTS[state.type_index]
	var loss := "미세 손상" if amount < 0.05 else "%.1f 감소" % amount
	var message := "내구도 소모: %s - %s %s" % [data["label"], reason, loss]
	target_damaged.emit(index, state.health, message)
	if amount >= 0.1 and state.is_body_valid():
		var origin := effect_position
		if origin == Vector2.ZERO:
			origin = state.body.global_position + Vector2(0.0, -22.0)
		spawn_damage_effect(origin, maxf(amount, 14.0) if destroyed else amount, "break" if destroyed else effect_kind, impact_direction, destroyed)


func spawn_damage_effect(position: Vector2, amount: float, effect_kind := "impact", impact_direction := Vector2.ZERO, destroyed := false) -> void:
	var intensity := clampf(amount / 8.0, 0.35, 2.2)
	if destroyed:
		intensity = maxf(intensity, 1.8)
	var origin := position
	var primary := Color(1.0, 0.42, 0.18, 0.96)
	var secondary := Color(1.0, 0.82, 0.34, 0.94)
	match effect_kind:
		"hazard":
			primary = Color(1.0, 0.16, 0.12, 0.98)
			secondary = Color(1.0, 0.28, 0.72, 0.96)
		"hull":
			primary = Color(0.28, 0.92, 1.0, 0.98)
			secondary = Color(1.0, 0.72, 0.2, 0.96)
		"wind":
			primary = Color(0.48, 0.88, 1.0, 0.9)
			secondary = Color(0.8, 0.96, 1.0, 0.9)
		"break":
			primary = Color(1.0, 0.2, 0.12, 1.0)
			secondary = Color(1.0, 0.9, 0.38, 1.0)

	damage_ripples.append({
		"kind": "flash",
		"position": origin,
		"life": 0.14,
		"duration": 0.14,
		"start_radius": 5.0,
		"end_radius": 20.0 + intensity * 10.0,
		"width": 0.0,
		"color": secondary,
	})
	damage_ripples.append({
		"kind": "ring",
		"position": origin,
		"life": 0.42,
		"duration": 0.42,
		"start_radius": 7.0,
		"end_radius": 38.0 + intensity * 22.0,
		"width": 2.5 + intensity,
		"color": primary,
		"bright_core": true,
	})
	if intensity >= 0.8:
		damage_ripples.append({
			"kind": "ring",
			"position": origin,
			"life": 0.58,
			"duration": 0.58,
			"start_radius": 13.0,
			"end_radius": 58.0 + intensity * 28.0,
			"width": 1.5 + intensity * 0.7,
			"color": secondary,
			"arc_start": impact_direction.angle() - PI * 0.68 if impact_direction != Vector2.ZERO else 0.0,
			"arc_length": PI * 1.36 if impact_direction != Vector2.ZERO else TAU,
		})
		damage_screen_flash = maxf(damage_screen_flash, DAMAGE_SCREEN_FLASH_DURATION * clampf(intensity / 1.8, 0.45, 1.0))
		damage_screen_flash_color = primary

	var emission_direction := impact_direction.normalized()
	if emission_direction == Vector2.ZERO:
		emission_direction = Vector2.UP
	var debris_count := clampi(4 + int(round(amount * 0.75)), 5, 18)
	if destroyed:
		debris_count = maxi(debris_count, 18)
	for i in range(debris_count):
		var angle := emission_direction.angle() + randf_range(-PI * 0.72, PI * 0.72)
		if destroyed and randf() < 0.42:
			angle = randf_range(-PI, PI)
		var speed := randf_range(95.0, 235.0) * (0.75 + intensity * 0.45)
		var color := primary.lerp(Color(0.68, 0.7, 0.74, 0.96), randf_range(0.2, 0.72))
		var life := randf_range(0.5, 0.95)
		damage_debris.append({
			"kind": "shard",
			"position": origin + Vector2(randf_range(-18.0, 18.0), randf_range(-16.0, 8.0)),
			"velocity": Vector2(cos(angle), sin(angle)) * speed,
			"life": life,
			"duration": life,
			"size": randf_range(2.5, 5.5) * (0.75 + intensity * 0.35),
			"color": color,
			"rotation": randf_range(-PI, PI),
			"angular_velocity": randf_range(-12.0, 12.0),
			"drag": 0.986,
		})

	var spark_count := clampi(3 + int(round(intensity * 5.0)), 4, 14)
	for i in range(spark_count):
		var spark_angle := emission_direction.angle() + randf_range(-PI * 0.48, PI * 0.48)
		var spark_speed := randf_range(220.0, 460.0) * (0.75 + intensity * 0.28)
		var spark_life := randf_range(0.16, 0.36)
		damage_debris.append({
			"kind": "spark",
			"position": origin + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
			"velocity": Vector2.from_angle(spark_angle) * spark_speed,
			"life": spark_life,
			"duration": spark_life,
			"size": randf_range(1.5, 3.1) * (0.8 + intensity * 0.2),
			"color": secondary,
			"rotation": 0.0,
			"angular_velocity": 0.0,
			"drag": 0.94,
		})

	if destroyed:
		for i in range(7):
			var smoke_life := randf_range(0.8, 1.35)
			damage_debris.append({
				"kind": "smoke",
				"position": origin + Vector2(randf_range(-22.0, 22.0), randf_range(-12.0, 16.0)),
				"velocity": Vector2(randf_range(-24.0, 24.0), randf_range(-85.0, -42.0)),
				"life": smoke_life,
				"duration": smoke_life,
				"size": randf_range(9.0, 17.0),
				"color": Color(0.18, 0.2, 0.23, 0.66),
				"rotation": 0.0,
				"angular_velocity": 0.0,
				"drag": 0.97,
			})

	while damage_debris.size() > DAMAGE_EFFECT_PARTICLE_LIMIT:
		damage_debris.pop_front()
	queue_redraw()


func apply_ufo_hull_collision(zone_rect: Rect2) -> void:
	if ufo == null:
		return

	var damage_rects := get_ufo_damage_rects()
	for i in range(target_states.size()):
		var state: RecoveryTargetState = target_states[i]
		if not state.is_available() or state.hull_hit_cooldown > 0.0:
			continue

		var bounds := get_target_world_bounds(i)
		if is_in_recovery_intake(bounds, zone_rect):
			continue

		for damage_rect in damage_rects:
			if not damage_rect.intersects(bounds):
				continue

			var target_body := state.body
			var data: Dictionary = RECOVERY_OBJECTS[state.type_index]
			if data.get("earth_object", false) and not _touches_hull(target_body, damage_rect):
				continue
			var impact := maxf(target_body.linear_velocity.length(), UFO_HULL_DAMAGE_SPEED)
			var target_damage := (6.0 + maxf(0.0, impact - UFO_HULL_DAMAGE_SPEED) * 0.045) * float(data["fragility"])
			var impact_direction := -target_body.linear_velocity.normalized()
			var target_size: Vector2 = data["size"]
			var hull_contact_position := target_body.global_position - impact_direction * maxf(target_size.x, target_size.y) * 0.68
			damage_target(i, target_damage, "UFO 동체 충돌", "hull", impact_direction, hull_contact_position)
			ufo_damage_requested.emit(3.5 + target_body.mass * 2.2 + impact * 0.012)
			bounce_target_from_ufo(target_body, damage_rect)
			state.start_hull_cooldown(UFO_HULL_HIT_COOLDOWN)
			break


func _touches_hull(body: RigidBody2D, rect: Rect2) -> bool:
	# Bounds can overlap a ship corner even when it fits in a gap between parts.
	hull_probe.size = rect.size
	var pose := Transform2D(0.0, rect.get_center())
	for child in body.get_children():
		if child is CollisionShape2D and not child.disabled and child.shape != null:
			if hull_probe.collide(pose, child.shape, child.global_transform):
				return true
	return false


func handle_impact(body: Node, damaged_target: RigidBody2D, impact: float, normal: Vector2, contact_position: Vector2) -> void:
	var target_index := get_target_index(damaged_target)
	if target_index < 0 or target_index >= target_states.size() or target_states[target_index].recovered:
		return

	const CargoBody := preload("res://scripts/recovery/recovery_cargo_body.gd")
	var state: RecoveryTargetState = target_states[target_index]
	var data: Dictionary = RECOVERY_OBJECTS[state.type_index]
	var damage := maxf(0.0, impact - CargoBody.SAFE_SPEED) * 0.04 * float(data["fragility"])
	damage *= float(body.get_meta("contact_damage_scale", 1.0))
	if body.is_in_group("hazard"):
		damage *= float(body.get_meta("damage_multiplier", 1.6))

	if damage <= 0.1:
		return
	var reason := "충돌 속도 %.0f" % impact
	var effect_kind := "impact"
	if body.is_in_group("hazard"):
		reason += " / 위험물 배율"
		effect_kind = "hazard"
	damage_target(target_index, damage, reason, effect_kind, normal, contact_position)


func get_target_world_bounds(index: int) -> Rect2:
	if index < 0 or index >= target_states.size() or not target_states[index].is_body_valid():
		return Rect2(Vector2.ZERO, Vector2.ZERO)

	var state: RecoveryTargetState = target_states[index]
	var target_body := state.body
	var data: Dictionary = RECOVERY_OBJECTS[state.type_index]
	if data.get("test_object", false) or data.get("earth_object",false):
		return ShapeBounds.world_bounds(target_body)
	var size: Vector2 = data["size"]
	var half := size * 0.5
	var corners := [
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y),
	]
	var min_point := Vector2(INF, INF)
	var max_point := Vector2(-INF, -INF)
	for corner_variant in corners:
		var corner: Vector2 = corner_variant
		var point: Vector2 = target_body.global_position + corner.rotated(target_body.rotation)
		min_point.x = minf(min_point.x, point.x)
		min_point.y = minf(min_point.y, point.y)
		max_point.x = maxf(max_point.x, point.x)
		max_point.y = maxf(max_point.y, point.y)
	return Rect2(min_point, max_point - min_point)


func is_in_recovery_intake(bounds: Rect2, zone_rect: Rect2) -> bool:
	return zone_rect.grow(10.0).intersects(bounds)


func get_ufo_damage_rects() -> Array[Rect2]:
	if ufo == null:
		return []
	var center := ufo.global_position
	return [
		Rect2(center + Vector2(-430.0, -35.0), Vector2(860.0, 220.0)),
		Rect2(center + EMITTER_PIVOT_OFFSET + Vector2(-58.0, 24.0), Vector2(116.0, 98.0)),
	]


func get_lift_clearance(body: RigidBody2D, zone_rect: Rect2) -> float:
	var index := get_target_index(body)
	if index < 0 or index >= target_states.size(): return INF
	var bounds := get_target_world_bounds(index)
	# The intake is deliberately open. Safety does not block final recovery.
	if is_in_recovery_intake(bounds, zone_rect): return INF
	var clearance := INF
	for hull in get_ufo_damage_rects():
		if bounds.end.x > hull.position.x and bounds.position.x < hull.end.x and bounds.get_center().y > hull.end.y:
			clearance = minf(clearance, bounds.position.y - hull.end.y)
	return clearance


func bounce_target_from_ufo(target_body: RigidBody2D, source_rect: Rect2) -> void:
	var direction := separate_target_from_rect(target_body, source_rect)
	if direction == Vector2.ZERO:
		direction = (target_body.global_position - source_rect.get_center()).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.DOWN
	var bounce_speed := clampf(maxf(target_body.linear_velocity.length() * 0.9, UFO_HULL_BOUNCE_FORCE), UFO_HULL_BOUNCE_FORCE, UFO_HULL_BOUNCE_MAX_SPEED)
	target_body.linear_velocity = direction.normalized() * bounce_speed
	target_body.angular_velocity = clampf(target_body.angular_velocity + randf_range(-UFO_HULL_BOUNCE_ANGULAR_SPEED, UFO_HULL_BOUNCE_ANGULAR_SPEED), -UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED, UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED)


func separate_target_from_rect(target_body: RigidBody2D, source_rect: Rect2) -> Vector2:
	var target_index := get_target_index(target_body)
	if target_index < 0:
		return Vector2.ZERO

	var bounds := get_target_world_bounds(target_index)
	if not bounds.intersects(source_rect):
		return Vector2.ZERO

	var overlap_left := bounds.end.x - source_rect.position.x
	var overlap_right := source_rect.end.x - bounds.position.x
	var overlap_top := bounds.end.y - source_rect.position.y
	var overlap_bottom := source_rect.end.y - bounds.position.y
	var push := Vector2.ZERO
	var horizontal_push := -overlap_left if bounds.get_center().x < source_rect.get_center().x else overlap_right
	var vertical_push := -overlap_top if bounds.get_center().y < source_rect.get_center().y else overlap_bottom

	if absf(horizontal_push) < absf(vertical_push):
		push = Vector2(horizontal_push, 0.0)
	else:
		push = Vector2(0.0, vertical_push)

	if push == Vector2.ZERO:
		return Vector2.ZERO
	push += push.normalized() * 18.0
	target_body.global_position += push
	return push.normalized()


func get_target_index(body: Node) -> int:
	return RecoveryTargetState.current_index(body, target_states)


func _draw() -> void:
	for ripple in damage_ripples:
		var alpha: float = clampf(float(ripple["life"]) / float(ripple["duration"]), 0.0, 1.0)
		var progress := 1.0 - alpha
		var center: Vector2 = ripple["position"]
		var radius := lerpf(float(ripple["start_radius"]), float(ripple["end_radius"]), progress)
		var color: Color = ripple["color"]
		var effect_kind := str(ripple.get("kind", "ring"))
		if effect_kind == "flash":
			color.a *= alpha * alpha
			draw_circle(center, radius, color)
			draw_circle(center, radius * 0.42, Color(1.0, 0.96, 0.78, color.a * 0.92))
		else:
			color.a *= alpha
			var arc_start := float(ripple.get("arc_start", 0.0))
			var arc_length := float(ripple.get("arc_length", TAU))
			draw_arc(center, radius, arc_start, arc_start + arc_length, 36, color, float(ripple["width"]))
			if bool(ripple.get("bright_core", false)):
				var core_color := Color(1.0, 0.92, 0.72, color.a * 0.62)
				draw_arc(center, radius + 3.0, arc_start, arc_start + arc_length, 36, core_color, 1.5)

	for debris in damage_debris:
		var alpha: float = clampf(float(debris["life"]) / float(debris["duration"]), 0.0, 1.0)
		var color: Color = debris["color"]
		color.a *= alpha
		var pos: Vector2 = debris["position"]
		var vel: Vector2 = debris["velocity"]
		var size := float(debris["size"]) * (0.65 + alpha * 0.35)
		match str(debris.get("kind", "shard")):
			"spark":
				var trail := vel.normalized() * size * (3.5 + alpha * 2.0)
				draw_line(pos - trail, pos, color, maxf(1.0, size * 0.7))
				draw_circle(pos, maxf(1.0, size * 0.55), Color(1.0, 0.96, 0.78, alpha))
			"smoke":
				draw_circle(pos, size * (1.5 - alpha * 0.35), color)
				draw_arc(pos, size * 0.82, 0.0, TAU, 16, Color(0.78, 0.8, 0.84, alpha * 0.2), 1.0)
			_:
				var rotation := float(debris.get("rotation", 0.0))
				var forward := Vector2.RIGHT.rotated(rotation) * size
				var side := Vector2.DOWN.rotated(rotation) * size * 0.58
				var shard_points := PackedVector2Array([pos + forward, pos + side, pos - forward * 0.72, pos - side])
				draw_colored_polygon(shard_points, color)
				draw_polyline(PackedVector2Array([shard_points[0], shard_points[1], shard_points[2], shard_points[3], shard_points[0]]), Color(1.0, 0.92, 0.76, alpha * 0.48), 1.0)

	if damage_screen_flash > 0.0:
		var flash_ratio := clampf(damage_screen_flash / DAMAGE_SCREEN_FLASH_DURATION, 0.0, 1.0)
		var screen_color := damage_screen_flash_color
		screen_color.a = 0.055 * flash_ratio
		draw_rect(Rect2(Vector2.ZERO, play_size), screen_color, true)
		screen_color.a = 0.78 * flash_ratio
		draw_rect(Rect2(Vector2(7.0, 7.0), play_size - Vector2(14.0, 14.0)), screen_color, false, 7.0)
