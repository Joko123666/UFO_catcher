extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Observation := preload("res://scripts/recovery/recovery_observation_controller.gd")
const TargetState := preload("res://scripts/recovery/recovery_target_state.gd")
var output := preload("res://scripts/verify_output.gd").directory("res://build/observation_verification")
var scene: Node
var failures := 0
var checks: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run_checks")


func check(condition: bool, message: String) -> void:
	checks.append({"passed": condition, "check": message})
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
	for code in [KEY_V, KEY_SPACE, KEY_W, KEY_S, KEY_A, KEY_D, KEY_SHIFT, KEY_TAB, KEY_E]:
		key(code, false)


func prepare(stage := 2) -> void:
	release_all()
	scene._start_stage(0) if stage==0 else preload("res://scripts/verify_scene_fixtures.gd").three_targets(scene)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	if scene.tutorial_waiting:
		key(KEY_ENTER, true)
		key(KEY_ENTER, false)
	scene._set_targets_frozen(true)
	scene._update_beam_emitter()
	for index in range(scene.target_states.size()):
		place(index, Vector2(720, 650) if index == 0 else Vector2(1050 + 150 * index, 800))
	scene.beam_angle = rad_to_deg(Vector2.DOWN.angle_to(scene.target_states[0].body.position - scene.beam_emitter_pivot.global_position))
	scene._update_beam_emitter()
	scene._update_hud()
	await physics_frame
	await physics_frame


func place(index: int, position: Vector2) -> void:
	var body: RigidBody2D = scene.target_states[index].body
	body.position = position
	body.rotation = 0
	body.linear_velocity = Vector2.ZERO
	body.angular_velocity = 0


func tick(delta := 1.0 / 60.0) -> void:
	scene._physics_process(delta)


func scan_and_input() -> void:
	await prepare()
	var fuel: float = scene.fuel
	var selected: int = scene.selected_beam
	scene.selected_target = 2
	key(KEY_V, true)
	key(KEY_SPACE, true)
	tick(0.19)
	check(scene.observation_controller.active and not scene.target_states[0].observed, "V starts scanning but 0.19 seconds does not reveal mass")
	check(scene.view_state.aim_preview.is_empty() and scene.view_state.field_preview.is_empty(), "Observation hides force and placement previews")
	tick(0.02)
	check(scene.target_states[0].observed and not scene.target_states[2].observed, "Only the actually hit object is revealed after 0.2 seconds")
	check(scene.fuel == fuel and not scene.beam_line.visible and scene.field_controller.fields.is_empty(), "V plus Space spends no fuel and executes no beam or field")
	check(scene.selected_target == 2 and scene.selected_beam == selected and scene.capture_controller.stable_hold == 0, "Observation preserves equipment, Tab selection and capture progress")
	check(scene.beam_executor.last_hit_index == -1 and scene.beam_executor.last_hit_beam == -1, "Observation does not report a force-beam hit")
	key(KEY_V, false)
	tick()
	check(not scene.observation_controller.active and not scene.beam_line.visible and scene.fuel == fuel, "Releasing V while Space is held cannot fire")
	check(scene.view_state.observation_target.get("index", -1) == 0, "Known mass remains visible under ordinary aim")
	key(KEY_SPACE, false)
	key(KEY_SPACE, true)
	tick()
	check(scene.beam_line.visible and scene.fuel < fuel, "A fresh Space press restores normal firing")
	release_all()
	# The V tap happens entirely between physics updates.
	key(KEY_SPACE, true)
	key(KEY_V, true)
	key(KEY_V, false)
	fuel = scene.fuel
	tick()
	check(scene.fuel == fuel, "A between-tick V tap still protects held Space")
	release_all()
	scene.selected_target = 0
	place(0, Vector2(1150, 850))
	tick()
	check(scene.view_state.observation_target.get("index", -1) == 0, "Tab can show a known target when the aim has no known target")
	key(KEY_V, true)
	tick()
	check(scene.view_state.observation_target.is_empty(), "An empty active scan does not show a different Tab target")
	await prepare()
	key(KEY_V, true)
	tick(0.12)
	place(0, Vector2(1100, 800))
	place(1, Vector2(720, 650))
	tick(0.1)
	check(not scene.target_states[0].observed and not scene.target_states[1].observed, "Scan time is never transferred to a different object")
	place(1, Vector2(1200, 800))
	tick(0.05)
	place(1, Vector2(720, 650))
	tick(0.11)
	check(not scene.target_states[1].observed, "Missing the object resets partial scan time")
	tick(0.1)
	check(scene.target_states[1].observed, "The new target earns its own complete scan")


