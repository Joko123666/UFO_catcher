extends "res://scripts/verify_training_playtest.gd"

const Economy:=preload("res://scripts/recovery/recovery_economy.gd")
var arrival_time:=-1.0
var capture_time:=-1.0
var escape_time:=-1.0
var first_stage_hints: Array=[]
var initial_save:=PackedByteArray()
var training_save_unchanged:=true
var contact_lines: Array=[]
var contact_completed:=false

func configure_training_probe() -> void:
	scene.event_hooks_in_tests=true
	scene.progress_tracker.save_path=output+"/isolated_records.cfg"
	scene.progress_tracker.save_records()
	initial_save=FileAccess.get_file_as_bytes(scene.progress_tracker.save_path)

func before_first_mission_briefing() -> void:
	nav_begin(first_seed+10250)
	if not ui_snapshot.get("event_visible",false): fail("Real first-contact dialogue was not shown");return
	for index in range(4):
		if not ui_snapshot.get("event_visible",false): break
		contact_lines.append(ui_snapshot.event_text)
		await nav_key(KEY_ENTER,"enter","read the visible control message and continue")
	save_nav("first_contact")
	contact_completed=contact_lines.size()==2 and not scene.event_flow.is_active() and scene.progress_tracker.is_event_seen("first_contact") and is_instance_valid(scene.mission_briefing)
	if not contact_completed: fail("First-contact dialogue did not resume real mission preparation")

func run() -> void:
	await super.run()
	if probe_failed: quit(1)

func capture_briefing() -> Dictionary:
	var shown:=super.capture_briefing()
	shown["summary"]=scene.recovery_menu.result_summary_label.text if scene.recovery_menu.result_panel.is_visible_in_tree() else ""
	var player=scene.event_flow.player
	shown["event_visible"]=is_instance_valid(player) and player.ui.is_visible_in_tree()
	shown["event_text"]=player.text_label.text if shown.event_visible else ""
	shown["event_counter"]=player.counter.text if shown.event_visible else ""
	return shown

func evaluate_tick() -> void:
	super.evaluate_tick()
	if scene._training_active() and scene.training_course.done:
		training_save_unchanged=training_save_unchanged and not initial_save.is_empty() and FileAccess.get_file_as_bytes(scene.progress_tracker.save_path)==initial_save
	if arrival_time<0 or scene.practice_mode or scene.selected_stage!=0: return
	if capture_time<0 and scene.recovered_count>0: capture_time=time
	if escape_time<0 and scene.stage_phase==scene.PHASE_ESCAPE:
		escape_time=time;picture("first_mission_escape")
	if scene.ui_mode==scene.MODE_PLAYING and not scene.stage_finished:
		var shown: String=preload("res://scripts/recovery/recovery_ui_guidance.gd").resolve(scene.view_state).text
		if not first_stage_hints.has(shown): first_stage_hints.append(shown)

