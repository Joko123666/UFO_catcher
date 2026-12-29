extends "res://scripts/verify_zero_upgrade_fuel.gd"

# Diagnostic ablations affect only the disposable test scene. Exact telemetry
# remains output-only; the policy still receives delayed quantized Vision data.
var variant := "baseline"
var diagnostic_samples: Array = []
var diagnostic_runs: Array = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--variant="): variant = arg.trim_prefix("--variant=")
	if variant not in ["baseline", "closer_cargo", "no_wind"]:
		push_error("Unknown fuel diagnosis variant"); quit(1); return
	super._initialize()

func play_briefing(scenario: Dictionary, run_seed: int, profile_name: String) -> void:
	diagnostic_samples.clear()
	if variant == "closer_cargo":
		assert(int(scenario.stage) == 3)
		scene.target_states[0].body.global_position.x = 460.0
		scene.target_states[1].body.global_position.x = 820.0
	elif variant == "no_wind":
		assert(int(scenario.stage) == 10)
		for area in scene.wind_areas: area.set_meta("force", Vector2.ZERO)
	await super.play_briefing(scenario, run_seed, profile_name)

func evaluate_tick() -> void:
	super.evaluate_tick()
	if scene.stage_phase != 1: return
	var bodies: Array = []
	for state in scene.target_states:
		bodies.append({"recovered":state.recovered,"position":state.body.global_position if is_instance_valid(state.body) else null})
	diagnostic_samples.append({"time":time,"fuel_used":meter.used,
		"beam":scene.beam_loadout.selected_beam,"power":scene.beam_loadout.power_index,
		"firing":Input.is_action_pressed("beam_fire"),"hit":scene.beam_executor.last_hit_index,
		"target":scene.selected_target,"reserve":scene.beam_executor.get_transfer_snapshot(),
		"reserve_remaining":scene.beam_executor.transfer_remaining,
		"handoff_used":scene.beam_executor.handoff_used,"bodies":bodies})

func final_targets() -> Array:
	diagnostic_runs.append({"stage":current_stage+1,"variant":variant,"samples":diagnostic_samples.duplicate(true)})
	FileAccess.open(output+"/fuel_diagnostics.json",FileAccess.WRITE).store_string(JSON.stringify({"output_only":true,"runs":diagnostic_runs},"\t"))
	return super.final_targets()
