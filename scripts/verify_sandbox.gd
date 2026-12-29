extends "res://scripts/verify_practice_modes.gd"

const Objects := preload("res://scripts/recovery/recovery_test_objects.gd")
const Mass := preload("res://scripts/recovery/recovery_mass_profile.gd")
var sandbox_output := preload("res://scripts/verify_output.gd").directory("res://build/sandbox_verification")


func pilot(scene: Node, _seconds: float, _mistake: bool) -> void:
	# Input-only feasibility check. Use the live slot order even in free practice.
	var body: RigidBody2D = scene.target
	if not is_instance_valid(body):
		release_all()
		return
	var goal: Vector2 = scene.capture_controller.get_recovery_zone_rect().get_center()
	# An edge intersection alone can be too early to let go of a light sphere.
	if scene.capture_controller.candidate_index == scene.selected_target and body.position.y < goal.y + 150:
		release_all()
		return
	var dx := goal.x - body.position.x
	var beam := 0
	if body.position.y < goal.y + 425 and absf(dx)>64:
		beam = 5 if dx>0 else 4
	var slots: Array = scene.beam_loadout.key_slots()
	for i in slots.size():
		action(StringName("beam_%d" % (i + 1)), slots[i] == beam)
	var power := 2 if body.mass > 4 else 1
	action(&"beam_power_up", scene.beam_power_index < power)
	action(&"beam_power_down", scene.beam_power_index > power)
	if scene.view_state.aim_preview.get("index",-1) != scene.selected_target: key(KEY_F)
	action(&"beam_fire", scene.selected_beam == beam and not scene.input_router.primary_needs_release)


func collision_size(data: Dictionary) -> Vector2:
	# Earth art can include padding beyond the actual wheels, handles or branches.
	if data.shape == "polygon":
		var outline := Rect2(data.points[0], Vector2.ZERO)
		for vertex in data.points:
			outline = outline.expand(vertex)
		return outline.size
	if not data.has("mass_parts"): return data.size
	var bounds := Rect2()
	for part in data.mass_parts:
		if part.has("hulls"):
			for hull in part.hulls:
				var outline := Rect2(hull[0], Vector2.ZERO)
				for vertex in hull:
					outline = outline.expand(vertex)
				bounds = bounds.merge(outline) if bounds.has_area() else outline
			continue
		var rect := Rect2(part.position - part.size*0.5,part.size)
		bounds = bounds.merge(rect) if bounds.has_area() else rect
	return bounds.size


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sandbox_output + "/" + name + ".png") == OK, "Screenshot: " + name)


