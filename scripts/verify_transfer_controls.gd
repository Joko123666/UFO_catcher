extends SceneTree

var output := preload("res://scripts/verify_output.gd").directory("res://build/transfer_tuning_20261014/controls")
var scene: Node
var checks: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check": label, "passed": ok})
	if not ok:
		failures += 1
		push_error(label)

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code)
	key(code, false)

func reset_body() -> void:
	key(KEY_SPACE, false)
	key(KEY_V, false)
	scene.observation_controller.stop()
	scene.beam_executor.clear_transfer_support()
	scene._set_selected_beam(0)
	scene.input_router.require_controls_release()
	scene.target.freeze = true
	scene.target.position = Vector2(720, 640)
	scene.target.linear_velocity = Vector2.ZERO
	scene.target.angular_velocity = 0
	tap(KEY_F)

func step_frames(count: int, fire := false) -> void:
	for tick in range(count):
		await physics_frame
		if fire:
			tap(KEY_F)
		scene._handle_beam(1.0 / 60.0)

func shot(name: String) -> void:
	scene._update_hud()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output + "/" + name + ".png") == OK, "Screenshot: " + name)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene._start_recovery_practice(0)
	scene.set_physics_process(false)
	reset_body()
	key(KEY_SPACE)
	tap(KEY_F)
	check(scene.input_router.is_primary_action_pressed(), "F during force firing does not require Space reentry")
	scene._handle_beam(1.0 / 60.0)
	check(scene.beam_executor.last_hit_index == 0, "F continues an actual force hit")
	scene._set_selected_beam(4)
	check(scene.input_router.is_primary_action_pressed(), "Translation equipment switches preserve held firing")
	scene._set_selected_beam(6)
	tap(KEY_F)
	check(not scene.input_router.is_primary_action_pressed(), "Field switch and field F still require fresh Space")
	scene._handle_field(1.0 / 60.0)
	check(scene.field_controller.get_snapshot().is_empty(), "Held Space does not accidentally install a field")
	key(KEY_SPACE, false)
	await process_frame
	key(KEY_SPACE)
	scene._handle_field(1.0 / 60.0)
	check(scene.field_controller.get_snapshot().size() == 1, "A fresh field press installs once")
	scene._handle_field(1.0 / 60.0)
	check(scene.field_controller.get_snapshot().size() == 1, "Field is never repeated while held")
	scene._clear_fields()
	reset_body()
	key(KEY_V)
	scene._handle_observation(1.0 / 60.0)
	key(KEY_SPACE)
	key(KEY_V, false)
	check(not scene.input_router.is_primary_action_pressed(), "Observation still protects against accidental force firing")
	reset_body()
	scene.target.freeze = false
	key(KEY_SPACE)
	await step_frames(24, true)
	check(scene.beam_executor.transfer_remaining > 2.39 and scene.beam_executor.transfer_remaining <= 2.4, "Sustained actual translation hit arms residual lift")
	key(KEY_SPACE, false)
	var release_y: float = scene.target.position.y
	await step_frames(90)
	var supported_drop: float = scene.target.position.y - release_y
	check(absf(supported_drop) < 90, "1.5 seconds of release and equipment decision do not cause a ground fall")
	check(scene.beam_executor.transfer_active, "Residual lift is active without changing to a field")
	await shot("transfer_grace")
	await step_frames(90)
	check(not scene.beam_executor.transfer_active and scene.beam_executor.transfer_remaining == 0, "Residual lift expires after 2.4 seconds")
	var expired_y: float = scene.target.position.y
	await step_frames(20)
	check(scene.target.position.y > expired_y + 15, "Normal gravity returns after expiry")
	reset_body()
	scene.target.freeze = false
	await step_frames(108)
	check(scene.target.position.y - 640 > 200, "No actual force hit means no free residual lift")
	reset_body()
	scene.target.freeze = false
	key(KEY_SPACE)
	await step_frames(6, true)
	key(KEY_SPACE, false)
	await step_frames(1)
	check(not scene.beam_executor.transfer_active, "A short force tap cannot replenish residual lift")
	reset_body()
	scene.target.freeze = false
	key(KEY_SPACE)
	await step_frames(24, true)
	key(KEY_SPACE, false)
	var original_query: Callable = scene.beam_controller.obstruction_query
	scene.beam_controller.obstruction_query = func(_a: Vector2, _b: Vector2) -> Dictionary: return {"position": Vector2(720, 300)}
	await step_frames(1)
	check(not scene.beam_executor.transfer_active and scene.beam_executor.transfer_remaining == 0, "A beam shield cancels residual lift")
	scene.beam_controller.obstruction_query = original_query
	reset_body()
	var zone: Rect2 = scene.capture_controller.get_recovery_zone_rect()
	scene.tutorial_flow.step = 4
	scene.target.position = zone.get_center() + Vector2(0, 90)
	scene.capture_controller.check_recovery(0, 0)
	check(scene.capture_controller.capture_hint.contains("Space 놓고 자동 흡인"), "Approach guide explicitly releases Space for suction")
	await shot("capture_approach")
	scene.target.position = zone.get_center()
	scene.target.linear_velocity = Vector2(500, 0)
	scene.capture_controller.check_recovery(0, 0)
	check(scene.capture_controller.capture_hint.contains("감속 필요"), "Fast object gets a slowdown guide")
	scene.target.linear_velocity = Vector2.ZERO
	scene.target.angular_velocity = 5
	scene.capture_controller.check_recovery(0, 0)
	check(scene.capture_controller.capture_hint.contains("회전 감속"), "Spinning object gets a rotation slowdown guide")
	scene.target.angular_velocity = 0
	scene.capture_controller.check_recovery(0, 0.2)
	check(scene.capture_controller.capture_hint.contains("Space 놓고 대기") and scene.capture_controller.stable_hold > 0, "Stable intake explicitly instructs waiting and reports progress")
	await shot("capture_stable")
	scene.tutorial_flow.completed.fill(false)
	scene._reset_capture_progress()
	scene._check_recovery(0.6)
	check(scene.recovered_count == 0 and scene.capture_controller.stable_hold > 0, "Unfinished lessons still require the normal stability duration")
	check(scene.capture_controller.capture_hint.contains("Space 놓고 대기"), "Early tutorial intake shows actual capture progress")
	scene._check_recovery(0.6)
	check(not scene.tutorial_flow.completed[0] and not scene.tutorial_flow.completed[1] and not scene.tutorial_flow.completed[2] and not scene.tutorial_flow.completed[3], "Early capture preserves missing introductory lessons for optional practice")
	check(scene.recovered_count == 1 and scene.tutorial_flow.completed[4], "Stable tutorial capture completes independently of introductory lessons")
	scene.beam_executor.transfer_remaining = 2.4
	scene._start_recovery_practice(0)
	check(scene.beam_executor.transfer_remaining == 0, "Restart clears residual lift")
	FileAccess.open(output + "/checks.json", FileAccess.WRITE).store_string(JSON.stringify(checks, "\t"))
	print("TRANSFER_CONTROLS: ", "PASS" if failures == 0 else "FAIL", " checks=", checks.size())
	quit(0 if failures == 0 else 1)
