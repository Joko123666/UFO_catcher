extends "res://scripts/verify_playthrough.gd"

# Diagnostic audit, not a human completion-rate estimate. The inherited pilot
# knows exact position/velocity. Only its input update interval changes.
# Fixtures below deliberately arrange state; full runs only inject key events.
const KEY_MAP := {
	&"beam_angle_left": KEY_A, &"beam_angle_right": KEY_D,
	&"beam_select_previous": KEY_Q, &"beam_select_next": KEY_E,
	&"beam_power_up": KEY_W, &"beam_power_down": KEY_S,
	&"beam_fire": KEY_SPACE, &"target_next": KEY_TAB,
	&"beam_1": KEY_1, &"beam_2": KEY_2, &"beam_3": KEY_3,
	&"beam_4": KEY_4, &"beam_5": KEY_5, &"beam_6": KEY_6,
	&"beam_7": KEY_7, &"beam_8": KEY_8,
	&"beam_precision_aim": KEY_SHIFT,
}
var observations: Array[Dictionary] = []
var use_precision := false
var intervals := [1, 3, 6, 12, 18]
var audit_report_path := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--precision":
			use_precision = true
		elif arg.begins_with("--interval="):
			intervals = [maxi(1, int(arg.trim_prefix("--interval=")))]
		elif arg.begins_with("--report="):
			audit_report_path = arg.trim_prefix("--report=")
	call_deferred("run_checks")

