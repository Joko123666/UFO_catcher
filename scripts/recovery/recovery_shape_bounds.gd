extends RefCounted

static func world_bounds(body: RigidBody2D) -> Rect2:
	var result := Rect2()
	var found := false
	for child in body.get_children():
		if not child is CollisionShape2D or child.disabled or child.shape == null:
			continue
		var points: Array[Vector2] = []
		var radius := 0.0
		if child.shape is CircleShape2D:
			points.append(child.global_position)
			radius = child.shape.radius
		elif child.shape is CapsuleShape2D:
			radius = child.shape.radius
			var half_axis: float = child.shape.height * 0.5 - radius
			points.append(child.to_global(Vector2(0, -half_axis)))
			points.append(child.to_global(Vector2(0, half_axis)))
		elif child.shape is ConvexPolygonShape2D:
			for point in child.shape.points:
				points.append(child.to_global(point))
		else:
			var rect: Rect2 = child.shape.get_rect()
			for point in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
				points.append(child.to_global(point))
		for point in points:
			var bounds := Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2)
			result = result.merge(bounds) if found else bounds
			found = true
	return result
