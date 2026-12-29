extends "res://scripts/verify_ui_ux.gd"

const Data := preload("res://scripts/recovery/recovery_data.gd")
var checks := 0
var captures := 0

func check(value: bool, message: String) -> void:
	checks += 1; super.check(value, message)

func shot(label: String) -> void:
	await super.shot(label)
	if DisplayServer.get_name() != "headless":
		captures += 1
		if label.ends_with("_pause") or label.ends_with("_result"):
			var pixels := root.get_texture().get_image()
			var color := pixels.get_pixel(int(pixels.get_width() * 72.0 / 1920), int(pixels.get_height() * 160.0 / 1080))
			var metal := Color("293944")
			check(absf(color.r - metal.r) + absf(color.g - metal.g) + absf(color.b - metal.b) < 0.06, "Cockpit frame survives scaled menu transition: " + label)

func focus_with_tab(control: Control) -> void:
	for _step in range(15):
		if root.gui_get_focus_owner() == control: return
		key(KEY_TAB); await settle()
	check(false, "Tab reaches visible action: " + control.name)

func visible_buttons(node: Node) -> Array[Button]:
	var result: Array[Button] = []
	if node is Control and not node.is_visible_in_tree(): return result
	if node is Button: result.append(node)
	for child in node.get_children(): result.append_array(visible_buttons(child))
	return result

func enter_room() -> void:
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	scene.recovery_menu.test_room_button.grab_focus(); key(KEY_ENTER); await settle()
	check(scene.ui_mode == Data.MODE_TEST_MENU, "Main menu opens the single tool entry")

func check_help() -> void:
	var focus := root.gui_get_focus_owner()
	key(KEY_H); await settle()
	check(is_instance_valid(scene.help_overlay) and paused, "Test room H opens paused details")
	key(KEY_ESCAPE); await settle()
	check(scene.ui_mode == Data.MODE_TEST_MENU and root.gui_get_focus_owner() == focus, "Help Esc restores test room focus")

func check_practice_maintenance() -> void:
	var wallet: Dictionary = scene.progress_tracker.upgrades.snapshot()
	var focus := root.gui_get_focus_owner()
	key(KEY_U)
	check(scene.ui_mode == scene.MODE_RESULT and not is_instance_valid(scene.upgrade_menu) and root.gui_get_focus_owner() == focus, "U preserves practice result and focus")
	scene._open_upgrades()
	check(scene.ui_mode == scene.MODE_RESULT and wallet == scene.progress_tracker.upgrades.snapshot(), "Practice result cannot enter maintenance directly")


