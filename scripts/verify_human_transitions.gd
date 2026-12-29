extends "res://scripts/verify_human_playtest.gd"

# R1 is a paced UI regression, not an estimate of participant understanding.
var checks: Array = []
var context := ""

func check(value: bool, label: String) -> void:
	checks.append({"case": context, "check": label, "passed": value})
	if not value: push_error(context + ": " + label)

func advance(seconds: float) -> void:
	for tick in range(ceili(seconds * 60)):
		await physics_frame
		time += 1.0 / 60

func deliberate_key(code: Key, read := true) -> void:
	var delay := rng.randf_range(profile.s[0], profile.s[1]) + rng.randf_range(profile.c[0], profile.c[1])
	if read: delay += rng.randf_range(profile.h[0], profile.h[1])
	await advance(delay)
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await advance(profile.tap)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await advance(profile.tap)

func run() -> void:
	output = "res://build/human_playtest/transitions"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	if DisplayServer.get_name() == "headless":
		scene.recovery_hud.hide()
		scene.recovery_hud = null
	for profile_name in profiles:
		profile = Policy.PROFILES[profile_name]
		for scenario in scenarios():
			if not scenario.id in ["S1", "S4_L", "S4_hammer"]: continue
			context = profile_name + "/" + scenario.id
			rng.seed = 1209
			seed(1209)
			time = 0.0
			scene._start_test_stage(scenario.selection)
			await process_frame
			var selection: Array = scene.sandbox_selection.duplicate(true)
			await advance(profile.s[1] + profile.h[1])
			key("beam_fire", true, false)
			await deliberate_key(KEY_ESCAPE)
			check(scene.paused, "Esc pauses while Space is held")
			var position: Vector2 = scene.target.position
			var fuel: float = scene.fuel
			await advance(profile.h[1])
			check(scene.target.position == position and scene.fuel == fuel, "Pause freezes physics and fuel during reading")
			await deliberate_key(KEY_ESCAPE)
			check(not scene.paused and scene.input_router.primary_needs_release, "Resume requires held Space release")
			await advance(profile.s[1] + profile.h[1])
			key("beam_fire", false, false)
			await advance(profile.tap)
			check(not scene.input_router.primary_needs_release, "Release clears input lock")
			await deliberate_key(KEY_ESCAPE)
			await deliberate_key(KEY_R)
			check(not scene.paused and scene.sandbox_selection == selection and scene.recovered_count == 0, "Pause R restarts the same selection")
			# Run the same bounded-information policy to a genuine result screen.
			reset_keys()
			held.clear(); edges.clear(); previous_y.clear(); observed_ids.clear()
			pending = {}; snapshot = {}; events.clear(); observations.clear(); violations.clear()
			time = 0; sample_due = 0; busy_until = 0; injected = false; saw_lift = false
			policy = Policy.new()
			policy.profile = profile.duplicate(true)
			policy.require_observation = scenario.get("observe", false)
			var ticks := 0
			while not scene.stage_finished and ticks < 7200:
				await physics_frame
				ticks += 1
				time = ticks / 60.0
				if not scene.stage_finished: update_controller()
			# Release after the minimum planned hold, even at the result boundary.
			await advance(profile.tap)
			reset_keys()
			check(violations.is_empty(), "Post-restart policy respects minimum input intervals")
			check(scene.stage_finished, "Actual play reaches a result without forcing success")
			if scene.stage_finished:
				await deliberate_key(KEY_ENTER)
				check(is_instance_valid(scene.sandbox_setup) and scene.sandbox_setup.get_selection() == selection, "Result Enter opens selector with previous configuration")
			print("R1_CASE: ", context)
	var failures := checks.filter(func(item: Dictionary) -> bool: return not item.passed).size()
	var file := FileAccess.open(output + "/checks.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"classification": "paced UI regression; seed 1209 per profile and scenario", "checks": checks, "failures": failures}, "\t"))
	print("HUMAN_TRANSITIONS: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	quit(0 if failures == 0 else 1)
