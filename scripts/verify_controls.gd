extends SceneTree

var failures := 0
var scene: Node
var output_dir := preload("res://scripts/verify_output.gd").directory("res://build/controls_verification")

func _initialize() -> void:
	call_deferred("run_checks")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func release_all() -> void:
	for code in [KEY_A, KEY_D, KEY_SPACE, KEY_SHIFT, KEY_TAB]:
		key(code, false)

func prepare(stage := 2) -> void:
	release_all()
	preload("res://scripts/verify_scene_fixtures.gd").three_targets(scene) if stage==2 else scene._start_recovery_practice(stage)
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	if scene.tutorial_waiting:
		key(KEY_ENTER, true)
		key(KEY_ENTER, false)
	scene._update_beam_emitter()
	scene._set_targets_frozen(true)

func place(index: int, position: Vector2) -> void:
	var body: RigidBody2D = scene.target_states[index].body
	body.position = position
	body.rotation = 0
	body.linear_velocity = Vector2.ZERO
	body.angular_velocity = 0

func check_capture() -> void:
	prepare()
	var capture: Node = scene.capture_controller
	var center: Vector2 = capture.get_recovery_zone_rect().get_center()
	place(0, center + Vector2(-40, 0))
	place(1, center + Vector2(40, 0))
	place(2, Vector2(1100, 850))
	scene.target_controller.select_index(2)
	scene._check_recovery(0.6)
	check(capture.candidate_index == 0, "Tied capture candidates use stable index order, independent of inspection")
	scene.target_controller.select_index(1)
	scene._check_recovery(0.1)
	check(capture.candidate_index == 0 and is_equal_approx(capture.stable_hold, 0.7), "Inspection changes preserve active capture progress")
	place(0, Vector2(1050, 850))
	scene._check_recovery(1.0 / 60.0)
	check(capture.candidate_index == 1 and is_equal_approx(capture.stable_hold, 1.0 / 60.0), "New candidate must start its own timer")
	scene.target_controller.select_index(2)
	var inspected: RigidBody2D = scene.target
	var captured: RigidBody2D = scene.target_states[1].body
	scene._check_recovery(0.8)
	check(scene.recovered_count == 0, "Candidate must earn full stability duration")
	scene._check_recovery(0.4)
	check(scene.target_states[1].recovered and scene.recovered_count == 1, "Unselected intake candidate completes")
	check(captured.is_queued_for_deletion() and not inspected.is_queued_for_deletion(), "Capture frees the captured object, not the inspected object")
	check(scene.selected_target == 2, "Capture preserves a different inspection target")
	scene._on_capture_completed(1)
	check(scene.recovered_count == 1, "Duplicate capture signal cannot count twice")
	place(0, center)
	scene.target_states[0].health = 0
	scene._check_recovery(2.0)
	check(scene.recovered_count == 1 and capture.candidate_index == -1, "Destroyed candidate never receives capture credit")

func check_transitions() -> void:
	prepare(1)
	scene._set_stage_phase(scene.PHASE_ENTRY)
	var flight = scene.stage_flow.flight
	flight.elapsed = flight.duration - 0.01
	key(KEY_D, true)
	key(KEY_SPACE, true)
	scene._update_entry_phase(1.0 / 60.0)
	var fuel: float = scene.fuel
	scene._physics_process(1.0 / 60.0)
	check(scene.stage_phase == scene.PHASE_RECOVERY, "Entry fixture must naturally enter recovery")
	check(not scene.beam_line.visible and is_zero_approx(scene.beam_angle) and scene.fuel == fuel, "Held entry D+Space must not aim, fire or spend recovery fuel")
	check(scene.input_router.get_release_hint().contains("D / Space"), "Only held controls appear in release hint")
	key(KEY_D, false)
	key(KEY_SPACE, false)
	# Release and re-press before a physics tick must still unlock both controls.
	key(KEY_D, true)
	key(KEY_SPACE, true)
	scene._physics_process(1.0 / 60.0)
	check(scene.beam_line.visible and scene.beam_angle < 0 and scene.fuel < fuel, "Fresh input must work immediately after transition")
	scene._set_stage_phase(scene.PHASE_ESCAPE)
	var ship_position: Vector2 = scene.stage_flow.flight.position
	fuel = scene.fuel
	scene._update_escape_phase(1.0 / 60.0)
	check(scene.stage_flow.flight.position == ship_position, "Held recovery aim must not steer escape")
	check(is_equal_approx(fuel - scene.fuel, scene.stage_flow.ESCAPE_FUEL_PER_SEC / 60.0), "Held recovery Space does not change fixed flight fuel")
	check(not scene.input_router.is_primary_action_pressed(), "Escape retains release gate")
	key(KEY_A, true)
	check(scene.input_router.get_steer_axis() == -1.0, "A fresh opposite direction works while previous D remains blocked")
	release_all()
	key(KEY_SPACE, true)
	scene._set_paused(true)
	scene._set_paused(false)
	check(not scene.input_router.is_primary_action_pressed(), "Pause/resume retains held-fire protection")
	release_all()
	key(KEY_SPACE, true)
	check(scene.input_router.is_primary_action_pressed(), "Fresh resumed fire is accepted")
	scene._start_stage(1)
	check(not scene.input_router.is_primary_action_pressed(), "Restart protects held fire")
	release_all()