func run_checks() -> void:
	output_dir = preload("res://scripts/verify_output.gd").directory("res://build/menu_structure_20261013/screens")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false; root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true); scene.set_physics_process(false)
	await settle()
	check(not scene.recovery_menu.title_continue_button.visible and root.gui_get_focus_owner() == scene.recovery_menu.title_buttons[2], "First visit shows tutorial focus without disabled history slot")
	for resolution in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = resolution
		var prefix := str(resolution.x)
		scene._set_ui_mode(scene.MODE_TITLE); await shot(prefix + "_title"); check_visible_controls(scene.recovery_menu.title_panel)
		scene._set_ui_mode(scene.MODE_STAGE_SELECT)
		scene.recovery_menu._select_menu_stage(1, true)
		await shot(prefix + "_mission"); check_visible_controls(scene.recovery_menu.stage_panel)
		check(visible_buttons(scene.recovery_menu.stage_panel).size() == Data.STAGE_CONFIGS.size() + 4, "Main mission has one card per stage and four actions")
		for button in visible_buttons(scene.recovery_menu.stage_panel):
			check(button.text not in ["실험실", "회수 연습", "연습 설정", "자유 구성"], "No direct test controls in normal mission menu")
		key(KEY_TAB); check(root.gui_get_focus_owner() == scene.recovery_menu.stage_start_button, "Tab reaches the primary mission action")
		await focus_with_tab(scene.recovery_menu.test_room_button); key(KEY_ENTER); await settle()
		check(scene.ui_mode == Data.MODE_TEST_MENU and scene.test_menu.stage_picker.selected == 1, "Test room adopts selected mission")
		var attempts: Array = scene.stage_attempt_counts.duplicate()
		var points: int = scene.progress_tracker.upgrades.balance()
		await shot(prefix + "_test_room"); check_visible_controls(scene.test_menu.ui)
		check(scene.test_menu.lesson_button.visible == scene.practice_checkpoint.has(false), "Only unfinished session credits expose continuation")
		await check_help()
		await focus_with_tab(scene.test_menu.stage_picker); key(KEY_ENTER); await settle()
		check(scene.test_menu.stage_picker.get_popup().visible, "Keyboard opens practice mission picker")
		key(KEY_DOWN); key(KEY_ENTER); await settle()
		check(scene.test_stage_index == 2 and scene.recovery_menu.selected_menu_stage == 1, "Practice choice stays separate from real mission choice")
		key(KEY_ENTER); await settle(); key(KEY_ESCAPE); await settle()
		check(scene.ui_mode == Data.MODE_TEST_MENU and not scene.test_menu.stage_picker.get_popup().visible, "Picker Esc closes only popup")
		await focus_with_tab(scene.test_menu.sandbox_button); key(KEY_ENTER); await settle()
		check(scene.ui_mode == Data.MODE_SANDBOX_SETUP and not is_instance_valid(scene.test_menu), "Free configuration leaves one tool screen alive")
		await shot(prefix + "_sandbox"); check_visible_controls(scene.sandbox_setup.ui)
		key(KEY_ESCAPE); await settle()
		check(scene.ui_mode == Data.MODE_TEST_MENU and scene.test_stage_index == 2 and scene.test_menu.sandbox_button.has_focus(), "Tool return retains practice choice and restores tool focus")
		await focus_with_tab(scene.test_menu.lab_button); key(KEY_ENTER); await settle()
		check(scene.ui_mode == Data.MODE_FIELD_LAB, "Tab and Enter open equipment comparison")
		await shot(prefix + "_lab"); check_visible_controls(scene.field_lab.ui)
		key(KEY_ESCAPE); await settle()
		check(scene.ui_mode == Data.MODE_TEST_MENU and scene.test_menu.lab_button.has_focus(), "Comparison returns to its central entry")
		await focus_with_tab(scene.test_menu.recovery_button); key(KEY_ENTER); await settle()
		check(scene.recovery_practice and scene.selected_stage == 2 and scene.stage_phase == Data.PHASE_RECOVERY, "Selected practice launches the intended mission")
		key(KEY_ESCAPE); await shot(prefix + "_practice_pause")
		check(visible_buttons(scene.recovery_menu.pause_panel).size() == 3 and scene.recovery_menu.pause_return_button.text == "테스트룸", "Practice pause offers only continue, retry and test room")
		scene.recovery_menu.pause_return_button.grab_focus(); key(KEY_ENTER); await settle()
		check(scene.ui_mode == Data.MODE_TEST_MENU and not paused, "Leaving paused practice returns to live menus")
		check(scene.stage_attempt_counts == attempts and scene.progress_tracker.upgrades.balance() == points, "Tool visits and practice preserve normal records and rewards")
		key(KEY_ESCAPE); await settle()
		check(scene.ui_mode == scene.MODE_STAGE_SELECT and scene.recovery_menu.test_room_button.has_focus(), "Room Esc returns to its main-menu entry")
		scene._start_stage(2); scene._finish_stage(true, "UI fixture")
		await shot(prefix + "_result"); check_visible_controls(scene.recovery_menu.result_panel)
		check(visible_buttons(scene.recovery_menu.result_panel).size() == 3, "Normal result has next, maintenance and mission selection")
		var selected: int = scene.selected_stage
		scene.recovery_menu.result_upgrade_button.grab_focus(); key(KEY_ENTER); await settle()
		check(scene.ui_mode == Data.MODE_UPGRADES, "Result's maintenance button opens upgrades")
		key(KEY_ESCAPE); await settle()
		check(scene.ui_mode == scene.MODE_RESULT and scene.selected_stage == selected and scene.recovery_menu.result_upgrade_button.has_focus(), "Maintenance returns to same result and restores focus")
		scene.recovery_menu.result_primary_button.grab_focus(); key(KEY_ENTER)
		check(scene.selected_stage == 3 and scene.ui_mode == scene.MODE_PLAYING, "Next mission works after maintenance return")
		key(KEY_ESCAPE); await shot(prefix + "_pause")
		check(visible_buttons(scene.recovery_menu.pause_panel).size() == 3 and scene.recovery_menu.pause_return_button.text == "임무 선택", "Normal pause contains no tool controls")
		key(KEY_ESCAPE); check(not paused, "Pause Esc resumes once")
		# Success in a completed tutorial practice must match its displayed parent action.
		scene._start_stage(0, true); scene.tutorial_flow.completed.fill(true); scene._finish_stage(true, "UI fixture")
		check_practice_maintenance()
		key(KEY_ENTER); await settle()
		check(scene.ui_mode == Data.MODE_TEST_MENU and not scene.test_menu.lesson_button.visible, "Completed tutorial practice returns to room without a hidden normal-stage start")
		scene._start_stage(0); scene.tutorial_flow.completed.assign([true, true, true, false, true]); scene._finish_stage(true, "UI fixture")
		scene.recovery_menu.result_practice_button.grab_focus(); key(KEY_ENTER); await settle()
		check(scene.ui_mode == Data.MODE_TEST_MENU and scene.test_menu.lesson_button.visible, "Missing guided lesson is reachable through the room")
		await shot(prefix + "_remaining_lesson")
		await focus_with_tab(scene.test_menu.lesson_button); key(KEY_ENTER)
		check(scene.practice_mode and scene.tutorial_step == 3 and scene.selected_beam == 1, "Room resumes actual missing tutorial step")
		scene._start_recovery_practice(2); scene._finish_stage(false, "UI fixture")
		check_practice_maintenance()
		await shot(prefix + "_practice_result")
		check(visible_buttons(scene.recovery_menu.result_panel).size() == 2, "Practice failure has one room action and one retry")
		key(KEY_ENTER); check(scene.ui_mode == Data.MODE_TEST_MENU, "Practice failure primary returns only to tools")
		scene._start_test_stage([{"type":28}])
		scene._finish_stage(true, "Sandbox result fixture")
		check_practice_maintenance()
		scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	var file := FileAccess.open(output_dir + ("/rendered_report.json" if DisplayServer.get_name() != "headless" else "/headless_report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures, "screenshots": captures, "resolutions": [1280, 1366, 1920], "player_save_used": false}, "\t"))
	print("MENU_STRUCTURE: ", "PASS" if failures == 0 else "FAIL", " (", checks, " checks)")
	quit(0 if failures == 0 else 1)
