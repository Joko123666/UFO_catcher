extends RefCounted

# Use nearby free space before searching the rest of the visible play area.
static func place(preferred: Rect2, bounds: Rect2, occupied: Array[Rect2], gap := 8.0) -> Rect2:
	var first := _clamped(preferred.position, preferred.size, bounds)
	if _fits(first, occupied, gap): return first
	var candidates: Array[Vector2] = []
	for area in occupied:
		candidates.append(Vector2(preferred.position.x, area.end.y + gap))
		candidates.append(Vector2(preferred.position.x, area.position.y - preferred.size.y - gap))
		candidates.append(Vector2(area.end.x + gap, preferred.position.y))
		candidates.append(Vector2(area.position.x - preferred.size.x - gap, preferred.position.y))
	var best := first
	var distance := INF
	for candidate in candidates:
		var rect := _clamped(candidate, preferred.size, bounds)
		if _fits(rect, occupied, gap):
			var score := rect.position.distance_squared_to(preferred.position)
			if score < distance:
				distance = score
				best = rect
	if distance < INF: return best
	# Fallback for several simultaneous labels; maximum two fields are active.
	for y in range(int(bounds.position.y), int(bounds.end.y - preferred.size.y) + 1, 40):
		for x in range(int(bounds.position.x), int(bounds.end.x - preferred.size.x) + 1, 40):
			var rect := Rect2(Vector2(x, y), preferred.size)
			if _fits(rect, occupied, gap): return rect
	return first


static func _clamped(position: Vector2, size: Vector2, bounds: Rect2) -> Rect2:
	return Rect2(Vector2(clampf(position.x, bounds.position.x, bounds.end.x - size.x),
		clampf(position.y, bounds.position.y, bounds.end.y - size.y)), size)


static func _fits(rect: Rect2, occupied: Array[Rect2], gap: float) -> bool:
	for area in occupied:
		if area.grow(gap).intersects(rect): return false
	return true
