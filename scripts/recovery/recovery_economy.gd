extends RefCounted

# One payment per replay objective. Stable IDs survive stage reordering.
const COMMISSION_BONUS := 50
enum Commission { PERFECT, HULL, RESERVE, FIELD, FINAL }
const COMMISSION_NAMES := ["완전 회수", "선체 무손상", "연료 80% 남기기", "필드 활용 · 완전 회수", "선체 무손상 · 완전 회수"]

static func commission_for(id: String) -> Commission:
	match id:
		"horizontal_wind", "screen_lift_practice", "relay", "anti_practice":
			return Commission.RESERVE
		"slow_intro", "anti_intro", "anti_combo":
			return Commission.FIELD
		"anti_advanced":
			return Commission.FINAL
		"ranch", "horizontal_intro", "screen_lift_intro":
			return Commission.HULL
	return Commission.PERFECT

static func commission_name(id: String) -> String:
	return COMMISSION_NAMES[commission_for(id)]

static func commission_met(id: String, perfect: bool, full_hull: bool, run: Dictionary) -> bool:
	if run.is_empty(): return false
	match commission_for(id):
		Commission.RESERVE: return run.get("fuel_ratio", 0.0) >= 0.8
		Commission.FIELD: return perfect and run.get("field_contact", false)
		Commission.FINAL: return full_hull and perfect
		Commission.HULL: return full_hull
	return perfect

# Provisional economy, independent of movement/beam balance.
const Data := preload("res://scripts/recovery/recovery_data.gd")
const CURRENCY := "우주달러"
const LEGACY_POINT_VALUE := 100
const BASE_UPGRADE_COST := 100
const RANK_MULTIPLIERS := [1.0, 1.6, 2.5]
const FLEET_COST_STEP := 0.12
const MAX_MONEY := 1000000000
const SALVAGE_PAYOUT_RATE := 0.85


static func quotation(stage_id: String) -> int:
	for stage in Data.STAGE_CONFIGS:
		if stage.id == stage_id: return int(stage.get("reward_value", 0))
	return 0


static func salvage_quotation(stage_id: String, repeated := false) -> int:
	return int(round(quotation(stage_id) * SALVAGE_PAYOUT_RATE * (repeat_rate(stage_id) if repeated else 1.0)))


static func first_clear_bonus(stage_id: String) -> int:
	for stage in Data.STAGE_CONFIGS:
		if stage.id == stage_id: return int(stage.get("first_clear_bonus", 0))
	return 0


static func repeat_rate(stage_id: String) -> float:
	for stage in Data.STAGE_CONFIGS:
		if stage.id == stage_id: return clampf(float(stage.get("repeat_rate", 1.0)), 0.0, 1.0)
	return 1.0


static func upgrade_cost(rank: int, installed_levels: int) -> int:
	if rank < 0 or rank >= RANK_MULTIPLIERS.size(): return 0
	return int(round(BASE_UPGRADE_COST * RANK_MULTIPLIERS[rank] * (1.0 + FLEET_COST_STEP * maxi(0, installed_levels))))


static func settlement(stage_id: String, success: bool, count: int, recovered: Array[bool], healths: Array[float], maximums: Array[float], escape_integrity: float, first_clear := false) -> Dictionary:
	var quote := quotation(stage_id) * SALVAGE_PAYOUT_RATE * (1.0 if first_clear else repeat_rate(stage_id))
	var retention := clampf(escape_integrity / 100.0, 0.0, 1.0) if is_finite(escape_integrity) else 0.0
	var items: Array = []
	var raw_total := 0.0
	if count > 0:
		for i in range(count):
			var condition := 0.0
			if i < recovered.size() and recovered[i] and i < healths.size() and i < maximums.size() and is_finite(healths[i]) and is_finite(maximums[i]) and maximums[i] > 0:
				condition = clampf(healths[i] / maximums[i], 0.0, 1.0)
			var value: float = float(quote) / count * condition * retention if success else 0.0
			raw_total += value
			items.append({"index": i, "condition": condition, "quoted_share": float(quote) / count, "value": value})
	# Round once after summing, so splitting a shipment cannot mint cash.
	var salvage_amount := int(round(raw_total))
	var bonus := first_clear_bonus(stage_id) if success and first_clear else 0
	return {"stage_id": stage_id, "quotation": int(round(quote)), "retention": retention, "items": items, "salvage_amount": salvage_amount, "first_clear_bonus": bonus, "amount": salvage_amount + bonus, "status": "ready" if success else "no_reward"}
