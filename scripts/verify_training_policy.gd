extends "res://scripts/verify_unlock_human_policy.gd"

# All course choices use the delayed visible card and the ordinary quantized
# gameplay monitor. No lesson flags, contact timers or body velocities are read.
func decide(s: Dictionary) -> Dictionary:
	var card: Dictionary=s.get("training",{})
	if card.is_empty(): return request("wait","wait for the visible training card")
	if card.get("confirming",false):
		return request("release","release controls and read the visible action confirmation",{"read":true}) if held.values().has(true) else request("wait","read the confirmed visible response",{"read":true})
	if card.waiting:
		if held.values().has(true): return request("release","release controls before reading the next card")
		return request("enter","read the visible key, effect and goal before practicing",{"read":true,"choice":true}) if card.ready else request("wait","wait for the training read indicator")
	if not str(s.release_hint).is_empty(): return request("release","release controls as the visible monitor requests")
	match int(card.step):
		1:
			if float(s.stable)>0 or str(s.capture_hint).contains("Space 놓"):
				return request("release","let the visible intake secure the box") if held.values().has(true) else request("wait","watch the intake")
			if int(s.hit)!=int(s.selected_target): return request("snap","aim at the box as instructed")
			return request("fire","lift the first box toward the blue bay")
		2: return request("route","hold D to move the ship right",{"direction":1,"duration":0.25,"choice":true})
		3: return super.decide(s)
		4: return request("aim","move the visible beam guide",{"direction":1,"duration":0.18,"choice":true})
		5: return request("target_next","change the visible information target",{"choice":true})
		6: return request("snap","align with the newly selected visible object")
		7: return request("observe","hold V to reveal the visible mass point",{"choice":true})
		8: return request("beam","choose clockwise from the visible 3 key",{"beam":3,"choice":true})
		10: return request("beam","choose counterclockwise from the visible 2 key",{"beam":2,"choice":true})
		9,11:
			if bool(held.get("beam_fire",false)): return request("wait","allow the planned short rotation pulse to finish")
			if int(s.hit)!=int(s.selected_target): return request("snap","reaim the selected visible box before rotation")
			return request("pulse","short rotation beam contact",{"duration":0.28})
		12: return request("power","lower output using the visible S instruction",{"direction":-1,"choice":true})
		13: return request("aim","move the guide slowly with Shift and A",{"direction":-1,"duration":0.18,"choice":true})
		14,15: return super.decide(s)
		16: return request("route","move the ship with D during escape",{"direction":1,"duration":0.18,"choice":true})
		17: return dodge_request(s.get("flight", {}))
	return request("wait","watch the training monitor")
