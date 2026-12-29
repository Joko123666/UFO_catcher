extends "res://scripts/verify_unlock_human_policy.gd"

# Delayed visible snapshots only. Practice counterclockwise, clockwise, scan,
# then use the unchanged transport policy. No lesson flags enter this policy.
var route_step := 0
var turn_origin := 0.0
var turn_sampled := false

func decide(s: Dictionary) -> Dictionary:
	if s.phase!=1 or seen_phase!=s.phase or not str(s.release_hint).is_empty() or str(s.tutorial).contains("Enter"):
		return super.decide(s)
	if route_step>=3: return super.decide(s)
	if s.objects.is_empty(): return request("release","no visible cargo remains")
	var body: Dictionary={}
	for candidate in s.objects:
		if candidate.id==focus: body=candidate
	if body.is_empty(): return request("focus","attend to the visible crate",{"target":s.objects[0].id,"choice":true,"read":true})
	if int(s.selected_target)!=focus: return request("target_next","select the attended crate",{"choice":true})
	if route_step==2:
		if observed.has(focus):
			if s.observing or bool(held.get("beam_observe",false)): return request("observe_end","release V after reading")
			route_step=3;return request("release","finish the chosen practice order")
		if int(s.observation.get("id",-1))==focus:
			return request("read_observation","read the visible mass after both turns",{"target":focus,"data":s.observation,"read":true})
		if s.hit!=focus: return request("snap","F aligns the visible scan")
		if not s.observing: return request("observe","observe after rotation practice",{"choice":true})
		return request("wait","wait for the visible scan result")
	var wanted:=2 if route_step==0 else 3
	if s.beam!=wanted:
		if bool(held.get("beam_fire",false)): return request("release","release before changing turn direction")
		return request("beam","choose rotation before observation",{"beam":wanted,"choice":true})
	if s.hit!=focus: return request("snap","align before the chosen turn")
	if not turn_sampled: turn_origin=body.angle;turn_sampled=true
	var visible_turn:=wrapf(float(body.angle)-turn_origin,-PI,PI)
	if (visible_turn<=-deg_to_rad(8) if route_step==0 else visible_turn>=deg_to_rad(8)):
		route_step+=1;turn_sampled=false
		return request("release","visible turn completed; choose the next practice",{"read":true})
	return request("pulse","turn briefly before following the observation prompt",{"duration":profile.tap*2})
