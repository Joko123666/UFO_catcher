extends SceneTree
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Policy := preload("res://scripts/verify_selective_slowdown_policy.gd")
const Vision := preload("res://scripts/verify_human_vision.gd")
const Guidance := preload("res://scripts/recovery/recovery_ui_guidance.gd")
var scene: Node
var checks: Array=[]
var failures:=0
var output:="res://build/stage4_selective_slowdown_20261014/checks"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok: failures+=1;push_error(label)
func prepare() -> void:
	scene._start_recovery_practice(10);scene.set_physics_process(false)
	scene.target_controller.select_index(0)
	var body: RigidBody2D=scene.target
	body.freeze=false;body.position=Vector2(552,380);body.rotation=0;body.linear_velocity=Vector2.ZERO;body.angular_velocity=0
	scene.capture_controller.reset_progress()
func screenshot(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	scene._update_hud()
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/"+label+".png")
func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene)
	prepare();await physics_frame
	var capture=scene.capture_controller
	var body: RigidBody2D=scene.target
	body.position=Vector2(552,380);body.linear_velocity=Vector2(0,-240);body.angular_velocity=0
	check(capture.get_selective_slowdown_hint(0).is_empty(),"Straight rising motion alone does not recommend a field")
	body.linear_velocity=Vector2(-220,0)
	check(capture.get_selective_slowdown_hint(0).is_empty(),"Clear automatic lateral braking lane does not duplicate a field recommendation")
	body.position=Vector2(300,200)
	check(capture.get_selective_slowdown_hint(0).contains("좌우 흔들림"),"Fast lateral drift outside the intake lane offers optional slowdown")
	body.position=Vector2(552,380);body.linear_velocity=Vector2.ZERO;body.angular_velocity=2.8
	check(capture.get_selective_slowdown_hint(0).contains("회전 흔들림"),"Remaining rotation offers slowdown before intake")
	check(capture.get_selective_slowdown_hint(0,true).contains("감속 중"),"Existing field contact tells the player to wait instead of installing again")
	body.position=Vector2(552,550)
	check(capture.get_selective_slowdown_hint(0).contains("회전 흔들림"),"Spin advice is available before entering the automatic intake lane")
	body.position=Vector2(552,179);body.angular_velocity=1.5;body.linear_velocity=Vector2.ZERO
	check(capture.get_selective_slowdown_hint(0).is_empty(),"Safe enclosed cargo prioritizes ordinary stable intake")
	body.freeze=true
	check(capture.get_selective_slowdown_hint(0).is_empty(),"Frozen cargo is excluded")
	body.freeze=false;scene.target_states[0].health=0
	check(capture.get_selective_slowdown_hint(0).is_empty(),"Destroyed cargo is excluded")
	scene.target_states[0].health=scene.target_states[0].max_health;scene.target_states[0].mark_recovered()
	check(capture.get_selective_slowdown_hint(0).is_empty(),"Recovered cargo is excluded")
	prepare();body=scene.target;body.angular_velocity=0;body.linear_velocity=Vector2.ZERO;body.position=Vector2(552,380)
	scene._set_selected_beam(6);scene._update_hud()
	check(scene._get_field_preview().valid,"Stable target remains manually installable")
	check(not scene.recovery_hud.status_label.text.contains("흔들림"),"Stable armed field does not show a slowdown recommendation")
	var fuel: float=scene.fuel
	var press:=InputEventKey.new();press.keycode=KEY_SPACE;press.physical_keycode=KEY_SPACE;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	await physics_frame;scene._handle_field(1.0/60)
	check(scene.field_controller.fields.has(6),"Actual Space still installs intentionally without a recommendation")
	press.pressed=false;Input.parse_input_event(press);Input.flush_buffered_events()
	check(is_equal_approx(scene.fuel,fuel-1),"Intentional installation keeps its normal single cost")
	scene._clear_fields();scene._arm_field_target();body.angular_velocity=2.8;scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("회전 흔들림"),"Actual field-mode HUD shows the rotation recommendation")
	var shown: Dictionary=Vision.capture(scene,0,Policy.PROFILES.learning)
	check(str(shown.status_text)==scene.recovery_hud.status_label.text and str(shown.status_text).contains("흔들림 · 7"),"Headless presentation text equals the actual displayed HUD cue")
	check(not shown.has("velocity") and not shown.has("angular_velocity"),"No exact velocity or angular velocity crosses the vision boundary")
	var p:=Policy.new();p.profile=Policy.PROFILES.learning;p.focus=0;p.observed[0]={"mass":3.2};p.seen_phase=1;p.seen_lesson="";p.held={}
	var unchanged:=shown.duplicate(true)
	var command: Dictionary=p.decide(shown)
	check(command.kind=="install","Visible unstable armed field yields a planned install request")
	check(shown==unchanged,"Policy does not alter the visible snapshot")
	var hidden_cue:=shown.duplicate(true);hidden_cue.status_text="Space 한 번 · 이동·회전 제동"
	check(p.decide(hidden_cue).kind!="install","An internal capture hint cannot substitute for an actually displayed recommendation")
	body.angular_velocity=0;scene._update_hud();shown=Vision.capture(scene,0.3,p.profile)
	command=p.decide(shown)
	check(command.kind!="install","Recommendation clearing during setup cancels the pending installation")
	body.angular_velocity=2.8;scene._update_hud();await screenshot("stage4_rotation_advice")
	body.angular_velocity=0;body.linear_velocity=Vector2.ZERO;scene._update_hud();await screenshot("stage4_stable_intake")
	scene.field_target_index=-1;scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("Space 한 번"),"Free placement retains the standard installation instruction")
	check(Data.STAGE_CONFIGS[10].get("selective_slowdown",false),"Optional slowdown practice opts into selective guidance")
	check(not Data.STAGE_CONFIGS[11].get("selective_slowdown",false),"Antigravity introduction keeps direct installation guidance")
	scene._start_recovery_practice(11);scene.set_physics_process(false);scene._set_selected_beam(6);scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("Space 한 번"),"Antigravity introduction keeps the normal field instruction")
	scene.beam_executor.last_hit_index=0;scene.beam_executor.last_hit_beam=0;scene.beam_executor.update_transfer_support(0.35,true)
	check(is_equal_approx(scene.beam_executor.transfer_remaining,2.4),"Basic qualified movement reserve stays 2.4 seconds")
	check(scene.beam_executor.begin_handoff(0) and is_equal_approx(scene.beam_executor.transfer_remaining,6),"Single preparation reserve stays six seconds")
	FileAccess.open(output+"/selective_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("SELECTIVE_SLOWDOWN_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size());scene.queue_free();await process_frame;quit(0 if failures==0 else 1)
