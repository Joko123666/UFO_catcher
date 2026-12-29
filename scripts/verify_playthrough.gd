extends SceneTree

# Input-level smoke test: after stage initialization the pilot only sends
# Input actions. It never moves bodies, grants fuel, or forces phase/results.
const TIMEOUT_SECONDS := 180.0
var held: Dictionary = {}
var trace := false
var use_antigravity := false
var antigravity_deployed := false
var stage_filter := -1
var report_path := "res://build/verification/playthrough_report.json"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--trace":
			trace = true
		elif arg.begins_with("--stage="):
			stage_filter = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--report="):
			report_path = arg.trim_prefix("--report=")
	seed(1209)
	call_deferred("run_checks")


func action(name: StringName, pressed: bool) -> void:
	# Focus loss can clear engine input while the pilot still intends to hold it.
	if bool(held.get(name, false)) == pressed and Input.is_action_pressed(name) == pressed:
		return
	held[name] = pressed
	var event := InputEventAction.new()
	event.action = name
	event.pressed = pressed
	Input.parse_input_event(event)


func release_all() -> void:
	for name in held.keys():
		action(name, false)


func confirm_briefing() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func steer(axis: float) -> void:
	action(&"beam_angle_left", axis < -0.1)
	action(&"beam_angle_right", axis > 0.1)


func pilot(scene: Node, recovery_seconds: float, mistake: bool) -> void:
	if scene.tutorial_waiting:
		release_all()
		confirm_briefing()
		return
	if scene.stage_phase != scene.PHASE_RECOVERY:
		steer(signf(scene.stage_flow.get_stage_corridor_center() - scene.ufo.position.x) if absf(scene.stage_flow.get_stage_corridor_center() - scene.ufo.position.x) > 8.0 else 0.0)
		action(&"beam_fire", false)
		return
	if mistake and recovery_seconds < 0.8:
		# Deliberately sweep away from the target and waste some fuel, then
		# recover using the same controller and the remaining mission budget.
		steer(1.0)
		action(&"beam_fire", true)
		return
	var body: RigidBody2D = scene.target
	if not is_instance_valid(body):
		release_all()
		return
	var goal: Vector2 = scene.capture_controller.get_recovery_zone_rect().get_center()
	var desired_power := 2 if body.mass > 4.0 else 1

	var waypoint := recovery_waypoint(scene, body, goal)
	var desired_velocity := Vector2(clampf((waypoint.x - body.position.x) * 0.8, -150.0, 150.0), clampf((waypoint.y - body.position.y) * 0.8, -190.0, 150.0))
	var acceleration: Vector2 = (desired_velocity - body.linear_velocity) * 3.0
	var desired_tilt := clampf(atan2(acceleration.x, 700.0 - acceleration.y), -0.65, 0.65)
	if body.position.y > 650.0 and lift_before_steering(scene):
		desired_tilt = 0.0
	var angular_control := wrapf(desired_tilt - body.rotation, -PI, PI) * 3.0 - body.angular_velocity * 0.75
	var beam := 1
	if absf(angular_control) > 0.9:
		beam = 3 if angular_control > 0.0 else 2
	var near_intake := body.position.distance_to(goal) < 110.0
	if near_intake and scene.field_controller.get_strength(6, body.global_position) < 0.5:
		beam = 6
	var basic_lesson: bool = scene.selected_stage == 0 and scene.tutorial_step < 3
	if scene.selected_stage == 0:
		if scene.tutorial_step == 0:
			beam = 0
		elif scene.tutorial_step == 1:
			beam = 0
		elif scene.tutorial_step == 2:
			beam = 4
		elif scene.tutorial_step == 3 and allows_tutorial_field_lesson() and scene.field_controller.get_strength(6, body.global_position) < 0.5:
			beam = 6
	if scene.field_controller.fields.has(7):
		antigravity_deployed = true
	if use_antigravity and not antigravity_deployed:
		beam = 7
	for i in range(8):
		action(StringName("beam_%d" % (i + 1)), i == beam)
	var desired_angle := rad_to_deg(Vector2.DOWN.angle_to(body.position - scene.beam_emitter_pivot.global_position))
	var aim_error: float = desired_angle - scene.beam_angle
	steer(-signf(aim_error) if absf(aim_error) > 0.65 else 0.0)
	var observing: bool = scene.selected_stage == 0 and scene.tutorial_step == 0
	action(&"beam_observe", observing and absf(aim_error) < 4.0)
	if observing:
		action(&"beam_fire", false)
		return
	var effect_needed := body.linear_velocity.y > desired_velocity.y - 15.0 if beam == 1 else true
	if near_intake:
		effect_needed = body.linear_velocity.length() > 90.0 or absf(body.angular_velocity) > 1.0
	if basic_lesson:
		effect_needed = true
	if beam >= 6:
		var desired_distance: float = body.global_position.distance_to(scene.beam_emitter_pivot.global_position)
		var distance_error: float = desired_distance - scene.beam_loadout.field_distance
		action(&"beam_power_up", distance_error > 12 and scene.selected_beam == beam)
		action(&"beam_power_down", distance_error < -12 and scene.selected_beam == beam)
		var ready: bool = scene.selected_beam == beam and absf(aim_error) < 4.0 and absf(distance_error) < 20 and scene._get_field_preview()["valid"]
		action(&"beam_fire", ready and not bool(held.get(&"beam_fire", false)))
	else:
		action(&"beam_power_up", scene.beam_power_index < desired_power and scene.selected_beam < 6)
		action(&"beam_power_down", scene.beam_power_index > desired_power and scene.selected_beam < 6)
		if near_intake:
			effect_needed = false
		if scene.input_router.primary_needs_release:
			action(&"beam_fire", false)
		else:
			action(&"beam_fire", absf(aim_error) < 4.0 and effect_needed)


