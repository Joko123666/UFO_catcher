extends "res://scripts/verify_upgrade_progression.gd"

# Presentation front end only. Inherits unchanged v3 policy, S/C/H scheduler,
# quantized gameplay vision, input diagnostics and upgrade preparation.
const READING_SECONDS := 4.0
var briefing_sessions: Array = []
var ui_clock := 0.0
var ui_ticks := 0
var ui_sample_due := 0.0
var ui_observations: Array = []
var ui_snapshot: Dictionary = {}
var ui_first_ready := -1.0

# Optional continuation for flow probes; ordinary trials retain their timing.
func after_result(_scenario: Dictionary) -> void:
	pass

func capture_briefing() -> Dictionary:
	# Only controls visible on the cockpit monitor; no underlying world state.
	var shown := is_instance_valid(scene.mission_briefing)
	return {"time": ui_clock, "visible": shown, "ready": shown and not scene.mission_briefing.start_button.disabled,
		"required_tools": scene.mission_briefing.required_tools.duplicate() if shown else [],
		"checked_tools": scene.mission_briefing.checked_tools.duplicate() if shown else []}

func briefing_tick() -> void:
	await physics_frame
	ui_ticks += 1
	ui_clock = ui_ticks / 60.0
	if ui_clock + 0.000001 >= ui_sample_due:
		ui_snapshot = capture_briefing()
		ui_observations.append(ui_snapshot.duplicate(true))
		if ui_snapshot.ready and ui_first_ready < 0: ui_first_ready = ui_clock
		ui_sample_due += float(profile.q)

func briefing_decision(kind: String, read: bool, reading: float, reader_rng: RandomNumberGenerator, number: int, choice := false) -> Dictionary:
	var s := reader_rng.randf_range(profile.s[0], profile.s[1])
	var c := reader_rng.randf_range(profile.c[0], profile.c[1])
	if not choice: c = 0.0
	var h := reader_rng.randf_range(profile.h[0], profile.h[1])
	if not read: h = 0.0
	return {"event": "decision", "number": number, "kind": kind, "why": "read flight pictures and visible key legends" if read else "activate visible ready departure button", "choice": choice, "read": read, "reading": reading, "t_sample": ui_snapshot.time, "t_start": ui_clock, "S": s, "C": c, "H": h, "t_due": ui_clock + s + c + h + reading}

