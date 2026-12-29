extends "res://scripts/verify_human_input_sync.gd"

const UpgradeData := preload("res://scripts/recovery/recovery_upgrades.gd")
const StageData := preload("res://scripts/recovery/recovery_data.gd")
const PURCHASES := [["beam_0_efficiency", "ship_fuel"], ["beam_0_effect", "ship_hull"], ["beam_4_efficiency", "ship_efficiency"], ["beam_6_effect", "beam_7_effect"], ["beam_2_efficiency", "beam_3_efficiency"], ["ship_fuel", "beam_6_efficiency"]]
var plan := 1
var campaign := false
var campaign_started := false
var current_stage := -1
var preparation_log: Array = []
var purchases_after_clear: Array = []

func buy_available(tracker: RefCounted, order: Array, cleared_stage: int) -> void:
	for id in order:
		var price: int = tracker.upgrades.purchase_cost(id)
		var bought := false
		var reason := "max_rank" if price == 0 else "insufficient_money"
		if price > 0 and tracker.upgrades.balance() >= price:
			bought = tracker.purchase_upgrade(id)
			reason = "bought" if bought else "save_failure"
			if not bought: push_error("Affordable progression purchase could not be saved")
		purchases_after_clear.append({"after_stage": cleared_stage, "id": id, "price": price, "bought": bought, "reason": reason})

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--upgrades-per-stage="): plan = int(arg.trim_prefix("--upgrades-per-stage="))
		if arg == "--campaign": campaign = true
	if plan < 0:
		push_error("Expected a nonnegative historical purchase count"); quit(1); return
	super._initialize()

func prepare_scenario(scenario: Dictionary) -> bool:
	var stage := int(scenario.get("stage", -1))
	if stage < 0: return false
	var tracker = scene.progress_tracker
	purchases_after_clear = []
	if campaign:
		if not campaign_started:
			tracker.setup(StageData.get_stage_ids())
			campaign_started = true
		elif not scene.stage_success:
			preparation_log.append({"stage": stage, "blocked_by_previous_failure": true})
			write_preparation(); return false
		elif current_stage >= 0:
			buy_available(tracker, PURCHASES[current_stage].slice(0, plan), current_stage)
	else:
		# Isolated stage checkpoints assume preceding first clears. This is
		# separate from the campaign, which earns money only on actual wins.
		tracker.setup(StageData.get_stage_ids())
		for preceding in range(stage):
			tracker.upgrades.claim_stage(StageData.STAGE_CONFIGS[preceding].id)
			buy_available(tracker, PURCHASES[preceding].slice(0, plan), preceding)
	scene.recovery_menu.upgrades = tracker.upgrades
	current_stage = stage
	preparation_log.append({"stage": stage, "seed": rng.seed, "campaign": campaign, "upgrades_per_clear": plan, "currency": "우주달러", "levels": tracker.upgrades.levels.duplicate(), "balance": tracker.upgrades.balance(), "invested": tracker.upgrades.invested, "earned_total": tracker.upgrades.earned_total, "purchases_after_clear": purchases_after_clear.duplicate(true), "earned_from": tracker.upgrades.claimed_stages.duplicate()})
	write_preparation()
	return true

func write_preparation() -> void:
	FileAccess.open(output + "/upgrade_checkpoints.json", FileAccess.WRITE).store_string(JSON.stringify({"plan": plan, "campaign": campaign, "preparation": preparation_log}, "\t"))

func final_targets() -> Array:
	preparation_log[-1]["success"] = scene.stage_success
	preparation_log[-1]["reward"] = scene.progress_tracker.last_money_reward
	preparation_log[-1]["settlement"] = scene.progress_tracker.last_settlement.duplicate(true)
	preparation_log[-1]["balance_after_clear"] = scene.progress_tracker.upgrades.balance()
	write_preparation()
	return super.final_targets()
