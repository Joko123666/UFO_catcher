extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Controller := preload("res://scripts/recovery/recovery_field_controller.gd")
const SLOW_COST := float(Data.FIELDS[6]["cost"])
const GRAVITY_COST := float(Data.FIELDS[7]["cost"])
const TargetState := preload("res://scripts/recovery/recovery_target_state.gd")
var failures := 0
var scene: Node
var output_dir := preload("res://scripts/verify_output.gd").directory("res://build/field_verification")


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
	for code in [KEY_2, KEY_7, KEY_8, KEY_W, KEY_S, KEY_SPACE, KEY_A, KEY_D, KEY_SHIFT]:
		key(code, false)


func prepare(stage := 2) -> void:
	release_all()
	preload("res://scripts/verify_scene_fixtures.gd").three_targets(scene)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	if scene.tutorial_waiting:
		key(KEY_ENTER, true)
		key(KEY_ENTER, false)
	scene._update_beam_emitter()
	scene.beam_loadout.field_distance = 500.0
	scene.beam_loadout.field_distance_initialized = true


func spatial_rules() -> void:
	prepare()
	var manager: Node = scene.field_controller
	var center := Vector2(720, 600)
	var body: RigidBody2D = scene.target_states[0].body
	var second: RigidBody2D = scene.target_states[1].body
	body.position = center
	second.position = center + Vector2(80, 0)
	body.linear_velocity = Vector2(200, 0)
	body.angular_velocity = 4
	second.linear_velocity = Vector2(150, 0)
	var fuel: float = scene.fuel
	check(manager.deploy(6, center, fuel), "An empty or occupied valid location accepts a field")
	check(is_equal_approx(scene.fuel, fuel - SLOW_COST), "Slow field pays a fixed cost once")
	manager.apply_slow(0.5)
	check(body.linear_velocity.length() < 200 and second.linear_velocity.length() < 150, "One field slows every available body inside")
	check(body.angular_velocity < 4, "Slow field reduces spin")
	var inside_speed := body.linear_velocity.length()
	body.position = center + Vector2(180, 0)
	manager.apply_slow(0.5)
	check(is_equal_approx(body.linear_velocity.length(), inside_speed), "Leaving the field removes damping immediately, with no attached timer")
	body.position = center
	manager.apply_slow(0.5)
	check(body.linear_velocity.length() < inside_speed, "Reentering an existing field reapplies its effect")
	check(manager.get_strength(6, center + Vector2(130, 0)) > manager.get_strength(6, center + Vector2(145, 0)), "Outer edge fades smoothly")
	check(manager.get_strength(6, center + Vector2(150, 0)) == 0, "Exact radius boundary has no effect")
	var old_field: Node2D = manager.fields[6]
	check(not manager.deploy(6, center + Vector2(40, 0), scene.fuel) and manager.fields[6] == old_field, "Cooldown rejection preserves the previous field")
	manager.advance(1.0)
	check(not manager.deploy(6, center, SLOW_COST - 0.01) and manager.fields[6] == old_field, "Fuel rejection preserves the previous field")
	check(not manager.deploy(6, Vector2(720, 1040), scene.fuel) and manager.fields[6] == old_field, "Invalid placement preserves the previous field")
	check(is_equal_approx(scene.fuel, fuel - SLOW_COST), "Rejected placements never charge fuel")
	check(manager.deploy(6, center + Vector2(20, 0), scene.fuel), "Valid redeployment succeeds")
	check(manager.fields.size() == 1 and manager.fields[6] != old_field and is_equal_approx(manager.fields[6].remaining, 4), "Redeployment replaces, rather than stacks, its kind")
	var velocity := body.linear_velocity
	var spin := body.angular_velocity
	var mass := body.mass
	check(manager.deploy(7, center, scene.fuel), "Different field types coexist")
	check(manager.fields.size() == 2 and body.mass == mass and body.linear_velocity == velocity and body.angular_velocity == spin, "Antigravity installation preserves mass and current motion")
	scene._update_target_gravity_response()
	check(is_equal_approx(body.gravity_scale, 0.25), "Existing gravity response composes with low gravity")
	check(is_equal_approx(manager.get_gravity_multiplier(center, 10), 0.7), "Final partial gravity tick is weighted by remaining lifetime")
	body.position = center + Vector2(220, 0)
	scene._update_target_gravity_response()
	check(is_equal_approx(body.gravity_scale, 1), "Gravity restores immediately outside")
	body.position = center
	scene.target_states[0].health = 0
	scene._update_target_gravity_response()
	velocity = body.linear_velocity
	manager.apply_slow(0.5)
	check(body.gravity_scale == 1 and body.linear_velocity == velocity, "Destroyed targets receive neither field effect")
	scene.target_states[0].health = 75
	body.freeze = true
	manager.apply_slow(0.5)
	check(body.linear_velocity == velocity, "Frozen targets are not damped")
	body.freeze = false
	scene._update_target_gravity_response()
	scene._clear_fields()
	check(manager.fields.is_empty() and body.gravity_scale == 1, "Clearing fields also restores gravity")
	check(not scene._field_position_error(Vector2(720, 1040)).is_empty(), "Ground center is invalid")
	check(not scene._field_position_error(Vector2(-1, 500)).is_empty(), "Offscreen center is invalid")
	check(not scene._field_position_error(scene.ufo.position + Vector2(0, 100)).is_empty(), "Hull center is invalid")
	check(scene._field_position_error(scene._get_recovery_zone_rect().get_center()).is_empty(), "Recovery intake remains a valid field location")
	manager.deploy(6, center, scene.fuel)
	manager.advance(4.01)
	check(manager.fields.is_empty(), "An unused field expires without target contact")


