extends SceneTree

const Vision := preload("res://scripts/verify_human_vision.gd")
const PolicyV2 := preload("res://scripts/verify_human_policy_v2.gd")
const PolicyV3 := preload("res://scripts/verify_human_policy_v3.gd")
var policy_version := "v1"
const Policy := preload("res://scripts/verify_human_policy.gd")
const KEYS := {"beam_angle_left": KEY_A, "beam_angle_right": KEY_D, "beam_precision_aim": KEY_SHIFT, "beam_fire": KEY_SPACE, "beam_observe": KEY_V, "beam_power_up": KEY_W, "beam_power_down": KEY_S, "enter": KEY_ENTER,
	"snap": KEY_F, "target_next": KEY_TAB, "beam_1": KEY_1, "beam_2": KEY_2, "beam_3": KEY_3, "beam_4": KEY_4, "beam_5": KEY_5, "beam_6": KEY_6, "beam_7": KEY_7, "beam_8": KEY_8}
var profiles: Array = ["familiar", "learning", "deliberate"]
var repetitions := 30
var first_seed := 1209
var filter := ""
var error_case := "none"
var output := "res://build/human_playtest"
var scene: Node
var policy: RefCounted
var profile: Dictionary
var rng := RandomNumberGenerator.new()
var held: Dictionary = {}
var edges: Dictionary = {}
var jobs: Array = []
var pending: Dictionary = {}
var snapshot: Dictionary = {}
var events: Array = []
var observations: Array = []
var violations: Array = []
var time := 0.0
var busy_until := 0.0
var sample_due := 0.0
var injected := false
var injection_event: Dictionary = {}
var saw_lift := false
var previous_y := {}
var decisions := 0
var s_values: Array = []
var c_values: Array = []
var h_values: Array = []
var first_hit := -1.0
var first_capture := -1.0
var observed_ids: Dictionary = {}
var min_key_interval := INF
var save_trace := false
var cue_signature := ""
var cue_window := [0.0, 0.0]
var milestones: Array = []
var evaluation_signature := ""
var firing_seconds := 0.0
var hit_seconds := 0.0
var blocked_seconds := 0.0
var field_peak := 0


func evaluate_tick() -> void:
	# These diagnostics are output-only; they never enter Vision or the policy.
	var signature := str([scene.stage_phase, scene.recovered_count, scene.tutorial_flow.completed])
	if signature != evaluation_signature:
		milestones.append({"time": time, "phase": scene.stage_phase, "recovered": scene.recovered_count, "lessons": scene.tutorial_flow.completed.duplicate()})
		evaluation_signature = signature
	if Input.is_action_pressed("beam_fire"):
		firing_seconds += 1.0 / 60.0
		if scene.view_state.aim_preview.get("blocked", false): blocked_seconds += 1.0 / 60.0
	if scene.beam_executor.last_hit_index >= 0: hit_seconds += 1.0 / 60.0
	field_peak = maxi(field_peak, scene.view_state.active_fields.size())


func final_targets() -> Array:
	var result: Array = []
	for state in scene.target_states:
		var body = state.body
		result.append({"recovered": state.recovered, "health": state.health, "damage_sources": state.damage_sources.duplicate(),
			"position": body.global_position if is_instance_valid(body) else null,
			"velocity": body.linear_velocity if is_instance_valid(body) else null})
	return result


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="): profiles = [arg.trim_prefix("--profile=")]
		elif arg.begins_with("--runs="): repetitions = int(arg.trim_prefix("--runs="))
		elif arg.begins_with("--seed="): first_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--scenario="): filter = arg.trim_prefix("--scenario=")
		elif arg.begins_with("--error="): error_case = arg.trim_prefix("--error=")
		elif arg.begins_with("--policy="): policy_version = arg.trim_prefix("--policy=")
		elif arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")


func scenarios() -> Array:
	return [
		{"id": "T0", "stage": 0},
		{"id": "S1", "selection": [{"type": 4, "mass_option": 2}]},
		{"id": "S2_light", "selection": [{"type": 4, "mass_option": 1}]},
		{"id": "S2_standard", "selection": [{"type": 4, "mass_option": 3}]},
		{"id": "S2_heavy", "selection": [{"type": 4, "mass_option": 6}]},
		{"id": "S3_upright", "selection": [{"type": 5, "mass_option": 3}]},
		{"id": "S3_sideways", "selection": [{"type": 5, "mass_option": 3, "angle_option": 2}]},
		{"id": "S4_L", "selection": [{"type": 8, "angle_option": 1}], "observe": true},
		{"id": "S4_hammer", "selection": [{"type": 11, "angle_option": 1}], "observe": true},
		{"id": "S5", "selection": [{"type": 4, "mass_option": 1}, {"type": 7, "mass_option": 3}, {"type": 8, "mass_option": 6, "angle_option": 1}]},
		{"id": "M1", "stage": 1}, {"id": "M2_ranch", "stage": 2}, {"id": "M2_resort", "stage": 3},
		{"id": "S1_observe", "selection": [{"type": 4, "mass_option": 2}], "observe": true},
		{"id": "S1_field", "selection": [{"type": 4, "mass_option": 2}], "field": true},
		{"id": "S4_L_field", "selection": [{"type": 8, "angle_option": 1}], "observe": true, "field": true},
		{"id": "S4_hammer_field", "selection": [{"type": 11, "angle_option": 1}], "observe": true, "field": true}
	]


