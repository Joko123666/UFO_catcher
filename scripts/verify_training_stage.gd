extends SceneTree

const Lessons:=preload("res://scripts/recovery/recovery_training_lessons.gd")
var scene: Node
var checks: Array=[]
var output:="res://build/training_stage_20261025/component"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")

func check(label: String, value: bool) -> void:
	checks.append({"case":label,"passed":value})
	if not value: push_error(label)

func key(code: Key, pressed:=true) -> void:
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=pressed
	Input.parse_input_event(event);Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code);key(code,false)

func shot(name: String) -> void:
	scene._update_hud()
	await process_frame;await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/"+name+".png")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene);scene.set_physics_process(false)
	var records: Dictionary=scene.progress_tracker.upgrades.snapshot().duplicate(true)
	var attempts: Array=scene.stage_attempt_counts.duplicate()
	tap(KEY_T)
	check("T opens the one-box warmup",scene._training_active() and scene.custom_stage.id=="flight_training" and scene.target_states.size()==1 and scene.training_course.lesson_id()=="first_load")
	check("training is outside the 15 campaign IDs",scene.RecoveryData.STAGE_CONFIGS.size()==15 and not scene.RecoveryData.get_stage_ids().has("flight_training"))
	tap(KEY_ENTER)
	check("early Enter cannot skip reading",scene.training_course.index==0 and scene.training_course.waiting)
	tap(KEY_F)
	check("reading blocks snap aim", is_zero_approx(scene.beam_angle) and scene.training_course.waiting)
	tap(KEY_ESCAPE)
	check("reading still allows pause", scene.paused)
	tap(KEY_ESCAPE)
	check("resume keeps reading active", not scene.paused and scene.training_course.waiting)
	var fuel: float=scene.fuel
	var position: Vector2=scene.target.position
	for tick in range(120): scene._physics_process(1.0/60)
	check("reading freezes resources and cargo",scene.fuel==fuel and scene.target.position==position and scene.target.freeze)
	await process_frame
	key(KEY_SPACE)
	key(KEY_3)
	tap(KEY_W)
	tap(KEY_ENTER)
	check("Enter starts practice without crediting the box",scene.training_checkpoint==0 and not scene.training_course.waiting)
	await physics_frame
	scene._physics_process(1.0/60)
	check("reading input cannot fire or change equipment on the first tick", scene.selected_beam == 1 and scene.beam_power_index == 1 and not scene.beam_line.visible and scene.fuel == fuel)
	key(KEY_SPACE, false)
	key(KEY_3, false)
	await process_frame
	tap(KEY_3)
	await physics_frame
	scene._physics_process(1.0/60)
	check("fresh equipment input works immediately after reading", scene.selected_beam == 3)
	await process_frame
	tap(KEY_1)
	await physics_frame
	scene._physics_process(1.0/60)
	tap(KEY_F)
	check("snap aim works after acknowledgement", not is_zero_approx(scene.beam_angle))
	await put_in_intake(0)
	scene.training_course.after_tick(1.0/60)
	check("the first intake credits the warmup",scene.recovered_count==1 and scene.training_checkpoint==1 and scene.training_course.confirming)
	scene.training_course.before_tick(1.1)
	check("the full sortie starts with two fresh targets",scene.training_course.index==1 and scene.training_course.waiting and scene.target_states.size()==2 and scene.recovered_count==0)
	for checkpoint in range(1,Lessons.LESSONS.size()):
		scene.training_checkpoint=checkpoint;scene._start_training_course()
		var course=scene.training_course
		check("resume configures correct phase %d"%checkpoint,scene.stage_phase==Lessons.LESSONS[checkpoint].phase and course.index==checkpoint and course.waiting)
		check("training has only three base beams %d"%checkpoint,scene._get_available_beams()==[1,2,3] and scene.beam_loadout.upgrades.level("ship_fuel")==0)
		course.before_tick(2.1);tap(KEY_ENTER)
		check("reading acknowledgment enables current practice %d"%checkpoint,not course.waiting and course.index==checkpoint)
		scene._set_paused(true);scene._restart_current_stage()
		check("paused retry retains checkpoint %d"%checkpoint,scene.training_checkpoint==checkpoint and scene.training_course.index==checkpoint and not paused)
		scene._set_paused(true);scene._open_test_menu()
		check("test room exposes dedicated training %d"%checkpoint,scene.test_menu.training_button.visible)
		scene.test_menu.training_requested.emit()
		check("abandon and reenter retains completed lessons %d"%checkpoint,scene.training_course.index==checkpoint and scene.training_course.waiting)
		if Lessons.LESSONS[checkpoint].has("practice_beam"):
			check("resumed rotation restores the beam named by the lesson %d"%checkpoint,scene.selected_beam==Lessons.LESSONS[checkpoint].practice_beam)
	await check_capture_order()
	scene.training_checkpoint=8;scene._start_training_course()
	scene.training_course.before_tick(2.1);tap(KEY_ENTER)
	scene.training_course.after_tick(1.0)
	check("a rotation lesson requires actual contact",scene.training_course.index==8)
	# Controlled predicate fixture: selecting another target is already covered
	# by real keyboard play. Verify the new confirmation lifetime independently.
	scene.training_checkpoint=4;scene._start_training_course()
	var confirmation=scene.training_course
	confirmation.before_tick(2.1);tap(KEY_ENTER)
	scene.target_controller.select_index(1);confirmation.pressed[KEY_TAB]=true
	confirmation.after_tick(1.0/60)
	check("confirmed action preserves its result before the next card",confirmation.confirming and confirmation.index==4 and scene.training_checkpoint==5 and scene.target.freeze)
	var confirmed_angle: float = scene.beam_angle
	tap(KEY_F)
	check("confirmation blocks snap aim", scene.beam_angle == confirmed_angle and confirmation.confirming)
	await shot("confirmation_fixture")
	tap(KEY_ENTER);confirmation.before_tick(0.5)
	check("early Enter cannot erase the visible confirmation",confirmation.confirming and confirmation.index==4)
	confirmation.before_tick(0.51)
	check("confirmation exposes next unread card without starting physics",confirmation.index==5 and confirmation.waiting and confirmation.read_seconds==0)
	check("confirmed result remains visible through the next reading card",confirmation.feedback_label.text==confirmation.last_confirmation and confirmation.feedback_label.text.begins_with("확인 ·"))
	await shot("confirmation_next_card_fixture")
	scene._restart_current_stage()
	check("restart during or after confirmation resumes the uncompleted lesson",scene.training_course.index==5)
	for resolution in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size=resolution
		for checkpoint in [0,6,14,16]:
			scene.training_checkpoint=checkpoint;scene._start_training_course();await shot("%d_lesson_%d"%[resolution.x,checkpoint+1])
			var course=scene.training_course
			check("training panel stays inside logical screen %s %d"%[resolution,checkpoint],Rect2(Vector2.ZERO,Vector2(1920,1080)).encloses(course.panel.get_global_rect()))
			for control in [course.title_label,course.key_label,course.effect_label,course.goal_label,course.feedback_label,course.fuel_label,course.continue_button]:
				check("lesson control fits %s %d %s"%[resolution,checkpoint,control.name],course.panel.get_global_rect().encloses(control.get_global_rect()))
	check("all training visits preserve campaign data",scene.stage_attempt_counts==attempts and scene.progress_tracker.upgrades.snapshot()==records)
	# A loaded, upgraded legacy save must not leak its initial beam, key order
	# or steering multiplier into the base-equipment training simulator.
	scene.progress_tracker.upgrades.legacy_keys=true
	scene.progress_tracker.upgrades.levels["ship_speed"]=3
	var legacy: Dictionary=scene.progress_tracker.upgrades.snapshot().duplicate(true)
	scene._start_training_course()
	check("legacy training starts with local up and modern key slots",scene.selected_beam==1 and scene.input_router.beam_index_by_slot==[1,2,3,4,5,0,6,7])
	check("legacy training resets steering and capture equipment locally",scene.stage_flow.steer_multiplier==1.0 and scene.capture_controller.available_beams==[1,2,3])
	check("legacy player's levels keys and balance are preserved",scene.progress_tracker.upgrades.snapshot()==legacy)
	scene.progress_tracker.upgrades.restore(records)
	scene.training_checkpoint=16;scene._start_training_course()
	scene.training_course.before_tick(2.1);tap(KEY_ENTER)
	scene._physics_process(scene.stage_flow.flight.duration)
	check("a collision cannot credit the exit lesson",scene.stage_finished and not scene.stage_success and scene.training_course.failed and scene.training_checkpoint==16)
	scene._restart_current_stage()
	scene.training_course.before_tick(2.1);tap(KEY_ENTER)
	key(KEY_D);scene._physics_process(0.5);key(KEY_D,false)
	scene._physics_process(scene.stage_flow.flight.duration - scene.stage_flow.flight.elapsed)
	check("actually dodging completes the exit checkpoint",scene.stage_success and scene.training_course.done and scene.training_checkpoint==Lessons.LESSONS.size())
	scene._start_stage(0)
	check("normal mission disposes training and loads its own route",not is_instance_valid(scene.training_course) and not scene.practice_mode and not scene.stage_flow.training and scene.stage_flow.flight_route.label=="회수장 표지")
	check("normal mission remains locked to original equipment",scene._get_available_beams()==[1,2,3] and scene.stage_attempt_counts[0]==attempts[0]+1)
	scene._set_stage_phase(scene.PHASE_RECOVERY);scene._update_hud()
	check("mastered training avoids repeated first-mission lessons",scene.training_mastered and not scene.tutorial_waiting and scene.view_state.tutorial_hint.is_empty() and not scene.target.freeze)
	await shot("first_mission_arrival_fixture")
	scene.view_state.tutorial_result=true;scene._open_test_menu()
	check("stale legacy result cannot offer repeated practice after mastery",not scene.test_menu.lesson_button.visible)
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	var standalone=load("res://scenes/tutorial_stage.tscn").instantiate()
	standalone.set_meta("test_mode",true);root.add_child(standalone);standalone.set_physics_process(false)
	check("tutorial scene boots directly as a playable world",standalone._training_active() and standalone.custom_stage.id=="flight_training" and standalone.target_states.size()==1)
	check("standalone scene starts with the first box",standalone.training_course.index==0 and standalone.training_course.waiting and standalone.training_course.lesson_id()=="first_load")
	check("standalone training does not claim campaign attempts",standalone.stage_attempt_counts.all(func(count):return count==0))
	standalone._start_stage(0);standalone._set_stage_phase(standalone.PHASE_RECOVERY)
	check("untrained players retain optional first-mission learning",not standalone.training_mastered and standalone.tutorial_waiting)
	standalone.queue_free()
	var failures: Array=checks.filter(func(c):return not c.passed)
	FileAccess.open(output+"/checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("TRAINING_STAGE_CHECKS: ","PASS" if failures.is_empty() else "FAIL"," (",checks.size()," checks)")
	scene.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)


