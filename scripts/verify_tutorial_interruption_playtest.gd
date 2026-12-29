extends "res://scripts/verify_tutorial_resume_playtest.gd"

var retained: Array[bool]=[false,false,false,true,true]
var monotonic:=true
var missing_prompts:=true
var interrupt_checks: Array=[]
var segments: Array=[]
var audit_active:=false
var pause_world: Dictionary={}
var pause_world_kept:=true
var practice_ticks:=0
var active_ticks:=0

func policy_label() -> String:
	return "tutorial_remaining_interruptions_visible_cues_v1"

func audit() -> void:
	if not audit_active or not scene.practice_mode or scene.selected_stage!=0: return
	practice_ticks+=1
	if scene.ui_mode==scene.MODE_PLAYING and not scene.paused and not scene.stage_finished: active_ticks+=1
	for index in range(5):
		monotonic=monotonic and (not retained[index] or scene.tutorial_flow.completed[index])
		retained[index]=retained[index] or scene.tutorial_flow.completed[index]
	if scene.ui_mode==scene.MODE_PLAYING and not scene.stage_finished:
		var hint: String=scene.view_state.tutorial_hint
		if hint.length()>2 and hint[1]=="/":
			missing_prompts=missing_prompts and not scene.tutorial_flow.completed[int(hint[0])-1]

func evaluate_tick() -> void:
	super.evaluate_tick();audit()

func briefing_tick() -> void:
	await super.briefing_tick();audit()

func world() -> Dictionary:
	return {"fuel":scene.fuel,"position":scene.target.global_position,"rotation":scene.target.rotation,"credits":scene.tutorial_flow.completed.duplicate()}

func briefing_key(pressed: bool, ui_events: Array, code:=KEY_ENTER, action:="enter") -> void:
	if pressed and scene.paused and not pause_world.is_empty():
		pause_world_kept=pause_world_kept and world()==pause_world
	super.briefing_key(pressed,ui_events,code,action)

func record(label: String, value: bool) -> void:
	interrupt_checks.append({"case":label,"passed":value,"credits":scene.tutorial_flow.completed.duplicate(),"hint":scene.view_state.tutorial_hint})
	if not value: fail(label)

func last_key_elapsed() -> float:
	return ui_clock-float(nav_events.filter(func(e):return e.event=="key" and e.pressed).back().time)

func segment(label: String, until_hint: String, elapsed: float) -> void:
	# Rebuilt cargo is the same known practice object. Keep the pilot's actual
	# observation memory; discard old motion samples and unapplied decisions.
	policy.history.clear();previous_y.clear()
	held.clear();edges.clear();jobs.clear();pending={};snapshot={};events.clear();observations.clear();violations.clear()
	milestones.clear();evaluation_signature="";cue_signature=""
	time=elapsed;sample_due=time;busy_until=time;decisions=0;min_key_interval=INF
	practice_hints.clear();practice_hits.clear();practice_active=true
	var ticks:=int(round(time*60))
	while not scene.stage_finished and time<100:
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		if scene.stage_finished: break
		update_controller()
		# Only delayed visible cues select interruption times. Finish ordinary
		# scheduled releases before switching from gameplay to menu navigation.
		if not until_hint.is_empty() and str(snapshot.get("tutorial","")).begins_with(until_hint) and jobs.is_empty() and not held.values().has(true): break
	var completed_at:=time
	while not jobs.is_empty():
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		for job in jobs.duplicate():
			if time+0.000001>=float(job.at): key(job.key,job.value);jobs.erase(job)
	reset_keys(true);Input.flush_buffered_events();practice_active=false
	var report:={"id":label,"seconds":completed_at,"release_tail":time-completed_at,"hints":practice_hints.duplicate(),"hits":practice_hits.duplicate(),"credits":scene.tutorial_flow.completed.duplicate(),"violations":violations.duplicate(),"input_disagreements":disagreements.duplicate(true),"milestones":milestones.duplicate(true)}
	segments.append(report)
	FileAccess.open(output+"/"+profiles[0]+"_M1_none_%d_%s_trace.json"%[first_seed,label],FileAccess.WRITE).store_string(JSON.stringify({"events":events,"observations":observations},"\t"))
	record(label+" follows unchanged input rules",violations.is_empty() and disagreements.is_empty())
	if not until_hint.is_empty(): record(label+" reaches visible next unfinished lesson",str(snapshot.get("tutorial","")).begins_with(until_hint))

