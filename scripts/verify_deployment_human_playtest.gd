extends "res://scripts/verify_briefing_human_playtest.gd"

var active_deployment: Dictionary = {}
var arrival: Dictionary = {}
var site_trials: Array = []

func scenarios() -> Array:
	return [{"id":"M1_central","stage":1,"deployment_site":0},{"id":"M1_right","stage":1,"deployment_site":1}]

func capture_briefing() -> Dictionary:
	var result := super.capture_briefing()
	if result.visible:
		result["selected_site"] = scene.mission_briefing.selected_site
		result["site_names"] = scene.mission_briefing.sites.map(func(site): return site.label)
	return result

func prepare_scenario(scenario: Dictionary) -> bool:
	active_deployment = scenario.duplicate(true); arrival = {}; save_trace = true
	return super.prepare_scenario(scenario)

func play_briefing(scenario: Dictionary, run_seed: int, profile_name: String) -> void:
	if not scenario.has("stage"):
		push_error("Flight briefing test requires a regular mission"); quit(1); return
	if not is_instance_valid(scene.mission_briefing) or not paused or not scene.paused:
		push_error("Production briefing was bypassed"); quit(1); return
	# The production controller remains active and resumes immediately on Enter.
	# Its ordinary paused guard stops the world during the reading phase.
	paused = true
	await process_frame
	ui_clock = 0.0; ui_ticks = 0; ui_sample_due = float(profile.q); ui_first_ready = -1
	ui_snapshot = capture_briefing(); ui_observations = [ui_snapshot.duplicate(true)]
	var ui_events: Array = []
	var reader_rng := RandomNumberGenerator.new(); reader_rng.seed = run_seed
	var initial_fuel: float = scene.fuel
	var initial_position: Vector2 = scene.ufo.position
	var initial_attempts: int = scene.progress_tracker.stage_attempt_counts[scenario.stage]
	var read_command := briefing_decision("read_briefing", true, READING_SECONDS, reader_rng, 1)
	while ui_clock + 0.000001 < float(read_command.t_due): await briefing_tick()
	read_command.t_applied = ui_clock; ui_events.append(read_command)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output + "/%s_%s_%s_%d_briefing.png" % [profile_name, scenario.id, error_case, run_seed])
	if scenario.has("deployment_site"):
		var decision := briefing_decision("select_site",false,0.0,reader_rng,2)
		decision.choice = true; decision.C = reader_rng.randf_range(profile.c[0],profile.c[1]); decision.t_due += decision.C
		decision.why = "choose the named visible deployment site"
		while ui_clock + 0.000001 < float(decision.t_due): await briefing_tick()
		decision.t_applied = ui_clock; ui_events.append(decision)
		var code: Key = KEY_A if scenario.deployment_site == 0 else KEY_D
		var name := "site_left" if code == KEY_A else "site_right"
		var event := InputEventKey.new(); event.keycode = code; event.physical_keycode = code; event.pressed = true
		Input.parse_input_event(event); Input.flush_buffered_events(); ui_events.append({"event":"key","key":name,"time":ui_clock,"pressed":true})
		var pressed_at := ui_clock
		while ui_clock - pressed_at + 0.000001 < float(profile.tap): await briefing_tick()
		event = event.duplicate(); event.pressed = false; Input.parse_input_event(event); Input.flush_buffered_events()
		ui_events.append({"event":"key","key":name,"time":ui_clock,"pressed":false})
		while not ui_snapshot.has("selected_site") or int(ui_snapshot.selected_site) != int(scenario.deployment_site): await briefing_tick()
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output + "/%s_%s_none_%d_selected.png" % [profile_name,scenario.id,run_seed])
	var still_paused: bool = paused and scene.paused
	var no_world_change: bool = scene.fuel == initial_fuel and scene.ufo.position == initial_position
	# A fresh Q-spaced visible sample determines whether Enter is available.
	while not ui_snapshot.ready and ui_clock < 15.0: await briefing_tick()
	if not ui_snapshot.ready:
		push_error("Briefing departure never became ready"); quit(1); return
	var enter_command := briefing_decision("enter", false, 0.0, reader_rng, 3)
	while ui_clock + 0.000001 < float(enter_command.t_due): await briefing_tick()
	enter_command.t_applied = ui_clock; ui_events.append(enter_command)
	briefing_key(true, ui_events)
	var press_time := ui_clock
	while ui_clock - press_time + 0.000001 < float(profile.tap): await briefing_tick()
	briefing_key(false, ui_events)
	var departed: bool = not is_instance_valid(scene.mission_briefing) and not paused and not scene.paused
	var counted_once: bool = scene.progress_tracker.stage_attempt_counts[scenario.stage] == initial_attempts + 1
	var entry_released: bool = not scene.tutorial_waiting
	var immediate_motion: bool = scene.ufo.position.y == initial_position.y and scene.stage_flow.flight.elapsed > 0 and scene.fuel < initial_fuel and absf(scene.stage_flow.phase_time - (ui_clock - press_time)) <= 1.0 / 60.0 + 0.000001
	var id := "%s_%s_%s_%d" % [profile_name, scenario.id, error_case, run_seed]
	briefing_sessions.append({"id": id, "seed": run_seed, "stage": scenario.stage, "seconds": press_time, "ui_session_seconds": ui_clock, "entry_key_hold_seconds": ui_clock - press_time, "first_visible_ready": ui_first_ready, "reading_seconds": READING_SECONDS, "S": read_command.S, "H": read_command.H, "enter_S": enter_command.S, "enter_at": press_time, "physics_paused_while_reading": still_paused, "no_fuel_or_position_change": no_world_change, "departed": departed, "attempt_counted_once": counted_once, "tutorial_entry_released": entry_released, "physics_resumes_on_enter": immediate_motion, "departure_motion_seconds": scene.stage_flow.phase_time})
	FileAccess.open(output + "/briefing_sessions.json", FileAccess.WRITE).store_string(JSON.stringify({"reading_is_project_assumption": true, "sessions": briefing_sessions}, "\t"))
	FileAccess.open(output + "/" + id + "_briefing_trace.json", FileAccess.WRITE).store_string(JSON.stringify({"events": ui_events, "observations": ui_observations}, "\t"))
	if not (still_paused and no_world_change and departed and counted_once and entry_released and immediate_motion):
		push_error("Briefing flow invariant failed"); quit(1); return
	# Enter resumes physics immediately. Count its minimum hold/release interval
	# as gameplay time; never grant a frozen grace interval after departure.
	# UI RNG does not consume the unchanged gameplay delay stream.
	time = ui_clock - press_time
	Input.flush_buffered_events()


