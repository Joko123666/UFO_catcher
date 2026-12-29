extends "res://scripts/verify_ui_ux.gd"

const TransportPolicy := preload("res://scripts/verify_unlock_human_policy.gd")
const Vision := preload("res://scripts/verify_human_vision.gd")
var checks: Array = []

func check(value: bool, message: String) -> void:
	checks.append({"passed":value,"check":message})
	super.check(value,message)

func prepare_wind() -> void:
	scene._start_recovery_practice(10); scene.set_physics_process(false)
	scene.target_controller.select_index(0)
	scene.target.freeze = false
	scene.target.position = scene.capture_controller.get_recovery_zone_rect().get_center() + Vector2(180,420)
	scene.target.rotation = 0; scene.target.linear_velocity = Vector2(130,0); scene.target.angular_velocity = 0
	scene._set_selected_beam(4)
	scene._set_selected_beam(0); scene._update_hud()

func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after": output_dir = "res://build/fuel_spike_improvement_checks"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); root.add_child(scene)
	preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene)
	scene.set_physics_process(false); await settle()
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	scene._start_stage(3)
	var briefing: CanvasLayer = scene.mission_briefing
	briefing.set_process(false)
	var initial_fuel: float = scene.fuel; var initial_position: Vector2 = scene.ufo.position
	var initial_beam: int = scene.beam_loadout.selected_beam
	var attempts: int = scene.progress_tracker.stage_attempt_counts[3]
	check(briefing.required_tools == [4,5],"First lateral lesson visibly rehearses both unlocked keys")
	briefing._process(2.0); key(KEY_ENTER)
	check(scene.mission_briefing == briefing and briefing.start_button.disabled,"Time alone cannot skip unread first-use keys")
	key(KEY_3); key(KEY_4); key(KEY_4)
	check(briefing.checked_tools == [4] and not briefing.ready_to_depart(),"Wrong keys and repeated presses cannot acknowledge the other tool")
	key(KEY_5)
	check(briefing.ready_to_depart() and root.gui_get_focus_owner() == briefing.start_button,"Both actual keys enable keyboard departure")
	check(scene.fuel == initial_fuel and scene.ufo.position == initial_position and scene.progress_tracker.stage_attempt_counts[3] == attempts,"Rehearsal consumes no fuel, motion or attempts")
	for resolution in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size = resolution; await settle()
		check(root.get_visible_rect().encloses(briefing.start_button.get_global_rect()),"Departure remains visible after rehearsal at width %d" % resolution.x)
		await shot("preflight_ready_%d" % resolution.x)
	key(KEY_ENTER)
	check(not scene.paused and not paused and scene.progress_tracker.stage_attempt_counts[3] == attempts+1,"One Enter begins exactly one recorded attempt")
	check(scene.beam_loadout.selected_beam == initial_beam,"Rehearsal keys do not select a gameplay tool behind the briefing")
	scene._start_stage(3); briefing = scene.mission_briefing; briefing.set_process(false)
	check(briefing.checked_tools.is_empty(),"Restart has fresh rehearsal state")
	key(KEY_4); key(KEY_5); key(KEY_ENTER)
	check(is_instance_valid(scene.mission_briefing) and not briefing.ready_to_depart(),"Early rehearsal never bypasses the minimum picture reading time")
	key(KEY_ESCAPE)
	check(not paused and scene.ui_mode == scene.MODE_STAGE_SELECT,"Escape cancels rehearsal without leaking pause")
	scene.progress_tracker.upgrades.legacy_keys = true
	scene._start_stage(3); briefing = scene.mission_briefing; briefing.set_process(false); briefing._process(2)
	key(KEY_4); key(KEY_5)
	check(briefing.checked_tools == [4] and not briefing.ready_to_depart() and briefing.tool_labels[5].text.begins_with("6"),"Legacy keys match the ship slots in both labels and rehearsal")
	key(KEY_6)
	check(briefing.ready_to_depart() and briefing.key_slots == scene.input_router.beam_index_by_slot,"Legacy 5/6 complete rehearsal with the actual input mapping")
	key(KEY_ESCAPE)
	scene._start_stage(2); briefing = scene.mission_briefing; briefing.set_process(false); briefing._process(2)
	check(briefing.required_tools.is_empty() and briefing.ready_to_depart(),"Other briefings retain normal one-Enter departure")
	key(KEY_ESCAPE)
	check(scene.RecoveryData.STAGE_CONFIGS[6].target_types.size() == 2 and scene.RecoveryData.STAGE_CONFIGS[11].target_types.size() == 2,"New-tool introductions include one light follow-up cargo")
	prepare_wind()
	var capture = scene.capture_controller
	check(capture.wind_lift_target == 0 and scene.recovery_hud.status_label.text.contains("높이 확보"),"Actual lateral-to-lift switch shows persistent height guidance")
	var position: Vector2 = scene.target.position; var velocity: Vector2 = scene.target.linear_velocity
	var fuel: float = scene.fuel; var hull: float = scene.ufo_hull
	scene.beam_executor.clear_transfer_support(); capture.get_wind_lift_hint(0)
	check(scene.target.position == position and scene.target.linear_velocity == velocity and scene.fuel == fuel and scene.ufo_hull == hull,"Guidance changes no cargo physics, fuel or hull")
	check(scene.beam_executor.transfer_remaining == 0 and scene.field_controller.fields.is_empty(),"Guidance grants no extra support or automatic field")
	var policy := TransportPolicy.new(); policy.profile = TransportPolicy.PROFILES.learning
	policy.focus = 0; policy.observed[0] = {"mass":3.2}; policy.seen_phase = 1
	var command: Dictionary = policy.decide(Vision.capture(scene,1.0,policy.profile))
	check(policy.wind_lift_target == 0 and command.kind in ["fire","snap"],"Delayed visible instruction retains lift instead of lateral reselection")
	scene.beam_loadout.notify("정보 대상 1 위치에 맞춤"); scene._update_hud()
	command = policy.decide(Vision.capture(scene,1.2,policy.profile))
	check(policy.wind_lift_target == 0 and command.kind in ["fire","snap"],"Ordinary reaim feedback cannot interrupt the observed lift plan")
	scene.target.position.y = capture.get_recovery_zone_rect().get_center().y+280
	scene.beam_loadout.feedback = ""; scene._update_hud()
	policy.decide(Vision.capture(scene,1.5,policy.profile))
	check(capture.wind_lift_target == -1 and policy.wind_lift_target == -1,"Actual visible height ends the plan before ordinary transport resumes")
	prepare_wind(); scene._set_selected_beam(4)
	check(capture.wind_lift_target == -1,"Manual lateral choice overrides advice")
	prepare_wind(); scene._set_selected_beam(6)
	check(capture.wind_lift_target == -1,"Manual field choice overrides advice")
	prepare_wind(); scene.target_controller.select_index(1); scene._update_hud()
	check(capture.wind_lift_target == -1,"Changing cargo clears stale guidance")
	prepare_wind(); scene.target_states[0].mark_recovered(); scene._update_hud()
	check(capture.wind_lift_target == -1,"Recovered cargo cannot retain guidance or stale body access")
	prepare_wind(); scene.target_states[0].health = 0; scene._update_hud()
	check(capture.wind_lift_target == -1,"Destroyed cargo clears the plan")
	prepare_wind(); scene._set_stage_phase(2)
	check(capture.wind_lift_target == -1,"Phase transition clears guidance")
	prepare_wind(); scene._start_recovery_practice(10)
	check(capture.wind_lift_target == -1,"Restart cannot carry guidance to a reused object slot")
	scene._start_recovery_practice(9); scene._set_selected_beam(4); scene._set_selected_beam(0)
	check(capture.wind_lift_target == -1,"Other field lessons retain their existing control guidance")
	prepare_wind(); scene._set_selected_beam(6)
	var before: float = scene.fuel
	check(scene.field_controller.deploy(6,scene.target.position,scene.fuel) and is_equal_approx(before-scene.fuel,1),"Intentional slowdown keeps its original installation cost")
	prepare_wind(); await shot("wind_lift")
	scene.queue_free(); await process_frame
	FileAccess.open(output_dir+"/fuel_spike_improvement_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FUEL_SPIKE_IMPROVEMENT_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
