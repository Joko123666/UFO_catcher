extends "res://scripts/verify_entry_complex_policy.gd"
# Same observed-shape strategy and delays; predeclared equipment omissions.
var omit_slow := false
var omit_anti := false
func decide(s: Dictionary) -> Dictionary:
	if s.phase==1:
		for body in s.objects:
			if omit_slow: slow_used[body.id]=true
			if omit_anti: anti_used[body.id]=true
	return super.decide(s)
