extends "res://scripts/verify_practice_modes.gd"


func send_key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	root.push_input(event)


func exercise(picker: OptionButton, label: String) -> void:
	if failures:
		return
	var popup := picker.get_popup()
	var start := picker.selected
	var step := 1 if start + 2 < picker.item_count else -1
	var arrow := KEY_DOWN if step == 1 else KEY_UP
	picker.grab_focus()
	send_key(KEY_ENTER, true)
	send_key(KEY_ENTER, true, true)
	send_key(KEY_ENTER, false)
	check(popup.visible and picker.has_focus(), label + " opens once on held Enter")
	if failures:
		return
	await settle()
	key(arrow)
	check(popup.get_focused_item() == start + step, label + " moves one row")
	if failures:
		return
	popup.hide()
	await settle()
	key(arrow)
	check(popup.visible and popup.get_focused_item() == start + 2 * step, label + " resumes on a tap")
	if failures:
		return
	key(KEY_ESCAPE)
	await settle()
	check(not popup.visible and picker.has_focus() and picker.selected == start, label + " cancels without a selection")
	if failures:
		return
	key(KEY_ENTER)
	await settle()
	send_key(arrow, true)
	popup.hide()
	await settle()
	send_key(arrow, true, true)
	send_key(arrow, false)
	check(popup.visible and popup.get_focused_item() == start + 2 * step, label + " resumes on a held arrow")
	if failures:
		return
	key(KEY_ENTER)
	await settle()
	check(not popup.visible and picker.has_focus() and picker.selected == start + 2 * step, label + " confirms the intended row")


func run_checks() -> void:
	var scene: Node = load("res://scenes/recovery_test.tscn").instantiate()
	scene.set_meta("test_mode", true)
	root.add_child(scene)
	scene.set_physics_process(false)
	await settle()
	var attempts: Array = scene.stage_attempt_counts.duplicate()
	await exercise(scene.test_menu.stage_picker, "Practice mission")
	if not failures:
		await exercise(scene.test_menu.event_picker, "Event")
	if not failures:
		check(scene.ui_mode == Data.MODE_TEST_MENU and scene.test_stage_index == scene.test_menu.stage_picker.selected, "Menu selection never launches practice or preview")
	if not failures:
		scene.test_menu.sandbox_button.grab_focus()
		key(KEY_ENTER)
		await settle()
		await check_setup(scene.sandbox_setup)
	check(scene.stage_attempt_counts == attempts, "Configuration preserves mission attempts")
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("TEST_PICKERS: ", "PASS" if failures == 0 else "FAIL", " checks=", checks.size())
	quit(1 if failures else 0)


func check_setup(setup: Node) -> void:
	# Enable all three slots before exercising their individual controls.
	setup.count_picker.select(2)
	setup.count_picker.item_selected.emit(2)
	for i in 3:
		await exercise(setup.type_pickers[i], "Type %d" % i)
		await exercise(setup.mass_pickers[i], "Mass %d" % i)
		await exercise(setup.angle_pickers[i], "Angle %d" % i)
		if failures:
			return
		var choice: Dictionary = setup.get_selection()[i]
		check(choice.type == setup.type_pickers[i].selected and choice.mass_option == setup.mass_pickers[i].selected and choice.angle_option == setup.angle_pickers[i].selected, "Slot %d keeps its own values" % i)
	await exercise(setup.count_picker, "Target count")
	await exercise(setup.obstacle_picker, "Obstacle level")
	if failures:
		return
	check(setup.count == 1 and setup.angle_pickers[1].disabled and setup.features.get("obstacle_level") == 2, "Disabled slots stay inactive")
	await exercise(setup.preset_picker, "Layout")
	if failures:
		return
	key(KEY_ENTER)
	await settle()
	setup.preset_picker.get_popup().hide()
	await settle()
	key(KEY_TAB)
	check(not setup.preset_picker.has_focus(), "Tab leaves an interrupted list")
	setup.preset_picker.grab_focus()
	key(KEY_DOWN)
	check(not setup.preset_picker.get_popup().visible and setup.obstacle_picker.has_focus(), "Returning focus does not resume a stale cursor")
