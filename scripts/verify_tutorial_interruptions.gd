extends SceneTree

# State fixtures exercise every partial combination; human input is verified in
# the separate interruption playtest, never inferred from these injected flags.
var scene: Node
var checks: Array=[]
var output:="res://build/tutorial_resume_interruptions_20261024/component"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")

func check(label: String, value: bool) -> void:
	checks.append({"case":label,"passed":value})

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene=load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false
	root.add_child(scene);scene.set_physics_process(false)
	for mask in range(7):
		var original: Array[bool]=[false,false,false,true,true]
		var earned: Array[bool]=[bool(mask&1),bool(mask&2),bool(mask&4),true,true]
		scene._start_stage(0)
		scene.tutorial_flow.resume_lessons(original)
		scene.view_state.tutorial_result=true
		scene._start_tutorial_practice()
		scene.tutorial_flow.resume_lessons(earned)
		scene._update_hud()
		var fuel: float=scene.fuel
		var position: Vector2=scene.target.global_position
		scene._set_paused(true)
		for tick in range(12): await physics_frame
		check("pause preserves world and lessons %d"%mask,scene.paused and scene.fuel==fuel and scene.target.global_position==position and scene.tutorial_flow.completed==earned)
		scene._set_paused(false)
		check("resume preserves lessons %d"%mask,not paused and scene.tutorial_flow.completed==earned)
		scene._restart_current_stage()
		check("direct restart keeps newly earned lessons %d"%mask,scene.tutorial_flow.completed==earned)
		check("direct restart guides first missing lesson %d"%mask,scene.tutorial_flow.step==earned.find(false) and scene.view_state.tutorial_hint.begins_with("%d/5"%(earned.find(false)+1)))
		# Restore the fixture independently so a failing restart cannot mask a
		# different result in the paused restart or abandonment branch.
		scene.tutorial_flow.resume_lessons(earned)
		scene._set_paused(true)
		scene._restart_current_stage()
		check("paused restart unpauses and keeps lessons %d"%mask,not paused and not scene.paused and scene.tutorial_flow.completed==earned)
		scene.tutorial_flow.resume_lessons(earned)
		scene._set_paused(true)
		scene._request_ui_mode(scene.RecoveryData.MODE_TEST_MENU)
		check("abandonment exposes remaining practice %d"%mask,not paused and scene.test_menu.lesson_button.visible)
		scene.test_menu.closed.emit()
		scene._open_test_menu()
		check("mission menu detour preserves remaining entry %d"%mask,scene.test_menu.lesson_button.visible)
		scene.test_menu.lesson_requested.emit()
		check("reentry keeps lessons and skips completed %d"%mask,scene.tutorial_flow.completed==earned and scene.tutorial_flow.step==earned.find(false))
		scene._start_stage(0)
		check("fresh real mission resets its own lessons %d"%mask,scene.tutorial_flow.completed==[false,false,false,false,false] and not scene.practice_mode)
	await check_briefing_detours()
	check_completed_retry()
	var failures:=checks.filter(func(c):return not c.passed)
	FileAccess.open(output+"/checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("TUTORIAL_INTERRUPTION_CHECKS: ","PASS" if failures.is_empty() else "FAIL"," (",checks.size()," checks, ",failures.size()," failures)")
	for failure in failures: print("FAILED: ",failure.case)
	scene.queue_free();await process_frame
	quit(0 if failures.is_empty() else 1)


func check_briefing_detours() -> void:
	var earned: Array[bool] = [true,false,false,true,true]
	var original: Array[bool] = [false,false,false,true,true]
	scene.tutorial_flow.resume_lessons(original)
	scene._finish_stage(true, "Lesson fixture")
	scene._open_test_menu()
	scene.test_menu.lesson_requested.emit()
	scene.tutorial_flow.resume_lessons(earned)
	scene._set_paused(true)
	scene.recovery_menu.pause_return_button.pressed.emit()
	scene.test_menu.closed.emit()
	var attempts: Array = scene.stage_attempt_counts.duplicate()
	scene.mission_briefing_enabled = true
	for index in [1, 0]:
		scene._start_stage(index)
		check("briefing opened %d" % index, is_instance_valid(scene.mission_briefing))
		if index == 0:
			scene.progress_tracker.save_path = output + "/missing/records.cfg"
			scene._depart_after_briefing()
			check("failed departure keeps briefing", scene.briefing_pending_attempt and scene.progress_tracker.save_error != OK)
			scene.progress_tracker.save_path = ""
		var cancel := InputEventKey.new()
		cancel.keycode = KEY_ESCAPE
		cancel.pressed = true
		scene._input(cancel)
		await process_frame
		check("cancel leaves attempts unchanged %d" % index, scene.ui_mode == scene.MODE_STAGE_SELECT and scene.stage_attempt_counts == attempts)
		scene._open_test_menu()
		check("cancel preserves unfinished entry %d" % index, scene.test_menu.lesson_button.visible)
		scene.test_menu.closed.emit()
	scene._start_recovery_practice(0)
	scene._finish_stage(false, "Unrelated practice")
	check("ordinary practice has no lesson report", not scene.view_state.tutorial_result and scene.view_state.tutorial_missing.is_empty())
	scene._open_test_menu()
	scene.test_menu.lesson_requested.emit()
	check("only both turns still missing", scene.tutorial_flow.completed == earned and scene.tutorial_step == 1 and scene.selected_beam == 3)
	scene._set_paused(true)
	scene.recovery_menu.pause_return_button.pressed.emit()
	scene.test_menu.closed.emit()
	scene._start_stage(0)
	scene._depart_after_briefing()
	check("confirmed new mission resets session credits", scene.practice_checkpoint.is_empty() and not scene.tutorial_flow.completed.has(true) and not scene.briefing_pending_attempt)


func check_completed_retry() -> void:
	var attempts: Array = scene.stage_attempt_counts.duplicate()
	var wallet: Dictionary = scene.progress_tracker.upgrades.snapshot()
	scene.training_checkpoint = 4
	var partial: Array[bool] = [true, true, true, true, false]
	scene.tutorial_flow.resume_lessons(partial)
	scene._start_tutorial_practice()
	for keyboard in [true, false]:
		scene.tutorial_flow.resume_lessons(partial)
		scene._complete_recovery(0)
		scene._check_failure()
		check("5/5 reaches practice result", scene.stage_success and scene.ui_mode == scene.MODE_RESULT and not scene.practice_checkpoint.has(false))
		if keyboard:
			var retry := InputEventKey.new()
			retry.keycode = KEY_R
			retry.pressed = true
			scene._input(retry)
		else:
			scene.recovery_menu.result_retry_button.pressed.emit()
		scene._physics_process(1.0 / 60.0)
		check("completed retry stays playable after first tick", scene.ui_mode == scene.MODE_PLAYING and not scene.stage_finished and scene.recovered_count == 0)
		check("completed retry starts with observation", not scene.tutorial_flow.completed.has(true) and scene.view_state.tutorial_hint.begins_with("1/5") and scene.selected_beam == 1)
	check("drill retry leaves campaign and dedicated course alone", scene.training_checkpoint == 4 and scene.stage_attempt_counts == attempts and scene.progress_tracker.upgrades.snapshot() == wallet)
