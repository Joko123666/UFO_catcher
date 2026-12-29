extends "res://scripts/verify_ui_ux.gd"

# Functional navigation fixtures, separate from the human-constraint trials.
func run_checks() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	root.add_child(scene)
	scene.set_physics_process(false)
	await settle()
	# The title's default now opens dedicated training. Start the real campaign
	# through its mission-selection action instead.
	scene.recovery_menu.title_buttons[1].grab_focus()
	key(KEY_ENTER); key(KEY_TAB); key(KEY_ENTER)
	for stage in range(scene.RecoveryData.STAGE_CONFIGS.size()):
		check(scene.selected_stage == stage and is_instance_valid(scene.mission_briefing) and paused, "Title / next mission must reach its actual picture briefing")
		var attempts_before: int = scene.progress_tracker.stage_attempt_counts[stage]
		key(KEY_ENTER)
		check(scene.paused and scene.progress_tracker.stage_attempt_counts[stage] == attempts_before, "Early confirmation cannot begin a recorded attempt")
		scene.mission_briefing.set_process(false)
		scene.mission_briefing._process(2.0)
		for beam in scene.mission_briefing.required_tools:
			key(KEY_1 + preload("res://scripts/recovery/recovery_equipment_progression.gd").SLOT_ORDER.find(beam))
		key(KEY_ENTER)
		check(not scene.paused and not paused and not scene.tutorial_waiting, "One confirmation resumes entry")
		check(scene.progress_tracker.stage_attempt_counts[stage] == attempts_before + 1, "One departure records one attempt")
		key(KEY_ESCAPE)
		check(scene.paused and scene.recovery_menu.pause_panel.visible, "Esc after departure opens pause menu")
		key(KEY_ENTER)
		check(not scene.paused and not paused and not is_instance_valid(scene.mission_briefing), "Resume continues this attempt")
		# Synthetic result is only a UI fixture; real wins are tested separately.
		scene._finish_stage(true, "메뉴 흐름 검사용 완료")
		check(scene.ui_mode == scene.MODE_RESULT and not paused, "Result must not retain modal pause")
		key(KEY_U)
		check(scene.ui_mode == scene.RecoveryData.MODE_UPGRADES, "Result opens maintenance through keyboard")
		key(KEY_ESCAPE)
		check(scene.ui_mode == scene.MODE_RESULT and not paused, "Maintenance returns to the same result")
		scene.recovery_menu.result_primary_button.grab_focus()
		key(KEY_ENTER)
	check(scene.ui_mode == scene.MODE_STAGE_SELECT and not paused, "Final result returns to mission selection")
	# Mission selection start and a restart use the same production gate.
	scene.recovery_menu._select_menu_stage(2, true)
	key(KEY_TAB); key(KEY_ENTER)
	check(scene.selected_stage == 2 and is_instance_valid(scene.mission_briefing), "Native mission start enters pictures")
	scene.mission_briefing.set_process(false); scene.mission_briefing._process(2.0); key(KEY_ENTER)
	var attempts: int = scene.progress_tracker.stage_attempt_counts[2]
	key(KEY_R)
	check(is_instance_valid(scene.mission_briefing) and scene.paused, "R returns to safe briefing")
	key(KEY_ESCAPE)
	check(scene.ui_mode == scene.MODE_STAGE_SELECT and not paused and scene.progress_tracker.stage_attempt_counts[2] == attempts, "Cancelling restart cannot add an attempt or leak pause")
	print("BRIEFING_CAMPAIGN_FLOW: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
