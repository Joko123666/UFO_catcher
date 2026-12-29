extends "res://scripts/verify_equipment_utility_playtest.gd"

var previous_purchases := false
var previous_orders: Array = []

func _initialize() -> void:
	previous_purchases = "--previous-purchases" in OS.get_cmdline_user_args()
	if previous_purchases:
		var source: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/test_data/field_recommendations_before_v1.json"))
		if not source is Dictionary or source.get("recommendations",[]).size() != 15:
			push_error("Missing frozen purchase comparison"); quit(1); return
		previous_orders = source.recommendations
	super._initialize()

func buy_available(tracker: RefCounted, order: Array, cleared_stage: int) -> void:
	super.buy_available(tracker, previous_orders[cleared_stage].slice(0,purchase_limit(cleared_stage)) if previous_purchases else order, cleared_stage)

func prepare_scenario(scenario: Dictionary) -> bool:
	if not super.prepare_scenario(scenario): return false
	telemetry["previous_purchases"] = previous_purchases
	return true
