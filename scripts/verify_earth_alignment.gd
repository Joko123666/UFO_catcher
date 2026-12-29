extends SceneTree

# Compare gameplay textures against actual Godot point queries, independent of
# the code that authors the collision shapes. One sample per world pixel.
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Assets := preload("res://scripts/recovery/recovery_assets.gd")
const Builder := preload("res://scripts/recovery/recovery_world_builder.gd")
const Difficulty := preload("res://scripts/recovery/recovery_object_difficulty.gd")
const Bounds := preload("res://scripts/recovery/recovery_shape_bounds.gd")
const Observation := preload("res://scripts/recovery/recovery_observation_controller.gd")
const TargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const Collision := preload("res://scripts/recovery/recovery_collision_controller.gd")
const MIN_IOU := 0.90
const CELL := Vector2i(180, 160)
var output := "res://build/validation/earth_alignment_" + str(Time.get_ticks_usec())
var failures := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")


func run() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var textures: Array = Assets.load_all().targets
	var report := FileAccess.open(output + "/fit.csv", FileAccess.WRITE)
	report.store_csv_line(["id", "iou", "extra_px", "missing_px", "com_x", "com_y", "silhouette_x", "silhouette_y", "off_art_parts", "center_kind", "shapes"])
	var sheet := Image.create_empty(CELL.x * 4, CELL.y * 5, false, Image.FORMAT_RGB8)
	sheet.fill(Color("0b192b"))
	for type in Data.EarthObjects.indices():
		var data: Dictionary = Data.RECOVERY_OBJECTS[type]
		var body := Builder._create_target_body(world, 0, type, Vector2(400, 400), textures[type], Callable())
		body.freeze = true
		await physics_frame
		var i: int = type - Data.EarthObjects.FIRST_INDEX
		var origin := Vector2i(i % 4, i / 4) * CELL + CELL / 2
		var row := measure(body, data, textures[type].get_image(), sheet, origin)
		report.store_csv_line(row)
		body.free()
		await check_observation(world, textures, type)
	report.close()
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png(output + "/fit.png")
	print("EARTH_ALIGNMENT: ", "PASS" if failures == 0 else "FAIL", " objects=", Data.EarthObjects.OBJECTS.size(), " failures=", failures)
	quit(0 if failures == 0 else 1)


func measure(body: RigidBody2D, data: Dictionary, image: Image, sheet: Image, origin: Vector2i) -> PackedStringArray:
	var space := body.get_world_2d().direct_space_state
	var query := PhysicsPointQueryParameters2D.new()
	var half: Vector2 = data.size * 0.5
	var rect := Bounds.world_bounds(body)
	rect.position -= body.global_position
	rect = rect.merge(Rect2(-half, data.size)).grow(1)
	var intersection := 0
	var missing := 0
	var extra := 0
	var sum := Vector2.ZERO
	for y in range(floori(rect.position.y), ceili(rect.end.y)):
		for x in range(floori(rect.position.x), ceili(rect.end.x)):
			var point := Vector2(x + 0.5, y + 0.5)
			query.position = body.to_global(point)
			var solid := not space.intersect_point(query, 1).is_empty()
			var painted := opaque(image, point + half)
			var pixel := origin + Vector2i(x, y)
			if painted:
				sum += point
				if solid:
					intersection += 1
					sheet.set_pixelv(pixel, Color("53748b"))
				else:
					missing += 1
					sheet.set_pixelv(pixel, Color("24dce7"))
			elif solid:
				extra += 1
				sheet.set_pixelv(pixel, Color("ff6359"))
	var iou := float(intersection) / (intersection + missing + extra)
	var center := PhysicsServer2D.body_get_direct_state(body.get_rid()).center_of_mass_local
	var centroid := sum / (intersection + missing)
	var off_art := 0
	for part in body.get_meta("mass_parts", []):
		if not opaque(image, part.position + half):
			off_art += 1
		mark(sheet, origin + Vector2i(part.position), Color("ffd15c"), 1)
	mark(sheet, origin + Vector2i(center), Color.WHITE, 2)
	var profile := Difficulty.profile(data)
	if iou < MIN_IOU or off_art > 0:
		failures += 1
		push_error("%s overlap %.3f, %d mass points outside artwork" % [data.id, iou, off_art])
	for part in data.get("mass_parts", []):
		for hull in part.get("hulls", []):
			var vertices := PackedVector2Array(hull)
			if vertices.size() < 3 or Geometry2D.convex_hull(vertices).size() != vertices.size() + 1:
				failures += 1
				push_error(data.id + " non-convex contact polygon")
	if center.distance_to(profile.center) > 0.001 or not body.get_node("DeveloperCenter").world_center().is_equal_approx(body.to_global(center)):
		failures += 1
		push_error(data.id + " center mismatch")
	return PackedStringArray([data.id, "%.4f" % iou, str(extra), str(missing), "%.2f" % center.x, "%.2f" % center.y, "%.2f" % centroid.x, "%.2f" % centroid.y, str(off_art), profile.center_kind, str(body.get_shape_owners().size())])


