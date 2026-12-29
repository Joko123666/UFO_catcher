extends "res://scripts/verify_unlock_human_playtest.gd"

const DirectPolicy:=preload("res://scripts/verify_tutorial_direct_policy.gd")
var nav_rng:=RandomNumberGenerator.new()
var nav_events: Array=[]
var practice_active:=false
var credits_preserved:=true
var practice_hints: Array=[]
var practice_hits: Array=[]
var resume_report: Dictionary={}
var probe_failed:=false

func _initialize() -> void:
	profiles=["learning","deliberate"];repetitions=1
	super._initialize()
	if repetitions!=1: fail("Resume trials require one run per condition")

func run() -> void:
	await super.run()
	if probe_failed: quit(1)

func policy_label() -> String:
	return "tutorial_resume_actual_direct_clear_v1"

func scenarios() -> Array:
	return [{"id":"M1","stage":0,"observe":false}]

func prepare_scenario(scenario: Dictionary) -> bool:
	if not super.prepare_scenario(scenario): return false
	policy=DirectPolicy.new();policy.profile=profile.duplicate(true)
	# Isolated local records; never load or write the player's save.
	scene.progress_tracker.save_path=output+"/isolated_records.cfg"
	return true

func capture_briefing() -> Dictionary:
	var shown:=super.capture_briefing()
	var focused:=root.gui_get_focus_owner()
	shown["focus"]=focused.text if focused is Button else ""
	shown["buttons"]=visible_buttons(scene)
	shown["selection"]=scene.recovery_menu.stage_panel.is_visible_in_tree()
	shown["stage_title"]=str(shown.focus).get_slice("\n",0) if shown.selection and str(shown.focus).begins_with("스테이지 ") else ""
	shown["room"]=is_instance_valid(scene.test_menu) and scene.test_menu.ui.is_visible_in_tree()
	return shown

func visible_buttons(node: Node) -> Array:
	var result: Array=[]
	if node is Button and node.is_visible_in_tree() and not node.disabled: result.append(node.text)
	for child in node.get_children(): result.append_array(visible_buttons(child))
	return result

func nav_begin(seed_value: int) -> void:
	ui_clock=0;ui_ticks=0;ui_sample_due=float(profile.q);ui_first_ready=-1
	ui_snapshot=capture_briefing();ui_observations=[ui_snapshot.duplicate(true)]
	nav_events.clear();nav_rng.seed=seed_value

func nav_key(code: Key, name: String, why: String) -> float:
	var decision:=briefing_decision(name,true,0,nav_rng,nav_events.size()+1,true)
	decision.why=why
	while ui_clock+0.000001<float(decision.t_due): await briefing_tick()
	decision.t_applied=ui_clock;nav_events.append(decision)
	var pressed_at:=ui_clock
	briefing_key(true,nav_events,code,name)
	while ui_clock-pressed_at+0.000001<float(profile.tap): await briefing_tick()
	briefing_key(false,nav_events,code,name)
	var released_at:=ui_clock
	while float(ui_snapshot.time)+0.000001<released_at: await briefing_tick()
	return pressed_at

func activate(text: String) -> float:
	if not ui_snapshot.buttons.has(text): fail("Requested button is not visible: "+text);return -1
	for index in range(16):
		if ui_snapshot.focus==text: return await nav_key(KEY_ENTER,"enter","activate the visible "+text+" button")
		await nav_key(KEY_TAB,"tab","move focus toward the visible "+text+" button")
	fail("Keyboard could not focus "+text);return -1

func save_nav(suffix: String) -> void:
	FileAccess.open(output+"/"+profiles[0]+"_M1_none_%d_%s_trace.json" % [first_seed,suffix],FileAccess.WRITE).store_string(JSON.stringify({"events":nav_events,"observations":ui_observations},"\t"))

func records() -> Dictionary:
	var tracker=scene.progress_tracker
	return {"attempts":tracker.stage_attempt_counts.duplicate(),"scores":tracker.stage_best_scores.duplicate(),
		"ranks":tracker.stage_best_ranks.duplicate(),"perfect":tracker.stage_perfect_marks.duplicate(),
		"last":tracker.last_played_stage,"played":tracker.has_played_stage,"upgrades":tracker.upgrades.snapshot()}

func fail(reason: String) -> void:
	probe_failed=true;push_error(reason);quit(1)

func picture(name: String) -> void:
	if DisplayServer.get_name()!="headless": call_deferred("write_picture",name)

