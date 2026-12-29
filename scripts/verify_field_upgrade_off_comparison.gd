extends "res://scripts/verify_field_support_balance.gd"
# Supplemental counterfactual: isolate anti rank with added support disabled.
func scenarios() -> Array:
	return [{"id":"M5_off_anti_base","stage":5,"observe":true,"support":"off","fields":"both","downgrade":7}]
