extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Rules := preload("res://scripts/recovery/recovery_rules.gd")
var scene: Node
var failures := 0
var checks: Array[Dictionary] = []
var output := preload("res://scripts/verify_output.gd").directory("res://build/ui_controls_improvements")

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks.append({"check": message, "passed": condition})
	if not condition:
		failures += 1
		push_error(message)

func key(code: Key, pressed := true, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key, shift := false) -> void:
	key(code, true, shift)
	key(code, false, shift)

func mouse_click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)

func settle() -> void:
	await process_frame
	await process_frame
	await process_frame

func shot(name: String) -> void:
	scene._update_hud()
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output + "/" + name + ".png") == OK, "Screenshot saves: " + name)

func result_checks() -> void:
	for success in [false, true]:
		for complete in [false, true]:
			scene.practice_checkpoint.assign([true, true, true, false, false])
			scene._begin_tutorial_practice()
			if complete: scene.tutorial_flow.completed.fill(true)
			var earned: Array=scene.tutorial_flow.completed.duplicate()
			scene._finish_stage(success, "완료" if success else Rules.FAILURE_FUEL)
			var menu = scene.recovery_menu
			check(menu.result_primary_button.has_focus(), "Practice result focuses primary action")
			if not success:
				check(menu.result_title_label.text == "연습 실패" and menu.result_detail_label.text.contains(Rules.FAILURE_FUEL), "Failure remains visible regardless of lesson completion")
				check(menu.result_primary_button.text == "다시 연습" and not menu.result_retry_button.visible, "Failure offers one primary retry")
				if complete: await shot("lesson_failure")
				tap(KEY_ENTER)
				check(scene.practice_mode and scene.selected_stage == 0 and scene.stage_phase == Data.PHASE_RECOVERY, "Failure Enter retries practice, not the next mission")
				check(scene.tutorial_flow.completed==earned and scene.fuel > 0, "Retry preserves current lesson credits and restores resources")
				scene._physics_process(1.0 / 60.0)
				check(not scene.stage_finished and scene.ui_mode == Data.MODE_PLAYING, "Failure retry requires a new action even with 5/5 credit")
				if complete:
					scene._complete_recovery(0)
					scene._check_failure()
					check(scene.stage_success and scene.recovered_count == 1, "A safe capture completes the retry after a fatal final tick")
			else:
				check(menu.result_primary_button.text == "테스트룸", "Successful practice preserves lesson continuation")

func menu_checks() -> void:
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	await settle()
	var before := int(scene.recovery_menu.selected_menu_stage)
	mouse_click(scene.recovery_menu.stage_buttons[2])
	check(scene.ui_mode == Data.MODE_STAGE_SELECT and scene.recovery_menu.selected_menu_stage == before, "Keyboard-only policy ignores mouse card activation")
	tap(KEY_ENTER)
	check(scene.ui_mode == Data.MODE_STAGE_SELECT, "Enter card activation also only selects")
	scene.recovery_menu._select_menu_stage(0, true)
	tap(KEY_UP)
	check(scene.recovery_menu.stage_buttons.back().has_focus(), "Up wraps to final mission card")
	tap(KEY_DOWN)
	check(scene.recovery_menu.stage_buttons[0].has_focus(), "Down wraps within mission cards")
	tap(KEY_TAB)
	check(scene.recovery_menu.stage_start_button.has_focus(), "Tab enters action buttons")
	tap(KEY_TAB, true)
	check(scene.recovery_menu.stage_buttons[0].has_focus(), "Shift Tab returns to selected mission")
	tap(KEY_TAB)
	tap(KEY_ENTER)
	check(scene.ui_mode == Data.MODE_PLAYING and scene.selected_stage == 0, "Explicit start action starts exactly the selected mission")

