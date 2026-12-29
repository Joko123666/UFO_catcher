extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Mass := preload("res://scripts/recovery/recovery_mass_profile.gd")
var scene: Node
var rows: Array = []

func _initialize() -> void:
	call_deferred("run")

func prepare(type_index: int, position: Vector2, angle: float) -> void:
	paused = true
	scene._start_test_stage([{"type": type_index, "mass_option": 3}])
	scene.set_physics_process(false)
	paused = true
	await process_frame
	scene.target.position = position
	scene.target.rotation = deg_to_rad(angle)
	scene.target.linear_velocity = Vector2.ZERO
	scene.target.angular_velocity = 0.0
	paused = false
	await physics_frame

func tick_environment() -> void:
	scene.target_controller.update_gravity_response(1.0 / 60)
	scene.target_controller.apply_upright_assist()
	scene.field_controller.apply_slow(1.0 / 60)
	scene.field_controller.advance(1.0 / 60)

func field_trial(initial_velocity: Vector2, kind: int) -> void:
	await prepare(1, Vector2(720, 300), 0)
	var body: RigidBody2D = scene.target
	body.linear_velocity = initial_velocity
	var start: Vector2 = body.position
	if kind >= 0: scene.field_controller.deploy(kind, start, 240)
	var exposure := 0.0
	var samples: Array = []
	for tick in range(60):
		if kind >= 0 and scene.field_controller.get_strength(kind, body.position) > 0.0: exposure += 1.0 / 60
		tick_environment()
		await physics_frame
		if (tick + 1) % 15 == 0:
			samples.append({"time": (tick + 1) / 60.0, "velocity": body.linear_velocity, "offset": body.position - start})
	rows.append({"case": "field", "field": kind, "initial_velocity": initial_velocity, "exposure_seconds": exposure, "samples": samples})

func rotation_trial(type_index: int, ground: bool, beam: int, offset: float, pure_torque := false) -> void:
	await prepare(type_index, Vector2(720, 850 if ground else 350), 0)
	var body: RigidBody2D = scene.target
	if ground:
		for tick in range(120):
			tick_environment()
			await physics_frame
	var start := body.position
	var start_angle := body.rotation
	var direct := PhysicsServer2D.body_get_direct_state(body.get_rid())
	var inertia := 1.0 / direct.inverse_inertia if direct.inverse_inertia > 0 else 0.0
	var samples: Array = []
	for tick in range(48):
		tick_environment()
		if tick < 10:
			var center := Mass.world_center(body)
			if pure_torque:
				scene.beam_controller.apply_speed_limited_torque(body, -Data.BEAM_ROTATION_TORQUE, Data.BEAM_ROTATION_MAX_SPEED)
			else:
				scene.beam_controller.apply_beam_effect(beam, body, center + Vector2(offset, 0), Vector2.DOWN, 1.0, 1.0, 1.0 / 60)
		await physics_frame
		if tick in [9, 29, 47]:
			samples.append({"time": (tick + 1) / 60.0, "angle_change": rad_to_deg(body.rotation - start_angle), "angular_speed": body.angular_velocity, "offset": body.position - start, "velocity": body.linear_velocity})
	direct = PhysicsServer2D.body_get_direct_state(body.get_rid())
	inertia = 1.0 / direct.inverse_inertia if direct.inverse_inertia > 0 else 0.0
	rows.append({"case": "pulse", "type": type_index, "mass": body.mass, "inertia": inertia, "ground": ground, "beam": beam, "contact_offset": offset, "pure_torque_candidate": pure_torque, "samples": samples})

func run() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.recovery_hud.hide()
	scene.recovery_hud = null
	for velocity in [Vector2.ZERO, Vector2(0, 300), Vector2(300, 0)]:
		for kind in [-1, 6, 7]: await field_trial(velocity, kind)
	for type_index in [1, 4, 5]:
		for ground in [false, true]: await rotation_trial(type_index, ground, 2, 0)
	await rotation_trial(1, false, 0, 0)
	await rotation_trial(1, false, 0, 20)
	await rotation_trial(1, false, 1, 20)
	await rotation_trial(1, false, 2, 0, true)
	await rotation_trial(1, true, 2, 0, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/beam_handling_improved"))
	var file := FileAccess.open("res://build/beam_handling_improved/probes.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"classification": "A isolated physical probes; ideal contact, no aiming or decision delays, no hull/capture controller", "rows": rows}, "\t"))
	print("HANDLING_PROBES: ", rows.size(), " cases recorded")
	scene.queue_free()
	await process_frame
	quit()