func rate_checks() -> void:
	var reports: Array[Dictionary] = []
	for rate in [30, 60, 120]:
		var manager := Controller.new()
		root.add_child(manager)
		var body := RigidBody2D.new()
		root.add_child(body)
		var states: Array[TargetState] = [TargetState.new(body, 0, 75)]
		manager.setup(states, func(_point: Vector2) -> String: return "")
		body.position = Vector2(600, 600)
		body.linear_velocity = Vector2(100, 0)
		body.angular_velocity = 5
		manager.deploy(6, body.position, 100)
		manager.deploy(7, body.position, 100)
		var dt: float = 1.0 / rate
		var gravity_integral := 0.0
		for tick in range(rate * 5):
			manager.apply_slow(dt)
			gravity_integral += manager.get_gravity_multiplier(body.position, dt) * dt
			manager.advance(dt)
		check(absf(body.linear_velocity.x - 100 * pow(Data.FIELD_LINEAR_RETAIN, 4)) < 0.001, "Damping lasts exactly four seconds at %d Hz" % rate)
		check(absf(body.angular_velocity - 5 * pow(Data.FIELD_ANGULAR_RETAIN, 4)) < 0.001, "Angular damping is rate independent at %d Hz" % rate)
		check(absf(gravity_integral - 2) < 0.0001, "Four seconds low gravity plus one second restored at %d Hz" % rate)
		check(manager.fields.is_empty(), "Both field lifetimes expire at %d Hz" % rate)
		reports.append({"hz": rate, "final_speed": body.linear_velocity.x, "final_spin": body.angular_velocity, "gravity_integral": gravity_integral})
		manager.free()
		body.free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	var file := FileAccess.open(output_dir + "/rate_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(reports, "\t"))


func input_and_lifecycle() -> void:
	prepare()
	var manager: Node = scene.field_controller
	var fuel: float = scene.fuel
	key(KEY_7, true)
	await physics_frame
	scene._handle_selection()
	key(KEY_7, false)
	check(scene.selected_beam == 6, "Key 7 selects slow field")
	key(KEY_SPACE, true)
	await physics_frame
	scene._handle_field(1.0 / 60)
	check(manager.fields.has(6) and is_equal_approx(scene.fuel, fuel - SLOW_COST), "A fresh Space press deploys once")
	var center: Vector2 = manager.fields[6].global_position
	for tick in range(120):
		scene._handle_field(1.0 / 60)
		scene._handle_beam(1.0 / 60)
		manager.advance(1.0 / 60)
	check(is_equal_approx(scene.fuel, fuel - SLOW_COST) and manager.fields[6].remaining < 2.01, "Holding Space never renews the field or burns continuous fuel")
	key(KEY_8, true)
	await physics_frame
	scene._handle_selection()
	key(KEY_8, false)
	scene._handle_field(0.1)
	check(scene.selected_beam == 7 and not manager.fields.has(7), "Switching field kinds while Space is held requires release")
	key(KEY_SPACE, false)
	key(KEY_SPACE, true)
	await physics_frame
	scene._handle_field(1.0 / 60)
	check(manager.fields.size() == 2 and is_equal_approx(scene.fuel, fuel - SLOW_COST - GRAVITY_COST), "Key 8 then a fresh press deploys antigravity")
	key(KEY_SPACE, false)
	var power: int = scene.beam_power_index
	var distance: float = scene.beam_loadout.field_distance
	key(KEY_W, true)
	await physics_frame
	scene._handle_selection()
	scene._handle_field(0.1)
	check(scene.beam_loadout.field_distance > distance and scene.beam_power_index == power, "W changes placement distance and preserves beam power")
	key(KEY_W, false)
	key(KEY_SHIFT, true)
	key(KEY_S, true)
	distance = scene.beam_loadout.field_distance
	scene._handle_field(0.1)
	check(is_equal_approx(distance - scene.beam_loadout.field_distance, 10), "Shift provides precise field distance control")
	release_all()
	key(KEY_A, true)
	scene._handle_beam_angle(0.1)
	check(manager.fields[6].global_position == center, "Installed fields remain fixed when aim or distance changes")
	release_all()
	scene.beam_loadout.apply_distance_input(1, 100)
	check(scene.beam_loadout.field_distance == 980, "Maximum field distance is clamped")
	scene.beam_loadout.apply_distance_input(-1, 100)
	check(scene.beam_loadout.field_distance == 120, "Minimum field distance is clamped")
	var remaining: float = manager.fields[7].remaining
	scene._set_paused(true)
	scene._physics_process(2)
	check(manager.fields[7].remaining == remaining and scene.view_state.field_preview.is_empty(), "Pause freezes lifetime and hides placement preview")
	scene._set_paused(false)
	key(KEY_SPACE, true)
	key(KEY_2, true)
	await physics_frame
	scene._handle_selection()
	scene._handle_beam(0.1)
	check(not scene.beam_line.visible and manager.fields.size() == 2, "Switching back to a beam preserves fields and prevents held-fire activation")
	release_all()
	scene._set_stage_phase(Data.PHASE_ESCAPE)
	check(manager.fields.is_empty() and manager.cooldowns.is_empty(), "Escape clears fields and cooldowns")
	prepare()
	manager.deploy(6, Vector2(720, 600), scene.fuel)
	scene._start_stage(2)
	check(manager.fields.is_empty(), "Restart clears installed fields")
	prepare()
	manager.deploy(7, Vector2(720, 600), scene.fuel)
	scene._finish_stage(false, "fixture")
	check(manager.fields.is_empty(), "Failure clears installed fields")
	prepare()
	manager.deploy(6, Vector2(720, 600), scene.fuel)
	scene._set_ui_mode(Data.MODE_TITLE)
	check(manager.fields.is_empty(), "Leaving gameplay clears fields")
	prepare(0)
	check(scene.beam_loadout.select_available_beam(7), "Permanent unlock stays available during tutorial replay")


func physics_gravity() -> void:
	# Actual engine integration: only initial fixture positions and velocities are set.
	prepare()
	var body: RigidBody2D = scene.target_states[0].body
	body.position = Vector2(650, 500)
	body.linear_velocity = Vector2.ZERO
	body.linear_damp = 0
	scene.field_controller.deploy(7, body.position, scene.fuel)
	for tick in range(12):
		scene._update_target_gravity_response(1.0 / 60)
		await physics_frame
	check(body.linear_velocity.y > 20 and body.linear_velocity.y < 50, "Actual low-gravity physics still falls, at approximately one quarter acceleration")
	var speed := body.linear_velocity.y
	scene._clear_fields()
	for tick in range(12):
		scene._update_target_gravity_response(1.0 / 60)
		await physics_frame
	check(body.linear_velocity.y - speed > 100, "Actual normal gravity resumes after removal")


func screenshot(label: String) -> void:
	scene._update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output_dir + "/" + label + ".png") == OK, "Field screenshot saves")
	for control in [scene.recovery_hud.angle_label, scene.recovery_hud.status_label, scene.recovery_hud.damage_label]:
		check(control.get_global_rect().end.y < 928, "Field HUD fits above control help")


