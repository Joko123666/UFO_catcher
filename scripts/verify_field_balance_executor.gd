extends "res://scripts/recovery/recovery_beam_executor.gd"
# Experimental service used only by the comparison harness.
var enable_handoff := true
func begin_handoff(index: int) -> bool:
	return super.begin_handoff(index) if enable_handoff else false
