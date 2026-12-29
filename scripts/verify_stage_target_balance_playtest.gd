extends "res://scripts/verify_equipment_utility_playtest.gd"

# Test-only paid loadouts. The visible policy, reaction times and physics stay
# frozen. Caps prevent purchases from the start; no ranks or money are injected.
var review_caps: Dictionary = {}
var review_additions: Dictionary = {}
var review_stage := -1
var review_replay := false
var support_samples: Array = []
var support_diagnostic := false

func _initialize() -> void:
	review_replay = "--review-replay" in OS.get_cmdline_user_args()
	support_diagnostic = "--support-diagnostic" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		for option in ["--review-caps=","--review-additions="]:
			if not arg.begins_with(option): continue
			var destination := review_caps if option=="--review-caps=" else review_additions
			for token in arg.trim_prefix(option).split(","):
				var pair := token.split(":")
				if pair.size()!=2 or not UpgradeData.Catalog.PRICES.has(pair[0]) or not pair[1].is_valid_int() or int(pair[1])<0 or int(pair[1])>5:
					push_error("Invalid paid-loadout review parameter"); quit(1); return
				destination[pair[0]] = int(pair[1])
	super._initialize()

func buy_for_stage(tracker: RefCounted, stage: int) -> void:
	var targets := UpgradeData.purchase_targets(stage,upgrade_profile=="reserve")
	for id in review_caps:
		if targets.has(id): targets[id] = mini(int(targets[id]),int(review_caps[id]))
	if stage==review_stage:
		for id in review_additions: targets[id] = maxi(int(targets.get(id,0)),int(review_additions[id]))
	for id in targets:
		while tracker.upgrades.level(id)<int(targets[id]):
			var before: int = tracker.upgrades.level(id)
			buy_available(tracker,[id],stage-1)
			if before==tracker.upgrades.level(id): break

func prepare_scenario(scenario: Dictionary) -> bool:
	support_samples.clear()
	review_stage = int(scenario.stage)
	if not super.prepare_scenario(scenario): return false
	if review_replay:
		# Isolated endgame-save fixture, not an observed continuous campaign.
		# Grant only ordinary first-clear checkpoint income, then pay all ranks.
		var tracker: RefCounted = scene.progress_tracker
		for config in StageData.STAGE_CONFIGS: tracker.upgrades.claim_stage(config.id)
		buy_for_stage(tracker,StageData.STAGE_CONFIGS.size()-1)
		policy.known_beams = tracker.upgrades.available_beams()
		policy.required_intro_field = -1
		var row: Dictionary = preparation_log[-1]
		row["checkpoint_kind"] = "isolated_endgame_replay"
		row["levels"] = tracker.upgrades.levels.duplicate()
		row["balance"] = tracker.upgrades.balance()
		row["invested"] = tracker.upgrades.invested
		row["earned_total"] = tracker.upgrades.earned_total
		row["stage_targets"] = UpgradeData.stage_targets(StageData.STAGE_CONFIGS.size()-1)
		row["purchase_targets"] = UpgradeData.purchase_targets(StageData.STAGE_CONFIGS.size()-1,upgrade_profile=="reserve")
		row["target_deficits"] = tracker.upgrades.target_deficits(StageData.STAGE_CONFIGS.size()-1)
		row["earned_from"] = tracker.upgrades.claimed_stages.duplicate()
		row["available"] = tracker.upgrades.available_beams()
		row["cap"] = preload("res://scripts/recovery/recovery_equipment_progression.gd").global_cap(tracker.upgrades.claimed_stages)
		row["purchases_after_clear"] = purchases_after_clear.duplicate(true)
		telemetry["paid_levels"] = tracker.upgrades.levels.duplicate()
		write_preparation()
	telemetry["review_caps"] = review_caps.duplicate()
	telemetry["review_additions"] = review_additions.duplicate()
	telemetry["review_replay"] = review_replay
	var model: RefCounted = scene.progress_tracker.upgrades
	telemetry["balance_before"] = model.balance()
	telemetry["invested_before"] = model.invested
	telemetry["rank_cap_violations"] = []
	for id in model.levels:
		if model.level(id)>model.rank_cap(id): telemetry.rank_cap_violations.append(id)
	var config := ConfigFile.new(); model.write_config(config)
	var restored := UpgradeData.new()
	if not restored.read_config(config) or restored.snapshot()!=model.snapshot():
		push_error("Paid review checkpoint cannot round-trip"); return false
	if not telemetry.rank_cap_violations.is_empty():
		push_error("Review attempted an untrained purchase"); return false
	return true

func evaluate_tick() -> void:
	super.evaluate_tick()
	if not support_diagnostic or scene.stage_phase!=1: return
	if not (time>=40.5 and time<=42.0) and int(round(time*60))%10!=0: return
	var executor = scene.beam_executor
	var state = scene.target_states[0]
	if not state.is_available(): return
	support_samples.append({"time":time,"position":state.body.position,"velocity":state.body.linear_velocity,
		"beam":scene.beam_loadout.selected_beam,"fire":Input.is_action_pressed("beam_fire"),
		"hit":executor.last_hit_beam,"hit_index":executor.last_hit_index,"transfer_target":executor.transfer_target,
		"valid_first":executor._is_transfer_target_valid(0),"transfer":executor.transfer_remaining,"handoff_used":executor.handoff_used,
		"translation_hold":executor.translation_hit_hold,"rotation":executor.rotation_remaining})

func final_targets() -> Array:
	if support_diagnostic: FileAccess.open(output+"/support_samples.json",FileAccess.WRITE).store_string(JSON.stringify(support_samples,"\t"))
	return super.final_targets()