func after_result(_scenario: Dictionary) -> void:
	if not scene.stage_success or scene.tutorial_flow.completed!=[false,false,false,true,true]: fail("First mission must really earn lift and capture");return
	var original:=records()
	var path: String=scene.progress_tracker.save_path
	var bytes:=FileAccess.get_file_as_bytes(path)
	nav_begin(first_seed+9200)
	await activate("테스트룸");await activate("남은 실습")
	var elapsed:=last_key_elapsed();save_nav("interrupt_enter")
	policy=UnlockPolicy.new();policy.profile=profile.duplicate(true);policy.require_observation=true
	rng.seed=first_seed+1;audit_active=true
	await segment("observe_before_pause","2/5",elapsed)
	record("actual observation credit earned",scene.tutorial_flow.completed==[true,false,false,true,true])
	nav_begin(first_seed+9300)
	await nav_key(KEY_ESCAPE,"escape","pause after visible observation completion")
	pause_world=world();picture("paused_after_observation")
	await activate("계속")
	record("pause and resume freeze the world and retain lessons",pause_world_kept and not paused and not scene.paused and scene.tutorial_flow.completed==[true,false,false,true,true])
	pause_world={}
	await nav_key(KEY_R,"r","restart while retaining completed practice lessons")
	record("live R preserves newly completed observation",scene.tutorial_flow.completed==[true,false,false,true,true] and scene.view_state.tutorial_hint.begins_with("2/5"))
	await nav_key(KEY_ESCAPE,"escape","pause before retrying the same remaining practice")
	pause_world=world()
	await nav_key(KEY_R,"r","retry from pause with completed observation retained")
	pause_world={}
	record("paused R preserves observation and releases pause",not paused and not scene.paused and scene.tutorial_flow.completed==[true,false,false,true,true] and scene.view_state.tutorial_hint.begins_with("2/5"))
	elapsed=last_key_elapsed();save_nav("pause_and_restarts")
	picture("after_restarts")
	await segment("clockwise_before_abandon","3/5",elapsed)
	record("actual clockwise credit earned",scene.tutorial_flow.completed==[true,true,false,true,true])
	nav_begin(first_seed+9400)
	await nav_key(KEY_ESCAPE,"escape","pause before abandoning remaining practice")
	pause_world=world()
	await activate("테스트룸");pause_world={}
	record("abandoned practice still offers remaining lessons",scene.test_menu.lesson_button.visible)
	await nav_key(KEY_ESCAPE,"escape","leave the test room for mission selection")
	await activate("테스트룸");await activate("남은 실습")
	record("reentry through mission selection retains all four credits",scene.tutorial_flow.completed==[true,true,false,true,true] and scene.view_state.tutorial_hint.begins_with("3/5"))
	elapsed=last_key_elapsed();save_nav("abandon_and_reenter")
	picture("reentry_only_counterclockwise")
	await segment("counterclockwise_after_reentry","",elapsed)
	record("only the final unfinished operation completes practice",scene.stage_success and scene.tutorial_flow.missing_lessons().is_empty() and scene.recovered_count==0)
	picture("practice_complete")
	record("all earned credits retained throughout physics and UI",monotonic)
	record("only missing lessons prompted",missing_prompts)
	record("practice cannot change records wallet or saved bytes",records()==original and FileAccess.get_file_as_bytes(path)==bytes)
	nav_begin(first_seed+9500)
	await activate("테스트룸")
	record("completed practice link disappears",not scene.test_menu.lesson_button.visible)
	await nav_key(KEY_ESCAPE,"escape","return to mission selection after completed practice")
	for index in range(15):
		if ui_snapshot.stage_title=="스테이지 2 - 기울어진 화물": break
		await nav_key(KEY_DOWN,"down","choose visible second mission")
	await activate("시작");save_nav("interrupt_return")
	audit_active=false
	await play_briefing({"id":"M2","stage":1},first_seed,profiles[0])
	record("next real mission departs without additional rewards",not scene.practice_mode and scene.selected_stage==1 and scene.stage_phase==0 and not paused and scene.progress_tracker.upgrades.balance()==int(original.upgrades.balance))
	var report:={"profile":profiles[0],"rules":"1.0","seed":first_seed,"practice_rng_seed":first_seed+1,"checks":interrupt_checks,"segments":segments,"all_credits_monotonic":monotonic,"only_missing_prompts":missing_prompts,"pause_world_kept":pause_world_kept,"audited_practice_seconds":practice_ticks/60.0,"active_practice_seconds":active_ticks/60.0,"final_balance":scene.progress_tracker.upgrades.balance(),"passed":not probe_failed}
	FileAccess.open(output+"/interruption_report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("TUTORIAL_INTERRUPTION_PLAYTEST: ","PASS" if not probe_failed else "FAIL"," ",JSON.stringify(report))
