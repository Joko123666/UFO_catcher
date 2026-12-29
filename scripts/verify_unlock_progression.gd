extends SceneTree
const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Tracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Catalog := preload("res://scripts/recovery/recovery_upgrade_catalog.gd")
const Progression := preload("res://scripts/recovery/recovery_equipment_progression.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")
var checks: Array = []
var failures := 0
var output := "res://build/campaign_15_implementation_20261014/checks"
var scene: Node

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok: failures += 1; push_error(label)

func tap(code: Key) -> void:
	scene.set_physics_process(true)
	var event := InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true
	Input.parse_input_event(event);Input.flush_buffered_events()
	for tick in range(8): await physics_frame
	event = event.duplicate();event.pressed=false;Input.parse_input_event(event);Input.flush_buffered_events()
	await physics_frame
	scene.set_physics_process(false)


func old_config(rank: int) -> ConfigFile:
	var config := ConfigFile.new()
	var levels := {}
	var paid := 0
	var installed := 0
	for item in Model.legacy_catalog():
		if item.id=="early_antigravity": continue
		levels[item.id]=rank
		for old_rank in range(rank):
			paid += Economy.upgrade_cost(old_rank,installed); installed += 1
	config.set_value("records","version",4)
	config.set_value("records","recent","relay")
	config.set_value("upgrades","version",2)
	config.set_value("upgrades","levels",levels)
	config.set_value("upgrades","claimed",["tutorial","island","ranch","resort","observatory","relay"])
	config.set_value("upgrades","balance",1234)
	config.set_value("upgrades","invested",paid)
	config.set_value("upgrades","earned",1234+paid)
	config.set_value("stage/relay","score",97)
	config.set_value("stage/relay","rank",3)
	config.set_value("stage/relay","attempts",8)
	return config

func settle(tracker: RefCounted, stage: int) -> void:
	var count: int = Data.STAGE_CONFIGS[stage].target_types.size()
	var recovered: Array[bool] = []; var healths: Array[float] = []
	for i in range(count): recovered.append(true);healths.append(100.0)
	tracker.calculate_and_record_result(stage,true,100,100,count,recovered,healths,healths,100)


