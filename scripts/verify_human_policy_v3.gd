extends "res://scripts/verify_human_policy_v2.gd"

# Same transport decisions and delays as v2; only add the advertised Tab/F
# shortcuts. The game resolves F at the actual input time, as for a player.
const KEYBOARD_VERSION := "human_constraints_v3_keyboard_F_stage_rebuild"


func aim_request(s: Dictionary, _aim_error: float) -> Dictionary:
	# V and fields render different previews; an absent force preview does not
	# mean they missed. Let v2 read/end V, and use the visible field guide.
	if s.observing: return {}
	if int(s.selected_target) != focus:
		return request("target_next", "Tab to the attended visible object's information selection", {"choice": true})
	var pos := Vector2.ZERO
	for body in s.objects:
		if body.id == focus: pos = body.position
	var range_error: float = absf(clampf(pos.distance_to(s.pivot), 120, 980) - float(s.field_distance))
	var needs_aim: bool = (absf(_aim_error) > 4.0 or range_error > 35) if s.beam in [6, 7] else s.hit != focus
	if needs_aim:
		return request("snap", "F once to aim at the selected visible object's current position")
	return {}
