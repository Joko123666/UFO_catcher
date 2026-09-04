extends RefCounted


static func create_static_box(parent: Node, node_name: String, pos: Vector2, size: Vector2, color: Color) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = node_name
	body.global_position = pos
	parent.add_child(body)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)

	if color.a > 0.0:
		var poly := Polygon2D.new()
		var half := size * 0.5
		poly.polygon = PackedVector2Array([
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(half.x, half.y),
			Vector2(-half.x, half.y),
		])
		poly.color = color
		body.add_child(poly)
	return body


static func add_sprite(parent: Node, texture: Texture2D, target_size: Vector2, offset := Vector2.ZERO) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = offset
	if texture != null:
		var texture_size := texture.get_size()
		if texture_size.x > 0.0 and texture_size.y > 0.0:
			sprite.scale = Vector2(target_size.x / texture_size.x, target_size.y / texture_size.y)
	parent.add_child(sprite)
	return sprite


static func make_flat_style(bg_color: Color, border_color: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_right = border_width
	style.border_width_top = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style


static func clip_to_ground(origin: Vector2, target_position: Vector2, ground_y: float) -> Vector2:
	if target_position.y <= ground_y or is_equal_approx(target_position.y, origin.y):
		return target_position

	var t := clampf((ground_y - origin.y) / (target_position.y - origin.y), 0.0, 1.0)
	return origin.lerp(target_position, t)


static func make_wavy_points(origin: Vector2, target_position: Vector2, amplitude: float, phase: float, segment_count := 12) -> Array:
	var points := []
	var beam_vector := target_position - origin
	var normal := beam_vector.normalized().orthogonal()
	for i in range(segment_count + 1):
		var t := float(i) / float(segment_count)
		var wave := sin(t * TAU * 2.0 + phase) * amplitude
		points.append(origin.lerp(target_position, t) + normal * wave)
	return points


static func make_offset_points(origin: Vector2, target_position: Vector2, offset: Vector2) -> Array:
	return [
		origin + offset,
		origin.lerp(target_position, 0.35) + offset * 0.4,
		origin.lerp(target_position, 0.7) - offset * 0.25,
		target_position,
	]


static func strongest_wind_force(stage: Dictionary) -> Vector2:
	var strongest := Vector2.ZERO
	for wind in stage["winds"]:
		var force: Vector2 = wind["force"]
		if force.length() > strongest.length():
			strongest = force
	return strongest


static func format_wind_direction(force: Vector2) -> String:
	if force.length() < 1.0:
		return "무풍"
	var direction := ""
	var threshold := force.length() * 0.28
	if force.x > threshold:
		direction += "우"
	elif force.x < -threshold:
		direction += "좌"
	if force.y < -threshold:
		direction += "상"
	elif force.y > threshold:
		direction += "하"
	if direction.is_empty():
		return "불규칙"
	return direction + "향"
