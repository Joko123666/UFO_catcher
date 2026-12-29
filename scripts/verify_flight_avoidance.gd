extends RefCounted

# The automatic player uses only the sampled ship and visible rectangles.
const MIN_X := 52.0
const MAX_X := 1068.0
const CLEARANCE := 57.0
const GROUP_DEPTH := 115.0


static func horizontal_move(flight: Dictionary) -> float:
	if flight.is_empty():
		return 0.0
	var ship: Vector2 = flight.position
	var direction := -1.0 if flight.escaping else 1.0
	var threat := INF
	var ahead: Array[Dictionary] = []
	for rect: Rect2 in flight.obstacles:
		var distance := (rect.get_center().y - ship.y) * direction
		if distance + rect.size.y * 0.5 + 24.0 < 0.0:
			continue
		var left := rect.position.x - CLEARANCE
		var right := rect.end.x + CLEARANCE
		ahead.append({"left": left, "right": right, "distance": distance})
		if ship.x > left and ship.x < right:
			threat = minf(threat, distance)
	if not is_finite(threat):
		return 0.0

	var edges: Array[float] = [MIN_X, MAX_X]
	var relevant: Array[Dictionary] = []
	for item in ahead:
		if item.distance <= threat + GROUP_DEPTH:
			relevant.append(item)
			edges.append(clampf(item.left, MIN_X, MAX_X))
			edges.append(clampf(item.right, MIN_X, MAX_X))
	edges.sort()
	var best := INF
	for index in range(edges.size() - 1):
		var width := edges[index + 1] - edges[index]
		if width < 20.0:
			continue
		var margin := minf(35.0, width * 0.5)
		var target := clampf(ship.x, edges[index] + margin, edges[index + 1] - margin)
		if relevant.any(func(item): return blocks_path(item, ship.x, target, threat)):
			continue
		var movement := target - ship.x
		if absf(movement) < absf(best):
			best = movement
	return best if is_finite(best) else 0.0


static func blocks_path(item: Dictionary, from_x: float, to_x: float, threat: float) -> bool:
	if to_x > item.left and to_x < item.right:
		return true
	# Start steering early if the path also clears the obstacle in front.
	return item.distance < threat - GROUP_DEPTH and minf(from_x, to_x) < item.right and maxf(from_x, to_x) > item.left
