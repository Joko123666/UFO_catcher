extends RefCounted

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Obstacles := preload("res://scripts/recovery/recovery_obstacles.gd")
const Landforms := preload("res://scripts/recovery/recovery_landforms.gd")
const Rules := preload("res://scripts/recovery/recovery_rules.gd")
const FREE_LAYOUT := "자유 구성"
const MASS_OPTIONS := [0.0, 0.6, 1.2, 2.4, 4.0, 5.4, 8.0, 1.8, 3.2, 5.0]
const ANGLE_OPTIONS := [0.0, 45.0, 90.0, -45.0, 6.0, -6.0, -10.0, 15.0, 30.0, 60.0, -30.0, -60.0, -90.0, 12.0, -12.0, 25.0, -25.0, 22.5, 13.5, -11.0]
const MAX_TARGETS := 3
const DEFAULT_FEATURES := {"objects": true, "terrain": false, "wind": false, "props": false}
const PRACTICE_PROPS := [{"kind": "cone", "x": 430}, {"kind": "bottle", "x": 620},
	{"kind": "barricade", "x": 880}, {"kind": "wheel", "x": 1050}]

static func wind_available(features: Dictionary) -> bool:
	return not features.has("layout_stage") or not Data.STAGE_CONFIGS[features.layout_stage].winds.is_empty()


static func normalize_features(features: Dictionary) -> Dictionary:
	var result := DEFAULT_FEATURES.duplicate()
	for key in result:
		if features.get(key) is bool:
			result[key] = features[key]
	var level := clampi(int(features.get("obstacle_level", 0)), 0, 3)
	if level > 0:
		result["obstacle_level"] = level
	if features.has("layout_stage") and features["layout_stage"] is int and int(features["layout_stage"]) in range(Data.STAGE_CONFIGS.size()):
		result["layout_stage"] = features["layout_stage"]
	if not wind_available(result):
		result.wind = false
	return result

static func preset(stage_index: int) -> Dictionary:
	stage_index = clampi(stage_index, 0, Data.STAGE_CONFIGS.size() - 1)
	var stage: Dictionary = Data.STAGE_CONFIGS[stage_index]
	var selection: Array[Dictionary] = []
	for i in range(stage["target_types"].size()):
		var angle := float(stage.get("target_angles", [])[i]) if i < stage.get("target_angles", []).size() else 0.0
		var angle_option := 0
		for option in range(ANGLE_OPTIONS.size()):
			if is_equal_approx(deg_to_rad(ANGLE_OPTIONS[option]), angle): angle_option = option
		var mass_option := 0
		if i < stage.get("target_masses",[]).size():
			mass_option = MASS_OPTIONS.find(float(stage.target_masses[i]))
			if mass_option < 0: mass_option = 0
		selection.append({"type": stage["target_types"][i], "mass_option": mass_option, "angle_option": angle_option})
	return {"selection": selection, "features": normalize_features({"objects": true, "terrain": stage.has("region") or not stage.obstacles.is_empty(), "wind": not stage["winds"].is_empty(), "props": not stage.get("props", []).is_empty(), "obstacle_level": stage.get("obstacle_level", 0), "layout_stage": stage_index})}



static func normalize_selection(selection: Array) -> Array[Dictionary]:
	var normalized: Array[Dictionary] = []
	for entry in selection.slice(0, MAX_TARGETS):
		if not entry is Dictionary:
			continue
		var type := clampi(int(entry.get("type", 28)), 0, Data.RECOVERY_OBJECTS.size() - 1)
		var mass_option := clampi(int(entry.get("mass_option", 0)), 0, MASS_OPTIONS.size() - 1)
		var angle_option := clampi(int(entry.get("angle_option", 0)), 0, ANGLE_OPTIONS.size() - 1)
		normalized.append({"type": type, "mass_option": mass_option, "angle_option": angle_option})
	if normalized.is_empty():
		normalized.append({"type": 28, "mass_option": 0, "angle_option": 0})
	return normalized


