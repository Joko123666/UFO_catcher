extends "res://scripts/verify_field_support_balance.gd"
var checks: Array=[]
var failures:=0
func check(ok: bool,label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok:failures+=1;push_error(label)
func run() -> void:
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);root.add_child(scene)
	scene.mission_briefing_enabled=false;scene.set_physics_process(false);profile=Policy.PROFILES.learning;plan=1
	var cfg: Dictionary={"id":"metric_fixture","stage":5,"observe":true,"support":"on","fields":"both","downgrade":-1}
	prepare_scenario(cfg);scene._start_stage(5);scene._set_stage_phase(1);configure_support(cfg);scene._set_targets_frozen(false)
	var body: RigidBody2D=scene.target_states[0].body
	body.position=Vector2(650,500);body.linear_velocity=Vector2(300,200);body.angular_velocity=4
	scene._set_selected_beam(6)
	check(scene.field_controller.deploy(6,body.position,scene.fuel),"Slow field really deploys with its actual fuel callback")
	var speed: float=body.linear_velocity.length();var spin: float=absf(body.angular_velocity)
	scene.field_controller.apply_slow(0.1)
	check(metrics.slow_contact_seconds>0.09,"Slow contact evaluator sees an actual applied effect")
	check(body.linear_velocity.length()<speed and absf(body.angular_velocity)<spin,"Slow field damps both translation and spin")
	check(metrics.max_slow_speed>300 and metrics.max_slow_spin==4,"Pre-brake metric values are captured")
	scene._set_selected_beam(7)
	check(scene.field_controller.deploy(7,body.position,scene.fuel),"Anti field really deploys with its actual fuel callback")
	check(scene.field_controller.get_gravity_multiplier(body.position,1.0/60)<0.26,"Anti effect is physically present")
	scene._update_hud();evaluate_tick()
	check(metrics.anti_contact_seconds>0,"Anti coverage evaluator sees the target in the field")
	var slow_before: float=metrics.slow_contact_seconds;scene.target_states[0].recovered=true
	scene.field_controller.apply_slow(0.1)
	check(metrics.slow_contact_seconds==slow_before,"Recovered targets contribute no active slow contact")
	var out:="res://build/field_support_balance_20261014/fixture"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out));FileAccess.open(out+"/contact_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	scene.queue_free();await process_frame
	print("FIELD_CONTACT_METRICS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size());quit(0 if failures==0 else 1)