func field_and_lifecycle() -> void:
	await prepare()
	scene.beam_loadout.select_available_beam(7)
	var distance: float = scene.beam_loadout.field_distance
	var power: int = scene.beam_power_index
	var fuel: float = scene.fuel
	key(KEY_V, true)
	key(KEY_SPACE, true)
	key(KEY_W, true)
	tick(0.21)
	check(scene.field_controller.fields.is_empty() and scene.fuel == fuel, "Observation also blocks one-shot field installation")
	check(scene.beam_loadout.field_distance == distance and scene.beam_power_index == power, "W cannot alter field distance or power while observing")
	key(KEY_V, false)
	tick()
	check(scene.field_controller.fields.is_empty() and scene.beam_loadout.field_distance == distance, "Held Space and W remain gated after observation ends")
	release_all()
	key(KEY_SPACE, true)
	await physics_frame
	tick()
	check(scene.field_controller.fields.has(7) and scene.fuel == fuel - 2, "A fresh Space press installs the selected field at its existing cost")
	release_all()
	var state = scene.target_states[0]
	var mass: float = state.observed_mass
	var color := Observation.mass_color(mass)
	scene.field_controller.clear()
	scene.field_controller.deploy(6, state.body.position, scene.fuel)
	scene.field_controller.deploy(7, state.body.position, scene.fuel)
	var lifetime: float = scene.field_controller.fields[7].remaining
	key(KEY_V, true)
	tick(0.21)
	check(scene.field_controller.fields[7].remaining < lifetime, "Installed field lifetimes continue during observation")
	check(state.observed_mass == mass and Observation.mass_color(state.observed_mass) == color, "Both fields preserve observed mass and its color")
	scene._set_paused(true)
	lifetime = scene.field_controller.fields[7].remaining
	tick(1)
	check(not scene.observation_controller.active and scene.view_state.observation_ray.is_empty() and scene.view_state.observation_target.is_empty(), "Pause hides the scan and mass overlay")
	check(state.observed and scene.field_controller.fields[7].remaining == lifetime, "Pause retains knowledge and freezes field lifetime")
	scene._set_paused(false)
	tick()
	check(not scene.observation_controller.active, "Held V must be released after pause")
	key(KEY_V, false)
	key(KEY_V, true)
	tick()
	check(scene.observation_controller.active, "Fresh V works after resume")
	scene._set_stage_phase(Data.PHASE_ESCAPE)
	scene._update_hud()
	check(not state.observed and scene.view_state.observation_target.is_empty(), "Leaving recovery clears observation data")
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	tick()
	check(not scene.observation_controller.active, "Held V cannot leak across a phase transition")
	await prepare(0)
	key(KEY_V, true)
	tick(0.3)
	check(scene.target_states[0].observed and scene.tutorial_step == 1, "Tutorial actual observation completes the first lesson")
	var old_state = scene.target_states[0]
	scene._start_stage(0)
	check(not old_state.observed and not scene.target_states[0].observed, "Restart clears old and new target observation state")
	await prepare()
	key(KEY_V, true)
	tick(0.21)
	scene.target_states[0].mark_recovered()
	tick()
	check(not scene.target_states[0].observed and scene.view_state.observation_target.is_empty(), "Recovered targets immediately lose their markers")
	await prepare()
	key(KEY_V, true)
	tick(0.21)
	scene.target_states[0].body.queue_free()
	await process_frame
	tick()
	check(scene.view_state.observation_target.is_empty(), "Freed bodies cannot leave stale observation references")
	await prepare()
	key(KEY_V, true)
	tick(0.21)
	scene.fuel = 0
	tick()
	check(scene.stage_finished and not scene.observation_controller.active, "Free observation cannot delay fuel-exhaustion failure")