func check_aim_and_preview() -> void:
	prepare()
	place(0, scene.beam_emitter_pivot.global_position + Vector2(0, 480))
	place(1, Vector2(1100, 850))
	place(2, Vector2(1250, 850))
	scene.target_controller.select_index(2)
	key(KEY_D, true)
	scene._handle_beam_angle(0.1)
	check(is_equal_approx(scene.beam_angle, -9.5), "Normal aim retains 95 degrees per second")
	scene.beam_loadout.reset_angle()
	key(KEY_SHIFT, true)
	check(scene.input_router.is_precision_aim_pressed(), "Shift keyboard binding activates precision aim")
	scene._handle_beam_angle(0.1)
	check(is_equal_approx(scene.beam_angle, -3.0), "Shift aim moves 3 degrees in 100ms")
	check(is_equal_approx(scene.beam_emitter_pivot.rotation, deg_to_rad(-3.0)), "Emitter follows aim in the same tick")
	release_all()
	scene.beam_loadout.reset_angle()
	var fuel: float = scene.fuel
	var health: float = scene.target_states[0].health
	for beam in range(6):
		scene.beam_loadout.select_available_beam(beam)
		var preview: Dictionary = scene.beam_executor.get_aim_preview()
		check(preview["index"] == 0 and scene.selected_target == 2, "Preview predicts target without changing inspection")
		check(scene.fuel == fuel and scene.target_states[0].health == health, "Preview has no gameplay cost")
		scene.beam_executor.update_fire(0.01, true, scene.fuel)
		check(scene.beam_executor.last_hit_index == preview["index"], "All six continuous beams use the same preview and actual hit query")
		check(scene.selected_target == 2, "Actual hits preserve Tab inspection")
		fuel = scene.fuel
	scene.beam_executor.stop()
	scene.beam_loadout.select_available_beam(1)
	scene.target_states[0].body.rotation = 0.5
	var preview: Dictionary = scene.beam_executor.get_aim_preview()
	check(preview["force_direction"].is_equal_approx(-scene.target_states[0].body.global_transform.y.normalized()), "Local-up preview follows object rotation")
	place(0, Vector2(1000, 850))
	preview = scene.beam_executor.get_aim_preview()
	check(preview["index"] == -1, "Empty aim has no predicted target")
	check(scene.capture_controller.stable_hold == 0, "Preview never advances capture")
	# Tab goes through the keyboard polling path, then a hit preserves its choice.
	place(0, scene.beam_emitter_pivot.global_position + Vector2(0, 480))
	scene.target_controller.select_index(0)
	scene.set_physics_process(true)
	key(KEY_TAB, true)
	key(KEY_TAB, false)
	await physics_frame
	await physics_frame
	scene.set_physics_process(false)
	check(scene.selected_target == 1, "Tab keyboard tap selects next inspection target")
	scene.beam_executor.update_fire(0.01, true, scene.fuel)
	check(scene.selected_target == 1 and scene.beam_executor.last_hit_index == 0, "Tab selection survives firing at a different object")
	scene.beam_executor.stop()

func screenshot(label: String) -> void:
	scene._update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(output_dir + "/" + label + ".png")
	check(error == OK, "Screenshot must save")

func capture_screens() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		prepare(0)
		place(0, Vector2(720, 750))
		scene.target.rotation = -0.45
		scene.beam_angle = rad_to_deg(Vector2.DOWN.angle_to(scene.target.position - scene.beam_emitter_pivot.global_position))
		scene.tutorial_flow.step = 2
		key(KEY_SHIFT, true)
		for beam in [1, 2, 3, 6]:
			scene.beam_loadout.select_available_beam(beam)
			scene._update_beam_emitter()
			await screenshot("%d_preview_%d" % [size.x, beam + 1])
		release_all()
		key(KEY_D, true)
		key(KEY_SPACE, true)
		scene._set_stage_phase(scene.PHASE_RECOVERY)
		await screenshot("%d_transition" % size.x)
		release_all()
		scene._set_paused(true)
		await screenshot("%d_pause" % size.x)
		check(scene.world_overlay.view_state.aim_preview.is_empty(), "Pause hides preview")
		scene._set_paused(false)

func run_checks() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	check_capture()
	check_transitions()
	await check_aim_and_preview()
	if DisplayServer.get_name() != "headless":
		await capture_screens()
	release_all()
	print("CONTROLS_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
