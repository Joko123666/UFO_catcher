extends SceneTree

var scene: Node
var checks: Array = []
var failures := 0

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok: failures+=1;push_error(label)
func hit(index: int, beam: int, seconds: float) -> void:
	scene.beam_executor.last_hit_index=index;scene.beam_executor.last_hit_beam=beam
	scene.beam_executor.update_transfer_support(seconds,true)
func reset() -> void:
	scene.beam_executor.clear_transfer_support()
	for i in range(scene.target_states.size()):
		var state=scene.target_states[i];state.recovered=false;state.health=state.max_health
		state.body.freeze=false;state.body.position=Vector2(650+i*70,500)
		state.body.linear_velocity=Vector2.ZERO
func run() -> void:
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene)
	scene._start_recovery_practice(3);scene.set_physics_process(false)
	await physics_frame
	for beam in [0,1,4,5]:
		reset();hit(0,beam,0.34);check(scene.beam_executor.transfer_remaining==0,"Below 0.35 seconds does not arm: "+str(beam))
		hit(0,beam,0.01);check(is_equal_approx(scene.beam_executor.transfer_remaining,2.4),"Continuous same-beam hit arms at threshold: "+str(beam))
		hit(-1,-1,0.5);check(scene.beam_executor.transfer_active and is_equal_approx(scene.beam_executor.transfer_remaining,1.9),"Release consumes, not extends reserve: "+str(beam))
		check(scene.beam_executor.get_transfer_snapshot().get("duration",0)==2.4,"Indicator receives actual duration: "+str(beam))
		hit(-1,-1,1.9);check(not scene.beam_executor.transfer_active and scene.beam_executor.transfer_remaining==0,"Reserve expires at 2.4 seconds: "+str(beam))
	for beam in [2,3,6,7,-1]:
		reset();hit(0,beam,1);check(scene.beam_executor.transfer_remaining==0,"Rotation/field/observation cannot arm: "+str(beam))
	reset();hit(0,0,0.2);hit(0,4,0.2);check(scene.beam_executor.transfer_remaining==0,"Different beams cannot pool short hits")
	reset();hit(0,0,0.2);hit(1,0,0.2);check(scene.beam_executor.transfer_remaining==0,"Different targets cannot pool short hits")
	reset();hit(0,0,0.2);hit(-1,-1,0.01);hit(0,0,0.2);check(scene.beam_executor.transfer_remaining==0,"A miss breaks continuous qualification")
	reset();hit(0,0,0.35);hit(0,4,0.1);check(scene.beam_executor.transfer_remaining==0,"A new beam must requalify instead of inheriting reserve")
	reset();hit(0,0,0.35);hit(1,0,0.1)
	check(scene.beam_executor.transfer_target==0 and is_equal_approx(scene.beam_executor.transfer_remaining,2.3),"A short other-cargo graze spends the original reserve without transferring it")
	check(scene.beam_executor.get_transfer_snapshot().get("index",-1)==0,"Support indicator stays on the cargo that earned it")
	hit(1,0,0.25)
	check(scene.beam_executor.transfer_target==1 and is_equal_approx(scene.beam_executor.transfer_remaining,2.4),"Only a sustained new-cargo hit replaces the reserve")
	reset();hit(0,0,0.35);scene.beam_executor.begin_handoff(0);hit(1,0,0.07)
	check(scene.beam_executor.transfer_target==0 and scene.beam_executor.handoff_used and is_equal_approx(scene.beam_executor.transfer_remaining,5.93),"A graze preserves the existing handoff budget and cannot rearm its one-use extension")
	check(not scene.beam_executor.begin_handoff(0) and not scene.beam_executor.begin_handoff(1),"Repeated selection cannot extend or move the retained budget")
	reset();hit(0,0,0.35)
	for attempt in range(20): hit(1,0,0.1);hit(-1,-1,0.1)
	check(scene.beam_executor.transfer_remaining==0,"Repeated short grazes cannot keep the original cargo floating")
	reset();hit(0,0,0.35);scene.target_states[0].health=0;hit(1,0,0.1)
	check(scene.beam_executor.transfer_remaining==0,"A destroyed original cargo cannot retain a graze reserve")
	reset();scene.target_states[0].body.freeze=true;hit(0,0,1);check(scene.beam_executor.transfer_remaining==0,"Frozen cargo cannot arm")
	reset();scene.target_states[0].health=0;hit(0,0,1);check(scene.beam_executor.transfer_remaining==0,"Destroyed cargo cannot arm")
	reset();scene.target_states[0].recovered=true;hit(0,0,1);check(scene.beam_executor.transfer_remaining==0,"Recovered cargo cannot arm")
	reset();hit(99,0,1);check(scene.beam_executor.transfer_remaining==0,"Invalid index cannot arm")
	reset();scene.target_states[0].body.position=Vector2(100,980);hit(0,0,1);check(scene.beam_executor.transfer_remaining==0,"Out-of-range cargo cannot arm")
	reset();var query: Callable=scene.beam_controller.obstruction_query
	scene.beam_controller.obstruction_query=func(_a:Vector2,_b:Vector2)->Dictionary:return {"position":Vector2.ZERO}
	hit(0,0,1);check(scene.beam_executor.transfer_remaining==0,"Shielded cargo cannot arm")
	scene.beam_controller.obstruction_query=query
	reset();hit(0,0,0.35);scene.target_states[0].health=0;hit(-1,-1,0.01);check(scene.beam_executor.transfer_remaining==0,"Destroyed cargo immediately cancels an armed reserve")
	reset();hit(0,0,0.35);hit(0,2,0.01);check(scene.beam_executor.transfer_remaining==0,"An actual rotation hit ends the old translation reserve")
	reset();hit(0,0,0.35);hit(-1,-1,1);hit(0,0,0.1);hit(-1,-1,0.01);check(scene.beam_executor.transfer_remaining==0,"Short retap cannot refill or retain an earlier reserve")
	var output := preload("res://scripts/verify_output.gd").directory("res://build/transfer_tuning_20261014/conditions")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	FileAccess.open(output+"/checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	scene.queue_free();await process_frame
	print("TRANSFER_CONDITIONS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size());quit(0 if failures==0 else 1)
