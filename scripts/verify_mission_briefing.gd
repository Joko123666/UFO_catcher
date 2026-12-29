extends "res://scripts/verify_ui_ux.gd"

var checks := 0

func check(value: bool, message: String) -> void:
	checks += 1
	super.check(value, message)

func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after":
		output_dir = "res://build/entry_minigame_20261014/briefing"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	await settle()
	check(scene.mission_briefing_enabled, "Production briefing must be enabled by default")
	# Actual first-visit title path, no synthetic gameplay start.
	key(KEY_ENTER)
	check(scene._training_active() and scene.training_course.waiting and scene.training_course.picture.texture!=null, "First visit opens the pictured dedicated training course before moving")
	# Mission instructions remain a separate contract from the training course.
	# Their real cancel/departure keys are exercised in the cases below.
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	check(not paused and scene.progress_tracker.stage_attempt_counts[0] == 0, "Training instructions do not count a campaign attempt or pause menus")
	for resolution in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = resolution
		scene._start_stage(1)
		var briefing: CanvasLayer = scene.mission_briefing
		briefing.set_process(false)
		check(scene.paused and paused, "Briefing must pause controller and physics tree")
		var start_position: Vector2 = scene.ufo.position
		var fuel_before: float = scene.fuel
		var hull_before: float = scene.ufo_hull
		var attempts_before: int = scene.progress_tracker.stage_attempt_counts[1]
		key(KEY_ENTER); key(KEY_SPACE); key(KEY_R); key(KEY_H); key(KEY_7)
		scene._physics_process(10.0)
		check(scene.mission_briefing == briefing and scene.ufo.position == start_position and scene.fuel == fuel_before and scene.ufo_hull == hull_before, "Early input must not skip, restart or consume resources")
		await shot(str(resolution.x) + "_briefing_reading")
		check_visible_controls(briefing.ui)
		briefing._process(1.99)
		key(KEY_ENTER)
		check(is_instance_valid(scene.mission_briefing) and briefing.start_button.disabled, "At least two seconds must be reserved")
		briefing._process(0.01)
		check(not briefing.start_button.disabled and root.gui_get_focus_owner() == briefing.start_button, "Ready button must get keyboard focus")
		# Time expiring never launches, and early Enter is never queued.
		scene._physics_process(1.0)
		check(scene.paused and scene.ufo.position == start_position, "After reading time player must explicitly depart")
		await shot(str(resolution.x) + "_briefing_ready")
		check_visible_controls(briefing.ui)
		var held := InputEventKey.new(); held.keycode = KEY_A; held.pressed = true; Input.parse_input_event(held); Input.flush_buffered_events()
		var space := InputEventKey.new(); space.keycode = KEY_SPACE; space.pressed = true; Input.parse_input_event(space); Input.flush_buffered_events()
		key(KEY_ENTER)
		check(not is_instance_valid(scene.mission_briefing) and not scene.paused and not paused, "Enter must resume exactly once")
		check(scene.progress_tracker.stage_attempt_counts[1] == attempts_before + 1, "An actual departure counts one attempt")
		check(scene.input_router.primary_needs_release and &"beam_angle_left" in scene.input_router.blocked_steer_actions, "Held controls must require release at departure")
		scene._physics_process(0.1)
		check(is_equal_approx(scene.ufo.position.x, start_position.x) and is_equal_approx(scene.ufo.position.y, start_position.y) and scene.stage_flow.flight.position == scene.stage_flow.flight.launch_position, "Held menu keys cannot change the starting position")
		held = held.duplicate(); space = space.duplicate(); held.pressed = false; space.pressed = false; Input.parse_input_event(held); Input.flush_buffered_events(); Input.parse_input_event(space); Input.flush_buffered_events()
		for tick in range(140):
			scene._physics_process(0.1)
			if scene.stage_phase == scene.PHASE_RECOVERY: break
		check(scene.stage_phase == scene.PHASE_RECOVERY and not scene.stage_finished and is_equal_approx(scene.ufo.position.y, scene.UFO_Y), "Automatic flight must arrive at the selected recovery position")
		await shot(str(resolution.x) + "_arrival")
		scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	# Real process clock while the SceneTree is paused.
	scene._start_stage(2)
	check(is_instance_valid(scene.mission_briefing), "Stage 2 must show briefing")
	await create_timer(2.1, true).timeout
	check(not scene.mission_briefing.start_button.disabled and scene.paused, "Reading clock runs while world stays paused")
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	check(scene.paused and scene.recovery_menu.pause_panel.visible, "Normal Esc pause must still work after departure")
	key(KEY_ENTER)
	check(not scene.paused and not paused, "Pause resume must not reopen briefing")
	scene._start_stage(3)
	check(is_instance_valid(scene.mission_briefing), "Stage 3 must show briefing")
	key(KEY_ESCAPE)
	check(scene.ui_mode == scene.MODE_STAGE_SELECT and scene.recovery_menu.selected_menu_stage == 3 and not paused, "Cancel must restore the selected mission")
	scene._start_recovery_practice(2)
	check(not is_instance_valid(scene.mission_briefing) and not paused, "Recovery-only test practice must start directly")
	scene._start_stage(0)
	scene.mission_briefing.set_process(false)
	scene.mission_briefing._process(2.0)
	key(KEY_ENTER)
	check(not scene.tutorial_waiting, "Tutorial entry must not ask for Enter twice")
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	check(scene.tutorial_waiting, "Existing recovery lesson gate must remain intact")
	key(KEY_ENTER)
	check(not scene.tutorial_waiting, "Tutorial recovery lesson must still be keyboard accessible")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	check(not paused, "No modal pause can leak into menus")
	print("MISSION_BRIEFING: ", "PASS" if failures == 0 else "FAIL", " (", checks, " checks)")
	quit(0 if failures == 0 else 1)
