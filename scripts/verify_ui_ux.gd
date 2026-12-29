extends SceneTree

const Tracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
var scene: Node
var failures := 0
var output_dir := "res://build/ui_ux_after"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output_dir = arg.trim_prefix("--output=")
	call_deferred("run_checks")


func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)


func settle() -> void:
	await process_frame
	await process_frame
	await process_frame


func shot(label: String) -> void:
	scene._update_hud()
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output_dir + "/" + label + ".png")


func key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func run_checks() -> void:
	check_records()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	await settle()
	check(root.gui_get_focus_owner() == scene.recovery_menu.title_buttons[2], "First play must focus tutorial")
	key(KEY_ENTER)
	check(scene.ui_mode == scene.MODE_PLAYING and scene._training_active(), "Focused tutorial opens the dedicated training world")
	var fuel_before: float = scene.fuel
	scene._physics_process(0.1)
	check(scene.training_course.waiting and scene.fuel == fuel_before, "Training briefing must wait without spending fuel")
	scene.training_course.before_tick(2.0)
	key(KEY_ENTER)
	check(scene.training_course.lesson_id()=="first_load" and not scene.training_course.waiting and not scene.target.freeze and scene.recovered_count==0, "Enter enables the first lift without awarding capture")
	key(KEY_ESCAPE)
	check(scene.paused, "Escape must pause through real input path")
	key(KEY_DOWN)
	check(root.gui_get_focus_owner() == scene.recovery_menu.pause_buttons[1], "Arrow must move focus once")
	key(KEY_TAB, true)
	check(root.gui_get_focus_owner() == scene.recovery_menu.pause_buttons[0], "Shift Tab must reverse focus")
	key(KEY_ENTER)
	check(not scene.paused, "Enter must activate visible resume focus")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	await settle()
	var selected: int = scene.recovery_menu.selected_menu_stage
	scene.recovery_menu.stage_buttons[2].mouse_entered.emit()
	check(scene.recovery_menu.selected_menu_stage == selected, "Hover must not change selected mission")
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(scene.ui_mode == scene.MODE_STAGE_SELECT, "Card Enter only selects the mission")
	key(KEY_TAB)
	check(root.gui_get_focus_owner() == scene.recovery_menu.stage_start_button, "Tab from card focuses the start action")
	key(KEY_ENTER)
	check(scene.selected_stage == 1, "Stage keyboard selection must start selected mission")
	scene._finish_stage(true, "완료")
	check(root.gui_get_focus_owner() == scene.recovery_menu.result_primary_button, "Result must have initial focus")
	key(KEY_ENTER)
	check(scene.selected_stage == 2, "Success primary action must advance mission")
	scene._start_stage(scene.RecoveryData.STAGE_CONFIGS.size() - 1)
	scene._finish_stage(true, "완료")
	key(KEY_ENTER)
	check(scene.ui_mode == scene.MODE_STAGE_SELECT, "Final mission must return to selection")
	check_capture_hints()
	for resolution in [Vector2i(1920, 1080), Vector2i(1366, 768), Vector2i(1280, 720)]:
		root.size = resolution
		var prefix := str(resolution.x)
		scene._set_ui_mode(scene.MODE_TITLE)
		await shot(prefix + "_title")
		check_visible_controls(scene.recovery_menu.title_panel)
		scene._set_ui_mode(scene.MODE_STAGE_SELECT)
		scene.recovery_menu._select_menu_stage(3, true)
		await shot(prefix + "_stage")
		check_visible_controls(scene.recovery_menu.stage_panel)
		scene._start_stage(2)
		await shot(prefix + "_entry")
		check(not scene.recovery_hud.beam_slots.visible, "Entry must hide beam slots")
		scene._set_stage_phase(scene.PHASE_RECOVERY)
		await shot(prefix + "_recovery")
		check_visible_controls(scene.recovery_hud.get_node("InfoPanel"))
		var hud = scene.recovery_hud
		check(hud.status_label.text.contains("F 조준") and not hud.help_label.text.contains("Space 유지"), "Turntable shows aim before fire")
		key(KEY_F)
		scene.beam_loadout.feedback = ""
		scene._update_hud()
		check(hud.status_label.text.contains("Space 짧게") and not hud.help_label.text.contains("Space 유지"), "Aligned turntable shows a short pulse")
		scene._start_stage(5)
		scene._set_stage_phase(scene.PHASE_RECOVERY)
		scene._update_hud()
		check(hud.help_label.text.contains("Space 유지 발사"), "Free recovery shows the normal fire control")
		scene._set_paused(true)
		await shot(prefix + "_pause")
		check_visible_controls(scene.recovery_menu.pause_panel)
		scene._set_paused(false)
		scene._set_stage_phase(scene.PHASE_ESCAPE)
		await shot(prefix + "_escape")
		check(not scene.recovery_hud.beam_slots.visible, "Escape must hide beam slots")
		scene._finish_stage(false, "실패: 연료를 모두 사용했습니다.")
		await shot(prefix + "_failure")
		check_visible_controls(scene.recovery_menu.result_panel)
		scene._start_stage(2)
		scene._finish_stage(true, "완료")
		await shot(prefix + "_success")
		check_visible_controls(scene.recovery_menu.result_panel)
	scene._start_stage(2)
	scene._finish_stage(false, "실패 원인을 확인하고 다음 임무에 다시 도전하세요.\n".repeat(30))
	await shot("1280_long_result")
	check_visible_controls(scene.recovery_menu.result_panel)
	key(KEY_H)
	await shot("1280_long_report_help")
	check_visible_controls(scene.help_overlay.ui)
	check(scene.help_overlay.scroll.get_v_scroll_bar().max_value > 700, "Long report detail must scroll independently of help close button")
	key(KEY_ESCAPE)
	scene._start_stage(0)
	await shot("1280_tutorial_entry")
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	key(KEY_ENTER)
	scene.tutorial_step = 3
	await shot("1280_tutorial_recovery")
	check_visible_controls(scene.recovery_hud.get_node("InfoPanel"))
	print("UI_UX_CHECKS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func check_visible_controls(node: Node) -> void:
	if node is Control and not node.is_visible_in_tree():
		return
	if node is Control and (node is Button or node is Label or node is ProgressBar):
		# A scroll container intentionally clips its document content.
		var parent := node.get_parent()
		var scroll_content := false
		while parent != null:
			if parent is ScrollContainer:
				scroll_content = true
			parent = parent.get_parent()
		if not scroll_content:
			check(Rect2(0, 0, 1921, 1081).encloses(node.get_global_rect()), "Control outside viewport: %s %s" % [node.get_path(), node.get_global_rect()])
	for child in node.get_children():
		check_visible_controls(child)


func check_records() -> void:
	var path := "user://ui_ux_test_%d.cfg" % Time.get_ticks_usec()
	var records := Tracker.new()
	records.setup(["tutorial", "island", "ranch", "resort"], path)
	check(not records.has_played_stage, "Missing save must initialize clean records")
	records.begin_stage(2)
	records.calculate_and_record_result(2, true, 100.0, 100.0, 1, [true], [100.0], [100.0], 100.0)
	check(records.save_error == OK, "Repeated atomic save must succeed")
	var restored := Tracker.new()
	restored.setup(["tutorial", "island", "ranch", "resort"], path)
	check(restored.last_played_stage == 2 and restored.stage_attempt_counts[2] == 1, "Records must survive a fresh tracker")
	check(restored.stage_best_scores[2] == records.result_score and restored.stage_perfect_marks[2], "Best score and perfect mark must persist")
	print("EXPECTED: corrupt-save parse error below verifies fallback")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[broken")
	file.close()
	restored.setup(["tutorial", "island", "ranch", "resort"], path)
	check(not restored.has_played_stage and restored.stage_best_scores[2] == -1, "Corrupt save must reset safely")
	restored.begin_stage(0)
	check(restored.save_error == OK, "Recovered profile must be writable after backing up corruption")
	check(FileAccess.get_file_as_string(path + ".invalid.bak") == "[broken", "Corrupt source must be preserved before replacing it")
	DirAccess.remove_absolute(path + ".invalid.bak")
	DirAccess.remove_absolute(path)


func check_capture_hints() -> void:
	scene._start_stage(2)
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	var body: RigidBody2D = scene.target
	var capture: Node = scene.capture_controller
	var zone: Rect2 = capture.get_recovery_zone_rect()
	body.rotation = 0
	body.global_position = zone.get_center()
	body.linear_velocity = Vector2(500, 0)
	body.angular_velocity = 0
	capture.check_recovery(scene.selected_target, 0.0)
	check(capture.capture_hint.contains("감속 필요") and capture.capture_detail.contains("7"), "Fast target explains release and optional field slowdown")
	body.linear_velocity = Vector2.ZERO
	body.angular_velocity = 4.0
	capture.check_recovery(scene.selected_target, 0.0)
	check(capture.capture_hint.contains("회전"), "Rotating target needs rotation hint")
	body.angular_velocity = 0
	body.global_position = zone.end
	capture.check_recovery(scene.selected_target, 0.0)
	check(capture.capture_hint.contains("자동 흡인") and capture.capture_detail.contains("전체"), "Partially enclosed target explains suction and full enclosure")
	body.global_position = zone.get_center()
	capture.check_recovery(scene.selected_target, 0.2)
	check(capture.stable_hold > 0 and capture.capture_hint.contains("회수 중"), "Stable target needs actual hold progress")
	Input.action_press("beam_fire")
	scene.input_router.require_primary_release()
	check(not scene.input_router.is_primary_action_pressed(), "Held menu Space must not fire")
	Input.action_release("beam_fire")
	check(not scene.input_router.is_primary_action_pressed(), "Release must clear primary gate")
	Input.action_press("beam_fire")
	check(scene.input_router.is_primary_action_pressed(), "Fresh Space must fire")
	Input.action_release("beam_fire")