func recovery_waypoint(_scene: Node, body: RigidBody2D, goal: Vector2) -> Vector2:
	var waypoint := goal
	if absf(goal.x - body.position.x) > 130.0:
		waypoint.y = maxf(goal.y, 410.0)
	return waypoint


func lift_before_steering(_scene: Node) -> bool:
	return true

func allows_tutorial_field_lesson() -> bool:
	return true


func run_checks() -> void:
	action(&"beam_fire", true)
	Input.flush_buffered_events()
	Input.action_release(&"beam_fire")
	action(&"beam_fire", true)
	Input.flush_buffered_events()
	if not Input.is_action_pressed(&"beam_fire"):
		push_error("Automated pilot must restore input after an engine input reset")
		quit(1)
		return
	release_all()
	Input.flush_buffered_events()
	print("INPUT_RESET_RECOVERY: PASS")
	var reports: Array[Dictionary] = []
	var failures := 0
	for scenario in [{"stage": 0, "mistake": false}, {"stage": 1, "mistake": false}, {"stage": 2, "mistake": false}, {"stage": 3, "mistake": false}, {"stage": 0, "mistake": true}, {"stage": 2, "mistake": false, "antigravity": true}]:
		var stage := int(scenario["stage"])
		if stage_filter >= 0 and stage_filter != stage:
			continue
		release_all()
		use_antigravity = bool(scenario.get("antigravity", false))
		antigravity_deployed = false
		var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
		scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
		root.add_child(scene)
		scene._start_stage(stage)
		var ticks := 0
		var fire_seconds := 0.0
		var miss_seconds := 0.0
		var phase_seconds := [0.0, 0.0, 0.0]
		var phase_fuel := [0.0, 0.0, 0.0]
		var beam_fuel := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		var recovery_events: Array[Dictionary] = []
		var previous_recovered := 0
		var dt := 1.0 / Engine.physics_ticks_per_second
		while not scene.stage_finished and ticks < TIMEOUT_SECONDS * Engine.physics_ticks_per_second:
			var phase_before: int = scene.stage_phase
			var fuel_before: float = scene.fuel
			await physics_frame
			phase_seconds[phase_before] += dt
			phase_fuel[phase_before] += maxf(0.0, fuel_before - scene.fuel)
			if phase_before == scene.PHASE_RECOVERY:
				beam_fuel[scene.selected_beam] += maxf(0.0, fuel_before - scene.fuel)
			if scene.recovered_count > previous_recovered:
				recovery_events.append({"count": scene.recovered_count, "seconds": snappedf(ticks * dt, 0.01), "fuel": snappedf(scene.fuel, 0.01)})
				previous_recovered = scene.recovered_count
			if scene.stage_finished:
				break
			if scene.beam_line.visible:
				fire_seconds += dt
				if scene.beam_executor.last_hit_index < 0:
					miss_seconds += dt
			pilot(scene, phase_seconds[1], bool(scenario["mistake"]))
			if trace and ticks % 60 == 0 and is_instance_valid(scene.target):
				print("PILOT ", ticks / 60.0, " pos=", scene.target.position, " vel=", scene.target.linear_velocity, " angle=", snappedf(scene.target.rotation, 0.01), " fuel=", snappedf(scene.fuel, 0.1), " beam=", scene.selected_beam, " capture=", scene.capture_controller.stable_hold)
			ticks += 1
		release_all()
		var report := {"stage": scene.STAGE_CONFIGS[stage]["id"], "success": scene.stage_success, "seconds": snappedf(ticks * dt, 0.01), "firing_seconds": snappedf(fire_seconds, 0.01), "fuel_remaining": snappedf(scene.fuel, 0.01), "recovered": scene.recovered_count, "target_count": scene.target_states.size(), "hull": scene.ufo_hull, "reason": scene.failure_reason if scene.stage_finished else "timeout"}
		report["antigravity_deployed"] = antigravity_deployed
		if use_antigravity and (not antigravity_deployed or beam_fuel[7] + 0.00001 < float(scene.RecoveryData.FIELDS[7]["cost"])):
			push_error("Antigravity scenario must deploy through input and pay its cost")
			failures += 1
		report["deliberate_misfire"] = scenario["mistake"]
		report["miss_seconds"] = snappedf(miss_seconds, 0.01)
		report["phase_seconds"] = phase_seconds
		report["phase_fuel"] = phase_fuel
		report["initial_fuel"] = scene.resource_state.fuel_capacity
		report["fuel_used"] = scene.resource_state.fuel_capacity - scene.fuel
		report["beam_fuel"] = beam_fuel
		report["recoveries"] = recovery_events
		report["tutorial_step"] = scene.tutorial_step
		reports.append(report)
		print("PLAYTHROUGH: ", JSON.stringify(report))
		if not scene.stage_success or scene.recovered_count != scene.target_states.size():
			failures += 1
		if stage == 0 and scene.tutorial_step != 4:
			push_error("Tutorial pilot must complete observation, lift, transport and slowdown lessons")
			failures += 1
		if bool(scenario["mistake"]) and miss_seconds < 0.5:
			push_error("Mistake scenario must include an actual missed beam")
			failures += 1
		scene.queue_free()
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(report_path).get_base_dir())
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"engine": Engine.get_version_info()["string"], "physics_ticks_per_second": Engine.physics_ticks_per_second, "input_only": true, "runs": reports}, "\t"))
	else:
		push_error("Could not write playthrough report")
		failures += 1
	print("PLAYTHROUGH_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