func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sandbox_output))
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	var save_path := "user://sandbox_records_%d.cfg" % Time.get_ticks_usec()
	scene.progress_tracker.save_path = save_path
	for stage in [0,1]: scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[stage].id)
	scene._start_stage(1)
	var saved := FileAccess.get_file_as_bytes(save_path)
	check(not saved.is_empty(),"Begin with an actual mission record before checking sandbox isolation")
	var attempts: Array = scene.stage_attempt_counts.duplicate()
	var catalog: Array = Data.RECOVERY_OBJECTS.duplicate(true)
	var missions: Array = Data.STAGE_CONFIGS.duplicate(true)
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	scene.recovery_menu.test_room_button.grab_focus()
	key(KEY_ENTER)
	scene.test_menu.sandbox_button.grab_focus()
	key(KEY_ENTER)
	check(scene.ui_mode == Data.MODE_SANDBOX_SETUP and is_instance_valid(scene.sandbox_setup), "Test room keyboard opens object selector")
	check(not scene.recovery_hud.visible and not paused, "Selector hides HUD and unpauses tree")
	check(scene.target_textures.size() == Data.RECOVERY_OBJECTS.size() and not scene.target_textures.has(null), "All catalog shapes have usable textures")
	for size in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = size
		await settle()
		check_layout(scene.sandbox_setup.ui)
		await shot("selector_%d" % size.x)
	var editor = scene.sandbox_setup
	editor.count_picker.item_selected.emit(0)
	check(editor.count == 1 and editor.type_pickers[1].disabled and editor.mass_pickers[2].disabled, "Single-object configuration disables unused slots")
	editor.count_picker.item_selected.emit(2)
	for i in range(3):
		editor.type_pickers[i].item_selected.emit(8)
		editor.mass_pickers[i].item_selected.emit([1, 3, 6][i])
		editor.angle_pickers[i].item_selected.emit(i)
	var chosen: Array = editor.get_selection().duplicate(true)
	check(chosen.size() == 3 and chosen[0]["type"] == chosen[2]["type"], "Repeated shape accepts independent weight and orientation")
	check(editor.previews[2].rotation_degrees == 90, "Preview shows selected starting angle")
	for preview in editor.previews:
		var area := Rect2(preview.position, preview.size).grow(0.01)
		for corner in [Vector2.ZERO, Vector2(170, 0), Vector2(0, 170), Vector2(170, 170)]:
			check(area.has_point(preview.get_transform() * corner), "Rotated preview remains inside its area")
	await shot("selector_weights")
	editor.start_button.grab_focus()
	key(KEY_ENTER)
	await settle()
	check(scene.ui_mode == Data.MODE_PLAYING and not is_instance_valid(scene.sandbox_setup), "Native button keyboard starts practice and releases selector")
	check(scene.practice_mode and scene.recovery_practice and scene.stage_phase == Data.PHASE_RECOVERY, "Sandbox skips entry and is excluded from mission scoring")
	check(scene.fuel == 240 and scene._get_available_beams().size() == 8, "Sandbox grants 240 fuel and all equipment")
	check(scene.wind_areas.is_empty() and scene.custom_stage["rocks"].is_empty() and scene.custom_stage["spikes"].is_empty(), "Sandbox has no wind or authored hazards")
	check(scene.recovery_hud.mission_label.text.contains("테스트 스테이지"), "HUD identifies custom stage")
	for i in range(3):
		var state = scene.target_states[i]
		var expected: float = [0.6, 2.4, 8.0][i]
		check(is_equal_approx(state.body.mass, expected), "Selected weight applied to actual rigid body: " + str(i))
		state.refresh_mass_snapshot()
		var profile := Mass.calculate(state.body.get_meta("mass_parts"))
		check(is_equal_approx(profile["mass"], expected) and is_equal_approx(state.body.inertia, profile["inertia"]), "Mass parts and rotational inertia scale with selected weight: " + str(i))
		check(state.center_of_mass_local.is_equal_approx(profile["center"]), "Actual center of mass matches weighted parts: " + str(i))
		scene.observation_controller.update_scan(0.2, true, {"index": i, "origin": Vector2.ZERO, "position": state.body.position})
		var display: Dictionary = scene.observation_controller.get_display(i, i)
		check(display["known"] and is_equal_approx(display["mass"], expected), "Observation shows selected actual weight: " + str(i))
		check(scene.observation_controller.mass_label(display["mass"]) == ["경량", "표준", "중량"][i], "Observation weight category changes with selected mass: " + str(i))
	scene._update_hud()
	await shot("weight_observation")
	key(KEY_ESCAPE)
	await settle()
	check(scene.paused and scene.recovery_menu.pause_return_button.text == "테스트룸", "Pause offers target reselection")
	check_layout(scene.recovery_menu.pause_panel)
	await shot("pause_reselect")
	scene.recovery_menu.pause_return_button.grab_focus()
	key(KEY_ENTER)
	scene.test_menu.sandbox_button.grab_focus()
	key(KEY_ENTER)
	check(scene.ui_mode == Data.MODE_SANDBOX_SETUP and not paused and scene.sandbox_setup.get_selection() == chosen, "Pause reselection preserves choices and unpauses")
	scene.sandbox_setup.rng.seed = 92026
	scene.sandbox_setup.random_button.pressed.emit()
	check(scene.sandbox_setup.get_selection() != chosen, "Randomize produces a fresh valid configuration")
	check(scene.sandbox_setup.get_selection() == Objects.normalize_selection(scene.sandbox_setup.get_selection()), "Random configuration stays within supported options")
	key(KEY_ESCAPE)
	await settle()
	check(scene.ui_mode == Data.MODE_TEST_MENU and not is_instance_valid(scene.sandbox_setup), "Escape releases selector and returns to stage menu")
	key(KEY_ESCAPE)
	await settle()
	check_layout(scene.recovery_menu.stage_panel)
	await shot("stage_entry")
	scene._start_test_stage(chosen)
	key(KEY_R)
	check(scene.sandbox_selection == chosen and scene.fuel == 240 and scene.target_states.size() == 3, "In-game R restarts identical custom configuration")
	scene._finish_stage(false, "Test fixture")
	check(scene.recovery_menu.result_primary_button.text.contains("테스트룸"), "Sandbox result offers reselection, not an unrelated regular mission")
	key(KEY_R)
	check(not scene.custom_stage.is_empty() and scene.sandbox_selection == chosen, "Result R restarts same sandbox")
	key(KEY_ESCAPE)
	key(KEY_R)
	check(not scene.paused and scene.sandbox_selection == chosen and scene.stage_phase == Data.PHASE_RECOVERY, "Pause R retains sandbox and recovery phase")
	# Primitive collision types and actual geometry are checked independently of their textures.
	for type in range(4, Data.RECOVERY_OBJECTS.size()):
		scene._start_test_stage([{"type": type}])
		await settle()
		var body: RigidBody2D = scene.target
		var collision_shapes: Array = []
		for child in body.get_children():
			if child is CollisionShape2D:
				collision_shapes.append(child)
		if type == 4:
			check(collision_shapes[0].shape is CircleShape2D, "Circle uses circle physics")
		elif type == 7:
			check(collision_shapes[0].shape is ConvexPolygonShape2D, "Triangle uses convex triangle physics")
			scene.target_states[0].refresh_mass_snapshot()
			check(scene.target_states[0].center_of_mass_local.distance_to(Vector2(0, 44.0 / 3)) < 0.01, "Triangle observation uses physical centroid")
			check(absf(body.inertia - body.mass * (88.0 * 88 / 24 + 88.0 * 88 / 18)) < 0.01, "Triangle inertia matches uniform isosceles triangle formula")
		elif Data.RECOVERY_OBJECTS[type].has("mass_parts"):
			var expected_shapes := 0
			for part in Data.RECOVERY_OBJECTS[type].mass_parts:
				expected_shapes += part.hulls.size() if part.has("hulls") else 1
			check(collision_shapes.size() == expected_shapes, "Composite shape has actual separated parts: " + str(type))
		var bounds: Rect2 = scene.collision_controller.get_target_world_bounds(0)
		var dimensions := collision_size(Data.RECOVERY_OBJECTS[type])
		check(bounds.size.is_equal_approx(dimensions), "Capture bounds match unrotated collision geometry: " + str(type))
		body.rotation = PI / 2
		bounds = scene.collision_controller.get_target_world_bounds(0)
		check(bounds.size.distance_to(Vector2(dimensions.y, dimensions.x)) < 0.01, "Capture bounds rotate with actual shape: " + str(type))
	check(Objects.normalize_selection([]).size() == 1 and Objects.normalize_selection([{}, {}, {}, {}]).size() == 3, "Empty and oversized configurations have safe target counts")
	check(Objects.normalize_selection([{"type": 500, "mass_option": -3, "angle_option": 99}]) == [{"type": Data.RECOVERY_OBJECTS.size() - 1, "mass_option": 0, "angle_option": Objects.ANGLE_OPTIONS.size()-1}], "Invalid option indices are bounded")
	# After setup these runs send gameplay inputs only: no body moves, added fuel, or forced results.
	scene.set_physics_process(true)
	var scenarios: Array = []
	for type in range(Data.RECOVERY_OBJECTS.size()):
		scenarios.append([{"type": type}])
	scenarios.append([{"type": 11, "mass_option": 6, "angle_option": 2}])
	scenarios.append([{"type": 4, "mass_option": 1}, {"type": 7, "mass_option": 3}, {"type": 8, "mass_option": 6, "angle_option": 1}])
	for selection in scenarios:
		release_all()
		scene._start_test_stage(selection)
		var ticks := 0
		while not scene.stage_finished and ticks < 60 * 150:
			await physics_frame
			if scene.stage_finished:
				break
			pilot(scene, ticks / 60.0, false)
			ticks += 1
		release_all()
		check(scene.stage_success and scene.recovered_count == selection.size(), "Input-only recovery: " + str(selection))
		var run := {"selection": selection, "success": scene.stage_success, "recovered": scene.recovered_count, "seconds": ticks / 60.0, "fuel_remaining": scene.fuel, "reason": scene.failure_reason, "position": str(scene.target.position) if is_instance_valid(scene.target) else "recovered"}
		runs.append(run)
		print("SANDBOX_RUN: ", JSON.stringify(run))
		check(scene.stage_phase == Data.PHASE_RECOVERY and scene.result_score == 0, "Sandbox completion skips escape and awards")
	await shot("test_result")
	check_layout(scene.recovery_menu.result_panel)
	scene.recovery_menu.result_primary_button.grab_focus()
	key(KEY_ENTER)
	check(scene.ui_mode == Data.MODE_TEST_MENU, "Completed result returns to the test room")
	check(Data.RECOVERY_OBJECTS == catalog and Data.STAGE_CONFIGS == missions, "Practice does not mutate shared object catalog or mission list")
	check(scene.stage_attempt_counts == attempts and FileAccess.get_file_as_bytes(save_path) == saved, "Sandbox UI, retries, failures and completions preserve mission records byte-for-byte")
	scene._start_stage(2)
	check(scene.custom_stage.is_empty() and not scene.practice_mode and scene.resource_state.fuel_capacity == Data.STAGE_CONFIGS[2]["fuel"], "Regular missions restore their original configuration and budget")
	DirAccess.remove_absolute(save_path)
	scene.progress_tracker.save_path = ""
	scene.queue_free()
	await process_frame
	var file := FileAccess.open(sandbox_output + ("/headless.json" if DisplayServer.get_name() == "headless" else "/rendered.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures, "input_runs": runs}, "\t"))
	print("SANDBOX_CHECKS: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	quit(0 if failures == 0 else 1)
