extends RefCounted

const Campaign := preload("res://scripts/recovery/recovery_campaign.gd")

const SLOT_ORDER := [1, 2, 3, 4, 5, 0, 6, 7]
const INITIAL_BEAMS := [1, 2, 3]
const PREVIOUS_TRAINING := {
	4: ["horizontal_intro", "horizontal_wind", "transport_combo", "screen_lift_intro"],
	5: ["horizontal_intro", "horizontal_wind", "transport_combo", "screen_lift_intro"],
	0: ["screen_lift_intro", "screen_lift_practice", "observatory", "slow_intro"],
	6: ["slow_intro", "slow_practice", "relay", "anti_intro"],
	7: ["anti_intro", "anti_practice", "anti_combo", "anti_advanced"]
}

static func beams(completed: Array, legacy: Array = []) -> Array:
	var available := INITIAL_BEAMS.duplicate()
	for stage in Campaign.STAGES:
		if completed.has(stage.id):
			for beam in stage.growth.get("unlocks", []):
				if not available.has(beam): available.append(beam)
	for beam in legacy:
		if not available.has(beam): available.append(beam)
	var ordered: Array = []
	for beam in SLOT_ORDER:
		if available.has(beam): ordered.append(beam)
	return ordered

static func global_cap(completed: Array) -> int:
	var cap := 1
	for stage in Campaign.STAGES:
		if completed.has(stage.id): cap = maxi(cap, int(stage.growth.get("global_cap", 1)))
	return cap

static func previous_cap(id: String, completed: Array, available: Array) -> int:
	return _cap_with_training(id, completed, available, PREVIOUS_TRAINING)

static func cap(id: String, completed: Array, available: Array) -> int:
	return _cap_with_training(id, completed, available, Campaign.training())

static func _cap_with_training(id: String, completed: Array, available: Array, training: Dictionary) -> int:
	var cap_value := global_cap(completed)
	if not id.begins_with("beam_"): return cap_value
	var beam := int(id.split("_")[1])
	if not available.has(beam): return 0
	if training.has(beam):
		var trained := 1
		for training_id in training[beam]:
			if completed.has(training_id): trained += 1
		cap_value = mini(cap_value, trained)
	return cap_value

static func slot(beam: int, legacy_keys := false) -> int:
	return beam + 1 if legacy_keys else SLOT_ORDER.find(beam) + 1

static func unlock_hint(beam: int) -> String:
	return Campaign.unlock_hint(beam)

static func unlocks() -> Dictionary:
	return Campaign.unlocks()

static func global_caps() -> Dictionary:
	return Campaign.global_caps()

static func training() -> Dictionary:
	return Campaign.training()
