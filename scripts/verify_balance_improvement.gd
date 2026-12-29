extends SceneTree

const Data:=preload("res://scripts/recovery/recovery_data.gd")
const Economy:=preload("res://scripts/recovery/recovery_economy.gd")
const Model:=preload("res://scripts/recovery/recovery_upgrades.gd")
const Obstacles:=preload("res://scripts/recovery/recovery_obstacles.gd")
var checks: Array=[]
var failures:=0
var output:="res://build/campaign_balance_improvement_20261016/checks"

func check(ok: bool,label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok: failures+=1;push_error(label)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func run() -> void:
	var old:=Model.new()
	for stage in Data.STAGE_CONFIGS:old.record_clear(stage.id)
	old.credit(10000)
	for id in ["beam_7_effect","beam_7_effect","beam_7_effect","beam_6_efficiency","beam_6_efficiency","ship_fuel"]:
		check(old.purchase(id),"Prepare existing five-rank receipt "+id)
	old.legacy_keys=true;old.retained_caps={"beam_6_effect":5}
	var config:=ConfigFile.new();old.write_config(config)
	var before:=old.snapshot();var restored:=Model.new()
	check(restored.read_config(config) and restored.snapshot()==before,"Current wallet preserves exact cash, receipts, levels, key scheme and retained rights")
	for beam in range(8):
		check(is_equal_approx(old.effect(beam),restored.effect(beam)) and is_equal_approx(old.beam_fuel(beam),restored.beam_fuel(beam)),"Saved beam coefficients preserved %d" % beam)
	for kind in [6,7]:check(old.field_config(kind)==restored.field_config(kind),"Saved field upgrade coefficients preserved %d" % kind)
	var paid: int=restored.invested;var cash: int=restored.balance();restored.refund()
	check(restored.balance()==cash+paid and restored.retained_caps==before.retained_caps and restored.claimed_stages==before.claimed,"Refund preserves historical payments and permanent rights")
	var yes: Array[bool]=[true];var full: Array[float]=[100.0]
	for stage in Data.STAGE_CONFIGS:
		var first:=Economy.settlement(stage.id,true,1,yes,full,full,100,true)
		var repeat:=Economy.settlement(stage.id,true,1,yes,full,full,100,false)
		check(first.amount==Economy.salvage_quotation(stage.id)+Economy.first_clear_bonus(stage.id),"First-clear budget matches actual settlement "+stage.id)
		check(repeat.amount==int(round(stage.reward_value*.85*stage.repeat_rate)) and repeat.first_clear_bonus==0 and repeat.amount<first.salvage_amount,"Repeat reward is separately lower "+stage.id)
		check(Economy.settlement(stage.id,false,1,yes,full,full,100,true).amount==0,"Failure pays no money "+stage.id)
	var scene: Node=load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene)
	for config_stage in Data.STAGE_CONFIGS:scene.progress_tracker.upgrades.record_clear(config_stage.id)
	scene._start_stage(6);scene._set_stage_phase(1)
	for tick in range(300):await physics_frame
	check(absf(scene.target.rotation)>deg_to_rad(20) and absf(scene.target.rotation)<deg_to_rad(40),"Angled support retains screen-lift lesson pose through human reading time")
	check(not scene.target.freeze,"Lesson support is physical terrain; cargo remains freely movable")
	scene.set_physics_process(false);scene.target.position=Vector2(720,600)
	scene.target.linear_velocity=Vector2(200,-300);scene.target.angular_velocity=3
	check(scene.field_controller.deploy(6,scene.target.position,100),"Install a real slow field")
	scene.field_controller.apply_slow(.1)
	check(is_equal_approx(scene.target.linear_velocity.y,-300) and absf(scene.target.linear_velocity.x)<200 and absf(scene.target.angular_velocity)<3,"Slow field brakes drift and spin without fighting upward transport")
	scene.target.linear_velocity=Vector2(200,300);scene.field_controller.apply_slow(.1)
	check(scene.target.linear_velocity.y<300,"Existing fall braking remains effective")
	check(not Obstacles.overlaps_target(Vector2(574,758.4),Vector2(64,72),PI/6,Data.STAGE_CONFIGS[6].obstacles[0]),"Angled rest does not collide with its rotated spawn")
	scene.queue_free();await process_frame
	FileAccess.open(output+"/balance_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("BALANCE_IMPROVEMENT_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
