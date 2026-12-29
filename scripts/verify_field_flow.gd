extends SceneTree
const Upgrades := preload("res://scripts/recovery/recovery_upgrades.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
var scene: Node
var checks: Array=[]
var failures:=0
var output:="res://build/field_flow_improvement_20261014/checks"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok: failures+=1;push_error(label)
func key(code: Key,pressed: bool) -> void:
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=pressed
	Input.parse_input_event(event);Input.flush_buffered_events()
func tap(code: Key) -> void: key(code,true);key(code,false)
func run() -> void:
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene)
	scene._start_recovery_practice(5);scene.set_physics_process(false)
	await physics_frame
	var body: RigidBody2D=scene.target_states[0].body
	body.freeze=true;body.position=Vector2(650,500);scene.target_controller.select_index(0)
	scene.beam_angle=65;scene._set_selected_beam(6)
	check(scene.field_target_index==0,"Field equipment arms the selected target even if previous beam missed")
	check(scene._get_field_center().distance_to(body.global_position)<0.01,"Field choice aims directly at the selected body")
	body.position+=Vector2(60,-30);scene._sync_field_aim();scene._update_hud()
	check(scene.view_state.field_preview.center.distance_to(body.global_position)<0.01,"Placement preview follows current position before installation")
	check(is_equal_approx(scene.view_state.beam_angle,scene.beam_angle),"Displayed angle and preview are from the same update")
	var fuel: float=scene.fuel
	key(KEY_SPACE,true);await physics_frame;scene._handle_field(1.0/60)
	check(scene.field_controller.fields.has(6),"Fresh Space installs without an extra F input")
	var center: Vector2=scene.field_controller.fields[6].global_position
	check(is_equal_approx(scene.fuel,fuel-1),"Installation charges exactly once")
	body.position+=Vector2(80,0);scene._handle_field(1.0/60)
	check(scene.field_controller.fields[6].global_position==center,"Installed field never follows the armed target")
	scene._handle_field(1.0/60);check(is_equal_approx(scene.fuel,fuel-1),"Held Space does not repeat deployment")
	scene._set_selected_beam(7);scene._handle_field(1.0/60)
	check(not scene.field_controller.fields.has(7),"Switching fields while Space is held requires release")
	key(KEY_SPACE,false);await physics_frame;scene._handle_field(1.0/60)
	key(KEY_W,true);scene._handle_field(0.1)
	check(scene.field_target_index==-1,"Distance input explicitly switches to free placement")
	var manual: Vector2=scene._get_field_center();body.position+=Vector2(40,0)
	check(scene._get_field_center()==manual,"Free placement stays independent of target motion")
	key(KEY_W,false);tap(KEY_F)
	check(scene.field_target_index==0 and scene._get_field_center().distance_to(body.position)<0.01,"F rearms target placement after manual adjustment")
	key(KEY_A,true);scene._handle_beam_angle(0.1);key(KEY_A,false)
	check(scene.field_target_index==-1,"Direction input also enables free placement")
	tap(KEY_F);scene.target_states[0].mark_recovered();scene.target_controller.select_index(1)
	var preview: Dictionary=scene._get_field_preview()
	check(not preview.valid and preview.reason.contains("대상 없음"),"Recovered armed target cancels a stale placement instead of following automatic selection")
	fuel=scene.fuel;key(KEY_SPACE,true);await physics_frame;scene._handle_field(1.0/60)
	check(scene.fuel==fuel and not scene.field_controller.fields.has(7),"Stale installation consumes no fuel")
	key(KEY_SPACE,false);await physics_frame
	key(KEY_TAB,true);await physics_frame;scene._handle_selection();key(KEY_TAB,false)
	check(scene.field_target_index==scene.selected_target and scene.field_target_index>=1,"Explicit Tab arms a new available target")
	var state=scene.target_states[scene.selected_target];state.health=0
	check(not scene._get_field_preview().valid,"Destroyed armed target cannot receive a charged field")
	state.health=state.max_health;state.body.position=Vector2(0,1100);scene._sync_field_aim()
	check(not scene._get_field_preview().valid,"Unreachable target preview rejects placement outside its actual field range")
	scene.field_target_index=-1;scene._aim_field_at(Vector2(720,550))
	check(scene._get_field_preview().valid,"Intentional empty-location preplacement remains available")
	scene.target_states[1].body.position=Vector2(700,500);scene.target_controller.select_index(1);scene._arm_field_target()
	var paused_center: Vector2=scene._get_field_center();scene._set_paused(true);scene.target_states[1].body.position+=Vector2(30,0);tap(KEY_F)
	check(scene._get_field_center()==paused_center,"Pause blocks both target tracking and F rearming")
	scene._set_paused(false);paused_center=scene._get_field_center();key(KEY_V,true);scene.target_states[1].body.position+=Vector2(30,0);tap(KEY_F)
	check(scene._get_field_center()==paused_center,"Observation blocks target tracking and F rearming")
	key(KEY_V,false)
	scene._clear_fields();check(scene.field_target_index==-1 and scene.field_controller.fields.is_empty(),"Lifecycle clear resets fields and arming")
	for stage in range(6):
		var items:=Upgrades.catalog_for_stage(stage);var expected:=Upgrades.purchases_after_clear(maxi(0,stage-1))
		check(items.size()==Upgrades.catalog().size(),"Menu preserves every upgrade at stage %d" % stage)
		check(items[0].id==expected[0] and items[1].id==expected[1],"Stage %d recommendations match the shared purchase schedule" % stage)
		var ids: Array=[]
		for item in items: ids.append(item.id)
		check(ids.size()==ids.reduce(func(acc,x):if not acc.has(x):acc.append(x);return acc,[]).size(),"No duplicate catalog ID at stage %d" % stage)
	check(Upgrades.purchases_after_clear(2)==["beam_4_effect","beam_5_effect"],"New lateral tools recommend effects before the two-direction lesson")
	check(Upgrades.purchases_after_clear(3)==["beam_4_effect","beam_5_effect"],"Following lateral intro recommends both directional effects")
	for completed in range(4): scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[completed].id)
	# Recommendations belong to a campaign result. A practice result cannot open maintenance.
	scene._start_stage(3)
	for index in scene.target_states.size(): scene._complete_recovery(index)
	scene._finish_stage(true, "Campaign success fixture")
	scene._open_upgrades()
	check(scene.upgrade_menu.items[0].id=="beam_4_effect" and scene.upgrade_menu.items[1].id=="beam_1_effect" and scene.upgrade_menu.items[2].id=="beam_5_effect","Successful stage 4 result prioritizes stage 5 transport before optional rightward headroom")
	check(scene.upgrade_menu.base_fuel==float(Data.STAGE_CONFIGS[4].fuel),"Result menu quotes the next mission fuel capacity")
	scene._return_from_upgrades()
	scene._start_stage(3)
	scene._finish_stage(false, "Campaign failure fixture")
	scene._open_upgrades()
	check(scene.upgrade_menu.items[0].id=="beam_4_effect","Failure result keeps recommendations for retrying the same mission")
	scene._return_from_upgrades()
	if DisplayServer.get_name()!="headless":
		scene._start_recovery_practice(5);scene.set_physics_process(false);scene.target_states[0].body.position=Vector2(650,500);scene._set_selected_beam(6);scene._update_hud()
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output));root.get_texture().get_image().save_png(output+"/field_target_preview.png")
		scene._set_ui_mode(Data.MODE_STAGE_SELECT);scene.recovery_menu.selected_menu_stage=5;scene._open_upgrades();await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/upgrade_recommendations.png")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output));FileAccess.open(output+"/field_flow_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FIELD_FLOW_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size());scene.queue_free();await process_frame;quit(0 if failures==0 else 1)
