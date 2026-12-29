extends "res://scripts/verify_playthrough.gd"

const Data := preload("res://scripts/recovery/recovery_data.gd")
const OUTPUT := "res://build/practice_verification"
var failures := 0
var checks: Array[Dictionary] = []
var runs: Array[Dictionary] = []
var comparisons: Array[Dictionary] = []


func check(condition: bool, message: String) -> void:
	checks.append({"passed": condition, "check": message})
	if not condition:
		failures += 1
		push_error(message)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func settle(count := 3) -> void:
	for i in range(count):
		await physics_frame
		await process_frame


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OUTPUT + "/" + name + ".png") == OK, "Screenshot: " + name)


func check_layout(node: Node) -> void:
	if node is Control and node.is_visible_in_tree():
		var scroll_content := false
		var ancestor := node.get_parent()
		while ancestor != null:
			if ancestor is ScrollContainer:
				scroll_content = true
			ancestor = ancestor.get_parent()
		if not scroll_content:
			check(Rect2(0, 0, 1921, 1081).encloses(node.get_global_rect()), "Fits viewport: " + str(node.get_path()))
	for child in node.get_children():
		check_layout(child)


func compare_field(scene: Node, kind: int) -> Array:
	var lab = scene.field_lab
	key(KEY_7 if kind == 6 else KEY_8)
	check(lab.kind == kind and not lab.running and lab.elapsed == 0, "Equipment switch returns to identical ready state")
	check(lab.states[0].body.mass == lab.states[1].body.mass and lab.states[0].body.linear_damp == lab.states[1].body.linear_damp, "Comparison bodies have equal mass and damping")
	lab.run_button.grab_focus()
	key(KEY_ENTER)
	var ticks := 0
	while not lab.finished and ticks < 120:
		await physics_frame
		ticks += 1
	check(lab.finished and is_equal_approx(lab.elapsed, lab.DURATION), "Comparison completes on real physics ticks")
	check(is_equal_approx(lab.comparison_cost, Data.FIELDS[kind]["cost"]), "Comparison uses production field installation cost")
	check(lab.fields.get_strength(kind, lab.states[0].body.global_position) == 0, "Reference body is outside the installed field")
	var metrics: Array = lab.metrics.duplicate(true)
	check(metrics[0]["fall"] > 0 and metrics[1]["fall"] > 0, "Both bodies fall under positive gravity")
	check(metrics[1]["fall"] < metrics[0]["fall"] and metrics[1]["speed"] < metrics[0]["speed"], "Field reduces fall distance and total speed in this fixture")
	if kind == 6:
		check(metrics[1]["spin"] < metrics[0]["spin"] * 0.75, "Slow field distinctly reduces rotation")
	else:
		check(absf(metrics[1]["spin"] - metrics[0]["spin"]) < 0.001, "Antigravity preserves the same rotational damping as reference")
	comparisons.append({"kind": kind, "metrics": metrics, "elapsed": lab.elapsed})
	return metrics


