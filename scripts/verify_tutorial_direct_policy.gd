extends "res://scripts/verify_unlock_human_policy.gd"

# Alternative player route: ignore lesson prompts and transport the initial
# upright crate directly. Only the same delayed, quantized visible state enters.
func decide(s: Dictionary) -> Dictionary:
	if s.phase!=1 or seen_phase!=s.phase or not str(s.release_hint).is_empty() or str(s.tutorial).contains("Enter"):
		return super.decide(s)
	if s.objects.is_empty(): return request("release","no visible cargo remains")
	var body: Dictionary={}
	for candidate in s.objects:
		if candidate.id==focus: body=candidate
	if body.is_empty(): return request("focus","attend to the first visible crate",{"target":s.objects[0].id,"choice":true,"read":true})
	if int(s.selected_target)!=focus: return request("target_next","select the attended cargo",{"choice":true})
	if s.beam!=1:
		if bool(held.get("beam_fire",false)): return request("release","release before selecting lift")
		return request("beam","use the initial lift beam",{"beam":1,"choice":true})
	if s.hit!=focus: return request("snap","F aligns the visible crate")
	var pos: Vector2=body.position
	var predicted: Vector2=pos+(estimate(body,s.time)*((profile.s[0]+profile.s[1])*.5)).limit_length(100)
	if s.stable>0 or (predicted.y<Vector2(s.goal).y+85 and absf(predicted.x-Vector2(s.goal).x)<100):
		return request("release","release lift near the intake") if bool(held.get("beam_fire",false)) else request("wait","allow intake to recover the crate")
	return request("fire","lift the upright crate without completing tutorial lessons")
