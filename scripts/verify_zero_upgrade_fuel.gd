extends "res://scripts/verify_unlock_human_playtest.gd"

const Meter := preload("res://scripts/verify_unlimited_fuel_state.gd")
const FuelPolicy := preload("res://scripts/verify_zero_upgrade_fuel_policy.gd")
var meter: Node
var measurements: Array = []
var requests := 0.0
var by_source: Dictionary = {}
var by_equipment: Dictionary = {}

func gameplay_time_budget(_scenario: Dictionary) -> float:
	return 600.0

func install_meter() -> void:
	if is_instance_valid(meter): return
	var old: Node = scene.resource_state
	meter = Meter.new(); scene.add_child(meter)
	meter.phase_provider = func(): return scene.stage_phase
	scene.resource_state = meter; old.free()
	scene.beam_executor.fuel_spend_requested.connect(meter.spend_fuel)
	scene.field_controller.fuel_spend_requested.connect(meter.spend_fuel)
	scene.stage_flow.fuel_spend_requested.connect(meter.spend_fuel)
	scene.collision_controller.ufo_damage_requested.connect(meter.damage_hull)
	scene.stage_flow.ufo_damage_requested.connect(meter.damage_hull)
	scene.stage_flow.damage_message_requested.connect(meter.set_damage_message)
	for pair in [[scene.beam_executor,"beam"],[scene.field_controller,"field"],[scene.stage_flow,"flight"]]:
		pair[0].fuel_spend_requested.connect(record_request.bind(pair[1]))

func prepare_scenario(scenario: Dictionary) -> bool:
	if plan != 0 or campaign or not upgrade_schedule.is_empty():
		push_error("Fuel baseline requires zero purchases and independent checkpoints"); quit(1); return false
	install_meter()
	if not super.prepare_scenario(scenario): return false
	if not scene.progress_tracker.upgrades.levels.is_empty():
		push_error("Unexpected installed upgrade"); quit(1); return false
	var next := FuelPolicy.new()
	next.profile = policy.profile.duplicate(true); next.require_observation = policy.require_observation
	next.known_beams = policy.known_beams.duplicate(); next.required_intro_field = policy.required_intro_field
	policy = next
	requests = 0; by_source = {"flight":0.0,"beam":0.0,"field":0.0}; by_equipment = {}
	return true

func record_request(amount: float, source: String) -> void:
	var cost: float = maxf(0,amount)*meter.fuel_multiplier
	requests += cost; by_source[source] = float(by_source.get(source,0.0))+cost
	var key: String = str(scene.beam_loadout.selected_beam) if source != "flight" else ("entry" if scene.stage_phase == 0 else "escape")
	by_equipment[key] = float(by_equipment.get(key,0.0))+cost

func policy_label() -> String:
	return FuelPolicy.FUEL_POLICY_VERSION

func final_targets() -> Array:
	var conserved: bool = absf(meter.initial_fuel+meter.replenished-scene.fuel-meter.used)<0.000001
	var complete: bool = scene.stage_finished and scene.stage_success
	var row := {"stage":current_stage+1,"stage_id":StageData.STAGE_CONFIGS[current_stage].id,
		"title":StageData.STAGE_CONFIGS[current_stage].title,"profile":profiles[0],"seed":rng.seed,
		"success":complete,"outcome":"clear" if complete else ("game_failure" if scene.stage_finished else "test_timeout"),
		"seconds":time,"fuel_on_clear":meter.used if complete else null,"fuel_until_stop":meter.used,
		"by_phase":meter.by_phase.duplicate(),"by_source":by_source.duplicate(),"by_equipment":by_equipment.duplicate(),
		"base_capacity":meter.initial_fuel,"replenished":meter.replenished,"refill_count":meter.refills,"gauge_remaining":scene.fuel,
		"hull":scene.ufo_hull,"levels":scene.beam_loadout.upgrades.levels.duplicate(),
		"available":scene.beam_loadout.get_available_beams(),"policy":FuelPolicy.FUEL_POLICY_VERSION,
		"request_sum":requests,"conservation_ok":conserved,"request_sum_ok":absf(meter.used-requests)<0.000001}
	measurements.append(row)
	FileAccess.open(output+"/fuel_measurements.json",FileAccess.WRITE).store_string(JSON.stringify({"unlimited_supply":true,"not_minimum_cost":true,"time_budget_seconds":600,"runs":measurements},"\t"))
	if not conserved or absf(meter.used-requests)>0.000001:
		push_error("Fuel accounting mismatch")
	print("FUEL_MEASUREMENT: ",JSON.stringify(row))
	return super.final_targets()