func prepare_scenario(_scenario: Dictionary) -> bool:
	# Optional test-fixture preparation before stage creation and any elapsed
	# simulation/input. The ordinary frozen policy and executor remain unchanged.
	return true

func gameplay_time_budget(scenario: Dictionary) -> float:
	return 240.0 if scenario.has("stage") or scenario.selection.size() > 1 else 120.0


func key(name: String, value: bool, record := true) -> void:
	if bool(held.get(name, false)) == value:
		return
	if record and edges.has(name):
		var interval: float = time - float(edges[name])
		min_key_interval = minf(min_key_interval, interval)
		if interval + 0.0001 < float(profile.tap):
			violations.append("short key edge: %s %.5f" % [name, interval])
	edges[name] = time
	held[name] = value
	var event := InputEventKey.new()
	event.keycode = KEYS[name]
	event.physical_keycode = KEYS[name]
	event.pressed = value
	Input.parse_input_event(event)
	if record and save_trace:
		events.append({"event": "key", "time": time, "key": name, "pressed": value})


func reset_keys(record := false) -> void:
	for name in held.keys(): key(name, false, record)
	jobs.clear()


func plan_release(names: Array, duration: float) -> void:
	var finish := time + maxf(duration, float(profile.tap))
	for name in names: jobs.append({"at": finish, "key": name, "value": false})
	busy_until = maxf(busy_until, finish + float(profile.tap))


func tap(name: String) -> void:
	key(name, true)
	plan_release([name], profile.tap)


func inject(label: String) -> void:
	injected = true
	injection_event = {"kind": error_case, "time": time, "trigger": label}
	if save_trace: events.append({"event": "injection", "data": injection_event})


func execute(command: Dictionary) -> void:
	# This executor never reads live scene/physics to revise a queued decision.
	if error_case == "E1" and not injected and saw_lift and command.kind in ["release", "pulse"] and bool(held.get("beam_fire", false)):
		inject("first planned release after visible lift")
		jobs.append({"at": time + 0.30, "key": "beam_fire", "value": false})
		busy_until = time + 0.30 + float(profile.tap)
		for name in held.keys():
			if name != "beam_fire": key(name, false)
		return
	match command.kind:
		"release": reset_keys(true)
		"enter": tap("enter")
		"snap", "target_next": tap(command.kind)
		"route", "aim":
			if command.kind == "aim": key("beam_precision_aim", true)
			var steering := "beam_angle_right" if command.direction > 0 else "beam_angle_left"
			key(steering, true)
			plan_release([steering, "beam_precision_aim"], command.duration)
		"beam":
			var beam: int = command.beam
			if error_case == "E2" and not injected:
				var available: Array = command.equipment
				beam = available[(available.find(beam) + 1) % available.size()]
				inject("first equipment selection replaced by available neighbor")
			tap("beam_%d" % (beam + 1))
		"fire": key("beam_fire", true)
		"pulse", "install":
			if command.kind == "install" and error_case == "E4" and not injected:
				inject("first installation: real W/S input displaces range by 60px")
				injection_event["range_before"] = command.field_distance
				var gap := ceilf(float(profile.tap) * 60.0) / 60.0
				var distance_key := "beam_power_down" if command.field_distance >= 180 else "beam_power_up"
				key("beam_precision_aim", true)
				key(distance_key, true)
				plan_release([distance_key, "beam_precision_aim"], 0.60)
				jobs.append({"at": time + 0.60 + gap, "key": "beam_fire", "value": true})
				jobs.append({"at": time + 0.60 + gap * 2, "key": "beam_fire", "value": false})
				busy_until = time + 0.60 + gap * 3
			else:
				if bool(held.get("beam_fire", false)):
					key("beam_fire", false)
				else:
					key("beam_fire", true)
					plan_release(["beam_fire"], command.duration)
		"distance":
			key("beam_precision_aim", true)
			var distance_key := "beam_power_up" if command.direction > 0 else "beam_power_down"
			key(distance_key, true)
			plan_release([distance_key, "beam_precision_aim"], command.duration)
		"observe": key("beam_observe", true)
		"observe_end":
			if error_case == "E3" and not injected:
				key("beam_fire", true)
				inject("Space pressed during observation and kept held after V")
			key("beam_observe", false)
	policy.applied(command)


