extends "res://scripts/verify_unlock_human_policy.gd"

# Predeclared zero-upgrade procedure: standard for ordinary cargo, high for
# observed mass >= 3kg. W/S uses the unchanged delayed keyboard scheduler.
const FUEL_POLICY_VERSION := "campaign_15_zero_upgrade_fuel_v2_preflight_transport"
func desired_transport_power(observed_mass: float) -> int:
	return 2 if observed_mass >= 3.0 else 1
