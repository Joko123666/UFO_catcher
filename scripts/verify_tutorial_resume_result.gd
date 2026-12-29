extends SceneTree

var failures:=0
var checks: Array=[]
var output:="res://build/tutorial_resume_20261024/result_checks"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	call_deferred("run")

func check(label: String, ok: bool) -> void:
	checks.append({"case":label,"passed":ok})
	if not ok: failures+=1;push_error(label)

func shot(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/"+name+".png")

func run() -> void:
	var scene: Node=load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false
	root.add_child(scene);scene.set_physics_process(false)
	# Presentation fixtures only; actual completion is tested with paced keys.
	scene._start_stage(0,true);scene.tutorial_flow.completed.fill(true)
	scene._finish_stage(true,"실습 완료")
	check("Lesson result reports 5/5 without a misleading new capture count",scene.recovery_menu.result_summary_label.text.is_empty() and scene.recovery_menu.result_full_details.contains("학습 완료 · 5/5"))
	check("Lesson result keeps keyboard return action",scene.recovery_menu.result_primary_button.text=="테스트룸" and scene.recovery_menu.result_primary_button.has_focus())
	await shot("lesson_complete")
	scene._start_recovery_practice(0);scene._finish_stage(false,"UI fixture")
	check("Recovery practice still shows its own capture count",scene.recovery_menu.result_summary_label.text.contains("회수 0/1"))
	await shot("recovery_practice")
	scene._start_test_stage([{"type":28}],{"objects":true,"terrain":false,"wind":false});scene._finish_stage(false,"UI fixture")
	check("Sandbox still shows its own capture count",scene.recovery_menu.result_summary_label.text.contains("회수 0/1"))
	scene._start_stage(0);scene._finish_stage(true,"UI fixture")
	check("Normal mission still shows its settlement",scene.recovery_menu.result_summary_label.text.contains("정산 +"))
	FileAccess.open(output+"/checks.json",FileAccess.WRITE).store_string(JSON.stringify({"failures":failures,"checks":checks},"\t"))
	scene.queue_free();await process_frame
	print("TUTORIAL_RESUME_RESULT: ","PASS" if failures==0 else "FAIL"," (",checks.size()," checks)")
	quit(0 if failures==0 else 1)