func capture_gameplay() -> Dictionary:
	return Vision.capture(scene,time,profile)


func update_controller() -> void:
	for job in jobs.duplicate():
		if time + 0.000001 >= float(job.at):
			key(job.key, job.value)
			jobs.erase(job)
	if time + 0.000001 >= sample_due:
		var previous_sample: float = snapshot.get("time", 0.0)
		snapshot = capture_gameplay()
		var signature := str([snapshot.phase, snapshot.objects, snapshot.release_hint, snapshot.tutorial, snapshot.observation, snapshot.fields])
		if signature != cue_signature:
			cue_window = [previous_sample, time]
			cue_signature = signature
		policy.feed(snapshot)
		sample_due += float(profile.q)
		for obj in snapshot.objects:
			if previous_y.has(obj.id) and float(previous_y[obj.id]) - obj.position.y > float(profile.grid): saw_lift = true
			previous_y[obj.id] = obj.position.y
		if not snapshot.observation.is_empty(): observed_ids[snapshot.observation.id] = true
		if save_trace: observations.append(snapshot.duplicate(true))
	if not pending.is_empty():
		if time + 0.000001 >= float(pending.t_due):
			if time - float(pending.t_due) > 1.0 / 60 + 0.00001: violations.append("late scheduled decision")
			pending["t_applied"] = time
			if save_trace: events.append(pending.duplicate(true))
			execute(pending)
			pending = {}
		return
	if time + 0.000001 < busy_until or snapshot.is_empty(): return
	policy.held = held.duplicate()
	var command: Dictionary = policy.decide(snapshot.duplicate(true))
	var s := rng.randf_range(profile.s[0], profile.s[1])
	# Draw all three streams on every decision, independent of which costs apply.
	var c := rng.randf_range(profile.c[0], profile.c[1])
	var h := rng.randf_range(profile.h[0], profile.h[1])
	c = c if command.choice else 0.0
	h = h if command.read else 0.0
	s_values.append(s)
	if c > 0: c_values.append(c)
	if h > 0: h_values.append(h)
	decisions += 1
	command.merge({"event": "decision", "number": decisions, "cue_change_interval": cue_window.duplicate(), "t_cue": null, "t_sample": snapshot.time, "t_start": time, "S": s, "C": c, "H": h, "t_due": time + s + c + h + float(command.get("reading", 0.0)), "evidence_position": snapshot.objects.duplicate(true), "evidence_angle": snapshot.angle, "evidence_phase": snapshot.phase, "equipment": snapshot.equipment.duplicate(), "field_distance": snapshot.field_distance}, true)
	pending = command


func limits(values: Array) -> Array:
	return [values.min(), values.max()] if not values.is_empty() else []


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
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
				# Stage setup unpauses the tree. Suspend physics again while queued
				# old bodies leave, so first/subsequent and rendered/headless trials
				# all begin from zero elapsed simulation ticks.
				paused = true
				await process_frame
				paused = false
				var budget := gameplay_time_budget(scenario)
				var ticks := 0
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
					"seconds": time, "wall_seconds": (Time.get_ticks_msec() - started) / 1000.0, "first_hit": first_hit, "first_capture": first_capture,
					"fuel": scene.fuel, "recovered": scene.recovered_count, "target_count": scene.target_states.size(), "hull": scene.ufo_hull,
					"damage": scene._get_target_health_values(), "tutorial_missing": scene.tutorial_flow.missing_lessons() if scenario.get("stage", -1) == 0 else [],
					"final_phase": scene.stage_phase, "final_hint": scene.view_state.tutorial_hint, "milestones": milestones.duplicate(true), "final_targets": final_targets(),
					"firing_seconds": firing_seconds, "hit_seconds": hit_seconds, "blocked_seconds": blocked_seconds, "field_peak": field_peak,
					"observed_objects": observed_ids.keys(), "decisions": decisions, "S_range": limits(s_values), "C_range": limits(c_values), "H_range": limits(h_values), "min_key_interval": min_key_interval if min_key_interval < INF else -1, "violations": violations.duplicate()}
				reports.append(report)
				total_runs += 1
				var summary := FileAccess.open(output + "/" + profile_name + "_" + error_case + "_" + (filter.replace(",", "_") if not filter.is_empty() else "all") + ".json", FileAccess.WRITE)
				summary.store_string(JSON.stringify({"policy": policy_label(), "rules": "1.0", "information": "quantized visible-state adapter, not pixel recognition", "time_scale": 1.0, "physics_fps": 60, "runs": reports}, "\t"))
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
	scene.queue_free()
	await process_frame
	print("HUMAN_MODEL_EXECUTION: PASS (performance failures retained, ", total_runs, " runs)")
	quit(0)


func policy_label() -> String:
	return PolicyV3.KEYBOARD_VERSION if policy_version == "v3" else (PolicyV2.VERSION if policy_version == "v2" else Policy.VERSION)