func evaluate_tick() -> void:
	super.evaluate_tick()
	if scene.stage_phase == 1 and arrival.is_empty():
		arrival = {"time":time,"anchor":scene.ufo.position,"goal":scene.capture_controller.get_recovery_zone_rect().get_center(),"hint":scene.view_state.arrival_notice,"primary_needs_release":scene.input_router.primary_needs_release,"entry_hits":scene.stage_flow.flight.hits}

func final_targets() -> Array:
	var result := super.final_targets()
	var id := "%s_%s_none_%d" % [profiles[0],active_deployment.id,rng.seed]
	var expected: Vector2 = StageData.STAGE_CONFIGS[active_deployment.stage].deployment_sites[active_deployment.deployment_site].anchor if active_deployment.has("deployment_site") else Vector2(preload("res://scripts/recovery/recovery_rules.gd").stage_corridor_center(active_deployment.stage,scene.PLAY_SIZE.x),StageData.UFO_Y)
	site_trials.append({"id":id,"plan":plan,"arrival":arrival.duplicate(true),"expected_anchor":expected,"arrived_at_selected_site":not arrival.is_empty() and arrival.anchor.distance_to(expected) < 0.01,"success":scene.stage_success,"reward":scene.progress_tracker.last_money_reward,"settlement":scene.progress_tracker.last_settlement.duplicate(true)})
	FileAccess.open(output + "/deployment_trials.json",FileAccess.WRITE).store_string(JSON.stringify({"entries":site_trials},"\t"))
	FileAccess.open(output + "/" + id + "_input_sync.json",FileAccess.WRITE).store_string(JSON.stringify({"disagreements":disagreements,"focus_events":focus_events},"\t"))
	return result
