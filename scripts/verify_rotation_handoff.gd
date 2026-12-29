extends "res://scripts/verify_transfer_conditions.gd"

var output := preload("res://scripts/verify_output.gd").directory("res://build/rotation_handoff_20261014/checks")
func key(code: Key, pressed: bool) -> void:
	var e:=InputEventKey.new(); e.keycode=code; e.physical_keycode=code; e.pressed=pressed
	Input.parse_input_event(e); Input.flush_buffered_events()
func run() -> void:
	scene=load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); scene.mission_briefing_enabled=false; root.add_child(scene)
	scene._start_recovery_practice(12); scene.set_physics_process(false); await physics_frame
	for beam in [2,3]:
		reset(); hit(0,beam,0.19)
		check(scene.beam_executor.rotation_remaining==0,"Short rotation cannot arm: "+str(beam))
		hit(0,beam,0.01)
		check(is_equal_approx(scene.beam_executor.rotation_remaining,2.4),"Same rotation arms at 0.2 seconds: "+str(beam))
		check(scene.beam_executor.transfer_remaining==0,"Rotation has a separate finite reserve: "+str(beam))
		hit(-1,-1,0.5)
		check(scene.beam_executor.rotation_active and is_equal_approx(scene.beam_executor.rotation_remaining,1.9),"Released rotation uses a diminishing reserve: "+str(beam))
		check(scene.beam_executor.get_transfer_snapshot().get("rotation",false),"Visible support indicates rotation: "+str(beam))
		check(not scene.beam_executor.begin_handoff(0),"F cannot extend rotation into six-second movement support: "+str(beam))
		hit(-1,-1,1.9)
		check(not scene.beam_executor.rotation_active and scene.beam_executor.rotation_remaining==0,"Rotation reserve expires: "+str(beam))
	reset(); hit(0,2,0.1); hit(0,3,0.1)
	check(scene.beam_executor.rotation_remaining==0,"Opposite beams cannot pool short contacts")
	reset(); hit(0,2,0.1); hit(1,2,0.1)
	check(scene.beam_executor.rotation_remaining==0,"Different targets cannot pool short contacts")
	reset(); hit(0,2,0.1); hit(-1,-1,0.01); hit(0,2,0.1)
	check(scene.beam_executor.rotation_remaining==0,"A miss breaks qualification")
	reset(); hit(0,2,0.2); hit(-1,-1,1); hit(0,2,0.1); hit(-1,-1,0.01)
	check(scene.beam_executor.rotation_remaining==0,"Short recontact cannot retain or refill an old reserve")
	reset(); hit(0,0,0.35); scene.beam_executor.begin_handoff(0); hit(0,2,0.01)
	check(scene.beam_executor.transfer_remaining==0 and scene.beam_executor.rotation_remaining==0,"Rotation ends movement preparation before qualifying itself")
	reset(); hit(0,2,0.2); hit(0,4,0.01)
	check(scene.beam_executor.rotation_remaining==0,"Actual transport ends the old rotation reserve")
	reset(); hit(0,2,0.2)
	var query: Callable=scene.beam_controller.obstruction_query
	scene.beam_controller.obstruction_query=func(_a:Vector2,_b:Vector2)->Dictionary:return {"position":Vector2.ZERO}
	hit(-1,-1,0.01); check(scene.beam_executor.rotation_remaining==0,"Shield cancels rotation support")
	scene.beam_controller.obstruction_query=query
	reset(); scene.target_states[0].body.freeze=true; hit(0,2,1)
	check(scene.beam_executor.rotation_remaining==0,"Frozen cargo cannot arm rotation support")
	reset(); hit(0,2,0.2); scene.target_states[0].health=0; hit(-1,-1,0.01)
	check(scene.beam_executor.rotation_remaining==0,"Destroyed cargo immediately loses support")
	reset(); hit(0,2,0.2); var remaining: float=scene.beam_executor.rotation_remaining
	hit(-1,-1,0); check(scene.beam_executor.rotation_remaining==remaining,"Pause preserves remaining time")
	scene._start_recovery_practice(12)
	check(scene.beam_executor.rotation_remaining==0,"Restart clears rotation support")
	scene._start_recovery_practice(3); reset(); hit(0,2,1)
	check(scene.beam_executor.rotation_remaining==0,"Ordinary cargo retains its existing rotation and fall behaviour")
	scene._start_recovery_practice(12)
	for state in scene.target_states: state.body.freeze=true
	var body: RigidBody2D=scene.target_states[0].body
	body.position=Vector2(720,500); body.freeze=false; body.linear_velocity=Vector2.ZERO; body.angular_velocity=0
	scene._set_selected_beam(2); key(KEY_F,true); key(KEY_F,false); key(KEY_SPACE,true)
	for tick in range(24):
		await physics_frame; scene._handle_beam(1.0/60)
	check(scene.beam_executor.last_hit_beam==2 and scene.beam_executor.rotation_remaining>2.39,"Actual keyboard rotation qualifies")
	var release_y: float=body.position.y; var release_angle: float=body.rotation
	key(KEY_SPACE,false)
	for tick in range(90):
		await physics_frame; scene._handle_beam(1.0/60)
	check(absf(body.position.y-release_y)<90,"1.5 seconds of delayed gear selection avoids a ground fall")
	check(absf(body.rotation-release_angle)>0.001,"Support does not lock orientation")
	for tick in range(75):
		await physics_frame; scene._handle_beam(1.0/60)
	check(not scene.beam_executor.rotation_active and scene.beam_executor.rotation_remaining==0,"Real released support expires")
	var expired_y: float=body.position.y
	for tick in range(18): await physics_frame
	check(body.position.y>expired_y+15,"Normal gravity resumes after expiry")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	FileAccess.open(output+"/rotation_handoff.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	scene.queue_free(); await process_frame
	print("ROTATION_HANDOFF: ","PASS" if failures==0 else "FAIL"," checks=",checks.size()); quit(0 if failures==0 else 1)
