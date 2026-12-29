extends "res://scripts/verify_beam_handling_review.gd"

var failures := 0
var checks: Array = []

func check(value: bool, label: String) -> void:
	checks.append({"passed": value, "check": label})
	if not value:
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
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	for type_index in [1, 3, 4, 5, 12]:
		await prepare(type_index, Vector2(720, 350), 0)
		var body: RigidBody2D = scene.target
		for tick in range(10):
			tick_environment()
			scene.beam_controller.apply_beam_effect(0, body, Mass.world_center(body) + Vector2(25, 0), Vector2.DOWN, 1, 1, 1.0 / 60)
			await physics_frame
		check(absf(body.angular_velocity) < 0.001, "Off-center lift adds no spin, type %d" % type_index)
		var start_x := Mass.world_center(body).x
		for tick in range(30):
			tick_environment()
			scene.beam_controller.apply_beam_effect(2, body, body.position, Vector2.DOWN, 1, 1, 1.0 / 60)
			await physics_frame
		check(absf(Mass.world_center(body).x - start_x) < 0.01, "Airborne rotation adds no lateral movement, type %d" % type_index)
		check(body.angular_velocity < -0.5 and absf(body.angular_velocity) <= 1.21, "Rotation reaches controlled spin without overshoot, type %d" % type_index)
		for tick in range(60):
			tick_environment()
			await physics_frame
		check(absf(body.angular_velocity) < 0.1, "Release brakes residual rotation, type %d" % type_index)
	await field_trial(Vector2(0, 300), 6)
	var last: Dictionary = rows.back()
	check(Vector2(last.samples[1].velocity).y < 135, "Slow field brakes 300 px/s descent below 135 within 0.5 seconds")
	check(last.exposure_seconds > 0.99, "Braked body remains within the fixed field for one second")
	for mass in [0.6, 2.4, 8.0]:
		for speed in [0.0, 300.0, 480.0]:
			await prepare(1, Vector2(720, 300), 0)
			scene.target.mass = mass
			scene.target.linear_velocity = Vector2(0, speed)
			scene.field_controller.deploy(6, scene.target.position, scene.fuel)
			for tick in range(30):
				tick_environment()
				await physics_frame
			check(scene.target.linear_velocity.y < 135, "Gravity-aware braking at mass %.1f / descent %.0f" % [mass, speed])
	await prepare(12, Vector2(720, 350), 0)
	var body: RigidBody2D = scene.target
	body.linear_velocity = Vector2(0, 150)
	for tick in range(60):
		tick_environment()
		scene.beam_controller.apply_beam_effect(4, body, body.position, Vector2.DOWN, 1, 1, 1.0 / 60)
		await physics_frame
	check(absf(body.linear_velocity.y) < 5 and body.linear_velocity.x < -100, "Horizontal beam brakes vertical drift while moving cargo sideways")
	for tick in range(15):
		tick_environment()
		await physics_frame
	check(body.linear_velocity.y > 120, "Horizontal support ends immediately when the beam is released")
	await prepare(12, Vector2(620, 550), 0)
	scene._set_selected_beam(6)
	scene.beam_angle = 0
	scene.beam_loadout.field_distance = 120
	key(KEY_F, true)
	key(KEY_F, false)
	check(scene._get_field_center().distance_to(scene.target.position) < 0.01, "F aligns both angle and distance to selected cargo")
	var center: Vector2 = scene._get_field_center()
	check(scene.field_controller.deploy(6, center, scene.fuel), "Aligned field can be installed")
	scene.target.position += Vector2(45, 30)
	scene._sync_field_aim()
	check(scene._get_field_center().distance_to(scene.target.position) < 0.01 and scene.field_controller.fields[6].position == center, "Armed preview follows current cargo while installed field remains fixed")
	center = scene._get_field_center()
	scene._set_paused(true)
	key(KEY_F, true)
	key(KEY_F, false)
	check(scene._get_field_center() == center, "Pause blocks F alignment")
	scene._set_paused(false)
	key(KEY_V, true)
	key(KEY_F, true)
	key(KEY_F, false)
	check(scene._get_field_center() == center, "Observation blocks F alignment")
	key(KEY_V, false)
	scene._start_stage(0)
	check(scene.target_states[0].type_index == 28 and scene._get_available_beams()==[1,2,3], "Tutorial offers a short symmetric wooden crate with the initial three tools")
	check(Data.STAGE_CONFIGS[0].rocks.is_empty(), "Introductory cargo has no rock obstacles")
	var output := preload("res://scripts/verify_output.gd").directory("res://build/beam_handling_improved")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var file := FileAccess.open(output.path_join("checks.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(checks, "\t"))
	print("HANDLING_IMPROVEMENTS: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
