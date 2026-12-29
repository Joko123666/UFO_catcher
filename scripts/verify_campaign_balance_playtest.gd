extends "res://scripts/verify_unlock_human_playtest.gd"

const BalancePolicy := preload("res://scripts/verify_campaign_balance_policy.gd")
var omitted_beams: Array = []
var telemetry: Dictionary = {}
var telemetry_runs: Array = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--omit-beams="):
			for token in arg.trim_prefix("--omit-beams=").split(","):
				if not token.is_valid_int() or int(token) not in [0,4,5,6,7]:
					push_error("Invalid omission experiment"); quit(1); return
				omitted_beams.append(int(token))
	super._initialize()

func prepare_scenario(scenario: Dictionary) -> bool:
	if not super.prepare_scenario(scenario): return false
	if not omitted_beams.is_empty():
		var probe := BalancePolicy.new()
		probe.profile = policy.profile.duplicate(true)
		probe.require_observation = policy.require_observation
		probe.known_beams = policy.known_beams.duplicate()
		probe.required_intro_field = -1 if omitted_beams.has(policy.required_intro_field) else policy.required_intro_field
		probe.omitted_beams = omitted_beams.duplicate()
		policy = probe
	telemetry = {"stage": current_stage, "omitted_beams": omitted_beams.duplicate(),
		"upgrade_schedule":upgrade_schedule.duplicate(),
		"beam_fire_seconds": {}, "beam_hit_seconds": {}, "field_deployments": {},
		"field_cost": {}, "field_contact_target_seconds": {}, "slow_weighted_seconds": 0.0,
		"crosswind_seconds": 0.0, "crosswind_slow_seconds": 0.0, "max_wind_drift_speed": 0.0,
		"slow_speed_before_max": 0.0, "slow_spin_before_max": 0.0,
		"anti_gravity_reduction_target_seconds": 0.0, "maximum_fuel": 0.0}
	if not scene.field_controller.field_deployed.is_connected(on_deployed):
		scene.field_controller.field_deployed.connect(on_deployed)
		scene.field_controller.slow_applied.connect(on_slow)
	return true

func on_deployed(kind: int) -> void:
	var key := str(kind)
	telemetry.field_deployments[key] = int(telemetry.field_deployments.get(key,0)) + 1
	telemetry.field_cost[key] = float(telemetry.field_cost.get(key,0.0)) + scene.field_controller.effective_cost(kind)

func on_slow(_state: RefCounted, delta: float, speed: float, spin: float) -> void:
	telemetry.slow_weighted_seconds += delta
	telemetry.slow_speed_before_max = maxf(telemetry.slow_speed_before_max,speed)
	telemetry.slow_spin_before_max = maxf(telemetry.slow_spin_before_max,spin)

func evaluate_tick() -> void:
	super.evaluate_tick()
	# Exact diagnostics are strictly output-only, never passed to the policy.
	telemetry.maximum_fuel = scene.progress_tracker.upgrades.fuel_capacity(float(StageData.STAGE_CONFIGS[current_stage].fuel))
	if scene.stage_phase != 1: return
	var beam: int = scene.beam_loadout.selected_beam
	if beam < 6 and Input.is_action_pressed("beam_fire"):
		var key := str(beam)
		telemetry.beam_fire_seconds[key] = float(telemetry.beam_fire_seconds.get(key,0.0)) + 1.0/60.0
		if scene.beam_executor.last_hit_index >= 0:
			telemetry.beam_hit_seconds[key] = float(telemetry.beam_hit_seconds.get(key,0.0)) + 1.0/60.0
	for state in scene.target_states:
		if not state.is_available() or state.health <= 0.0 or state.body.freeze: continue
		var point: Vector2 = state.body.global_position
		for wind in StageData.STAGE_CONFIGS[current_stage].winds:
			if not Rect2(wind.pos - wind.size * 0.5, wind.size).has_point(point): continue
			telemetry.crosswind_seconds += 1.0 / 60.0
			telemetry.max_wind_drift_speed = maxf(telemetry.max_wind_drift_speed, absf(state.body.linear_velocity.x))
			if scene.field_controller.get_strength(6, point) > 0.0:
				telemetry.crosswind_slow_seconds += 1.0 / 60.0
			break
		for kind in [6,7]:
			if scene.field_controller.get_strength(kind,state.body.global_position) > 0.0:
				var key := str(kind)
				telemetry.field_contact_target_seconds[key] = float(telemetry.field_contact_target_seconds.get(key,0.0)) + 1.0/60.0
		telemetry.anti_gravity_reduction_target_seconds += (1.0-scene.field_controller.get_gravity_multiplier(state.body.global_position,1.0/60.0))/60.0

func final_targets() -> Array:
	telemetry["seconds"] = time
	telemetry["fuel"] = scene.fuel
	telemetry["success"] = scene.stage_success
	telemetry["profile"] = profiles[0]
	telemetry["plan"] = null if stage_target_mode else plan
	telemetry["upgrade_policy"] = "stage_targets_v2" if stage_target_mode else "historical_purchase_count"
	telemetry["upgrade_profile"] = upgrade_profile
	telemetry["id"] = "%s_M%d_none_%d" % [profiles[0],current_stage+1,rng.seed]
	telemetry_runs.append(telemetry.duplicate(true))
	FileAccess.open(output+"/balance_telemetry.json",FileAccess.WRITE).store_string(JSON.stringify({"output_only":true,"runs":telemetry_runs},"\t"))
	return super.final_targets()