static func selected_mass(entry: Dictionary) -> float:
	var mass: float = MASS_OPTIONS[int(entry["mass_option"])]
	return float(Data.RECOVERY_OBJECTS[int(entry["type"])]["mass"]) if mass <= 0 else mass


# A replacement roster needs its own supports. Work in horizontal intervals
# so three small objects can share a short ledge without starting on a belt.
static func _level_slots(half: Vector2, contour: PackedVector2Array, blocks: Array) -> Array[Vector3]:
	# Each slot stores the left and right limits for the center, and its y.
	var slots: Array[Vector3] = []
	for i in range(1, contour.size()):
		var a := contour[i - 1]
		var b := contour[i]
		if a.y == b.y and b.x - a.x >= 2 * half.x + 2:
			slots.append(Vector3(a.x + half.x + 1, b.x - half.x - 1, a.y - half.y - 6))
	for block in blocks:
		if block.get("rotation", 0.0) != 0 or block.get("blocks_beam", false):
			continue
		if block.get("device", "") == "belt" and not block.get("after_first", false):
			continue
		var room: float = block.size.x * 0.5 - half.x - 1
		if room >= 0:
			slots.append(Vector3(block.pos.x - room, block.pos.x + room, block.pos.y - block.size.y * 0.5 - half.y - 6))
	for block in blocks:
		var extent := _half_bounds(block.size, block.get("rotation", 0.0))
		var left: float = block.pos.x - extent.x - half.x - 1
		var right: float = block.pos.x + extent.x + half.x + 1
		for i in range(slots.size() - 1, -1, -1):
			var slot := slots[i]
			if absf(slot.z - block.pos.y) >= half.y + extent.y + 1 or slot.y <= left or slot.x >= right:
				continue
			slots.remove_at(i)
			if slot.x <= left: slots.append(Vector3(slot.x, left, slot.z))
			if slot.y >= right: slots.append(Vector3(right, slot.y, slot.z))
	return slots


static func _half_bounds(size: Vector2, angle: float) -> Vector2:
	var axis := Vector2.from_angle(angle).abs()
	return (axis * size.x + Vector2(axis.y, axis.x) * size.y) * 0.5


static func _place_on_level_surfaces(spawns: Array[Vector2], halves: Array[Vector2], contour: PackedVector2Array, blocks: Array) -> bool:
	var order := range(spawns.size())
	order.sort_custom(func(a,b): return spawns[a].x < spawns[b].x)
	var choices := {}
	var limits := {}
	var edge := 1440.0
	# Reserve space from the right before moving any object. If no row fits,
	# leave the original columns for the terrain clearance pass below.
	for i in range(order.size() - 1, -1, -1):
		var index: int = order[i]
		var half := halves[index]
		var slots := _level_slots(half, contour, blocks)
		var last := -INF
		for slot in slots:
			if slot.x <= edge - half.x:
				last = maxf(last, minf(slot.y, edge - half.x))
		if not is_finite(last): return false
		choices[index] = slots
		limits[index] = last
		edge = last - half.x - 3
	edge = 0
	for index in order:
		var half := halves[index]
		var preferred := spawns[index]
		var distance := INF
		for slot: Vector3 in choices[index]:
			var left := maxf(slot.x, edge + half.x)
			var right := minf(slot.y, limits[index])
			if left > right: continue
			var x := clampf(preferred.x, left, right)
			if absf(x - preferred.x) < distance:
				spawns[index] = Vector2(x, slot.z)
				distance = absf(x - preferred.x)
		edge = spawns[index].x + half.x + 3
	return true