func write_picture(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/"+name+".png")

func evaluate_tick() -> void:
	super.evaluate_tick()
	if not practice_active: return
	credits_preserved=credits_preserved and scene.tutorial_flow.completed[3] and scene.tutorial_flow.completed[4]
	if scene.beam_executor.last_hit_beam>=0 and not practice_hits.has(scene.beam_executor.last_hit_beam): practice_hits.append(scene.beam_executor.last_hit_beam)
	if not scene.stage_finished and scene.ui_mode==scene.MODE_PLAYING:
		var hint: String=scene.view_state.tutorial_hint
		if not practice_hints.has(hint): practice_hints.append(hint)

func after_result(_scenario: Dictionary) -> void:
	if not scene.stage_success or scene.tutorial_flow.completed!=[false,false,false,true,true]:
		fail("Actual first mission did not earn exactly lift and capture");return
	var initial_records:=records()
	var record_path: String=scene.progress_tracker.save_path
	var initial_bytes:=FileAccess.get_file_as_bytes(record_path)
	if initial_bytes.is_empty(): fail("Missing isolated mission records");return
	nav_begin(first_seed+9000)
	await activate("테스트룸")
	await activate("남은 실습")
	var entered_at: float=float(nav_events.filter(func(e):return e.event=="key" and e.pressed).back().time)
	var entry_elapsed:=ui_clock-entered_at
	save_nav("resume_enter")
	var entry_ok: bool=scene.practice_mode and not scene.recovery_practice and scene.stage_phase==1 and scene.tutorial_flow.completed==[false,false,false,true,true] and scene.view_state.tutorial_hint.begins_with("1/5")
	if not entry_ok: fail("Remaining lesson entry lost credits or selected a completed lesson");return
	picture("practice_entry")
	# Continue ordinary physics and use the same reaction scheduler. No force,
	# pose, lesson, result or resource edits are made during this practice.
	held.clear();edges.clear();jobs.clear();pending={};snapshot={};events.clear();observations.clear();violations.clear()
	previous_y.clear();observed_ids.clear();milestones.clear();evaluation_signature="";cue_signature=""
	time=entry_elapsed;sample_due=time;busy_until=time;decisions=0;min_key_interval=INF
	s_values.clear();c_values.clear();h_values.clear();rng.seed=first_seed+1
	policy=UnlockPolicy.new();policy.profile=profile.duplicate(true);policy.require_observation=true
	practice_active=true;credits_preserved=true;practice_hints.clear();practice_hits.clear()
	var ticks:=int(round(time*60))
	while not scene.stage_finished and time<120:
		await physics_frame;ticks+=1;time=ticks/60.0
		evaluate_tick()
		if not scene.stage_finished: update_controller()
	var completed_at:=time
	# A lesson can complete partway through a planned pulse. Honor its normal
	# release time even on the result screen, and keep those key edges in trace.
	while not jobs.is_empty():
		await physics_frame;ticks+=1;time=ticks/60.0
		evaluate_tick()
		for job in jobs.duplicate():
			if time+0.000001>=float(job.at): key(job.key,job.value);jobs.erase(job)
	reset_keys(true);Input.flush_buffered_events()
	practice_active=false
	var practice_ok: bool=scene.stage_success and scene.tutorial_flow.missing_lessons().is_empty() and scene.recovered_count==0 and not practice_hits.has(1)
	var prompts_ok:=practice_hints.all(func(h):return not h.begins_with("4/5") and not h.begins_with("5/5"))
	var persisted_ok: bool=records()==initial_records and FileAccess.get_file_as_bytes(record_path)==initial_bytes
	resume_report={"rules":"1.0","profile":profiles[0],"entry_credits":[false,false,false,true,true],"entry_ok":entry_ok,
		"credits_preserved_every_tick":credits_preserved,"hints":practice_hints.duplicate(),"only_missing_prompts":prompts_ok,
		"practice_seconds":completed_at,"release_tail_seconds":time-completed_at,"practice_success":practice_ok,"practice_hits":practice_hits.duplicate(),
		"final_credits":scene.tutorial_flow.completed.duplicate(),"records_and_save_unchanged":persisted_ok,
		"milestones":milestones.duplicate(true),"violations":violations.duplicate(),"min_key_interval":min_key_interval}
	FileAccess.open(output+"/practice_report.json",FileAccess.WRITE).store_string(JSON.stringify(resume_report,"\t"))
	FileAccess.open(output+"/"+profiles[0]+"_M1_none_%d_practice_trace.json" % first_seed,FileAccess.WRITE).store_string(JSON.stringify({"events":events,"observations":observations},"\t"))
	if not (practice_ok and prompts_ok and credits_preserved and persisted_ok and violations.is_empty()): fail("Remaining lesson practice failed its invariants");return
	picture("practice_complete")
	nav_begin(first_seed+9100)
	await activate("테스트룸")
	var no_remaining: bool=not scene.test_menu.lesson_button.visible
	await nav_key(KEY_ESCAPE,"escape","return from the test room to mission selection")
	var returned: bool=ui_snapshot.selection
	picture("mission_return")
	for index in range(15):
		if ui_snapshot.stage_title=="스테이지 2 - 기울어진 화물": break
		await nav_key(KEY_DOWN,"down","choose the visible second mission")
	await activate("시작")
	save_nav("resume_return")
	if not returned or not no_remaining or not is_instance_valid(scene.mission_briefing) or scene.selected_stage!=1:
		fail("Practice completion could not return to a normal mission");return
	await play_briefing({"id":"M2","stage":1},first_seed,profiles[0])
	resume_report["completed_lesson_link_hidden"]=no_remaining
	resume_report["mission_selection_returned"]=returned
	resume_report["next_departed"]=not scene.practice_mode and scene.selected_stage==1 and scene.stage_phase==0 and not scene.paused and not paused
	resume_report["balance_preserved_after_return"]=scene.progress_tracker.upgrades.balance()==int(initial_records.upgrades.balance)
	FileAccess.open(output+"/resume_report.json",FileAccess.WRITE).store_string(JSON.stringify(resume_report,"\t"))
	if not resume_report.next_departed or not resume_report.balance_preserved_after_return:
		fail("Second mission departure or wallet preservation failed");return
	print("TUTORIAL_RESUME: PASS ",JSON.stringify(resume_report))
