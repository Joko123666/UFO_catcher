extends SceneTree

const Policy := preload("res://scripts/verify_unlock_human_policy.gd")
const Vision := preload("res://scripts/verify_human_vision.gd")
var output := "res://build/slow_cancel_recovery_checks"
var checks: Array = []
var failures := 0
var scene: Node
var diagnostics: Dictionary = {}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok: failures += 1; push_error(label)

func prepare(stage := 9) -> void:
	scene._start_recovery_practice(stage); scene.set_physics_process(false)
	scene.target_controller.select_index(0)
	var body: RigidBody2D = scene.target
	body.freeze = false; body.position = scene.capture_controller.get_recovery_zone_rect().get_center()+Vector2(280,470)
	body.rotation = deg_to_rad(35); body.linear_velocity = Vector2(160,180); body.angular_velocity = 0
	scene._set_selected_beam(6); scene._arm_field_target(); scene._update_hud()

func cancel() -> void:
	scene._set_selected_beam(0); scene._update_hud()

func run() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); scene.mission_briefing_enabled = false; root.add_child(scene); scene.set_physics_process(false)
	prepare()
	var capture = scene.capture_controller
	var body: RigidBody2D = scene.target
	check(scene.recovery_hud.status_label.text.begins_with("상승 먼저"),"Actual low-field HUD first explains why to cancel")
	var policy := Policy.new(); policy.profile = Policy.PROFILES.deliberate
	policy.focus = 0; policy.observed[0] = {"mass":3.2}; policy.seen_phase = 1; policy.seen_lesson = ""; policy.preparing_field = 6
	var shown := Vision.capture(scene,1.0,policy.profile)
	var command: Dictionary = policy.decide(shown)
	check(command.kind == "beam" and command.beam == 0,"Delayed policy chooses lift from the displayed cancellation advice")
	var position: Vector2 = body.position; var velocity: Vector2 = body.linear_velocity
	var fuel: float = scene.fuel; var hull: float = scene.ufo_hull
	scene.beam_executor.clear_transfer_support()
	cancel(); policy.applied(command)
	check(capture.slow_recovery_target == 0 and scene.recovery_hud.status_label.text.begins_with("상승 복구"),"Actual field-to-lift switch retains the recovery instruction")
	check(body.position == position and body.linear_velocity == velocity and scene.fuel == fuel and scene.ufo_hull == hull,"Recovery advice never moves cargo or grants fuel/hull")
	check(scene.beam_executor.transfer_remaining == 0 and scene.beam_executor.rotation_remaining == 0,"Cancelling a field grants no new support reserve")
	capture.check_recovery(-1,1.0/60.0); scene._update_hud()
	check(scene.recovery_hud.status_label.text.begins_with("상승 복구"),"Ordinary intake progress resets cannot erase unfinished lift advice")
	body.position.y = capture.get_recovery_zone_rect().get_center().y+400
	scene.beam_loadout.notify("정보 대상 1 위치에 맞춤"); scene._update_hud()
	shown = Vision.capture(scene,1.4,policy.profile)
	check(not str(shown.status_text).contains("상승 복구"),"Ordinary F feedback remains visible instead of being hidden by advice")
	command = policy.decide(shown)
	diagnostics["feedback"] = {"command":command,"hint":shown.status_text,"advice_target":capture.slow_recovery_target,"policy_target":policy.recovery_lift_target}
	check(command.kind in ["fire","snap"] and policy.recovery_lift_target == 0,"Known recovery plan survives F feedback and premature lateral prediction")
	body.position.y = capture.get_recovery_zone_rect().get_center().y+351
	check(not capture.get_slow_recovery_hint(0).is_empty(),"Advice persists until actual cargo height reaches the return band")
	body.position.y = capture.get_recovery_zone_rect().get_center().y+330
	scene.beam_loadout.feedback = ""; scene._update_hud(); shown = Vision.capture(scene,1.8,policy.profile)
	command = policy.decide(shown)
	diagnostics["recovered_height"] = {"command":command,"hint":shown.status_text,"advice_target":capture.slow_recovery_target,"policy_target":policy.recovery_lift_target,"position":shown.objects,"goal":shown.goal,"beam":shown.beam}
	check(capture.slow_recovery_target == -1 and policy.recovery_lift_target == -1 and command.kind == "beam" and command.beam in [4,7],"Recovered visible height returns to ordinary transport or available field planning")
	prepare(); cancel(); scene._set_selected_beam(4)
	check(capture.slow_recovery_target == -1,"Manual lateral selection overrides recovery advice")
	prepare(); scene._set_selected_beam(0); scene._set_selected_beam(6)
	check(capture.slow_recovery_target == -1,"Manual field reselection overrides recovery advice")
	prepare(); cancel(); scene._set_stage_phase(2)
	check(capture.slow_recovery_target == -1,"Phase change clears advisory context")
	prepare(); cancel(); scene._start_recovery_practice(9)
	check(capture.slow_recovery_target == -1,"Rebuilding a stage cannot transfer advice to a reused object slot")
	prepare(10); cancel(); scene.target_controller.select_index(1); scene._update_hud()
	check(capture.slow_recovery_target == -1,"Changing information target clears the previous cargo advice")
	prepare(); cancel(); scene.target_states[0].mark_recovered(); scene._update_hud()
	check(capture.slow_recovery_target == -1,"Recovered cargo clears advisory context without stale body access")
	prepare(); cancel(); scene.target_states[0].health = 0; scene._update_hud()
	check(capture.slow_recovery_target == -1,"Destroyed cargo cannot retain recovery advice")
	prepare(); scene.field_target_index = -1; cancel()
	check(capture.slow_recovery_target == -1,"Free placement does not start cargo recovery advice")
	prepare(); body = scene.target
	check(scene.field_controller.deploy(6,body.position,scene.fuel),"Intentional low placement remains available at normal fuel cost")
	cancel()
	check(capture.slow_recovery_target == -1,"Returning after an actual installation is not treated as cancellation")
	prepare(); body = scene.target; body.position.y = capture.get_recovery_zone_rect().get_center().y+240
	scene._arm_field_target(); scene._update_hud()
	check(not scene.recovery_hud.status_label.text.contains("상승 먼저") and not scene.recovery_hud.status_label.text.contains("생략") and scene._get_field_preview().valid,"Useful nearby tilted-field preparation keeps its installation cue")
	cancel()
	check(capture.slow_recovery_target == -1,"Useful nearby field preparation never forces a recovery detour")
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		prepare(); cancel()
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/recovery_lift.png")
	scene.queue_free(); await process_frame
	FileAccess.open(output+"/slow_cancel_recovery_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"diagnostics":diagnostics},"\t"))
	print("SLOW_CANCEL_RECOVERY_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
