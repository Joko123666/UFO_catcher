extends "res://scripts/verify_sandbox.gd"

func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sandbox_output))
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	var selection := [{"type": 12, "mass_option": 3, "angle_option": 1}]
	var attempts: Array = scene.stage_attempt_counts.duplicate()
	for mask in range(16):
		var features := {"objects": bool(mask & 1), "terrain": bool(mask & 2), "wind": bool(mask & 4), "props": bool(mask & 8)}
		scene._start_test_stage(selection, features)
		await settle()
		check(scene.field_props.get_child_count() == (4 if features.props else 0), "Independent prop switch, combination %d" % mask)
		check(scene.target_states.size() == (1 if features.objects else 0), "Object spawn switch, combination %d" % mask)
		check(scene.wind_areas.size() == (1 if features.wind else 0), "Wind area switch, combination %d" % mask)
		var rocks := 0
		for node in scene.get_children():
			if node is StaticBody2D and node.is_in_group("stage_dynamic"):
				rocks += 1
		check(rocks == (2 if features.terrain else 0), "Terrain collision switch, combination %d" % mask)
		for tick in range(4): scene._physics_process(1.0 / 60)
		check(not scene.stage_finished, "Empty or occupied field stays playable, combination %d" % mask)
		scene._restart_current_stage()
		check(scene.custom_stage.sandbox_features == features, "Restart preserves independent switches, combination %d" % mask)
	scene._update_hud()
	await shot("features_world")
	check(scene.stage_attempt_counts == attempts, "All combinations preserve mission records")
	scene._open_test_setup()
	var editor: Node = scene.sandbox_setup
	check(editor.feature_toggles.size() == 4, "Four independently focusable switches are available")
	editor.feature_toggles.props.grab_focus()
	key(KEY_SPACE)
	check(not editor.feature_toggles.props.button_pressed, "Space toggles props independently")
	editor.feature_toggles.objects.button_pressed = false
	editor.feature_toggles.objects.grab_focus()
	key(KEY_SPACE)
	check(editor.feature_toggles.objects.button_pressed, "Keyboard Space enables a focused switch")
	key(KEY_SPACE)
	check(not editor.feature_toggles.objects.button_pressed, "Keyboard Space disables a focused switch")
	check(editor.count_picker.disabled and editor.type_pickers[0].disabled, "Objects OFF disables irrelevant selectors")
	check(editor.get_selection()[0].type == 12 and editor.get_selection()[0].mass_option == 3, "Disabling spawn preserves chosen object and weight")
	editor.feature_toggles.terrain.button_pressed = false
	editor.feature_toggles.wind.button_pressed = true
	check(scene.sandbox_features == {"objects": false, "terrain": false, "wind": true, "props": false}, "UI changes reach saved sandbox settings")
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		await settle()
		check_layout(editor.ui)
		await shot("features_%d" % size.x)
	editor.start_button.pressed.emit()
	await settle()
	check(scene.target_states.is_empty() and scene.wind_areas.size() == 1, "Start applies empty windy field")
	scene._open_test_setup()
	editor = scene.sandbox_setup
	check(not editor.feature_toggles.objects.button_pressed and editor.feature_toggles.wind.button_pressed, "Reopening restores switch state")
	editor.feature_toggles.objects.button_pressed = true
	check(not editor.type_pickers[0].disabled and editor.get_selection()[0].type == 12, "Reenabling restores editable selection")
	editor.start_button.pressed.emit()
	await settle()
	# Spawn directly inside the wind to test integration without teleporting a live body.
	var wind_fixture: Dictionary = Objects.make_stage(selection, scene.sandbox_features)
	wind_fixture.target_spawns[0] = Vector2(720, 650)
	scene._start_stage(2, true, wind_fixture)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	await settle()
	var body: RigidBody2D = scene.target
	for tick in range(10):
		scene._apply_environment(1.0 / 60)
		await physics_frame
	check(body.linear_velocity.x > 10, "Enabled wind applies physical force to spawned objects")
	scene._start_test_stage(selection, {"objects": true, "terrain": false, "wind": false})
	await settle()
	check(scene.wind_areas.is_empty(), "Wind OFF removes the previous force area")
	check(scene.sandbox_selection[0].angle_option == 1, "Environment changes preserve object angle")
	scene._start_stage(0)
	check(scene.custom_stage.is_empty() and scene.target_states[0].type_index == 28, "Regular missions keep their own authored wooden crate")
	var file := FileAccess.open(sandbox_output + "/features.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures": failures, "checks": checks}, "\t"))
	print("SANDBOX_FEATURES: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
