extends SceneTree

const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")
const Campaign := preload("res://scripts/recovery/recovery_campaign.gd")
var output := "res://build/stage_upgrade_targets_20261023/checks"
var checks: Array = []
var rows: Array = []
var failures := 0

func tap(code: Key) -> void:
	var event := InputEventKey.new(); event.keycode = code; event.physical_keycode = code; event.pressed = true
	Input.parse_input_event(event); Input.flush_buffered_events()
	for i in range(3): await process_frame
	event = event.duplicate(); event.pressed = false; Input.parse_input_event(event); Input.flush_buffered_events()
	for i in range(3): await process_frame

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok: failures += 1; push_error(label)

func run() -> void:
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280,720)
	for quality in [1.0,0.85,0.5]:
		var model := Model.new()
		for stage in range(Data.STAGE_CONFIGS.size()):
			var targets := Model.stage_targets(stage)
			var purchases := 0
			for id in targets:
				check(model.rank_cap(id)>=int(targets[id]),"Entry target is unlocked and trained M%d %s" % [stage+1,id])
				while model.level(id)<int(targets[id]) and model.purchase_cost(id)>0 and model.balance()>=model.purchase_cost(id):
					check(model.purchase(id),"Affordable rank purchased")
					purchases += 1
			var missing := model.target_deficits(stage)
			if quality>=0.85: check(missing.is_empty(),"No repeat grinding required at %.0f%% cargo quality M%d" % [quality*100,stage+1])
			check(model.can_start_stage(stage),"Recommendations never gate entry M%d" % (stage+1))
			var state := model.snapshot()
			model.maintenance_catalog(stage)
			check(model.snapshot()==state,"Opening recommendations never spends, grants or downgrades")
			if quality==1.0 and stage==1: check(purchases==1,"First transport recommendation leaves room for optional headroom")
			if quality==1.0 and stage==7: check(purchases==1,"Shield lesson separates effect rank from optional efficiency")
			if quality==1.0 and stage==10: check(purchases==0,"Adequate stage needs no purchase")
			var config := ConfigFile.new(); model.write_config(config)
			var restored := Model.new()
			check(restored.read_config(config) and restored.snapshot()==state,"Rank targets preserve current save and paid receipts")
			rows.append({"stage":stage+1,"quality":quality,"targets":targets,"levels":model.levels.duplicate(),"purchases":purchases,"balance":model.balance(),"deficits":missing})
			var stage_id: String = Data.STAGE_CONFIGS[stage].id
			var reward := Economy.settlement(stage_id,true,1,[true],[quality*100],[100.0],100,true)
			model.credit(reward.amount); model.record_clear(stage_id)
		check(model.balance()>=0,"Low-quality campaign cannot overspend")
	var reserve_model := Model.new()
	for stage in range(15):
		for id in Model.purchase_targets(stage,true):
			while reserve_model.level(id)<int(Model.purchase_targets(stage,true)[id]):
				var bought := reserve_model.purchase(id)
				check(bought,"Optional full profile remains affordable and trained")
				if not bought: break
		reserve_model.claim_stage(Data.STAGE_CONFIGS[stage].id)
	check(reserve_model.installed_levels()==28 and reserve_model.invested==5610,"Splitting recommendations preserves every former optional rank and price")
	check(reserve_model.balance() <= 1600, "Full-quality reserve path limits unused cash after the finale")
	var careful := Model.new()
	for stage in range(15):
		var goals := Model.purchase_targets(stage,true)
		for id in goals:
			while careful.level(id)<int(goals[id]):
				var bought := careful.purchase(id)
				check(bought,"Optional ranks affordable at 85%% quality before M%d" % (stage+1))
				if not bought: break
		var stage_id: String = Data.STAGE_CONFIGS[stage].id
		var payment := Economy.settlement(stage_id,true,1,[true],[85.0],[100.0],100,true)
		careful.credit(payment.amount)
		careful.record_clear(stage_id)
	check(careful.installed_levels()==28, "Optional progression needs no repeats at 85% and full exit integrity")
	check(Model.stage_targets(14).beam_0_effect==4 and Model.reserve_targets(14).beam_0_effect==5,"Final lift rank 5 is headroom beyond transport rank 4")
	check(not Model.stage_targets(1).has("ship_fuel") and Model.reserve_targets(1).ship_fuel==1,"Early fuel capacity is explicit optional headroom")
	for stage in range(15):
		check(not Model.stage_targets(stage).keys().any(func(id):return id.ends_with("efficiency") or id=="ship_fuel"),"Fuel reserves never become compulsory transport recommendations")
	var legacy := Model.new(); legacy.legacy_keys = true; legacy.legacy_beams.assign([0,1,2,3,4,5,6,7]); legacy.retained_caps["beam_0_effect"] = 5
	legacy.levels["beam_0_effect"] = 5; legacy.credit(12345)
	var before := legacy.snapshot(); legacy.maintenance_catalog(0); legacy.maintenance_catalog(14)
	check(legacy.snapshot()==before,"Higher legacy performance, money and unlock rights survive target changes")
	var copy := Model.stage_targets(14); copy.clear()
	check(not Model.stage_targets(14).is_empty(),"Target callers cannot mutate campaign data")
	var stages: Array = Campaign.STAGES.duplicate(true)
	stages[0].growth.recommended = []
	stages[1].growth.recommended = ["ship_fuel","ship_hull","ship_speed"]
	check(Campaign.validate_growth(Model.catalog().map(func(item):return item.id),stages).is_empty(),"Authoring no longer limits recommendations to one or two")
	var complete := Model.new()
	for stage in Data.STAGE_CONFIGS: complete.record_clear(stage.id)
	complete.credit(20000)
	for id in Model.stage_targets(14): complete.levels[id] = Model.stage_targets(14)[id]
	check(complete.maintenance_catalog(14).all(func(item):return not item.recommended),"Meeting all targets does not generate arbitrary replacement purchases")
	check(complete.purchase("beam_7_effect"),"Optional field purchase remains available beyond target ranks")
	check(complete.maintenance_catalog(100).all(func(item):return not item.recommended),"Unknown future missions have no invented targets")
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); root.add_child(scene); scene.set_physics_process(false)
	if DisplayServer.get_name()!="headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	var tracker: RefCounted = scene.progress_tracker
	tracker.save_path = output+"/keyboard_save.cfg"
	tracker.upgrades.claim_stage(Data.STAGE_CONFIGS[0].id)
	scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene.recovery_menu._select_menu_stage(1,true); scene._open_upgrades()
	for i in range(5): await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/stage2_before.png")
	for id in Model.purchase_targets(1,true):
		var menu: CanvasLayer = scene.upgrade_menu
		for i in range(menu.items.size()):
			if menu.items[i].id==id: menu.list.select(i)
		menu.refresh(); menu.list.grab_focus()
		check(menu.rank_label.text.contains("운반 권장 1" if Model.stage_targets(1).has(id) else "여유 선택 1"),"UI distinguishes transport recommendations from optional reserves")
		var cash: int = tracker.upgrades.balance()
		await tap(KEY_RIGHT)
		check(menu.purchase_button.has_focus() and tracker.upgrades.balance()==cash,"Focus change never auto-buys target ranks")
		await tap(KEY_ENTER)
		check(tracker.upgrades.level(id)==1 and not menu.list.get_item_text(menu.selected()).begins_with("운반 · ") and not menu.list.get_item_text(menu.selected()).begins_with("여유 · "),"Reaching a target immediately removes its recommendation")
	check(tracker.upgrades.installed_levels()==3 and tracker.upgrades.balance()==34,"Keyboard buys three ranks before starting the second mission")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/stage2_ready.png")
	var restored_tracker = load("res://scripts/recovery/recovery_progress_tracker.gd").new()
	restored_tracker.setup(Data.get_stage_ids(),tracker.save_path)
	check(restored_tracker.upgrades.snapshot()==tracker.upgrades.snapshot(),"Variable-count keyboard purchases reload without loss")
	scene.queue_free(); await process_frame
	FileAccess.open(output+"/stage_upgrade_targets.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"rows":rows,"failures":failures},"\t"))
	print("STAGE_UPGRADE_TARGETS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
