extends "res://scripts/verify_unlock_human_policy.gd"

# An intentional tool omission experiment. Only the already delayed visible
# snapshot is filtered; physics, available equipment and all timing stay intact.
var omitted_beams: Array = []

func decide(s: Dictionary) -> Dictionary:
	var view := s.duplicate(true)
	view.equipment = view.equipment.filter(func(beam): return not omitted_beams.has(beam))
	return super.decide(view)
