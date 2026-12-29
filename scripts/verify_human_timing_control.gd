extends "res://scripts/verify_human_playtest.gd"

# A diagnostic control, NOT a human-profile run. Same quantized information,
# policy, key pulse limits and game; shorten only S/C/H to expose policy limits.
var timing_scaled := false


func key(name: String, value: bool, record := true) -> void:
	var changed := bool(held.get(name, false)) != value
	super.key(name, value, record)
	if record and changed:
		busy_until = maxf(busy_until, time + float(profile.tap))


func update_controller() -> void:
	if not timing_scaled:
		profile = profile.duplicate(true)
		profile.s = [0.02, 0.03]
		profile.c = [0.02, 0.03]
		profile.h = [0.04, 0.08]
		timing_scaled = true
	policy.profile = profile.duplicate(true)
	super.update_controller()
