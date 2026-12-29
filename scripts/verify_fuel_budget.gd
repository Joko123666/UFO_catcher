extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
var scene: Node
var failures := 0


func _initialize() -> void:
	call_deferred("run_checks")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func run_checks() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	for stage in range(Data.STAGE_CONFIGS.size()):
		scene._start_stage(stage)
		var capacity: float = Data.STAGE_CONFIGS[stage]["fuel"]
		var hud: Node = scene.recovery_hud
		check(scene.fuel == capacity and scene.resource_state.fuel_capacity == capacity, "Stage initializes full capacity above 100")
		check(hud.fuel_bar.value == capacity and hud.fuel_bar.max_value == capacity, "HUD does not clamp increased fuel to 100")
		scene.resource_state.spend_fuel(capacity * 0.5)
		scene._update_hud()
		check(is_equal_approx(hud.fuel_bar.ratio, 0.5), "Half tank has half meter at every stage capacity")
		check(hud.fuel_value_label.text == "%.1f / %.0f" % [capacity * 0.5, capacity], "HUD displays actual units matching installation prices")
		check(is_equal_approx(hud.fuel_marker.anchor_left, Data.ESCAPE_FUEL_RESERVE / capacity), "Reserve marker follows the exit fuel budget")
		scene.fuel = Data.ESCAPE_FUEL_RESERVE
		scene._update_hud()
		check(hud.fuel_value_label.text.contains("주의"), "Fuel reserve warning triggers in absolute units")
		scene.fuel = Data.ESCAPE_FUEL_RESERVE + 0.1
		scene._update_hud()
		check(not hud.fuel_value_label.text.contains("주의"), "Fuel above reserve clears warning")
		scene._start_stage(stage)
		check(scene.fuel == capacity, "Restart refills this stage's whole capacity")

	scene._start_stage(2)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	scene._set_targets_frozen(true)
	scene.beam_angle = -72.0
	scene._update_beam_emitter()
	# Exercise actual charging at each output, including held empty-space firing.
	for beam in range(6):
		for power in range(3):
			scene.selected_beam = beam
			scene.beam_power_index = power
			var before: float = scene.fuel
			for tick in range(60):
				scene.beam_executor.update_fire(1.0 / 60, true, scene.fuel)
			var expected: float = Data.BEAMS[beam]["fuel"] * Data.BEAM_POWER_FUEL[power]
			check(absf(before - scene.fuel - expected) < 0.0001, "Actual one-second charge matches quoted price and output")
	scene.beam_executor.stop()
	var before: float = scene.fuel
	for tick in range(600):
		scene._physics_process(0.1)
	check(scene.fuel == before, "Sixty seconds spent aiming without firing consumes no recovery fuel")

	for power in range(3):
		scene.beam_power_index = power
		scene._clear_fields()
		before = scene.fuel
		scene.field_controller.deploy(6, Vector2(720, 650), scene.fuel)
		scene.field_controller.deploy(7, Vector2(720, 650), scene.fuel)
		check(is_equal_approx(before - scene.fuel, 3.0), "Both field installations cost 3 total at every beam output")
		scene.field_controller.advance(4.1)
		check(is_equal_approx(before - scene.fuel, 3.0), "Field duration and expiry add no ongoing fuel cost")

	for rate in [30, 60, 120]:
		scene._start_stage(2)
		scene.stage_flow.configure_flight("anti_advanced")
		scene._set_stage_phase(Data.PHASE_ESCAPE)
		scene.fuel = Data.ESCAPE_FUEL_RESERVE
		var flight = scene.stage_flow.flight
		var steps := ceili(flight.duration * rate)
		for tick in range(steps):
			scene.stage_flow.update_escape(1.0 / rate, Vector2.RIGHT)
		var expected: float = Data.ESCAPE_FUEL_RESERVE - Data.ESCAPE_FUEL_PER_SEC * flight.duration
		check(flight.complete and scene.fuel > 0 and is_equal_approx(scene.fuel, expected), "Reserve covers the longest fixed fuel route at %d Hz" % rate)

	scene.queue_free()
	await process_frame
	print("FUEL_BUDGET_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
