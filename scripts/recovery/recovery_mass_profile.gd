extends RefCounted

# Each mass is approximated by a rectangle or disk at the observed point.
# Extra collision hulls on that part must never contribute additional mass.
static func calculate(parts: Array) -> Dictionary:
	var mass := 0.0
	var center := Vector2.ZERO
	for part in parts:
		var weight := float(part["mass"])
		mass += weight
		center += Vector2(part["position"]) * weight
	assert(mass > 0.0)
	center /= mass
	var inertia := 0.0
	for part in parts:
		var size: Vector2 = part["size"]
		var distance: Vector2 = Vector2(part["position"]) - center
		var local_inertia := size.x * size.x / 8.0 if part.get("shape","") == "circle" else (size.x * size.x + size.y * size.y) / 12.0
		inertia += float(part["mass"]) * (local_inertia + distance.length_squared())
	return {"mass": mass, "center": center, "inertia": inertia}


static func world_center(body: RigidBody2D) -> Vector2:
	var state := PhysicsServer2D.body_get_direct_state(body.get_rid())
	return body.to_global(state.center_of_mass_local) if state != null else body.to_global(body.center_of_mass)


static func calculate_polygon(points: PackedVector2Array, mass: float) -> Dictionary:
	# Uniform polygon area integrals, then shift inertia to its centroid.
	var twice_area := 0.0
	var center := Vector2.ZERO
	var moment := 0.0
	for i in range(points.size()):
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var cross := a.cross(b)
		twice_area += cross
		center += (a + b) * cross
		moment += cross * (a.dot(a) + a.dot(b) + b.dot(b))
	assert(not is_zero_approx(twice_area))
	center /= 3.0 * twice_area
	return {"mass": mass, "center": center, "inertia": mass * (moment / (6.0 * twice_area) - center.length_squared())}