func check_capture_order() -> void:
	# The intake uses its actual bounds, speed and stability checks. Placement
	# isolates the premature capture case from transport difficulty.
	scene.training_checkpoint = 3
	scene._start_training_course()
	scene.training_course.before_tick(2.1)
	tap(KEY_ENTER)
	for index in range(2):
		await put_in_intake(index)
		var body: RigidBody2D = scene.target_states[index].body
		check("premature intake returns box %d to practice without credit"%index,
			scene.training_course.early_capture_notice > 0.0 and body.position == scene.custom_stage.target_spawns[index] and not scene.target_states[index].recovered)
	check("early intake keeps both targets and the current recovery lesson",
		scene.stage_phase == scene.PHASE_RECOVERY and scene.recovered_count == 0 and scene.training_course.lesson_id() == "aim" and scene.target_states.all(func(state): return state.is_available()))
	scene.training_checkpoint = 14
	scene._start_training_course()
	scene.training_course.before_tick(2.1)
	tap(KEY_ENTER)
	for index in range(2):
		await put_in_intake(index)
	check("actual capture lesson credits both boxes before leaving recovery",scene.recovered_count==2 and scene.stage_phase==scene.PHASE_RECOVERY)
	scene.training_course.after_tick(1.0/60)
	check("cargo acknowledgement precedes the escape phase",scene.training_course.confirming and scene.training_checkpoint==15 and scene.stage_phase==scene.PHASE_RECOVERY)
	scene.training_course.before_tick(1.1)
	check("escape steering starts with the acknowledged load",scene.stage_phase==scene.PHASE_ESCAPE and scene.recovered_count==2 and scene.training_course.lesson_id()=="escape_steer")

	scene.training_checkpoint = 14
	scene._start_training_course()
	scene.training_course.before_tick(2.1)
	tap(KEY_ENTER)
	await put_in_intake(0)
	await put_in_intake(1)
	scene.fuel = 0.0
	scene._physics_process(1.0 / 60.0)
	check("fatal final capture keeps the credit and offers continuation", scene.training_course.failed and scene.training_checkpoint == 15 and scene.training_course.continue_button.text.begins_with("다음 실습 이어가기"))
	check("failed course blocks controls", not scene.training_course.accepts_controls())
	tap(KEY_ENTER)
	check("continuation opens the advertised escape practice", scene.training_course.lesson_id() == "escape_steer" and scene.training_course.waiting)


func put_in_intake(index: int) -> void:
	var body: RigidBody2D = scene.target_states[index].body
	body.freeze = true
	body.global_position = scene._get_recovery_zone_rect().get_center()
	body.rotation = 0.0
	await physics_frame
	body.freeze = false
	scene._check_recovery(scene.RECOVERY_STABLE_DURATION + 0.01)