# Some layouts have less level ground than the combined widths. Bridge only
# unsupported columns in custom practice, with a visible, ordinary solid.
static func _support_column(point: Vector2, half: Vector2, contour: PackedVector2Array, surfaces: Array, blocks: Array) -> Vector2:
	for slot in _level_slots(half, contour, surfaces):
		if point.x >= slot.x and point.x <= slot.y and is_equal_approx(point.y, slot.z):
			return point
	const THICKNESS := 16.0
	var bottom := point.y + half.y + 6
	for block in surfaces:
		var extent := _half_bounds(block.size, block.get("rotation", 0.0))
		if absf(point.x - block.pos.x) >= half.x + extent.x: continue
		if bottom - THICKNESS - 6 - half.y * 2 < block.pos.y + extent.y:
			bottom = minf(bottom, block.pos.y - extent.y)
	blocks.append({"pos": Vector2(point.x, bottom - THICKNESS * 0.5), "size": Vector2(half.x * 2, THICKNESS),
		"label": "연습 받침", "device": "rail", "damage_scale": 1.0})
	# A solid rail has no ground settling allowance. Start just above contact.
	return Vector2(point.x, bottom - THICKNESS - half.y - 0.5)


static func make_stage(selection: Array, features: Dictionary = {}) -> Dictionary:
	var enabled := normalize_features(features)
	var items := normalize_selection(selection)
	var types: Array[int] = []
	var masses: Array[float] = []
	var angles: Array[float] = []
	var spawns: Array[Vector2] = []
	var halves: Array[Vector2] = []
	# Keep long tilted custom shapes visible below the free-layout shield.
	var spacing := 270.0 if enabled.terrain and int(enabled.get("obstacle_level", 0)) == 3 and not enabled.has("layout_stage") else 290.0
	for i in range(items.size() if enabled.objects else 0):
		var entry := items[i]
		var type := int(entry["type"])
		var angle := deg_to_rad(ANGLE_OPTIONS[int(entry["angle_option"])])
		var size: Vector2 = Data.RECOVERY_OBJECTS[type]["size"]
		var half := _half_bounds(size, angle)
		halves.append(half)
		types.append(type)
		masses.append(selected_mass(entry))
		angles.append(angle)
		spawns.append(Vector2(720.0 + (i - (items.size() - 1) * 0.5) * spacing, 994.0 - half.y))
	var rocks: Array = [{"pos": Vector2(280, 960), "size": Vector2(120, 80)}, {"pos": Vector2(1160, 940), "size": Vector2(140, 120)}] if enabled.terrain else []
	var winds: Array = [{"pos": Vector2(720, 650), "size": Vector2(700, 160), "force": Vector2(550, -120)}] if enabled.wind else []
	var level := int(enabled.get("obstacle_level", 0))
	if level > 0:
		rocks.clear()
		winds.clear()
		if enabled.wind:
			winds.append(Obstacles.wind_example(level))
	var obstacle_items: Array[Dictionary] = []
	if enabled.terrain:
		obstacle_items.assign(Obstacles.examples(level))
	var anchor := Vector2(Rules.stage_corridor_center(2, 1440), Data.UFO_Y)
	if enabled.has("layout_stage"):
		var layout_index := int(enabled["layout_stage"])
		var layout: Dictionary = Data.STAGE_CONFIGS[layout_index]
		rocks = layout["rocks"].duplicate(true) if enabled.terrain else []
		winds = layout["winds"].duplicate(true) if enabled.wind else []
		obstacle_items.clear()
		if enabled.terrain:
			obstacle_items.assign(layout["obstacles"].duplicate(true))
		var original: bool = types == layout.target_types
		for i in range(angles.size()):
			original = original and is_equal_approx(angles[i], layout.target_angles[i])
		var bearing: bool = layout.get("turntable", false) and types == layout.target_types
		# Adding slots to a one/two-object preset must rebalance the whole row;
		# mixing preset and generic columns can put two objects at the same x.
		if spawns.size() <= layout["target_spawns"].size():
			for i in range(spawns.size()):
				spawns[i].x = layout.target_spawns[i].x
				if enabled.terrain and (original or bearing):
					spawns[i].y = minf(layout.target_spawns[i].y, spawns[i].y)
			# Preserve the campaign route for its normal roster, but give wide
			# rotated custom objects enough space in the tighter ranch row.
			for i in range(1, spawns.size()):
				var spacing_needed := halves[i - 1].x + halves[i].x + 12
				# Mission order can start on the right (wind lesson) and return
				# to a nearby left-hand object. Preserve that authored order.
				if layout.target_spawns[i].x >= layout.target_spawns[i - 1].x:
					spawns[i].x = maxf(spawns[i].x, spawns[i - 1].x + spacing_needed)
				else:
					spawns[i].x = minf(spawns[i].x, spawns[i - 1].x - spacing_needed)
		# Custom silhouettes can be taller than the preset support clearance.
		# Resolve from the lowest surface up. Lifting past a pad may put a
		# wide custom body inside the ramp above it. Keep authored order intact.
		var surfaces := obstacle_items.duplicate()
		var contour := Landforms.outline(layout.region) if enabled.terrain else PackedVector2Array()
		var needs_support := false
		if enabled.terrain and not original and not bearing:
			needs_support = not _place_on_level_surfaces(spawns, halves, contour, surfaces)
		surfaces.sort_custom(func(a,b): return a.pos.y > b.pos.y)
		for i in range(spawns.size()):
			var size: Vector2=Data.RECOVERY_OBJECTS[types[i]].size
			var half := halves[i]
			var floor_top := Landforms.floor_y(contour,spawns[i].x-half.x,spawns[i].x+half.x)
			spawns[i].y = minf(spawns[i].y, floor_top - half.y - 6.0)
			for obstacle in surfaces:
				if Obstacles.overlaps_target(spawns[i],size,angles[i],obstacle):
					var extent := _half_bounds(obstacle.size, obstacle.get("rotation", 0.0))
					spawns[i].y = obstacle.pos.y - extent.y - half.y - 6.0
			if needs_support:
				spawns[i] = _support_column(spawns[i], half, contour, surfaces, obstacle_items)
		anchor.x = float(layout.get("anchor_x", Rules.stage_corridor_center(layout_index,1440)))
	var layout_name: String = Data.STAGE_CONFIGS[enabled.layout_stage].title if enabled.has("layout_stage") else FREE_LAYOUT
	var stage := {"recovery_anchor": anchor, "sandbox_features": enabled, "obstacle_level": level, "obstacles": obstacle_items, "id": "object_test", "title": "테스트 스테이지 · " + layout_name, "summary": "형태·무게·각도 자유 선택", "mission": "배치: " + layout_name + "\n" + ("목표: 선택한 대상 회수" if enabled.objects else "오브젝트 OFF · 환경 확인 모드") + "\n지형 %s · 바람 %s · 장애물 단계 %d\nEsc → 구성 변경 · R 같은 구성 재시작" % ["ON" if enabled.terrain else "OFF", "ON" if enabled.wind else "OFF", level], "available_beams": [0, 1, 2, 3, 4, 5, 6, 7], "target_types": types, "target_masses": masses, "target_angles": angles, "target_spawns": spawns, "rocks": rocks, "spikes": [], "winds": winds, "fuel": 240.0}
	if enabled.has("layout_stage"):
		var source: Dictionary = Data.STAGE_CONFIGS[int(enabled.layout_stage)]
		stage["region"] = source.region
		stage["location"] = source.location
		# A single bearing supports the lesson cargo, not every added custom slot.
		if enabled.terrain and source.get("turntable", false) and types == source.target_types:
			stage["turntable"] = true
		if enabled.terrain and (enabled.wind or source.winds.is_empty()) and enabled.objects:
			stage["terrain_hint"] = source.terrain_hint
		stage["approach_brake"] = source.get("approach_brake", {}).duplicate()
		if not stage.approach_brake.is_empty():
			stage.mission += "\n회수구 아래 점선 구간 · 좌우 자동 감속 · 광선으로 운반"
	if enabled.props:
		var layout: Dictionary = Data.STAGE_CONFIGS[enabled.layout_stage] if enabled.has("layout_stage") else {}
		stage["props"] = layout.get("props", PRACTICE_PROPS).duplicate(true)
	return stage


static func make_texture(data: Dictionary) -> Texture2D:
	return preload("res://scripts/recovery/recovery_target_art.gd").make_texture(data)