func render_checks() -> void:
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		prepare()
		scene.beam_loadout.select_available_beam(7)
		scene.beam_loadout.field_distance = 480
		scene.field_controller.deploy(6, Vector2(650, 650), scene.fuel)
		scene.field_controller.deploy(7, Vector2(760, 650), scene.fuel)
		scene.target_states[0].body.position = Vector2(700, 650)
		scene.target_states[0].body.linear_velocity = Vector2.ZERO
		scene.field_controller.advance(1.1)
		await screenshot("%d_fields" % size.x)
		scene.fuel = 1
		await screenshot("%d_fuel_shortage" % size.x)
		prepare(0)
		scene.beam_loadout.select_available_beam(6)
		scene.tutorial_step = 3
		await screenshot("%d_tutorial" % size.x)


func run_checks() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	spatial_rules()
	rate_checks()
	await input_and_lifecycle()
	await physics_gravity()
	await obstacle_check()
	if DisplayServer.get_name() != "headless":
		await render_checks()
	release_all()
	scene.queue_free()
	await process_frame
	print("FIELD_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


func obstacle_check() -> void:
	prepare()
	var obstacle := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(60, 60)
	collision.shape = shape
	obstacle.add_child(collision)
	root.add_child(obstacle)
	obstacle.position = Vector2(1000, 650)
	await physics_frame
	await physics_frame
	check(not scene._field_position_error(obstacle.position).is_empty(), "Static terrain blocks placement of a field center")
	check(scene._field_position_error(obstacle.position + Vector2(50, 0)).is_empty(), "Field radius may overlap terrain when its center is clear")
	obstacle.queue_free()