func briefing_key(pressed: bool, ui_events: Array, code := KEY_ENTER, action := "enter") -> void:
	var event := InputEventKey.new(); event.keycode = code; event.physical_keycode = code; event.pressed = pressed
	Input.parse_input_event(event); Input.flush_buffered_events()
	ui_events.append({"event": "key", "key": action, "time": ui_clock, "pressed": pressed})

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
	# Pay ordinary S/C/H and key intervals before acknowledging each legend.
	# The policy learns only from a fresh visible acknowledgment, while paused.
	var tool_number := 2
	for beam in ui_snapshot.required_tools:
		var tool_command := briefing_decision("check_tool", true, 0.0, reader_rng, tool_number, true)
		while ui_clock + 0.000001 < float(tool_command.t_due): await briefing_tick()
		tool_command.t_applied = ui_clock; ui_events.append(tool_command)
		var slot: int = preload("res://scripts/recovery/recovery_equipment_progression.gd").SLOT_ORDER.find(beam)
		var tool_press := ui_clock
		briefing_key(true, ui_events, KEY_1 + slot, "beam_%d" % (slot + 1))
		while ui_clock - tool_press + 0.000001 < float(profile.tap): await briefing_tick()
		briefing_key(false, ui_events, KEY_1 + slot, "beam_%d" % (slot + 1))
		while not ui_snapshot.checked_tools.has(beam) and ui_clock < 20.0: await briefing_tick()
		if not ui_snapshot.checked_tools.has(beam):
			push_error("Visible equipment rehearsal was not acknowledged"); quit(1); return
		if "known_beams" in policy and not policy.known_beams.has(beam): policy.known_beams.append(beam)
		tool_number += 1
	var checked_tools: Array = ui_snapshot.checked_tools.duplicate()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output + "/%s_%s_%s_%d_briefing.png" % [profile_name, scenario.id, error_case, run_seed])
	var still_paused: bool = paused and scene.paused
	var no_world_change: bool = scene.fuel == initial_fuel and scene.ufo.position == initial_position
	# A fresh Q-spaced visible sample determines whether Enter is available.
	while not ui_snapshot.ready and ui_clock < 20.0: await briefing_tick()
	if not ui_snapshot.ready:
		push_error("Briefing departure never became ready"); quit(1); return
	var enter_command := briefing_decision("enter", false, 0.0, reader_rng, tool_number)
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
	briefing_sessions.append({"id": id, "seed": run_seed, "stage": scenario.stage, "seconds": press_time, "ui_session_seconds": ui_clock, "entry_key_hold_seconds": ui_clock - press_time, "first_visible_ready": ui_first_ready, "reading_seconds": READING_SECONDS, "checked_tools": checked_tools, "S": read_command.S, "H": read_command.H, "enter_S": enter_command.S, "enter_at": press_time, "physics_paused_while_reading": still_paused, "no_fuel_or_position_change": no_world_change, "departed": departed, "attempt_counted_once": counted_once, "tutorial_entry_released": entry_released, "physics_resumes_on_enter": immediate_motion, "departure_motion_seconds": scene.stage_flow.phase_time})
	FileAccess.open(output + "/briefing_sessions.json", FileAccess.WRITE).store_string(JSON.stringify({"reading_is_project_assumption": true, "sessions": briefing_sessions}, "\t"))
	FileAccess.open(output + "/" + id + "_briefing_trace.json", FileAccess.WRITE).store_string(JSON.stringify({"events": ui_events, "observations": ui_observations}, "\t"))
	if not (still_paused and no_world_change and departed and counted_once and entry_released and immediate_motion):
		push_error("Briefing flow invariant failed"); quit(1); return
	# Enter resumes physics immediately. Count its minimum hold/release interval
	# as gameplay time; never grant a frozen grace interval after departure.
	# UI RNG does not consume the unchanged gameplay delay stream.
	time = ui_clock - press_time
	Input.flush_buffered_events()


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = true
	root.add_child(scene)
	if DisplayServer.get_name() == "headless":
		# Avoid shaping HUD text millions of times. Presentation snapshot and all
		# physics/input paths remain active; rendered replay checks equivalence.
		scene.recovery_hud.hide()
		scene.recovery_hud = null
	var total_runs := 0
	for profile_name in profiles:
		var reports: Array = []
		profile = Policy.PROFILES[profile_name]
		for scenario in scenarios():
			if not filter.is_empty() and not scenario.id in filter.split(","): continue
			for iteration in range(repetitions):
				paused = true
				reset_keys()
				# Native events may be buffered until the next frame. Deliver old
				# releases before clearing tracking or starting the next trial.
				Input.flush_buffered_events()
				held.clear(); edges.clear(); previous_y.clear(); observed_ids.clear()
				pending = {}; snapshot = {}; events.clear(); observations.clear(); violations.clear()
				cue_signature = ""; cue_window = [0.0, 0.0]
				milestones.clear(); evaluation_signature = ""
				firing_seconds = 0.0; hit_seconds = 0.0; blocked_seconds = 0.0; field_peak = 0
				time = 0; sample_due = 0; busy_until = 0; injected = false; injection_event = {}; saw_lift = false
				decisions = 0; first_hit = -1; first_capture = -1; min_key_interval = INF
				s_values.clear(); c_values.clear(); h_values.clear()
				save_trace = iteration == 0
				var run_seed := first_seed + iteration
				seed(run_seed)
				rng.seed = run_seed
				policy = PolicyV3.new() if policy_version == "v3" else (PolicyV2.new() if policy_version == "v2" else Policy.new())
				policy.profile = profile.duplicate(true)
				policy.require_observation = scenario.get("observe", false)
				policy.require_field = scenario.get("field", false)
				if not prepare_scenario(scenario): continue
				if scenario.has("stage"): scene._start_stage(scenario.stage)
				else: scene._start_test_stage(scenario.selection)
				await play_briefing(scenario, run_seed, profile_name)
				var budget := gameplay_time_budget(scenario)
				var ticks := int(round(time * 60.0))
				var started := Time.get_ticks_msec()
				while not scene.stage_finished and time < budget:
					await physics_frame
					ticks += 1
					time = ticks / 60.0
					# Evaluation reads cannot enter the policy or command executor.
					evaluate_tick()
					if first_hit < 0 and scene.beam_executor.last_hit_index >= 0: first_hit = time
					if first_capture < 0 and scene.recovered_count > 0: first_capture = time
					if error_case == "E4" and injected and not injection_event.has("range_after") and not scene.view_state.active_fields.is_empty():
						injection_event["range_after"] = scene.beam_loadout.field_distance
					if scene.stage_finished: break
					update_controller()
					if DisplayServer.get_name() != "headless" and ticks == 480:
						root.get_texture().get_image().save_png(output + "/%s_%s_%s_%d_mid.png" % [profile_name, scenario.id, error_case, run_seed])
				var run_id: String = "%s_%s_%s_%d" % [profile_name, scenario.id, error_case, run_seed]
				var report := {"id": run_id, "profile": profile_name, "scenario": scenario, "seed": run_seed, "error": error_case, "injected": injected, "injection": injection_event,
					"success": scene.stage_success, "outcome": "success" if scene.stage_success else ("game_failure" if scene.stage_finished else "test_timeout"), "reason": scene.failure_reason,
					"briefing": briefing_sessions[-1].duplicate(true), "total_model_seconds": time + float(briefing_sessions[-1].seconds),
					"seconds": time, "wall_seconds": (Time.get_ticks_msec() - started) / 1000.0, "first_hit": first_hit, "first_capture": first_capture,
					"fuel": scene.fuel, "recovered": scene.recovered_count, "target_count": scene.target_states.size(), "hull": scene.ufo_hull,
					"damage": scene._get_target_health_values(), "tutorial_missing": scene.tutorial_flow.missing_lessons() if scenario.get("stage", -1) == 0 else [],
					"final_phase": scene.stage_phase, "final_hint": scene.view_state.tutorial_hint, "milestones": milestones.duplicate(true), "final_targets": final_targets(),
					"firing_seconds": firing_seconds, "hit_seconds": hit_seconds, "blocked_seconds": blocked_seconds, "field_peak": field_peak,
					"observed_objects": observed_ids.keys(), "decisions": decisions, "S_range": limits(s_values), "C_range": limits(c_values), "H_range": limits(h_values), "min_key_interval": min_key_interval if min_key_interval < INF else -1, "violations": violations.duplicate()}
				reports.append(report)
				total_runs += 1
				var summary := FileAccess.open(output + "/" + profile_name + "_" + error_case + "_" + (filter.replace(",", "_") if not filter.is_empty() else "all") + ".json", FileAccess.WRITE)
				summary.store_string(JSON.stringify({"policy": policy_label(), "briefing_included": true, "briefing_reading_assumption_seconds": 4.0, "seconds_scope": "gameplay after briefing, including original tutorial waits", "rules": "1.0", "information": "quantized visible-state adapter, not pixel recognition", "time_scale": 1.0, "physics_fps": 60, "runs": reports}, "\t"))
				summary.close()
				if save_trace:
					var trace_file := FileAccess.open(output + "/" + run_id + "_trace.json", FileAccess.WRITE)
					trace_file.store_string(JSON.stringify({"events": events, "observations": observations}, "\t"))
				print("HUMAN_RUN: ", JSON.stringify(report))
				reset_keys()
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(output + "/" + run_id + "_end.png")
				if not violations.is_empty():
					push_error("Human model invariants failed: " + str(violations))
					quit(1)
					return
				await after_result(scenario)
	scene.queue_free()
	await process_frame
	print("HUMAN_MODEL_EXECUTION: PASS (performance failures retained, ", total_runs, " runs)")
	quit(0)
