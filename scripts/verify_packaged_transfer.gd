extends SceneTree

# Run this external fixture with the exported exe and no source --path.
var checks: Array[Dictionary] = []
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check": label, "passed": ok})
	if not ok:
		failures += 1
		push_error(label)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	check(not FileAccess.file_exists("res://scripts/verify_transfer_controls.gd"), "Package excludes development verification scripts")
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene._start_recovery_practice(0)
	scene.set_physics_process(false)
	scene.target.freeze = true
	scene.target.position = Vector2(720, 640)
	await process_frame
	key(KEY_SPACE, true)
	key(KEY_F, true)
	key(KEY_F, false)
	check(scene.input_router.is_primary_action_pressed(), "Packaged force F preserves held Space")
	scene._handle_beam(1.0 / 60)
	check(scene.beam_executor.last_hit_index == 0, "Packaged F hits the actual object")
	check(scene.beam_executor.TRANSFER_DURATION == 2.4 and scene.beam_executor.TRANSFER_ARM_DURATION == 0.35, "Package includes finite 2.4-second grace with sustained same-beam qualification")
	scene._set_selected_beam(6)
	check(not scene.input_router.is_primary_action_pressed(), "Packaged field switch retains the fresh-press guard")
	key(KEY_SPACE, false)
	scene.target.position = scene._get_recovery_zone_rect().get_center()
	scene.target.linear_velocity = Vector2.ZERO
	scene.target.angular_velocity = 0
	scene._check_recovery(2.0)
	check(scene.recovered_count == 0 and scene.capture_controller.capture_hint.contains("실습 먼저"), "Package prevents tutorial lesson skipping")
	for lesson in range(4):
		scene.tutorial_flow.completed[lesson] = true
	scene._check_recovery(0.6)
	check(scene.recovered_count == 0, "Package waits for stable capture duration")
	scene._update_hud()
	check(scene.view_state.capture_hint.contains("Space 놓고 대기") and scene.view_state.capture_detail.contains("1.15"), "Package displays the new stable recovery guide")
	scene._check_recovery(0.6)
	check(scene.recovered_count == 1 and scene.tutorial_flow.missing_lessons().is_empty(), "Package completes all tutorial lessons and capture")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			FileAccess.open(argument.trim_prefix("--output="), FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failures": failures, "executable": OS.get_executable_path()}, "\t"))
	print("PACKAGED_TRANSFER: ", "PASS" if failures == 0 else "FAIL", " checks=", checks.size())
	quit(0 if failures == 0 else 1)
