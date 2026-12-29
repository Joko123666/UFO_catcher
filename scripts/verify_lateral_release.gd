extends SceneTree

var output := preload("res://scripts/verify_output.gd").directory("res://build/transfer_tuning_20261014/lateral")
var scene: Node
var body: RigidBody2D
var checks: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check": label, "passed": ok})
	if not ok: push_error(label)

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code; event.physical_keycode = code; event.pressed = pressed
	Input.parse_input_event(event); Input.flush_buffered_events()

func reset_body(velocity: Vector2) -> void:
	key(KEY_SPACE, false)
	scene.beam_executor.clear_transfer_support()
	body.freeze = true; body.global_position = Vector2(745, 500)
	body.linear_velocity = velocity; body.angular_velocity = .6
	body.freeze = false; body.sleeping = false
	scene.selected_target = 1; scene._set_selected_beam(4)
	scene.input_router.require_controls_release()

func arm(beam := 4, ticks := 24) -> void:
	# Unit precondition represents sustained actual translation hits. The first
	# case below also reaches this state through real F/Space and the executor.
	for tick in range(ticks):
		scene.beam_executor.last_hit_index = 1
		scene.beam_executor.last_hit_beam = beam
		scene.beam_executor.update_transfer_support(1.0 / 60, true)
	scene.beam_executor.last_hit_index = -1
	scene.beam_executor.last_hit_beam = -1

func step_frames(count: int) -> void:
	for tick in range(count):
		scene._handle_beam(1.0 / 60)
		await physics_frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false; root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.progress_tracker.upgrades.claim_stage("tutorial")
	scene.progress_tracker.purchase_upgrade("beam_0_effect")
	scene._start_stage(4); scene._set_stage_phase(1); scene.set_physics_process(false)
	for state in scene.target_states: state.body.freeze = true
	body = scene.target_states[1].body
	reset_body(Vector2.ZERO)
	key(KEY_SPACE)
	for tick in range(24):
		key(KEY_F); key(KEY_F, false)
		await step_frames(1)
	check(scene.beam_executor.transfer_beam == 4 and scene.beam_executor.transfer_remaining > 2.39, "Actual lateral F/Space hits arm the finite handoff reserve")
	key(KEY_SPACE, false)
	body.linear_velocity = Vector2(-300, 0)
	var start: Vector2 = body.global_position
	var fuel: float = scene.fuel
	await step_frames(30)
	check(scene.beam_executor.lateral_braking and absf(body.linear_velocity.x) < 20, "Space release physically brakes leftward momentum within half a second")
	check(absf(body.global_position.x - start.x) < 75, "Released drift stays bounded instead of crossing the screen")
	check(is_equal_approx(scene.fuel, fuel), "Release braking consumes no extra fuel")
	check(body.gravity_scale == 1 and absf(body.angular_velocity) > .1, "Release braking does not alter gravity scale or lock rotation")
	check(scene.recovered_count == 0, "Release braking cannot complete recovery by itself")
	scene._update_hud()
	check(scene.view_state.transfer_support.get("lateral_braking", false), "HUD snapshot exposes lateral braking")
	if DisplayServer.get_name() != "headless":
		await process_frame; await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output + "/release_braking.png") == OK, "Visible brake guide screenshot")
	reset_body(Vector2(300, 0)); arm(5); await step_frames(30)
	check(scene.beam_executor.lateral_braking and absf(body.linear_velocity.x) < 20, "Rightward momentum is braked symmetrically")
	reset_body(Vector2(-300, 0)); arm()
	scene.beam_executor.update_transfer_support(1.0 / 60, true)
	check(scene.beam_executor.transfer_active and not scene.beam_executor.lateral_braking, "Held Space during a reaiming miss preserves horizontal momentum")
	reset_body(Vector2(180, 0)); arm(0); await step_frames(20)
	check(scene.beam_executor.transfer_active and not scene.beam_executor.lateral_braking and body.linear_velocity.x > 120, "Lift-only release preserves lateral motion")
	reset_body(Vector2(-200, 0)); arm(4, 6); await step_frames(1)
	check(not scene.beam_executor.transfer_active and not scene.beam_executor.lateral_braking, "Brief hits cannot obtain free braking support")
	reset_body(Vector2(-200, 0)); arm()
	var query: Callable = scene.beam_controller.obstruction_query
	scene.beam_controller.obstruction_query = func(_a: Vector2, _b: Vector2) -> Dictionary: return {"position": Vector2(700,300)}
	await step_frames(1)
	check(not scene.beam_executor.transfer_active and not scene.beam_executor.lateral_braking, "A shield cancels both lift support and lateral braking")
	scene.beam_controller.obstruction_query = query
	reset_body(Vector2(-200, 0)); arm()
	body.global_position = Vector2(100, 970); await step_frames(1)
	check(scene.beam_executor.transfer_remaining == 0 and not scene.beam_executor.lateral_braking, "Out-of-range support stops instead of retrieving a lost object")
	reset_body(Vector2(-200, 0)); arm()
	scene.beam_executor.update_transfer_support(2.5)
	check(not scene.beam_executor.transfer_active and scene.beam_executor.transfer_remaining == 0 and not scene.beam_executor.lateral_braking, "The same 2.4-second reserve expires and clears braking")
	var expired: float = body.global_position.y
	await step_frames(30)
	check(body.global_position.y > expired + 30, "Gravity resumes after reserve expiry")
	reset_body(Vector2(-200, 0)); arm(); await step_frames(1)
	scene._start_stage(4)
	check(scene.beam_executor.transfer_beam == -1 and not scene.beam_executor.lateral_braking, "Restart clears the braking state")
	var failures := checks.filter(func(c): return not c.passed).size()
	FileAccess.open(output + "/release_checks.json", FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failures": failures}, "\t"))
	print("LATERAL_RELEASE: ", "PASS" if failures == 0 else "FAIL", " checks=", checks.size())
	quit(0 if failures == 0 else 1)