func verify_previous_campaign() -> void:
	var old_ids:=["tutorial","island","ranch","resort","horizontal_intro","horizontal_wind","transport_combo","screen_lift_intro","screen_lift_practice","observatory","slow_intro","slow_practice","relay","anti_intro","anti_practice","anti_combo","anti_advanced"]
	for end in [1,11,13,16]:
		var saved:=ConfigFile.new()
		var claimed:=old_ids.slice(0,end+1)
		var levels: Dictionary={"beam_1_effect":2,"ship_fuel":2}
		var receipts: Array=[{"id":"beam_1_effect","rank":1,"paid":80},{"id":"beam_1_effect","rank":2,"paid":140},{"id":"ship_fuel","rank":1,"paid":100},{"id":"ship_fuel","rank":2,"paid":170}]
		var paid:=490
		if end==1:
			levels={"beam_1_effect":1,"ship_fuel":1}
			receipts=[{"id":"beam_1_effect","rank":1,"paid":80},{"id":"ship_fuel","rank":1,"paid":100}]
			paid=180
		if end>=11:
			levels["beam_6_effect"]=2
			receipts.append({"id":"beam_6_effect","rank":1,"paid":160});receipts.append({"id":"beam_6_effect","rank":2,"paid":270});paid+=430
		saved.set_value("records","version",5);saved.set_value("records","recent",old_ids[end])
		var values: Dictionary={"version":3,"levels":levels,"claimed":claimed,"balance":4321,"invested":paid,"earned":4321+paid,"legacy_levels":{},"legacy_invested":0,"receipts":receipts,"legacy_keys":false,"legacy_beams":[]}
		for key in values: saved.set_value("upgrades",key,values[key])
		saved.set_value("stage/"+old_ids[end],"score",91)
		saved.set_value("stage/"+old_ids[end],"attempts",7)
		var path:=output+"/old_campaign_%d.cfg" % end
		saved.save(path)
		var original:=FileAccess.get_file_as_string(path)
		var tracker:=Tracker.new();tracker.setup(Data.get_stage_ids(),path)
		check(tracker.save_error==OK and tracker.upgrades.levels==levels,"V5 purchase ranks are never remapped twice (%d)" % end)
		check(tracker.upgrades.balance()==4321 and tracker.upgrades.invested==paid and not tracker.upgrades.legacy_keys,"V5 money and current key scheme survive (%d)" % end)
		check(tracker.upgrades.available_beams()==Progression.beams(claimed),"V5 owned equipment survives (%d)" % end)
		for id in Catalog.PRICES:
			check(tracker.upgrades.rank_cap(id)>=Progression.previous_cap(id,claimed,Progression.beams(claimed)),"Old training cap remains earned: "+id+" prefix%d" % end)
		var snapshot: Dictionary=tracker.upgrades.snapshot()
		tracker.save_records()
		check(FileAccess.get_file_as_string(path+".v5.bak")==original,"V5 original backup is exact (%d)" % end)
		var migrated:=ConfigFile.new();migrated.load(path)
		check(migrated.get_value("records","version")==6 and migrated.get_value("upgrades","version")==4,"V6/v4 schema emitted (%d)" % end)
		check(migrated.get_value("stage/"+old_ids[end],"score")==91,"Retired records remain in save (%d)" % end)
		var reloaded:=Tracker.new();reloaded.setup(Data.get_stage_ids(),path)
		check(reloaded.upgrades.snapshot()==snapshot,"V6 reload is idempotent (%d)" % end)
		if end==11:
			check(tracker.last_played_stage==10 and tracker.upgrades.rank_cap("beam_6_effect")==3,"Retired slowdown recent mission and Lv3 cap preserved")
			settle(tracker,10)
			check(tracker.last_settlement.first_clear_bonus==0 and tracker.last_unlocks==[7],"Merged clear grants new equipment without a second first bonus")
		var refund_before: int=tracker.upgrades.balance()
		tracker.upgrades.refund()
		check(tracker.upgrades.balance()==refund_before+paid,"Refund uses actual paid amounts (%d)" % end)
		check(tracker.upgrades.rank_cap("beam_6_effect")>=int(snapshot.retained_caps.get("beam_6_effect",0)),"Refund retains training entitlements (%d)" % end)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	verify_previous_campaign()
	var fresh := Model.new()
	check(fresh.available_beams()==[1,2,3],"Fresh game has exactly local-up and both rotation beams")
	check(fresh.key_slot(1)==1 and fresh.key_slot(2)==2 and fresh.key_slot(3)==3,"Initial tools occupy stable keyboard slots1/2/3")
	check(fresh.purchase_cost("beam_0_effect")==0 and fresh.purchase_block_reason("beam_0_effect")=="장비 미해금","Screen-up cannot be upgraded before unlock")
	check(fresh.purchase_cost("early_antigravity")==0,"Paid early-antigravity bypass is not purchasable")
	check(fresh.purchase_cost("beam_1_effect")==80 and fresh.purchase_cost("beam_1_efficiency")==70,"Initial approved prices")
	fresh.credit(1000);fresh.purchase("beam_1_effect")
	check(fresh.level("beam_1_effect")==1 and is_equal_approx(fresh.effect(1),1.06),"First half-rank effect applies")
	check(fresh.purchase_cost("beam_1_effect")==0 and fresh.purchase_block_reason("beam_1_effect").contains("훈련"),"A second rank needs a completed training milestone")
	check(fresh.purchase_cost("ship_fuel")==100,"Unrelated purchase does not inflate ship price")
	var tracker := Tracker.new();tracker.setup(Data.get_stage_ids())
	for stage in range(Data.STAGE_CONFIGS.size()):
		var config: Dictionary = Data.STAGE_CONFIGS[stage]
		check(tracker.upgrades.can_start_stage(stage),"Sequential stage %d is reachable" % stage)
		check(config.required_beams.all(func(beam):return tracker.upgrades.available_beams().has(beam)),"Stage %d never requires a future tool" % stage)
		var before: Array = tracker.upgrades.available_beams()
		settle(tracker,stage)
		var expected: Array = Progression.unlocks().get(config.id,[])
		check(tracker.last_unlocks==expected,"Actual settlement grants only the stage %d unlock" % stage)
		var wallet: int = tracker.upgrades.balance()
		settle(tracker,stage)
		check(tracker.upgrades.balance()==wallet,"Reopening stage %d result does not duplicate money" % stage)
		check(tracker.upgrades.available_beams().all(func(beam):return before.has(beam) or expected.has(beam)),"No unrelated equipment unlock")
	check(tracker.upgrades.available_beams()==Progression.SLOT_ORDER,"All planned equipment is reachable in the actual campaign")
	check(tracker.upgrades.rank_cap("beam_7_effect")==5,"Antigravity advanced lesson opens rank5")
	var late := tracker.upgrades
	check(late.purchase_cost("beam_7_effect")==190 and late.purchase_cost("beam_7_efficiency")==150,"Late equipment first ranks keep approved independent prices")
	var price_before: int = late.purchase_cost("beam_7_effect")
	late.purchase("ship_fuel")
	check(late.purchase_cost("beam_7_effect")==price_before,"Other equipment purchases never tax the new field")
	check(late.maintenance_catalog(100).all(func(item):return not item.get("recommended",false) or late.purchase_cost(item.id)>0),"Future stages do not recommend a blocked/maxed upgrade")
	var source: Variant = null
	if FileAccess.file_exists("res://docs/upgrade_pricing_design_v1.json"):
		source = JSON.parse_string(FileAccess.get_file_as_string("res://docs/upgrade_pricing_design_v1.json"))
	if source is Dictionary:
		var approved := true
		for id in source.items:
			for i in range(5):
				if int(Catalog.PRICES[id][i])!=int(source.items[id].prices[i]): approved=false
		check(approved,"Every runtime price matches the approved design data")
	for rank in [0,1,2,3]:
		var config := old_config(rank)
		var old_paid: int = config.get_value("upgrades","invested")
		var migrated := Model.new()
		check(migrated.read_config(config),"Version2 wallet rank%d migrates" % rank)
		check(migrated.balance()==1234 and migrated.invested==old_paid and migrated.earned_total==1234+old_paid,"Rank%d migration preserves exact money" % rank)
		check(migrated.legacy_keys and migrated.available_beams()==range(8),"Old keyboard layout and equipment rights survive")
		for index in range(8):
			check(is_equal_approx(migrated.effect(index),1+.12*rank) and is_equal_approx(migrated.beam_fuel(index),1-.08*rank),"Legacy beam%d rank%d retains force/fuel" % [index,rank])
		check(is_equal_approx(migrated.fuel_capacity(170),170*(1+.15*rank)) and is_equal_approx(migrated.max_hull(),100+20*rank),"Legacy rank%d fuel/hull are unchanged" % rank)
		check(is_equal_approx(migrated.global_fuel(),1-.05*rank) and is_equal_approx(migrated.ship_speed(),1+.08*rank),"Legacy rank%d global efficiency/speed are unchanged" % rank)
		for index in [6,7]:
			var field: Dictionary=migrated.field_config(index)
			check(is_equal_approx(field.radius,float(Data.FIELDS[index].radius)+10*rank) and is_equal_approx(field.duration,4+.5*rank) and is_equal_approx(field.gravity_scale,.25*pow(.85,rank)),"Legacy field%d rank%d retains radius/duration/gravity" % [index,rank])
		var next_config:=ConfigFile.new();migrated.write_config(next_config)
		var restored:=Model.new()
		check(restored.read_config(next_config) and restored.snapshot()==migrated.snapshot(),"New wallet roundtrip never repeats migration")
		var name:=output+"/legacy_rank%d.cfg" % rank
		config.save(name)
		var restored_tracker:=Tracker.new();restored_tracker.setup(Data.get_stage_ids(),name)
		check(restored_tracker.save_error==OK and restored_tracker.upgrades.balance()==1234,"Record-v4 rank%d loads safely" % rank)
		check(restored_tracker.last_played_stage==10 and restored_tracker.stage_best_scores[10]==97,"Recent/score records follow relay ID after reordering")
		var original:=FileAccess.get_file_as_string(name)
		restored_tracker.save_records()
		check(restored_tracker.save_error==OK and FileAccess.get_file_as_string(name+".v4.bak")==original,"Migration preserves the original save backup")
		var again:=Tracker.new();again.setup(Data.get_stage_ids(),name)
		check(again.upgrades.snapshot()==restored_tracker.upgrades.snapshot(),"Record-v5 reload preserves migrated wallet")
		migrated.refund()
		check(migrated.balance()==1234+old_paid and migrated.invested==0 and migrated.levels.is_empty(),"Refund returns actual historical payment")
	var receipt_config:=ConfigFile.new()
	late.write_config(receipt_config)
	var exact_receipts:=Model.new()
	check(exact_receipts.read_config(receipt_config),"New actual payment ledger roundtrips")
	var bad_levels: Dictionary=receipt_config.get_value("upgrades","levels").duplicate()
	bad_levels["beam_1_effect"]=5
	receipt_config.set_value("upgrades","levels",bad_levels)
	check(not Model.new().read_config(receipt_config),"A rank with no matching paid/migrated entitlement is rejected")
	late.write_config(receipt_config)
	var repeated: Array=receipt_config.get_value("upgrades","receipts").duplicate(true)
	repeated.append(repeated[0].duplicate())
	receipt_config.set_value("upgrades","receipts",repeated)
	check(not Model.new().read_config(receipt_config),"Duplicate purchase receipts cannot mint a rank")
	var money_before: int=late.balance()
	var paid_before: int=late.invested
	late.refund()
	check(late.balance()==money_before+paid_before and late.available_beams()==Progression.SLOT_ORDER,"Refund preserves permanent unlocks")
	var blocked := Tracker.new();blocked.setup(Data.get_stage_ids())
	blocked.upgrades.credit(1000)
	blocked.save_path=output+"/missing_parent/cannot.cfg"
	var previous: Dictionary=blocked.upgrades.snapshot()
	check(not blocked.purchase_upgrade("beam_1_effect") and blocked.upgrades.snapshot()==previous,"Failed purchase save rolls back money/levels/receipts")
	var bad:=old_config(1);bad.set_value("upgrades","balance",1235)
	var invalid:=Model.new();check(not invalid.read_config(bad),"Inconsistent historical monetary ledger is rejected")
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene)
	scene._start_stage(0);scene._set_stage_phase(1);scene.tutorial_waiting=false;scene.set_physics_process(false)
	await physics_frame
	check(scene.beam_loadout.get_available_beams()==[1,2,3],"Production initial mission restricts loadout")
	check(scene.capture_controller.available_beams==[1,2,3] and scene.capture_controller.get_field_approach_detail(0)=="","Fresh capture guidance cannot recommend a locked field")
	check(not scene._help_text().contains("5/6") and not scene._help_text().contains("감속장:"),"Initial help follows the usable gear and current keys")
	await tap(KEY_3);check(scene.selected_beam==3,"New key3 selects clockwise, not a storage index")
	await tap(KEY_6);check(scene.selected_beam==3,"Locked screen-up slot cannot be selected")
	scene._update_hud()
	check(scene.recovery_hud.beam_slot_panels.filter(func(panel):return panel.visible).size()==3,"HUD shows only three usable slots")
	scene._start_recovery_practice(13);scene.set_physics_process(false)
	check(scene.beam_loadout.get_available_beams()==Progression.SLOT_ORDER,"Free practice has every tool")
	check(scene.progress_tracker.upgrades.available_beams()==[1,2,3] and scene.progress_tracker.upgrades.balance()==0,"Practice cannot grant progression or money")
	var classic:=Model.new();classic.read_config(old_config(1));scene.progress_tracker.upgrades=classic
	scene._start_recovery_practice(0);scene.set_physics_process(false);await tap(KEY_2);await tap(KEY_1)
	check(scene.selected_beam==0 and scene.input_router.beam_index_by_slot==range(8),"Old save keeps classic key1 screen-up")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT);scene.recovery_menu.upgrades=classic
	scene.recovery_menu._select_menu_stage(14,true)
	check(scene.recovery_menu.stage_buttons.size()==15 and scene.recovery_menu.stage_buttons[14].has_focus(),"Keyboard can reach the expanded stage list")
	if DisplayServer.get_name()!="headless":
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/stage_list.png")
		scene.progress_tracker.upgrades=Model.new();scene.recovery_menu.upgrades=scene.progress_tracker.upgrades;scene._start_stage(0);scene._set_stage_phase(1);scene.set_physics_process(false);scene._update_hud()
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/initial_three.png")
		scene._set_ui_mode(Data.MODE_STAGE_SELECT);scene._open_upgrades()
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/initial_maintenance.png")
	FileAccess.open(output+"/unlock_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("UNLOCK_PROGRESSION_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	self.paused=false;scene.queue_free();await process_frame;quit(0 if failures==0 else 1)
