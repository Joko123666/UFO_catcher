extends "res://scripts/verify_field_support_balance.gd"
var checks: Array=[]
var failures:=0
func check(ok: bool,label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok:failures+=1;push_error(label)
func qualify(beam: int) -> void:
	scene.beam_executor.last_hit_index=0;scene.beam_executor.last_hit_beam=beam
	scene.beam_executor.update_transfer_support(0.35,true)
func run() -> void:
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);root.add_child(scene)
	scene.set_physics_process(false);profile=Policy.PROFILES.learning;plan=2
	for mode in ["on","off","rotation_off"]:
		var cfg: Dictionary={"id":"fixture","stage":5,"observe":true,"support":mode,"fields":"both","downgrade":-1}
		check(prepare_scenario(cfg),"Fixture preparation uses actual upgrades: "+mode)
		scene._start_stage(5);scene._discard_mission_briefing();scene._set_targets_frozen(false)
		configure_support(cfg);scene.target_states[0].body.position=Vector2(650,500)
		check(metrics.actual_rotation_enabled==(mode=="on"),"Rotation gate is accurate: "+mode)
		check(metrics.actual_handoff_enabled==(mode!="off"),"Six-second handoff gate is accurate: "+mode)
		qualify(0)
		check(is_equal_approx(scene.beam_executor.transfer_remaining,2.4),"Ordinary reserve remains unchanged: "+mode)
		var granted: bool=scene.beam_executor.begin_handoff(0)
		check(granted==(mode!="off"),"Actual handoff method honors gate: "+mode)
		check(scene.field_controller.upgrades==scene.beam_loadout.upgrades,"Replacement field service uses the actual mission upgrade snapshot")
		check(scene.target_controller.field_controller==scene.field_controller,"Gravity uses the replacement field service")
		check(scene.field_controller.fuel_spend_requested.get_connections().size()==2,"Only one production field fuel callback and one evaluation callback")
		check(scene.beam_executor.fuel_spend_requested.get_connections().size()==2,"Only one production beam fuel callback and one evaluation callback")
		var paid: Dictionary=scene.field_controller.upgrades.snapshot()
		var slow: Dictionary=scene.field_controller.field_config(6)
		scene.field_controller.downgrade_kind=6
		var base: Dictionary=scene.field_controller.field_config(6)
		check(slow.radius==160 and base.radius==150 and slow.duration==4.5 and base.duration==4,"Slow effect ablation changes only radius/duration/strength")
		check(base.cost==slow.cost and scene.field_controller.upgrades.snapshot()==paid,"Paid levels and installation price survive effect ablation")
		scene.field_controller.downgrade_kind=7
		base=scene.field_controller.field_config(7)
		check(base.gravity_scale==0.25 and base.radius==160 and base.duration==4,"Anti effect ablation restores rank-zero physics")
		check(scene.field_controller.field_config(6).slow_multiplier==1.15,"Anti ablation leaves slowdown upgrade active")
	check(scenarios().size()==15,"Plan2 has fifteen predeclared comparison cases")
	plan=1;check(scenarios().size()==14,"Plan1 omits zero-rank anti duplicate")
	var p:=ComparisonPolicy.new();p.profile=profile;p.omit_slow=true;p.omit_anti=true
	scene._set_stage_phase(1);scene._update_hud()
	var shown: Dictionary=Vision.capture(scene,0.0,profile);var original:=shown.duplicate(true)
	check(not shown.objects.is_empty(),"Omission policy receives visible cargo")
	p.decide(shown)
	check(shown==original,"Equipment omission policy does not alter the visible snapshot")
	for body in shown.objects:check(p.slow_used.has(body.id) and p.anti_used.has(body.id),"Omissions refer only to visible object IDs")
	var out:="res://build/field_support_balance_20261014/fixture"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out));FileAccess.open(out+"/checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	scene.queue_free();await process_frame
	print("FIELD_BALANCE_FIXTURE: ","PASS" if failures==0 else "FAIL"," checks=",checks.size());quit(0 if failures==0 else 1)
