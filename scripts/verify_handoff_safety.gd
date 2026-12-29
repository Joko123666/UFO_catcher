extends SceneTree

var scene: Node
var checks: Array = []
var failures := 0
var output := preload("res://scripts/verify_output.gd").directory("res://build/handling_safety_20261014/checks")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks.append({"check": label, "passed": ok})
	if not ok: failures += 1; push_error(label)
func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new(); event.keycode=code; event.physical_keycode=code; event.pressed=pressed
		Input.parse_input_event(event); Input.flush_buffered_events()
func hit(index: int, beam: int, seconds: float) -> void:
	scene.beam_executor.last_hit_index=index; scene.beam_executor.last_hit_beam=beam
	scene.beam_executor.update_transfer_support(seconds, false)
func reset() -> void:
	scene.beam_executor.clear_transfer_support(); scene._set_selected_beam(0)
	scene.target_states[0].body.freeze=false
	scene.target_states[0].body.position=Vector2(720,500)
	scene.target_states[0].body.linear_velocity=Vector2.ZERO
	scene.target_states[0].body.angular_velocity=0
func run() -> void:
	scene=load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); scene.mission_briefing_enabled=false; root.add_child(scene)
	scene._start_recovery_practice(2); scene.set_physics_process(false)
	await physics_frame
	reset(); key(KEY_F)
	check(scene.beam_executor.transfer_remaining==0, "F without a qualified hit gives no support")
	hit(0,0,0.2); key(KEY_F)
	check(scene.beam_executor.transfer_remaining==0, "A short force hit plus F gives no free support")
	reset(); hit(0,0,0.35); hit(-1,-1,0.7); key(KEY_F)
	check(is_equal_approx(scene.beam_executor.transfer_remaining,6.0), "Actual F starts one six-second handoff after qualification")
	hit(-1,-1,1.0); key(KEY_F); scene._set_selected_beam(4)
	check(is_equal_approx(scene.beam_executor.transfer_remaining,5.0), "Repeated F and equipment taps cannot extend the handoff")
	hit(-1,-1,4.99)
	check(scene.beam_executor.transfer_active, "Handoff supports the serial gear and reaim chain")
	hit(-1,-1,0.02)
	check(not scene.beam_executor.transfer_active and scene.beam_executor.transfer_remaining==0, "Six-second handoff expires")
	key(KEY_F); scene._set_selected_beam(0)
	check(scene.beam_executor.transfer_remaining==0, "Expired support cannot be revived by input alone")
	reset(); hit(0,0,0.35); scene._set_selected_beam(4)
	check(is_equal_approx(scene.beam_executor.transfer_remaining,6.0), "Actual movement-gear selection starts the qualified handoff")
	check(not scene.beam_executor.begin_handoff(1), "Other target cannot borrow the handoff")
	hit(0,4,0.1)
	check(scene.beam_executor.transfer_remaining==0, "A new beam still needs its own continuous qualification")
	hit(0,4,0.25)
	check(is_equal_approx(scene.beam_executor.transfer_remaining,2.4) and not scene.beam_executor.handoff_used, "Sustained new hit earns a fresh ordinary reserve")
	hit(-1,-1,0.1); check(scene.beam_executor.begin_handoff(0), "A new qualified force permits a new bounded handoff")
	hit(0,2,0.01)
	check(scene.beam_executor.transfer_remaining==0, "Rotation contact still cancels translation support")
	reset(); hit(0,0,0.35); key(KEY_F)
	var query: Callable=scene.beam_controller.obstruction_query
	scene.beam_controller.obstruction_query=func(_a:Vector2,_b:Vector2)->Dictionary: return {"position":Vector2.ZERO}
	hit(-1,-1,0.01)
	check(scene.beam_executor.transfer_remaining==0, "A shield cancels the longer handoff too")
	scene.beam_controller.obstruction_query=query
	reset(); hit(0,0,0.35); key(KEY_F); scene._start_test_stage([{"type":0},{"type":0},{"type":15}]); scene.ufo.position=Vector2(850,scene.UFO_Y)
	check(scene.beam_executor.transfer_remaining==0 and not scene.beam_executor.handoff_used, "Restart clears handoff state")
	for state in scene.target_states: state.body.freeze=true
	var body: RigidBody2D=scene.target_states[2].body
	body.freeze=false; body.rotation=0; body.position=Vector2(970,650)
	var zone: Rect2=scene._get_recovery_zone_rect()
	check(scene.collision_controller.get_lift_clearance(body,zone)>200, "Low cargo is outside hull braking distance")
	var bounds: Rect2=scene.collision_controller.get_target_world_bounds(2)
	body.position.y-=bounds.position.y-222.0-75.0
	body.linear_velocity=Vector2(0,-494)
	await physics_frame
	var clearance: float=scene.collision_controller.get_lift_clearance(body,zone)
	check(clearance<190 and clearance>0, "Complex outer silhouette is used for clearance")
	var before_speed: float=body.linear_velocity.y
	var guarded: bool=scene.beam_controller._brake_lift_near_hull(body,1.0/60)
	check(guarded and body.linear_velocity.y>before_speed, "Fast upgraded lift is slowed before hull contact")
	body.rotation=0.3; body.position=Vector2(970,390); body.linear_velocity=Vector2.ZERO
	scene.beam_controller.apply_beam_effect(1,body,body.position,Vector2.DOWN,1.0,1.0,1.0/60)
	await physics_frame
	check(body.linear_velocity.x>0.0, "Hull braking retains tilted local-lift horizontal force")
	body.position.x=zone.get_center().x; body.position.y=zone.get_center().y
	check(is_inf(scene.collision_controller.get_lift_clearance(body,zone)), "Open intake bypasses hull lift braking")
	body.position=Vector2(1700,400)
	check(is_inf(scene.collision_controller.get_lift_clearance(body,zone)), "Cargo beside the ship is not braked by an unrelated hull")
	body.position=Vector2(970,220); body.linear_velocity=Vector2(0,-180)
	scene.target_states[2].hull_hit_cooldown=0
	var hull: float=scene.ufo_hull
	scene.collision_controller.apply_ufo_hull_collision(zone)
	check(scene.ufo_hull<hull, "Actual hull collision still deals damage; safety is not invulnerability")
	scene._update_hud()
	check(scene._help_text().contains("6.0초 준비 여유"), "Detailed help explains the bounded preparation reserve")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	FileAccess.open(output+"/handoff_safety.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	scene.queue_free(); await process_frame
	print("HANDOFF_SAFETY: ","PASS" if failures==0 else "FAIL"," checks=",checks.size()); quit(0 if failures==0 else 1)
