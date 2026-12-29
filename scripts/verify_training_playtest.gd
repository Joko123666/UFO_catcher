extends "res://scripts/verify_tutorial_resume_playtest.gd"

const TrainingPolicy:=preload("res://scripts/verify_training_policy.gd")
var course_milestones: Array=[]
var last_course_step:=-1

# Extended flow probes continue with the same held inputs, pending decisions,
# RNG and physics clock. Ordinary entry-only checks keep their original scope.
func continue_after_entry(_arrived_at: float, _original: Dictionary, _training_report: Dictionary) -> bool:
	return false

func configure_training_probe() -> void:
	pass

func before_first_mission_briefing() -> void:
	pass

func capture_gameplay() -> Dictionary:
	var shown:=super.capture_gameplay()
	if scene._training_active() and scene.training_course.panel.visible:
		var card=scene.training_course
		shown["training"]={"step":card.title_label.text.get_slice(" ",0).to_int(),"title":card.title_label.text,"keys":card.key_label.text,
			"waiting":card.continue_button.visible,"ready":not card.continue_button.disabled,"confirming":not card.continue_button.visible and card.feedback_label.text.begins_with("확인 ·")}
	return shown

func evaluate_tick() -> void:
	super.evaluate_tick()
	var current: int=scene.training_checkpoint
	if current!=last_course_step:
		course_milestones.append({"time":time,"checkpoint":current,"phase":scene.stage_phase,"recovered":scene.recovered_count,"fuel":scene.fuel})
		last_course_step=current

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	profile=Policy.PROFILES[profiles[0]]
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);root.add_child(scene)
	configure_training_probe()
	if DisplayServer.get_name()=="headless": scene.recovery_hud.hide();scene.recovery_hud=null
	var original:=records()
	nav_begin(first_seed+10000)
	await activate("조작 배우기 · T")
	var entered_at:=float(nav_events.filter(func(e):return e.event=="key" and e.pressed).back().time)
	time=ui_clock-entered_at;save_nav("training_enter")
	policy=TrainingPolicy.new();policy.profile=profile.duplicate(true)
	rng.seed=first_seed;save_trace=true;sample_due=time;busy_until=time
	var ticks:=int(round(time*60))
	var rendered_steps: Array=[]
	while not scene.stage_finished and time<360:
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		if not scene.stage_finished: update_controller()
		if DisplayServer.get_name()!="headless" and scene.training_course.waiting and not rendered_steps.has(scene.training_checkpoint):
			rendered_steps.append(scene.training_checkpoint);picture("training_step_%02d"%(scene.training_checkpoint+1))
	var completed_at:=time
	while not jobs.is_empty():
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		for job in jobs.duplicate():
			if time+0.000001>=float(job.at): key(job.key,job.value);jobs.erase(job)
	reset_keys(true);Input.flush_buffered_events()
	var success: bool=scene.stage_success and scene.training_course.done and scene.training_checkpoint==17 and scene.recovered_count==2
	var preserved: bool=records()==original
	FileAccess.open(output+"/"+profiles[0]+"_Training_none_%d_trace.json"%first_seed,FileAccess.WRITE).store_string(JSON.stringify({"events":events,"observations":observations},"\t"))
	var report:={"profile":profiles[0],"rules":"1.0","seed":first_seed,"seconds":completed_at,"success":success,"records_preserved":preserved,
		"milestones":course_milestones,"violations":violations,"input_disagreements":disagreements,"fuel":scene.fuel,"hull":scene.ufo_hull,"current_card":scene.training_course.title_label.text,"min_key_interval":min_key_interval,"targets":scene.target_states.map(func(state):return {"health":state.health,"recovered":state.recovered})}
	FileAccess.open(output+"/training_report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	if not success or not preserved or not violations.is_empty() or not disagreements.is_empty():
		fail("Training playtest failed: "+JSON.stringify(report));return
	picture("training_complete")
	nav_begin(first_seed+10100);await activate("임무 선택 · Enter");save_nav("training_return")
	if scene.ui_mode!=scene.MODE_STAGE_SELECT: fail("Training completion did not reach mission selection");return
	# Continue through the real first-mission start, pictures and entry signal.
	# No result, phase, pose, resources or saved skill flags are injected.
	nav_begin(first_seed+10200);await activate("시작");save_nav("first_mission_select")
	await before_first_mission_briefing()
	held.clear();edges.clear();jobs.clear();pending={};snapshot={};events.clear();observations.clear();violations.clear()
	previous_y.clear();milestones.clear();evaluation_signature="";cue_signature="";consecutive.clear();disagreements.clear()
	policy=UnlockPolicy.new();policy.profile=profile.duplicate(true)
	rng.seed=first_seed+1;sample_due=0;busy_until=0;decisions=0;min_key_interval=INF
	await play_briefing({"id":"M1","stage":0},first_seed+1,profiles[0])
	ticks=int(round(time*60))
	while scene.stage_phase==scene.PHASE_ENTRY and not scene.stage_finished and time<45:
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick();update_controller()
	var arrived_at:=time
	if await continue_after_entry(arrived_at,original,report):
		scene.queue_free();await process_frame;quit(0);return
	# Finish scheduled releases at their original times after arrival.
	while not jobs.is_empty():
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		for job in jobs.duplicate():
			if time+0.000001>=float(job.at): key(job.key,job.value);jobs.erase(job)
	reset_keys(true);Input.flush_buffered_events()
	var upgraded: bool=scene.progress_tracker.upgrades.snapshot()==original.upgrades
	var first_mission:={"arrived":scene.selected_stage==0 and not scene.practice_mode and scene.stage_phase==scene.PHASE_RECOVERY and not scene.paused and not scene.stage_finished,
		"entry_seconds":arrived_at,"no_repeated_lessons":not scene.tutorial_waiting and scene.view_state.tutorial_hint.is_empty(),"attempts":scene.stage_attempt_counts[0],
		"records_and_balance_preserved":upgraded and scene.stage_best_scores==original.scores and scene.stage_best_ranks==original.ranks and scene.stage_perfect_marks==original.perfect,
		"violations":violations.duplicate(),"input_disagreements":disagreements.duplicate(true),"fuel":scene.fuel,"hull":scene.ufo_hull}
	FileAccess.open(output+"/first_mission_report.json",FileAccess.WRITE).store_string(JSON.stringify(first_mission,"\t"))
	FileAccess.open(output+"/"+profiles[0]+"_M1_none_%d_entry_trace.json"%(first_seed+1),FileAccess.WRITE).store_string(JSON.stringify({"events":events,"observations":observations},"\t"))
	if not first_mission.arrived or not first_mission.no_repeated_lessons or first_mission.attempts!=1 or not first_mission.records_and_balance_preserved or not violations.is_empty() or not disagreements.is_empty():
		fail("First mission handoff failed: "+JSON.stringify(first_mission));return
	# Capture before freeing the world; a deferred capture after queue_free
	# would only contain the empty window.
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/first_mission_arrival.png")
	print("TRAINING_PLAYTEST: PASS ",JSON.stringify(report))
	print("TRAINING_HANDOFF: PASS ",JSON.stringify(first_mission))
	scene.queue_free();await process_frame;quit(0)