func check_observation(world: Node2D, textures: Array, type: int) -> void:
	var data: Dictionary = Data.RECOVERY_OBJECTS[type]
	var stage := {"target_types": [type], "target_spawns": [Vector2(400, 400)],
		"target_angles": [0.73], "target_masses": [7.5]}
	var result := Builder.rebuild_stage_world(world, stage, {"targets": textures}, Callable())
	var states: Array[TargetState] = [result.target_states[0]]
	var body := states[0].body
	body.freeze = true
	await physics_frame
	var observer := Observation.new()
	observer.setup(states)
	observer.update_scan(Observation.SCAN_DURATION, true, {"index": 0, "origin": Vector2.ZERO, "position": body.position})
	var scan := observer.get_display(0, 0)
	var physics := PhysicsServer2D.body_get_direct_state(body.get_rid())
	var center := body.to_global(physics.center_of_mass_local)
	var valid: bool = scan.get("known", false) and is_equal_approx(scan.mass, 7.5)
	valid = valid and center.distance_to(scan.mass_center) < 0.001
	valid = valid and center.distance_to(body.get_node("DeveloperCenter").world_center()) < 0.001
	valid = valid and center.distance_to(body.to_global(Difficulty.profile(data).center)) < 0.001
	if data.has("mass_parts"):
		var total := 0.0
		var moment := Vector2.ZERO
		for part in scan.get("parts", []):
			total += part.mass
			moment += part.position * part.mass
		valid = valid and is_equal_approx(total, body.mass) and center.distance_to(moment / total) < 0.001
	if not valid:
		failures += 1
		push_error(data.id + " observation, developer or physics center mismatch after mass scaling and rotation")
	if data.id == "road_sign":
		check_hull_corner(world, states)
	observer.free()
	body.free()


func check_hull_corner(world: Node2D, states: Array[TargetState]) -> void:
	var controller := Collision.new()
	world.add_child(controller)
	controller.setup(world, states, Vector2(1440, 1080))
	var corner := controller.get_ufo_damage_rects()[0].end
	var body := states[0].body
	body.rotation = 0.0
	body.position = corner + Vector2(31, 30)
	var initial := states[0].health
	var zone := Rect2(-500, -500, 50, 50)
	controller.apply_ufo_hull_collision(zone)
	if states[0].health != initial or not Bounds.world_bounds(body).has_point(corner):
		failures += 1
		push_error("Transparent sign corner must clear the hull")
	body.position = corner + Vector2(2, 15)
	controller.apply_ufo_hull_collision(zone)
	if states[0].health >= initial:
		failures += 1
		push_error("Solid sign tip must hit the hull")
	controller.free()


func opaque(image: Image, point: Vector2) -> bool:
	var p := Vector2i((point * 3.0).floor())
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(p) and image.get_pixelv(p).a >= 0.5


func mark(sheet: Image, pos: Vector2i, color: Color, radius: int) -> void:
	sheet.fill_rect(Rect2i(pos - Vector2i.ONE * radius, Vector2i.ONE * (radius * 2 + 1)), color)
