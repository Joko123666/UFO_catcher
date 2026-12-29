extends "res://scripts/recovery/recovery_field_controller.gd"
# Keep paid levels, prices and installation cost; isolate effect rank only.
var downgrade_kind := -1
func field_config(kind: int) -> Dictionary:
	var result := super.field_config(kind)
	if kind==downgrade_kind:
		result.radius=Data.FIELDS[kind].radius
		result.duration=Data.FIELDS[kind].duration
		result.slow_multiplier=1.0
		result.gravity_scale=Data.FIELD_GRAVITY_SCALE
	return result
