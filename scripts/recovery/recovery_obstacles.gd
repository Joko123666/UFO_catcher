extends RefCounted

# The same geometry drives collision bodies and every visibility query. Rebuilt
# synchronously with the stage, so deferred deletion cannot leave stale blockers.
const LEVEL_NAMES := ["0 · 기존 배치", "1 · 낮은 벽", "2 · 우회 프레임", "3 · 광선 차단판"]
var blockers: Array[Dictionary] = []
var solids: Array[Dictionary] = []
var terrain := PackedVector2Array()
var highest := INF

const CAMPAIGN_LAYOUTS := [
	[],
	[
		{"pos": Vector2(285, 976), "size": Vector2(88, 48), "label": "낮은 벽", "damage_scale": 0.45},
		{"pos": Vector2(1200, 982), "size": Vector2(110, 36), "label": "완충 발판", "damage_scale": 0.0},
	],
	[
		{"pos": Vector2(285, 976), "size": Vector2(88, 48), "label": "낮은 벽", "damage_scale": 0.45},
		{"pos": Vector2(1200, 982), "size": Vector2(110, 36), "label": "완충 발판", "damage_scale": 0.0},
		{"pos": Vector2(1190, 775), "size": Vector2(42, 180), "label": "우회 기둥", "damage_scale": 0.6},
		{"pos": Vector2(1130, 675), "size": Vector2(162, 30), "label": "우회 프레임", "damage_scale": 0.6},
	],
	[
		{"pos": Vector2(285, 976), "size": Vector2(88, 48), "label": "낮은 벽", "damage_scale": 0.45},
		{"pos": Vector2(1200, 982), "size": Vector2(110, 36), "label": "완충 발판", "damage_scale": 0.0},
		{"pos": Vector2(1190, 775), "size": Vector2(42, 180), "label": "우회 기둥", "damage_scale": 0.6},
		{"pos": Vector2(1130, 675), "size": Vector2(162, 30), "label": "우회 프레임", "damage_scale": 0.6},
		{"pos": Vector2(1080, 570), "size": Vector2(42, 150), "label": "광선 차단판", "damage_scale": 0.6, "blocks_beam": true},
	],
	[
		{"pos": Vector2(220, 978), "size": Vector2(60, 44), "label": "낮은 벽", "damage_scale": 0.35},
		{"pos": Vector2(1250, 982), "size": Vector2(90, 36), "label": "완충 발판", "damage_scale": 0.0},
	],
	[
		{"pos": Vector2(220, 978), "size": Vector2(60, 44), "label": "낮은 벽", "damage_scale": 0.35},
		{"pos": Vector2(1310, 852), "size": Vector2(32, 240), "label": "우회 기둥", "damage_scale": 0.45},
		{"pos": Vector2(1240, 720), "size": Vector2(172, 24), "label": "우회 프레임", "damage_scale": 0.45},
	],
]

func configure(obstacles: Array, contour := PackedVector2Array()) -> void:
	blockers.clear()
	solids.assign(obstacles)
	terrain = contour
	highest = INF
	for point in terrain:
		highest = minf(highest,point.y)
	for obstacle in obstacles:
		if obstacle.get("blocks_beam", false):
			blockers.append(obstacle.duplicate())

# Point queries can precede the first physics sync after a mission change.
func contains_solid(point: Vector2) -> bool:
	for item in solids:
		var offset: Vector2 = (point-item.pos).rotated(-float(item.get("rotation",0.0)))
		if Rect2(-item.size*0.5,item.size).has_point(offset):
			return true
	return false


func first_block(start: Vector2, end: Vector2) -> Dictionary:
	var nearest := INF
	var result := {}
	for obstacle in blockers:
		var size: Vector2 = obstacle["size"]
		var rect := Rect2(obstacle["pos"] - size * 0.5, size)
		var fraction := segment_entry_fraction(start, end, rect)
		if fraction >= 0.0 and fraction < nearest:
			nearest = fraction
			result = {"position": start.lerp(end, fraction), "name": obstacle.get("label", "차단판")}
	if maxf(start.y,end.y) >= highest:
		var distance := start.distance_to(end) * nearest
		for i in range(1,terrain.size()):
			var hit = Geometry2D.segment_intersects_segment(start,end,terrain[i-1],terrain[i])
			if hit != null and start.distance_to(hit) < distance:
				distance = start.distance_to(hit)
				result = {"position": hit, "surface": true, "name": "지형"}
	return result

func is_clear(start: Vector2, end: Vector2) -> bool:
	return first_block(start, end).is_empty()


static func overlaps_target(position: Vector2, size: Vector2, angle: float, obstacle: Dictionary) -> bool:
	# SAT for two oriented rectangles; bounding boxes falsely overlap angled rests.
	var other_angle := float(obstacle.get("rotation", 0.0))
	var axes := [Vector2.RIGHT.rotated(angle), Vector2.DOWN.rotated(angle), Vector2.RIGHT.rotated(other_angle), Vector2.DOWN.rotated(other_angle)]
	var offset: Vector2 = obstacle.pos - position
	for axis: Vector2 in axes:
		var first := size.x*.5*absf(axis.dot(axes[0])) + size.y*.5*absf(axis.dot(axes[1]))
		var second := float(obstacle.size.x)*.5*absf(axis.dot(axes[2])) + float(obstacle.size.y)*.5*absf(axis.dot(axes[3]))
		if absf(offset.dot(axis)) >= first + second - 0.001: return false
	return true

static func segment_entry_fraction(start: Vector2, end: Vector2, rect: Rect2) -> float:
	var delta := end - start
	var entry := 0.0
	var exit := 1.0
	for axis in range(2):
		if absf(delta[axis]) < 0.00001:
			if start[axis] < rect.position[axis] or start[axis] > rect.end[axis]:
				return -1.0
		else:
			var a: float = (rect.position[axis] - start[axis]) / delta[axis]
			var b: float = (rect.end[axis] - start[axis]) / delta[axis]
			entry = maxf(entry, minf(a, b))
			exit = minf(exit, maxf(a, b))
			if entry > exit:
				return -1.0
	return entry

static func examples(level: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	result.assign(CAMPAIGN_LAYOUTS[clampi(level, 0, 3)].duplicate(true))
	if level >= 3:
		result.back()["pos"] = Vector2(945, 570)
	return result

static func wind_example(level: int) -> Dictionary:
	return {"pos": Vector2(720, 650), "size": Vector2(700, 160), "force": Vector2(180 if level <= 1 else (300 if level == 2 else 420), -60), "damage_per_second": 0.0}