func key_event(code: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	# Match the engine's input-delivery boundary before polling fixture state.
	Input.flush_buffered_events()

func action(name: StringName, pressed: bool) -> void:
	if bool(held.get(name, false)) == pressed:
		return
	held[name] = pressed
	key_event(int(KEY_MAP[name]), pressed)

func observe(id: String, values: Dictionary) -> void:
	values["id"] = id
	observations.append(values)
	print("CONTROL_OBSERVATION: ", JSON.stringify(values))

func fixture(stage := 1) -> Node:
	release_all()
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene._start_stage(stage)
	scene.set_physics_process(false)
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	scene._update_beam_emitter()
	scene._set_targets_frozen(true)
	return scene

func discard(scene: Node) -> void:
	release_all()
	paused = false
	scene.queue_free()
	await process_frame

func run_fixtures() -> void:
	var scene := fixture()
	# Both edges between physics polls: single-tap actions should remain visible.
	scene.set_physics_process(true)
	key_event(KEY_E, true)
	key_event(KEY_E, false)
	await physics_frame
	await physics_frame
	observe("short_tap", {"beam_after_e": scene.selected_beam, "expected": 2})
	key_event(KEY_W, true)
	key_event(KEY_W, false)
	await physics_frame
	await physics_frame
	observe("power_tap", {"power_after_w": scene.beam_power_index, "expected": 2})
	key_event(KEY_1, true)
	key_event(KEY_1, false)
	await physics_frame
	await physics_frame
	observe("locked_beam", {"selected": scene.selected_beam, "message": scene.stage_message})
	await discard(scene)
	# Aim travel from a held keyboard action, with production angle handling.
	scene = fixture()
	var sweeps: Array[Dictionary] = []
	for frames in [1, 3, 6, 12]:
		scene.beam_loadout.reset_angle()
		action(&"beam_angle_right", true)
		for tick in range(frames):
			scene._handle_beam_angle(1.0 / 60.0)
		var angle: float = absf(scene.beam_angle)
		sweeps.append({"milliseconds": snappedf(frames / 60.0 * 1000, 0.1), "degrees": angle, "travel_at_800_px": tan(deg_to_rad(angle)) * 800})
		release_all()
	observe("aim_sensitivity", {"samples": sweeps})
	await discard(scene)
	# End entry naturally in the next tick while holding D + Space.
	scene = fixture()
	scene._set_stage_phase(scene.PHASE_ENTRY)
	var flight = scene.stage_flow.flight
	flight.elapsed = flight.duration - 0.01
	action(&"beam_angle_right", true)
	action(&"beam_fire", true)
	scene._update_entry_phase(1.0 / 60.0)
	var fuel_before: float = scene.fuel
	scene._physics_process(1.0 / 60.0)
	observe("entry_input_carryover", {"phase": scene.stage_phase, "beam_visible": scene.beam_line.visible, "angle": scene.beam_angle, "fuel_used_first_recovery_tick": fuel_before - scene.fuel})
	scene._set_paused(true)
	scene._set_paused(false)
	var fire_blocked: bool = not scene.input_router.is_primary_action_pressed()
	release_all()
	scene.input_router.is_primary_action_pressed()
	action(&"beam_fire", true)
	observe("resume_release_gate", {"held_fire_blocked": fire_blocked, "new_fire_allowed": scene.input_router.is_primary_action_pressed()})
	await discard(scene)
	# Tab selects a different target, then firing at target 0 reselects it.
	scene = fixture()
	var origin: Vector2 = scene.beam_emitter_pivot.global_position
	scene.target_states[0].body.position = origin + Vector2(0, 400)
	scene.target_states[1].body.position = origin + Vector2(400, 400)
	scene.target_controller.select_index(0)
	scene.set_physics_process(true)
	key_event(KEY_TAB, true)
	key_event(KEY_TAB, false)
	await physics_frame
	await physics_frame
	scene.set_physics_process(false)
	var selected_after_tab: int = scene.selected_target
	action(&"beam_fire", true)
	scene._handle_beam(1.0 / 60.0)
	observe("tab_then_fire", {"selected_after_tab": selected_after_tab, "selected_after_hit": scene.selected_target, "hit_index": scene.beam_executor.last_hit_index})
	release_all()
	# Stable progress belongs to the controller, not the selected target.
	var zone_center: Vector2 = scene.capture_controller.get_recovery_zone_rect().get_center()
	for index in range(scene.target_states.size()):
		var state = scene.target_states[index]
		# Two separated objects fit inside the zone without overlapping.
		state.body.position = zone_center + Vector2(-40.0 if index == 0 else 40.0, 0.0)
		state.body.rotation = 0.0
		state.body.linear_velocity = Vector2.ZERO
		state.body.angular_velocity = 0.0
	scene.capture_controller.reset_progress()
	scene.target_controller.select_index(0)
	scene.capture_controller.check_recovery(0, 0.8)
	var stable_before: float = scene.capture_controller.stable_hold
	scene.target_controller.select_index(1)
	scene.capture_controller.check_recovery(1, 1.0 / 60.0)
	observe("capture_progress_on_target_change", {"before": stable_before, "after": scene.capture_controller.stable_hold, "expected_independent_first_tick": 1.0 / 60.0})
	await discard(scene)

func run_profile(stage: int, interval: int) -> Dictionary:
	release_all()
	seed(1209)
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene._start_stage(stage)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var ticks := 0
	var recovery_seconds := 0.0
	var misses := 0.0
	var fire_seconds := 0.0
	while not scene.stage_finished and ticks < TIMEOUT_SECONDS * Engine.physics_ticks_per_second:
		await physics_frame
		if scene.stage_finished:
			break
		if scene.stage_phase == scene.PHASE_RECOVERY:
			recovery_seconds += dt
		if scene.beam_line.visible:
			fire_seconds += dt
			if scene.beam_executor.last_hit_index < 0:
				misses += dt
		if ticks % interval == 0:
			action(&"beam_precision_aim", use_precision and scene.stage_phase == scene.PHASE_RECOVERY)
			pilot(scene, recovery_seconds, false)
		ticks += 1
	var result := {"stage": scene.STAGE_CONFIGS[stage]["id"], "control_interval_ms": snappedf(interval * dt * 1000, 0.1), "success": scene.stage_success, "seconds": snappedf(ticks * dt, 0.01), "fuel": snappedf(scene.fuel, 0.01), "recovered": scene.recovered_count, "target_count": scene.target_states.size(), "hull": snappedf(scene.ufo_hull, 0.01), "fire_seconds": snappedf(fire_seconds, 0.01), "miss_seconds": snappedf(misses, 0.01), "tutorial_step": scene.tutorial_step, "reason": scene.failure_reason if scene.stage_finished else "timeout"}
	print("CONTROL_PROFILE: ", JSON.stringify(result))
	await discard(scene)
	return result

func run_checks() -> void:
	if not "--profiles-only" in OS.get_cmdline_user_args():
		await run_fixtures()
	var runs: Array[Dictionary] = []
	if not "--fixtures-only" in OS.get_cmdline_user_args():
		for interval in intervals:
			for stage in range(4):
				runs.append(await run_profile(stage, interval))
	var output := {"engine": Engine.get_version_info()["string"], "physics_hz": Engine.physics_ticks_per_second, "method": "InputEventKey; exact-state deterministic pilot; altered control update interval, not a human test", "precision_aim": use_precision, "seed": 1209, "fixtures": observations, "runs": runs}
	var path := audit_report_path
	if path.is_empty():
		path = "res://build/controls_verification/current_fixtures.json" if "--fixtures-only" in OS.get_cmdline_user_args() else "res://build/controls_verification/current_audit.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write control audit report")
		quit(1)
		return
	file.store_string(JSON.stringify(output, "\t"))
	print("CONTROL_AUDIT: COMPLETE (diagnostic observations, not a pass/fail gate)")
	quit()