func continue_after_entry(arrived_at: float, original: Dictionary, training_report: Dictionary) -> bool:
	arrival_time=arrived_at
	if scene.tutorial_waiting or not scene.training_mastered or not training_save_unchanged or records()!=original.merged({"attempts":scene.stage_attempt_counts.duplicate(),"last":0,"played":true},true):
		fail("Training-to-first-mission state was not preserved");return true
	var ticks:=int(round(time*60))
	while not scene.stage_finished and time<150:
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		if not scene.stage_finished: update_controller()
	var result_at:=time
	while not jobs.is_empty():
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		for job in jobs.duplicate():
			if time+0.000001>=float(job.at): key(job.key,job.value);jobs.erase(job)
	reset_keys(true);Input.flush_buffered_events()
	var targets: Array=scene.target_states.map(func(s):return {"recovered":s.recovered,"health":s.health,"max_health":s.max_health})
	var settlement: Dictionary=scene.progress_tracker.last_settlement.duplicate(true)
	var before_exit_records:=records()
	var cleared: bool=scene.stage_success and scene.ui_mode==scene.MODE_RESULT and scene.recovered_count==1
	var record_path: String=scene.progress_tracker.save_path
	var saved_bytes:=FileAccess.get_file_as_bytes(record_path) if FileAccess.file_exists(record_path) else PackedByteArray()
	var mission:={"rules":"1.0","profile":profiles[0],"seed":first_seed+1,"entry_seconds":arrived_at,"capture_seconds":capture_time,"escape_seconds":escape_time,
		"result_seconds":result_at,"release_tail":time-result_at,"success":cleared,"targets":targets,"fuel":scene.fuel,"hull":scene.ufo_hull,
		"escape_integrity":scene.escape_cargo_integrity,"settlement":settlement,"records":before_exit_records,"hints":first_stage_hints,
		"violations":violations.duplicate(),"input_disagreements":disagreements.duplicate(true),"min_key_interval":min_key_interval}
	FileAccess.open(output+"/first_mission_complete.json",FileAccess.WRITE).store_string(JSON.stringify(mission,"\t"))
	FileAccess.open(output+"/"+profiles[0]+"_M1_none_%d_complete_trace.json"%(first_seed+1),FileAccess.WRITE).store_string(JSON.stringify({"events":events,"observations":observations},"\t"))
	if not cleared or not violations.is_empty() or not disagreements.is_empty(): fail("First mission full flow failed: "+JSON.stringify(mission));return true
	var expected: Dictionary=Economy.settlement(scene.RecoveryData.STAGE_CONFIGS[0].id,true,1,scene._get_target_recovered_flags(),scene._get_target_health_values(),scene._get_target_max_health_values(),scene.escape_cargo_integrity,true)
	var payment_ok: bool=settlement.status=="paid" and settlement.amount==expected.amount and scene.progress_tracker.upgrades.balance()==int(original.upgrades.balance)+int(expected.amount) and scene.stage_attempt_counts[0]==1 and scene.stage_best_scores[0]>=0
	if not payment_ok or saved_bytes.is_empty(): fail("Actual settlement or isolated save failed");return true
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/first_mission_result.png")
	# Reading and selecting the real result use ordinary S/C/H and Q. Reward
	# state must remain identical while the completed screen is revisited/read.
	nav_begin(first_seed+10300)
	await activate("다음 임무");save_nav("first_result_next")
	if scene.selected_stage!=1 or not is_instance_valid(scene.mission_briefing) or not paused:
		fail("Result could not open the second mission briefing");return true
	var repeat_payment_free: bool=scene.progress_tracker.upgrades.snapshot()==before_exit_records.upgrades and FileAccess.get_file_as_bytes(record_path)==saved_bytes
	held.clear();edges.clear();jobs.clear();pending={};snapshot={};events.clear();observations.clear();violations.clear();previous_y.clear();milestones.clear();evaluation_signature="";cue_signature="";consecutive.clear();disagreements.clear()
	policy=UnlockPolicy.new();policy.profile=profile.duplicate(true)
	rng.seed=first_seed+2;sample_due=0;busy_until=0;decisions=0;min_key_interval=INF
	await play_briefing({"id":"M2","stage":1},first_seed+2,profiles[0])
	ticks=int(round(time*60))
	while scene.stage_phase==scene.PHASE_ENTRY and not scene.stage_finished and time<45:
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick();update_controller()
	var second_arrived:=time
	while not jobs.is_empty():
		await physics_frame;ticks+=1;time=ticks/60.0;evaluate_tick()
		for job in jobs.duplicate():
			if time+0.000001>=float(job.at): key(job.key,job.value);jobs.erase(job)
	reset_keys(true);Input.flush_buffered_events()
	var saved:=ConfigFile.new();var save_ok:=saved.load(record_path)==OK
	var second:={"arrived":scene.selected_stage==1 and scene.stage_phase==scene.PHASE_RECOVERY and not scene.practice_mode and not scene.paused and not scene.stage_finished,
		"entry_seconds":second_arrived,"attempts":scene.stage_attempt_counts.duplicate(),"balance":scene.progress_tracker.upgrades.balance(),"no_duplicate_payment":repeat_payment_free and scene.progress_tracker.upgrades.snapshot()==before_exit_records.upgrades,
		"first_records_preserved":scene.stage_best_scores==before_exit_records.scores and scene.stage_best_ranks==before_exit_records.ranks and scene.stage_perfect_marks==before_exit_records.perfect,
		"save_readable":save_ok,"violations":violations.duplicate(),"input_disagreements":disagreements.duplicate(true)}
	FileAccess.open(output+"/second_mission_entry.json",FileAccess.WRITE).store_string(JSON.stringify(second,"\t"))
	FileAccess.open(output+"/"+profiles[0]+"_M2_none_%d_entry_trace.json"%(first_seed+2),FileAccess.WRITE).store_string(JSON.stringify({"events":events,"observations":observations},"\t"))
	if not second.arrived or not second.no_duplicate_payment or not second.first_records_preserved or not second.save_readable or scene.stage_attempt_counts[1]!=1 or not violations.is_empty() or not disagreements.is_empty():
		fail("Second mission continuation failed: "+JSON.stringify(second));return true
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/second_mission_arrival.png")
	FileAccess.open(output+"/continuous_flow.json",FileAccess.WRITE).store_string(JSON.stringify({"training":training_report,"training_save_unchanged":training_save_unchanged,"first_contact":{"completed":contact_completed,"lines":contact_lines},"mission_one":mission,"payment_ok":payment_ok,"mission_two":second,"passed":true},"\t"))
	print("TRAINING_CAMPAIGN_FLOW: PASS ",JSON.stringify({"profile":profiles[0],"training_seconds":training_report.seconds,"mission_one_seconds":result_at,"settlement":settlement,"mission_two":second}))
	return true