func feedback_checks() -> void:
	scene._start_stage(0)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	tap(KEY_ENTER)
	scene._on_beam_selected(7)
	scene._update_hud()
	check(scene.selected_beam == 1 and scene.recovery_hud.status_label.text.contains("해금"), "Locked equipment reports why it did not change")
	await shot("locked_equipment")
	scene._set_paused(true)
	scene._physics_process(3.0)
	check(not scene.beam_loadout.feedback.is_empty(), "Pause preserves feedback reading time")
	scene._set_paused(false)
	scene._physics_process(3.0)
	check(scene.beam_loadout.feedback.is_empty(), "Feedback expires during play")
	scene._on_beam_selected(7)
	scene._start_test_stage([{"type": 12}])
	check(scene.beam_loadout.feedback.is_empty(), "Restart clears previous feedback")
	scene.target.freeze = true
	scene._set_selected_beam(6)
	for position in [Vector2(1340, 105), Vector2(720, 1070), Vector2(720, 110), Vector2(720, 650)]:
		scene.target.position = position
		tap(KEY_F)
		scene._update_hud()
		var error: float = scene._get_field_center().distance_to(position)
		check(scene.beam_loadout.feedback.contains("범위 밖") == (error > 0.1), "F reports angle/distance limits: " + str(position))
		check(scene.view_state.field_preview.target_in_range == (error < 150), "Preview reports actual target coverage")
		if position == Vector2(1340, 105): await shot("field_limit")
	scene.field_target_index = -1 # Radius-boundary fixture intentionally uses free placement.
	scene.beam_angle = 0
	scene.beam_loadout.field_distance = 650
	for distance in [149.99, 150.0, 150.01]:
		scene.target.global_position = scene._get_field_center() + Vector2(distance, 0)
		check(scene._get_field_preview().target_in_range == (distance < 150), "Preview excludes the zero-strength outer edge: " + str(distance))
	scene.target.position = Vector2(720, 650)
	tap(KEY_F)
	key(KEY_SPACE)
	scene.input_router.require_primary_release()
	scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("놓고"), "Release gate takes precedence over normal feedback")
	await shot("release_required")
	key(KEY_SPACE, false)
	scene._update_hud()
	check(not scene.recovery_hud.status_label.text.contains("놓고"), "Release feedback clears immediately")
	scene.beam_loadout.advance_feedback(3.0)
	scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("한 번"), "Field explains press once")
	scene._set_selected_beam(0)
	scene.beam_loadout.step_power(-1)
	scene._update_hud()
	check(scene.recovery_hud.beam_label.text.contains("낮음") and scene.recovery_hud.help_label.text.contains("유지 발사"), "Power terminology and hold instruction differ from precision aim")
	scene._start_test_stage([{"type": 12}], {"objects": false})
	scene._set_selected_beam(6)
	tap(KEY_F)
	scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("대상이 없습니다") and scene.view_state.field_preview.target_hint.contains("자유 배치"), "Empty field reports that F has no target")

func layout(node: Node) -> void:
	if node is Control and not node.is_visible_in_tree(): return
	if node is Label or node is ProgressBar:
		check(node.get_parent().get_global_rect().grow(1).encloses(node.get_global_rect()), "HUD text/meter fits parent: " + node.name)
	for child in node.get_children(): layout(child)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	await result_checks()
	await menu_checks()
	await feedback_checks()
	for resolution in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = resolution
		for beam in [0, 6, 7]:
			scene._start_test_stage([{"type": 12}], {"objects": true, "terrain": false, "wind": false})
			scene.target.freeze = true
			scene._set_selected_beam(beam)
			scene.beam_loadout.notify("정보 대상 1 · 조준 범위 밖")
			await shot("%d_equipment_%d" % [resolution.x, beam + 1])
			var panel = scene.recovery_hud.get_node("InfoPanel")
			layout(panel)
			check(not panel.get_node("MissionPanel").get_global_rect().intersects(panel.get_node("ShipPanel").get_global_rect()), "Mission/ship panels do not overlap")
			check(not panel.get_node("ShipPanel").get_global_rect().intersects(panel.get_node("HelpPanel").get_global_rect()), "Ship/help panels do not overlap")
		# Longest release instruction together with three target icons and wind.
		scene._start_test_stage([{"type": 0}, {"type": 2}, {"type": 12}], {"objects": true, "wind": true})
		for code in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_SPACE, KEY_V]: key(code)
		scene.input_router.require_controls_release()
		await shot("%d_release_all" % resolution.x)
		var panel = scene.recovery_hud.get_node("InfoPanel")
		layout(panel)
		check(not panel.get_node("MissionPanel").get_global_rect().intersects(panel.get_node("ShipPanel").get_global_rect()), "Three-target/wind panels remain separate")
		check(not panel.get_node("ShipPanel").get_global_rect().intersects(panel.get_node("HelpPanel").get_global_rect()), "Long release instruction fits above help")
		for code in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_SPACE, KEY_V]: key(code, false)
	var file := FileAccess.open(output + "/" + ("headless" if DisplayServer.get_name() == "headless" else "rendered") + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures}, "\t"))
	file.close()
	print("UI_CONTROLS_IMPROVEMENTS: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
