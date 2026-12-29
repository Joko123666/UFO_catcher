extends "res://scripts/verify_unlock_human_playtest.gd"

const DirectPolicy:=preload("res://scripts/verify_tutorial_direct_policy.gd")
const OrderPolicy:=preload("res://scripts/verify_tutorial_order_policy.gd")
var route:="reverse"
var continuation: Dictionary={}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route="): route=arg.trim_prefix("--route=")
	if route not in ["reverse","direct"]: push_error("Unknown tutorial route");quit(1);return
	super._initialize()

func policy_label() -> String:
	return "tutorial_independent_"+route+"_v1"

func scenarios() -> Array:
	return [{"id":"M1","stage":0,"observe":route=="reverse"}]

func prepare_scenario(scenario: Dictionary) -> bool:
	if not super.prepare_scenario(scenario): return false
	policy=OrderPolicy.new() if route=="reverse" else DirectPolicy.new()
	policy.profile=profile.duplicate(true)
	return true

func capture_briefing() -> Dictionary:
	var shown:=super.capture_briefing()
	shown["result_ready"]=scene.ui_mode==scene.MODE_RESULT and scene.recovery_menu.result_primary_button.has_focus() and scene.recovery_menu.result_primary_button.text=="다음 임무"
	return shown

func after_result(_scenario: Dictionary) -> void:
	var earned: Array=scene.tutorial_flow.completed.duplicate()
	var expected: Array=[true,true,true,true,true] if route=="reverse" else [false,false,false,true,true]
	var lessons_ok: bool=earned==expected
	if route=="reverse":
		lessons_ok=lessons_ok and milestones.any(func(m):return m.lessons==[false,false,true,false,false]) and milestones.any(func(m):return m.lessons==[false,true,true,false,false])
	if not scene.stage_success or not lessons_ok:
		push_error("Tutorial route failed or actual independent credits did not match "+str(earned));quit(1);return
	var balance: int=scene.progress_tracker.upgrades.balance()
	# Use the existing S/C/H scheduler and Q sampling for the visible result.
	ui_clock=0;ui_ticks=0;ui_sample_due=float(profile.q);ui_first_ready=-1
	ui_snapshot=capture_briefing();ui_observations=[ui_snapshot.duplicate(true)]
	var ui_events: Array=[]
	var reader_rng:=RandomNumberGenerator.new();reader_rng.seed=first_seed+9000
	var decision:=briefing_decision("next_mission",true,0,reader_rng,1,true)
	decision.why="read the visible result and choose next mission"
	while ui_clock+0.000001<float(decision.t_due): await briefing_tick()
	if not ui_snapshot.result_ready: push_error("Next mission button is not visibly ready");quit(1);return
	decision.t_applied=ui_clock;ui_events.append(decision)
	briefing_key(true,ui_events)
	var press_time:=ui_clock
	while ui_clock-press_time+0.000001<float(profile.tap): await briefing_tick()
	briefing_key(false,ui_events)
	var result_trace: String=profiles[0]+"_M1_none_%d_next" % first_seed
	FileAccess.open(output+"/"+result_trace+"_trace.json",FileAccess.WRITE).store_string(JSON.stringify({"events":ui_events,"observations":ui_observations},"\t"))
	var next_briefing: bool=scene.selected_stage==1 and is_instance_valid(scene.mission_briefing) and scene.paused
	if not next_briefing: push_error("Next mission did not reach its production briefing");quit(1);return
	# Read and depart through the same production briefing, without buying or
	# granting equipment, forcing a phase, or editing mission progress.
	await play_briefing({"id":"M2","stage":1},first_seed,profiles[0])
	continuation={"route":route,"rules":"1.0","profile":profiles[0],"earned":earned,"lesson_credit_ok":lessons_ok,
		"next_briefing":next_briefing,"next_departed":scene.selected_stage==1 and scene.stage_phase==0 and not scene.paused and not paused,
		"attempts":scene.stage_attempt_counts.duplicate(),"balance_after_first_clear":balance,
		"balance_preserved":scene.progress_tracker.upgrades.balance()==balance,"result_trace":result_trace}
	FileAccess.open(output+"/continuation.json",FileAccess.WRITE).store_string(JSON.stringify(continuation,"\t"))
	if not continuation.next_departed or not continuation.balance_preserved or scene.stage_attempt_counts[1]!=1:
		push_error("Next mission departure or settlement preservation failed");quit(1);return
	print("TUTORIAL_CONTINUATION: PASS ",JSON.stringify(continuation))
