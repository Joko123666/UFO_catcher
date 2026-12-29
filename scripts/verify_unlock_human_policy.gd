extends "res://scripts/verify_entry_minigame_policy.gd"

# Only delayed quantized presentation snapshots enter this policy.
const UNLOCK_POLICY_VERSION := "campaign_15_visible_roles_v5_transport_lift"
var required_intro_field := -1
var used_field_targets: Dictionary = {}
var pending_field := -1
var known_beams: Array = [1,2,3]
var preparing_field := -1
var skipped_slow_targets: Dictionary = {}
var recovery_lift_target := -1
var wind_lift_target := -1

func desired_transport_power(observed_mass: float) -> int:
	return 0 if observed_mass <= 1.5 else 1

func applied(command: Dictionary) -> void:
	super.applied(command)
	if command.kind=="beam" and not known_beams.has(int(command.beam)): known_beams.append(int(command.beam))
	if command.kind=="beam": preparing_field=int(command.beam) if int(command.beam) in [6,7] else -1
	if command.has("prepare_field"): preparing_field=int(command.prepare_field)
	if command.kind=="install": pending_field=int(command.get("beam",-1))


func decide(s: Dictionary) -> Dictionary:
	if s.phase != 1 or seen_phase != s.phase or not str(s.release_hint).is_empty() or str(s.tutorial).contains("Enter"):
		return super.decide(s)
	if not str(s.tutorial).is_empty() and str(s.tutorial)!=seen_lesson:
		seen_lesson=str(s.tutorial)
		return request("release","read the changed tutorial instruction",{"read":true})
	if s.objects.is_empty(): return request("release","no visible cargo remains")
	var body: Dictionary = {}
	for candidate in s.objects:
		if candidate.id == focus: body = candidate
	if body.is_empty():
		return request("focus","attend to the next visible cargo",{"target":s.objects[0].id,"choice":true,"read":true})
	if int(s.selected_target) != focus:
		return request("target_next","Tab to the attended visible cargo",{"choice":true})
	if not observed.has(focus):
		var observe_angle := rad_to_deg(Vector2.DOWN.angle_to(Vector2(body.position)-Vector2(s.pivot)))
		if s.observing and absf(observe_angle-float(s.angle)) > 4:
			return request("observe_end","release V before reaiming the visible scan")
		if not s.observing and s.hit != focus:
			return request("snap","F to align before observing")
		if int(s.observation.get("id",-1)) == focus:
			return request("read_observation","read the visible mass/center",{"target":focus,"data":s.observation,"read":true})
		if not s.observing: return request("observe","inspect visible cargo",{"choice":true})
		return request("wait","wait for the visible scan result")
	if s.observing or bool(held.get("beam_observe",false)):
		return request("observe_end","release V after reading")
	var pos: Vector2 = body.position
	for field in s.fields:
		if int(field.kind)==pending_field and Vector2(field.center).distance_to(pos)<float(field.radius):
			used_field_targets[focus]=true; pending_field=-1
	var goal: Vector2 = s.goal
	var velocity := estimate(body,s.time)
	var predicted: Vector2 = pos + (velocity * ((profile.s[0]+profile.s[1])*.5)).limit_length(100)
	var tutorial: String = s.tutorial
	var wanted := 0 if s.equipment.has(0) else 1
	var lift_first: bool = str(s.get("status_text","")).contains("상승 먼저")
	var skip_slow: bool = str(s.get("status_text","")).contains("설치 생략") or lift_first
	if preparing_field == 6 and skip_slow: skipped_slow_targets[focus] = true
	if (preparing_field == 6 and lift_first) or str(s.get("status_text","")).contains("상승 복구"):
		recovery_lift_target = focus
	# Follow the last visible recovery instruction through ordinary F feedback.
	# Completion uses the current quantized observed position, never prediction.
	if recovery_lift_target != focus or pos.y <= goal.y + 350: recovery_lift_target = -1
	if str(s.get("status_text","")).contains("높이 확보 · Space 유지"): wind_lift_target = focus
	if wind_lift_target != focus or pos.y <= goal.y + 300: wind_lift_target = -1
	var rotation_lesson := false
	if tutorial.begins_with("2/5"):
		wanted = 3; rotation_lesson = true
	elif tutorial.begins_with("3/5"):
		wanted = 2; rotation_lesson = true
	elif tutorial.begins_with("4/5"):
		wanted = 1
	else:
		if not s.equipment.has(0) and absf(body.angle)>deg_to_rad(5):
			wanted = 2 if body.angle>0 else 3
		var x_error: float = goal.x-predicted.x
		var board_above:=false
		for barrier in s.get("barriers",[]):
			var rect:=Rect2(barrier.position,barrier.size)
			if barrier.blocks_beam and pos.y>rect.end.y+60 and pos.x>rect.position.x-100 and pos.x<rect.end.x+100:
				board_above=true
		if s.equipment.has(4) and absf(x_error)>100 and (pos.y < goal.y+430 or board_above or absf(velocity.x)>90):
			wanted = 5 if x_error>0 else 4
		elif pos.y < goal.y+200 and absf(body.angle)>deg_to_rad(15):
			wanted = 2 if body.angle>0 else 3
		if not used_field_targets.has(focus):
			if s.equipment.has(6) and not skipped_slow_targets.has(focus) and str(s.get("status_text","")).contains("흔들림 · 7"):
				wanted = 6
			elif s.equipment.has(7) and pos.y < goal.y+430 and pos.y > goal.y+200 and absf(body.angle)>deg_to_rad(25):
				wanted = 7
			# Reassess explicit skip/transport advice in the delayed HUD. A brief
			# absence of a drift cue alone must not discard useful preparation.
			if preparing_field in [6,7] and s.equipment.has(preparing_field) and s.stable<=0 and (preparing_field == 7 or not skipped_slow_targets.has(focus)):
				wanted = preparing_field
		if recovery_lift_target == focus: wanted = 0 if s.equipment.has(0) else 1
		if wind_lift_target == focus: wanted = 0 if s.equipment.has(0) else 1
	# Choose output from the mass actually read with V, after its reading delay.
	if s.equipment.has(4) and wanted in [0,1,4,5] and s.beam not in [6,7]:
		var wanted_power := desired_transport_power(float(observed[focus].get("mass",2.4)))
		if int(s.power)!=wanted_power:
			if bool(held.get("beam_fire",false)): return request("release","release before choosing cargo output")
			return request("power","choose output from the visible observed mass",{"direction":1 if wanted_power>int(s.power) else -1,"choice":true})
	if s.beam != wanted:
		if bool(held.get("beam_fire",false)): return request("release","release before equipment selection",{"prepare_field":wanted} if wanted in [6,7] else {})
		return request("beam","choose an unlocked tool for the visible task",{"beam":wanted,"equipment":s.equipment,"choice":true,"read":not known_beams.has(wanted)})
	if wanted in [6,7]:
		if not s.field_valid: return request("snap","F once to match the visible target")
		return request("install","install once at the visibly aimed target",{"duration":profile.tap,"field_distance":s.field_distance,"beam":wanted,"read":false})
	if s.hit != focus:
		return request("snap","F to the current visible cargo")
	if wanted in [2,3]:
		return request("pulse","short rotation toward the visible task",{"duration":profile.tap*2.0 if not rotation_lesson else profile.tap*2.0})
	if s.stable > 0 or (predicted.y < goal.y+85 and absf(predicted.x-goal.x)<135):
		return request("release","release near the visible intake") if bool(held.get("beam_fire",false)) else request("wait","allow visible intake stabilization")
	if wanted in [4,5] and (absf(goal.x-predicted.x)<90 or (wanted==4 and predicted.x<goal.x) or (wanted==5 and predicted.x>goal.x)):
		return request("release","brake lateral travel before the visible intake")
	return request("fire","hold the chosen force toward the visible intake")
