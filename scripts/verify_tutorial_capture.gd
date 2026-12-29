extends SceneTree

# Physical capture and lesson completion are independent. These placements are
# component fixtures, separate from the keyboard-only direct-transport playtest.
var scene: Node
var checks: Array = []
var failures := 0
var output := "res://build/tutorial_capture_fix_20261023/capture"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")

func record(label: String, passed: bool) -> void:
	checks.append({"case":label,"passed":passed})
	if not passed: failures+=1
	print("TUTORIAL_CAPTURE_CASE: ",label," ",passed)

func key(code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code;event.physical_keycode=code;event.pressed=true
	root.push_input(event)
	event=event.duplicate();event.pressed=false;root.push_input(event)

func run() -> void:
	scene=load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false
	root.add_child(scene);scene.set_physics_process(false)
	for checkpoint in [[false,false,false,false],[true,false,false,false],[true,true,false,false],[true,true,true,false],[true,true,true,true]]:
		scene._start_stage(0)
		scene._set_stage_phase(scene.PHASE_RECOVERY)
		key(KEY_ENTER)
		scene.tutorial_flow.completed.assign(checkpoint+[false])
		scene.tutorial_flow.resume_lessons(scene.tutorial_flow.completed.duplicate())
		var state=scene.target_states[0]
		var body: RigidBody2D=state.body
		body.freeze=true;body.global_position=scene._get_recovery_zone_rect().get_center();body.rotation=0
		await physics_frame
		body.freeze=false
		var peak:=0.0
		var visible_capture:=false
		for tick in range(180):
			await physics_frame
			if state.recovered: break
			scene._update_target_gravity_response(1.0/60)
			scene._check_recovery(1.0/60)
			peak=maxf(peak,scene.capture_controller.stable_hold)
			scene._update_hud()
			if not state.recovered and scene.capture_controller.stable_hold>0:
				visible_capture=scene.recovery_hud.status_label.text.contains("회수 중")
		var name:=str(checkpoint)
		scene._check_failure()
		record("Inside first-stage zone advances progress: "+name,peak>0.5)
		record("Inside first-stage zone actually captures: "+name,state.recovered and scene.stage_phase==scene.PHASE_ESCAPE)
		record("Capture status replaces the lesson prompt: "+name,visible_capture)
		var preserved:=true
		for index in range(4):
			preserved=preserved and scene.tutorial_flow.completed[index]==checkpoint[index]
		record("Capture does not fake unfinished lessons: "+name,preserved and scene.tutorial_flow.completed[4]==state.recovered)
		if state.recovered:
			key(KEY_ENTER)
			scene.stage_flow.update_escape(scene.stage_flow.flight.duration, Vector2.ZERO)
			scene._physics_process(0)
			record("Exit reaches paid result and allows next mission: "+name,scene.stage_success and scene.ui_mode==scene.MODE_RESULT and scene.recovery_menu.result_primary_button.text=="다음 임무" and scene.progress_tracker.upgrades.can_start_stage(1))
			record("Only missing lessons offer optional practice: "+name,scene.recovery_menu.result_practice_button.visible==(not checkpoint.all(func(done):return done)))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	FileAccess.open(output.path_join("checks.json"),FileAccess.WRITE).store_string(JSON.stringify({"failures":failures,"checks":checks},"\t"))
	scene.queue_free();await process_frame
	print("TUTORIAL_CAPTURE: ","PASS" if failures==0 else "FAIL"," (",checks.size()," checks)")
	quit(0 if failures==0 else 1)
