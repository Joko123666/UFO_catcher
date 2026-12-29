extends "res://scripts/verify_briefing_human_playtest.gd"

const UnlockPolicy := preload("res://scripts/verify_unlock_human_policy.gd")
var entry_sessions: Array = []
var arrival_entry_hits := -1
var slot_map: Array = [1,2,3,4,5,0,6,7]
var upgrade_schedule: Array = []
var stage_target_mode := true
var upgrade_profile := "transport"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--upgrade-profile="):
			upgrade_profile = arg.trim_prefix("--upgrade-profile=")
			if upgrade_profile not in ["transport","reserve"]: push_error("Unknown upgrade profile"); quit(1); return
		if arg.begins_with("--upgrades-per-stage="): stage_target_mode = false
		if arg.begins_with("--upgrade-schedule="):
			stage_target_mode = false
			for token in arg.trim_prefix("--upgrade-schedule=").split(","):
				if not token.is_valid_int() or int(token)<0: push_error("Schedule requires nonnegative purchase counts"); quit(1); return
				upgrade_schedule.append(int(token))
			if upgrade_schedule.size()!=StageData.STAGE_CONFIGS.size()-1: push_error("Schedule needs one count for each post-clear checkpoint"); quit(1); return
	super._initialize()

func buy_for_stage(tracker: RefCounted, stage: int) -> void:
	if not stage_target_mode:
		buy_available(tracker,UpgradeData.purchases_after_clear(stage-1).slice(0,purchase_limit(stage-1)),stage-1)
		return
	var targets := UpgradeData.purchase_targets(stage,upgrade_profile=="reserve")
	for id in targets:
		while tracker.upgrades.level(id) < int(targets[id]):
			var before: int = tracker.upgrades.level(id)
			buy_available(tracker,[id],stage-1)
			if tracker.upgrades.level(id) == before: break

func write_preparation() -> void:
	FileAccess.open(output+"/upgrade_checkpoints.json",FileAccess.WRITE).store_string(JSON.stringify({
		"upgrade_policy":"stage_targets_v2" if stage_target_mode else "historical_purchase_count","upgrade_profile":upgrade_profile,
		"plan":null if stage_target_mode else plan,"campaign":campaign,"preparation":preparation_log},"\t"))

func purchase_limit(stage: int) -> int:
	return int(upgrade_schedule[stage]) if not upgrade_schedule.is_empty() and stage<upgrade_schedule.size() else plan

func scenarios() -> Array:
	var result: Array = []
	for stage in range(StageData.STAGE_CONFIGS.size()):
		result.append({"id":"M%d" % (stage+1),"stage":stage,"observe":true})
	return result

func prepare_scenario(scenario: Dictionary) -> bool:
	arrival_entry_hits = -1
	var stage: int = scenario.stage
	var tracker = scene.progress_tracker
	purchases_after_clear = []
	if campaign:
		if not campaign_started:
			tracker.setup(StageData.get_stage_ids()); campaign_started = true
		elif not scene.stage_success:
			preparation_log.append({"stage":stage,"blocked_by_previous_failure":true}); write_preparation(); return false
		elif current_stage >= 0:
			buy_for_stage(tracker,stage)
	else:
		tracker.setup(StageData.get_stage_ids())
		for preceding in range(stage):
			tracker.upgrades.claim_stage(StageData.STAGE_CONFIGS[preceding].id)
			buy_for_stage(tracker,preceding+1)
	scene.recovery_menu.upgrades = tracker.upgrades
	current_stage = stage
	policy = UnlockPolicy.new(); policy.profile = profile.duplicate(true); policy.require_observation = true
	policy.known_beams = tracker.upgrades.available_beams().filter(func(beam):return not StageData.STAGE_CONFIGS[stage].get("introduces_beams",[]).has(beam))
	var introduced: Array=StageData.STAGE_CONFIGS[stage].get("introduces_beams",[])
	policy.required_intro_field = 6 if introduced.has(6) else (7 if introduced.has(7) else -1)
	slot_map = preload("res://scripts/recovery/recovery_equipment_progression.gd").SLOT_ORDER.duplicate()
	preparation_log.append({"stage":stage,"case_id":scenario.id,"seed":rng.seed,"campaign":campaign,"upgrades_per_clear":null if stage_target_mode else plan,
		"stage_targets":UpgradeData.stage_targets(stage) if stage_target_mode else {},
		"purchase_targets":UpgradeData.purchase_targets(stage,upgrade_profile=="reserve") if stage_target_mode else {},"upgrade_profile":upgrade_profile,
		"target_deficits":tracker.upgrades.target_deficits(stage) if stage_target_mode else {},
		"currency":"우주달러","levels":tracker.upgrades.levels.duplicate(),"balance":tracker.upgrades.balance(),
		"upgrade_schedule":upgrade_schedule.duplicate(),
		"invested":tracker.upgrades.invested,"earned_total":tracker.upgrades.earned_total,
		"available":tracker.upgrades.available_beams(),"cap":preload("res://scripts/recovery/recovery_equipment_progression.gd").global_cap(tracker.upgrades.claimed_stages),
		"purchases_after_clear":purchases_after_clear.duplicate(true),"earned_from":tracker.upgrades.claimed_stages.duplicate()})
	write_preparation()
	save_trace = true
	return true

func execute(command: Dictionary) -> void:
	if command.kind == "power":
		tap("beam_power_up" if command.direction>0 else "beam_power_down")
		policy.applied(command)
	elif command.kind == "beam":
		# Static visible key mapping, never a live physics/target lookup.
		tap("beam_%d" % (slot_map.find(int(command.beam))+1))
		policy.applied(command)
	else: super.execute(command)

func evaluate_tick() -> void:
	super.evaluate_tick()
	if scene.stage_phase == scene.PHASE_RECOVERY and arrival_entry_hits < 0:
		arrival_entry_hits = scene.stage_flow.flight.hits


func final_targets() -> Array:
	entry_sessions.append({"id":"%s_%s_none_%d" % [profiles[0],"M%d" % (current_stage+1),rng.seed],
		"stage":current_stage,"entry_hits":arrival_entry_hits,"exit_hits":scene.stage_flow.flight.hits if scene.stage_phase == scene.PHASE_ESCAPE else null,
		"minigame_completed":arrival_entry_hits >= 0,"actual_available":scene.beam_loadout.get_available_beams(),
		"actual_levels":scene.beam_loadout.upgrades.levels.duplicate(),"unlocks":scene.progress_tracker.last_unlocks.duplicate(),
		"policy":UnlockPolicy.UNLOCK_POLICY_VERSION})
	FileAccess.open(output+"/entry_sessions.json",FileAccess.WRITE).store_string(JSON.stringify({"sessions":entry_sessions},"\t"))
	return super.final_targets()


func policy_label() -> String:
	return UnlockPolicy.UNLOCK_POLICY_VERSION