func physical_center_and_no_effect() -> void:
	# A deliberately offset collision shape catches the AUTO-property-zero trap.
	var body := RigidBody2D.new()
	body.mass = 2.4
	body.gravity_scale = 0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(50, 70)
	collision.shape = shape
	collision.position = Vector2(20, -10)
	body.add_child(collision)
	root.add_child(body)
	body.position = Vector2(400, -800)
	await physics_frame
	await physics_frame
	var state := TargetState.new(body, 1, 100)
	var manager := Observation.new()
	root.add_child(manager)
	var states: Array[TargetState] = [state]
	manager.setup(states)
	var aim := {"origin": Vector2.ZERO, "position": body.position, "index": 0}
	body.linear_velocity = Vector2(50, -20)
	body.angular_velocity = 0.7
	var velocity := body.linear_velocity
	var spin := body.angular_velocity
	var inertia := PhysicsServer2D.body_get_direct_state(body.get_rid()).inverse_inertia
	manager.update_scan(0.21, true, aim)
	check(body.center_of_mass == Vector2.ZERO and state.center_of_mass_local.is_equal_approx(Vector2(20, -10)), "AUTO center comes from actual physics, not the default property")
	check(body.linear_velocity == velocity and body.angular_velocity == spin and body.gravity_scale == 0 and state.health == 100 and is_equal_approx(body.mass, 2.4) and PhysicsServer2D.body_get_direct_state(body.get_rid()).inverse_inertia == inertia, "Observation mutates no velocity, spin, gravity, health, mass or inertia")
	body.position = Vector2(520, -720)
	body.rotation = PI / 2
	var display := manager.get_display(0, -1)
	check(Vector2(display["mass_center"]).is_equal_approx(Vector2(530, -700)), "The marker follows translation and rotation in body-local coordinates")
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector2(-12, 22)
	await physics_frame
	await physics_frame
	manager.update_scan(0, false, {})
	check(state.center_of_mass_local.is_equal_approx(Vector2(-12, 22)), "Known custom center updates from physics without rescanning")
	check(Observation.mass_color(1.15) != Observation.mass_color(2.4) and Observation.mass_color(2.4) != Observation.mass_color(5.4), "All three current object masses have distinguishable shared colors")
	state.health = 0
	manager.update_scan(0.3, true, aim)
	check(not state.observed and manager.get_display(0, 0).is_empty(), "Destroyed objects cannot retain or earn observation")
	manager.free()
	body.free()


func screenshot(label: String) -> void:
	scene._update_hud()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output + "/" + label + ".png") == OK, "Screenshot saves: " + label)
	var hud: Node = scene.recovery_hud
	check(hud.damage_label.get_global_rect().end.y < 928 and hud.help_label.get_global_rect().end.y <= 1080, "Observation HUD fits: " + label)


func render_checks() -> void:
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		await prepare()
		for index in range(3):
			for other in range(3):
				place(other, Vector2(720, 650) if other == index else Vector2(250 + other * 130, 820))
			scene._select_target_index(index)
			key(KEY_V, true)
			tick(0.21)
			await screenshot("%d_mass_%d" % [size.x, index])
			release_all()
			tick()
		await screenshot("%d_retained" % size.x)
		key(KEY_V, true)
		scene.field_controller.deploy(6, Vector2(690, 650), scene.fuel)
		scene.field_controller.deploy(7, Vector2(750, 650), scene.fuel)
		tick()
		await screenshot("%d_fields" % size.x)
		await prepare(0)
		key(KEY_V, true)
		tick(0.08)
		await screenshot("%d_tutorial_progress" % size.x)
		tick(0.14)
		await screenshot("%d_tutorial_complete" % size.x)
		scene._set_ui_mode(Data.MODE_TITLE)
		await screenshot("%d_title" % size.x)


func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	await scan_and_input()
	await field_and_lifecycle()
	await physical_center_and_no_effect()
	if DisplayServer.get_name() != "headless":
		await render_checks()
	release_all()
	var report := FileAccess.open(output + ("/checks_headless.json" if DisplayServer.get_name() == "headless" else "/checks_rendered.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(checks, "\t"))
	scene.queue_free()
	await process_frame
	print("OBSERVATION_CHECKS: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	quit(0 if failures == 0 else 1)
