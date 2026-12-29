extends SceneTree
const Data:=preload("res://scripts/recovery/recovery_data.gd")
const Model:=preload("res://scripts/recovery/recovery_upgrades.gd")
const Catalog:=preload("res://scripts/recovery/recovery_upgrade_catalog.gd")
const Obstacles:=preload("res://scripts/recovery/recovery_obstacles.gd")
var output:="res://build/campaign_15_implementation_20261014/campaign_checks"
var checks: Array=[]
var failures:=0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok:failures+=1;push_error(label)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var expected_ids:=["tutorial","ranch","resort","horizontal_intro","horizontal_wind","transport_combo","screen_lift_intro","screen_lift_practice","observatory","slow_intro","relay","anti_intro","anti_practice","anti_combo","anti_advanced"]
	check(Data.get_stage_ids()==expected_ids,"Exactly15 numbered missions including the tutorial")
	var model:=Model.new()
	var plan: Variant=null
	if FileAccess.file_exists("res://docs/campaign_15_stage_design_v1.json"):plan=JSON.parse_string(FileAccess.get_file_as_string("res://docs/campaign_15_stage_design_v1.json"))
	if FileAccess.file_exists("res://docs/campaign_balance_v2.json"):plan=JSON.parse_string(FileAccess.get_file_as_string("res://docs/campaign_balance_v2.json"))
	for index in range(15):
		var config: Dictionary=Data.STAGE_CONFIGS[index]
		check(config.title.begins_with("스테이지 %d -" % (index+1)),"One-based menu title %d" % (index+1))
		check(config.available_beams==model.available_beams(),"Mission never introduces a future tool %d" % (index+1))
		check(config.target_types.size()<=2,"Two-object campaign limit %d" % (index+1))
		check(not config.winds.any(func(w):return w.get("damage_per_second",0.0)>0),"Wind never applies direct damage %d" % (index+1))
		var obstacle_query:=Obstacles.new();obstacle_query.configure(config.obstacles)
		var pivot:=Vector2(config.anchor_x,Data.UFO_Y)+Data.EMITTER_PIVOT_OFFSET
		var goal:=Vector2(config.anchor_x,Data.UFO_Y)+Data.RECOVERY_ZONE_OFFSET+Data.RECOVERY_ZONE_SIZE*.5
		for i in range(config.target_types.size()):
			var pos: Vector2=config.target_spawns[i]
			var size: Vector2=Data.RECOVERY_OBJECTS[config.target_types[i]].size
			var angle: float=config.target_angles[i]
			var extent:=Vector2(absf(cos(angle))*size.x+absf(sin(angle))*size.y,absf(sin(angle))*size.x+absf(cos(angle))*size.y)
			var bounds:=Rect2(pos-extent*.5,extent)
			check(pos.distance_to(pivot)<=980 and obstacle_query.is_clear(pivot,pos),"Initial cargo is visibly reachable %d/%d" % [index+1,i])
			check(bounds.end.y<=994.01 and not config.obstacles.any(func(o):return Obstacles.overlaps_target(pos,size,angle,o)),"Rotated spawn never overlaps terrain %d/%d" % [index+1,i])
		for id in Catalog.recommendations()[index]:
			check(model.purchase_cost(id)==0 or model.rank_cap(id)>0,"Catalog lookup is well formed "+id)
		if plan is Dictionary:
			var row: Dictionary=plan.stages[index]
			check(config.fuel==float(row.base_fuel) and config.reward_value==int(row.quote) and config.first_clear_bonus==int(row.first_clear_bonus),"Fuel and reward match the design %d" % (index+1))
		model.record_clear(config.id)
		for id in Catalog.recommendations()[index]:
			check(model.purchase_cost(id)>0,"Post-clear recommendation is available "+id+" stage%d" % (index+1))
	for index in [7,13,14]:
		var config: Dictionary=Data.STAGE_CONFIGS[index]
		var query:=Obstacles.new();query.configure(config.obstacles)
		var pivot:=Vector2(config.anchor_x,100)
		var route_clear:=true
		var bad_vertical:=false
		for spawn in config.target_spawns:
			for fraction in range(21):
				var point: Vector2=spawn.lerp(Vector2(550,spawn.y),fraction/20.0)
				route_clear=route_clear and query.is_clear(pivot,point)
				var vertical: Vector2=spawn.lerp(Vector2(spawn.x,220),fraction/20.0)
				bad_vertical=bad_vertical or not query.is_clear(pivot,vertical)
			for fraction in range(21):
				var point:=Vector2(550,lerpf(spawn.y,180,fraction/20.0))
				route_clear=route_clear and query.is_clear(pivot,point)
		check(route_clear and bad_vertical,"Board has a clear lateral route and a blocked shortcut stage%d" % (index+1))
	var scene: Node=load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene)
	for index in range(14):scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[index].id)
	scene.recovery_menu.upgrades=scene.progress_tracker.upgrades
	scene._start_stage(14);scene._set_stage_phase(1);scene.set_physics_process(false)
	for index in range(2):
		var body: RigidBody2D=scene.target_states[index].body
		body.freeze=false;body.position=scene._get_recovery_zone_rect().get_center();body.rotation=0;body.linear_velocity=Vector2.ZERO;body.angular_velocity=0
		for tick in range(7):scene._check_recovery(.2)
	scene._check_failure()
	check(scene.recovered_count==2 and scene.stage_phase==2,"Final mission still requires both cargo captures and escape")
	scene._finish_stage(true,"Final escape complete")
	check(scene.recovery_menu.result_title_label.text=="구조 임무 완료" and scene.recovery_menu.result_primary_button.text=="임무 선택","Final result presents an ending instead of stage16")
	if DisplayServer.get_name()!="headless":
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/ending.png")
	var balance: int=scene.progress_tracker.upgrades.balance()
	var attempts: Array=scene.progress_tracker.stage_attempt_counts.duplicate()
	scene.recovery_menu.result_primary_button.grab_focus()
	var key:=InputEventKey.new();key.keycode=KEY_ENTER;key.physical_keycode=KEY_ENTER;key.pressed=true
	Input.parse_input_event(key);Input.flush_buffered_events()
	for tick in range(8):await physics_frame
	key=key.duplicate();key.pressed=false;Input.parse_input_event(key);Input.flush_buffered_events()
	await process_frame
	check(scene.ui_mode==Data.MODE_STAGE_SELECT and scene.progress_tracker.upgrades.balance()==balance and scene.progress_tracker.stage_attempt_counts==attempts,"Keyboard ending returns to mission selection without starting or paying another mission")
	check(scene.progress_tracker.upgrades.rank_cap("beam_6_effect")==5 and scene.progress_tracker.upgrades.rank_cap("beam_7_effect")==5,"Ending grants the last field training entitlements")
	var wallet_before: int=scene.progress_tracker.upgrades.balance()
	for lesson in range(5):
		scene.practice_checkpoint.clear()
		for completed in range(5):scene.practice_checkpoint.append(completed<lesson)
		scene._begin_tutorial_practice();scene.set_physics_process(false)
		check(scene.selected_beam==[1,3,2,1,1][lesson] and scene.tutorial_step==lesson,"Remaining lesson resumes with its real beam %d" % lesson)
		check(scene.target.linear_velocity==Vector2.ZERO and scene.target.angular_velocity==0,"Remaining lesson does not inject obsolete field motion %d" % lesson)
	for kind in [6,7]:
		scene._open_field_lab();scene.field_lab.practice_requested.emit(kind);scene.set_physics_process(false)
		check(scene._get_active_stage().id==("slow_intro" if kind==6 else "anti_intro") and scene.selected_beam==kind,"Field laboratory opens its matching introduction %d" % kind)
	check(scene.progress_tracker.upgrades.balance()==wallet_before,"All resumed lessons and field tools preserve the real wallet")
	scene.queue_free();await process_frame
	FileAccess.open(output+"/campaign_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("CAMPAIGN15_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