func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	var path := "user://practice_records_%d.cfg" % Time.get_ticks_usec()
	scene.progress_tracker.save_path = path
	scene._start_stage(1)
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	scene._set_targets_frozen(true)
	var saved := FileAccess.get_file_as_bytes(path)
	var attempts: Array = scene.stage_attempt_counts.duplicate()
	var fuel: float = scene.fuel
	scene.recovery_menu.test_room_button.grab_focus()
	key(KEY_ENTER)
	scene.test_menu.lab_button.grab_focus()
	key(KEY_ENTER)
	check(scene.ui_mode == Data.MODE_FIELD_LAB and is_instance_valid(scene.field_lab), "Keyboard opens field lab from test room")
	check(not scene.recovery_hud.visible, "Gameplay HUD is hidden in comparison")
	await settle()
	await shot("lab_ready")
	var slow := await compare_field(scene, 6)
	await shot("lab_slow_result")
	key(KEY_R)
	check(scene.ui_mode == Data.MODE_FIELD_LAB and not scene.field_lab.finished and scene.field_lab.fields.fields.is_empty(), "Lab R resets comparison rather than starting a mission")
	var replay := await compare_field(scene, 6)
	check(absf(slow[1]["fall"] - replay[1]["fall"]) < 0.01 and absf(slow[1]["spin"] - replay[1]["spin"]) < 0.001, "Same conditions reproduce field result")
	await compare_field(scene, 7)
	await shot("lab_antigravity_result")
	check(scene.fuel == fuel and scene.stage_attempt_counts == attempts and FileAccess.get_file_as_bytes(path) == saved, "Comparison preserves mission resources and saved records")
	for size in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = size
		await settle()
		check_layout(scene.field_lab.ui)
		await shot("lab_%d" % size.x)
	key(KEY_ESCAPE)
	check(scene.ui_mode == Data.MODE_TEST_MENU and not is_instance_valid(scene.field_lab), "Escape closes lab and releases its world")
	await settle()
	check(scene.test_menu.lab_button.has_focus(), "Closing lab restores stage keyboard focus")
	key(KEY_ESCAPE)
	for size in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = size
		await settle()
		check_layout(scene.recovery_menu.stage_panel)
		await shot("stage_practice_%d" % size.x)
	# Practice button uses selected stage; a restart never increments attempts.
	scene.recovery_menu._select_menu_stage(3, false)
	scene._open_test_menu()
	scene.test_menu.recovery_button.grab_focus()
	key(KEY_ENTER)
	check(scene.recovery_practice and scene.selected_stage == 3 and scene.stage_phase == Data.PHASE_RECOVERY, "Selected stage opens directly in recovery practice")
	check(scene.recovery_hud.mission_label.text.contains("회수 연습") and scene.recovery_hud.mission_label.text.contains("기록 제외"), "Practice is clearly identified on HUD")
	key(KEY_ESCAPE)
	check(scene.paused and scene.recovery_menu.pause_buttons[1].text.contains("연습"), "Pause menu labels practice restart")
	key(KEY_R)
	check(scene.recovery_practice and scene.stage_phase == Data.PHASE_RECOVERY and not scene.paused, "Pause R repeats recovery practice")
	scene._finish_stage(false, "Fixture failure")
	check(scene.recovery_menu.result_primary_button.text.contains("테스트룸"), "Practice result returns to the test room")
	key(KEY_R)
	check(scene.recovery_practice and scene.stage_phase == Data.PHASE_RECOVERY, "Result R repeats recovery practice")
	check(scene.stage_attempt_counts == attempts and FileAccess.get_file_as_bytes(path) == saved, "Practice failure and retries preserve records")
	# The comparison can hand off to a stage with the selected equipment available.
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	scene._open_test_menu()
	scene.test_menu.lab_button.pressed.emit()
	key(KEY_8)
	scene.field_lab.practice_button.grab_focus()
	key(KEY_ENTER)
	check(scene.recovery_practice and scene.selected_stage == 2 and scene.selected_beam == 7 and not is_instance_valid(scene.field_lab), "Antigravity comparison hands off to equipped ranch practice")
	# Each practice is completed using only ordinary pilot inputs after setup.
	scene.set_physics_process(true)
	for stage in range(4):
		release_all()
		scene._start_recovery_practice(stage)
		var ticks := 0
		while not scene.stage_finished and ticks < 60 * 120:
			await physics_frame
			if scene.stage_finished:
				break
			pilot(scene, ticks / 60.0, false)
			ticks += 1
		release_all()
		check(scene.stage_success and scene.recovered_count == scene.target_states.size(), "Recovery practice input completion: " + str(stage))
		check(scene.stage_phase == Data.PHASE_RECOVERY and scene.result_score == 0 and not scene.result_perfect, "Practice skips escape and mission awards: " + str(stage))
		check(scene.stage_attempt_counts == attempts and FileAccess.get_file_as_bytes(path) == saved, "Completed practice preserves records: " + str(stage))
		runs.append({"stage": stage, "success": scene.stage_success, "seconds": ticks / 60.0, "fuel_remaining": scene.fuel, "recovered": scene.recovered_count})
		if stage == 0:
			check(scene.tutorial_flow.completed[4], "Tutorial free practice still completes actual capture")
		if stage == 3:
			await shot("recovery_practice_result")
			check_layout(scene.recovery_menu.result_panel)
	# Starting the regular mission is the only action that resumes recording.
	scene.recovery_menu.result_primary_button.grab_focus()
	key(KEY_ENTER)
	check(scene.ui_mode == Data.MODE_TEST_MENU and scene.stage_attempt_counts == attempts, "Practice return cannot accidentally start a recorded mission")
	key(KEY_ESCAPE)
	scene.recovery_menu.stage_buttons[3].grab_focus()
	key(KEY_TAB)
	key(KEY_ENTER)
	check(not scene.practice_mode and scene.selected_stage == 3 and scene.stage_phase == Data.PHASE_ENTRY and scene.stage_attempt_counts[3] == attempts[3] + 1, "Regular mission restores entry and attempt recording")
	scene.set_physics_process(false)
	# Exercise the tallest guided-result layout with the test-room route.
	scene._start_stage(0)
	scene._finish_stage(true, "Layout fixture")
	await shot("all_practice_actions")
	check_layout(scene.recovery_menu.result_panel)
	DirAccess.remove_absolute(path)
	scene.progress_tracker.save_path = ""
	scene.queue_free()
	await process_frame
	var file := FileAccess.open(OUTPUT + ("/headless.json" if DisplayServer.get_name() == "headless" else "/rendered.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures, "comparisons": comparisons, "input_practice_runs": runs}, "\t"))
	print("PRACTICE_CHECKS: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	quit(0 if failures == 0 else 1)
