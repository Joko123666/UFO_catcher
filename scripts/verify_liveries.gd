extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Tracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const Paint := preload("res://scripts/recovery/recovery_liveries.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")
var output := "res://build/liveries_" + str(Time.get_ticks_usec())
var failures := 0
var checks := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func tap(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for frame in 3: await process_frame

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + "/" + label + ".png")

func load_tracker(path: String) -> RefCounted:
	var tracker := Tracker.new()
	tracker.setup(Data.get_stage_ids(),path)
	return tracker

func check_first_run(quality: float) -> void:
	var model := Model.new()
	for i in range(15):
		for id in Model.stage_targets(i):
			while model.level(id)<Model.stage_targets(i)[id]:
				if not model.purchase(id):
					check(false,"Transport remains affordable after painting M%d" % (i+1))
					break
		var stage_id: String = Data.STAGE_CONFIGS[i].id
		var payment := Economy.settlement(stage_id,true,1,[true],[quality],[100.0],100,true)
		model.record_clear(stage_id)
		model.credit(payment.amount)
		for id in Paint.OPTIONS:
			if Paint.OPTIONS[id].mission == i+1:
				check(model.change_livery(id),"Buy on first unlock M%d at %.0f quality" % [i+1,quality])
	check(model.invested == 1850 and model.livery_payments.size()==4 and model.balance()==model.earned_total-6100,"All transport ranks remain funded")
	print("PAINT_BUDGET quality=",quality," remaining=",model.balance())

func check_ledger() -> void:
	var path := output + "/ledger.cfg"
	var a := load_tracker(path)
	var model: RefCounted = a.upgrades
	var base: Dictionary = model.snapshot()
	check(not model.change_livery("sunset") and model.snapshot()==base,"No purchase before unlock")
	for i in range(15):
		for key in Paint.OPTIONS:
			if key != Paint.STANDARD:
				check(model.livery_unlocked(key)==(i>=Paint.OPTIONS[key].mission), "Clear requirement %d %s" % [i,key])
		for id in Model.stage_targets(i):
			while model.level(id) < Model.stage_targets(i)[id]:
				if not model.purchase(id):
					check(false, "Cosmetics must leave enough for transport")
					break
		model.claim_stage(Data.STAGE_CONFIGS[i].id)
	check(model.balance()==5257 and model.invested==1850,"Full transport run has the same available funds")
	a.commissions[1]=true
	check(a.mark_event_seen("paint_probe"),"Baseline writes events and marks")
	var saved := FileAccess.get_sha256(path)
	var stale := load_tracker(path)
	var before: Dictionary = stale.upgrades.snapshot()
	check(a.change_livery("sunset"),"Purchase first finish")
	check(FileAccess.file_exists(path+".v6.bak") and FileAccess.get_sha256(path+".v6.bak")==saved,"First purchase backs up original file byte for byte")
	check(not stale.change_livery("nebula") and stale.save_error==ERR_ALREADY_IN_USE and stale.upgrades.snapshot()==before,"Conflicting writer preserves selection and cash")
	check(not a.change_livery("sunset") and model.balance()==4807,"Duplicate action cannot charge again")
	for id in ["nebula","aurora","return"]:
		check(a.change_livery(id),"Buy finish "+id)
	check(model.balance()==1007 and model.invested==1850 and model.earned_total==7107,"All four finishes and transport share one wallet")
	check(a.change_livery("standard") and a.change_livery("return") and model.balance()==1007,"Owned finishes switch free")
	var b := load_tracker(path)
	check(b.upgrades.snapshot()==model.snapshot() and b.is_event_seen("paint_probe") and b.commissions[1],"Paint, receipts and independent progress survive reload")
	check(b.refund_upgrades() and b.upgrades.balance()==2857 and b.upgrades.livery=="return","Upgrade reset leaves paint and its deposit intact")
	check(b.change_livery("nebula",true) and b.upgrades.livery=="return","Returning an inactive finish keeps the current one")
	check(b.change_livery("return",true) and b.upgrades.livery=="standard","Returning active paint restores standard")
	check(not b.change_livery("return",true),"No duplicate credit")
	check(b.change_livery("sunset",true) and b.change_livery("aurora",true) and b.upgrades.balance()==7107,"All deposits can be reclaimed")
	check(load_tracker(path).upgrades.snapshot()==b.upgrades.snapshot(),"Last refund remains readable")
	var poor := Model.new()
	poor.record_clear(Data.STAGE_CONFIGS[6].id)
	poor.credit(449)
	check(not poor.change_livery("sunset") and poor.balance()==449,"Insufficient cash is rejected")
	var config := ConfigFile.new()
	model.write_config(config)
	config.set_value("upgrades","livery","unowned")
	check(not Model.new().read_config(config),"Reject unknown active finish")
	config.set_value("upgrades","livery","return")
	config.set_value("upgrades","livery_payments",{"return":-1})
	check(not Model.new().read_config(config),"Reject forged payment")
	config.set_value("upgrades","livery_payments",{"return":4250})
	var historical := Model.new()
	check(historical.read_config(config) and historical.change_livery("return",true) and historical.balance()==5257,"Refund uses recorded historical price")
	config.set_value("upgrades","livery_payments",{"return":4249})
	check(not Model.new().read_config(config),"A one-dollar imbalance invalidates a paid ledger")

func run() -> void:
	check_first_run(100.0)
	check_first_run(85.0)
	check_ledger()
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280,720)
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true)
	scene.mission_briefing_enabled = false
	scene.event_scenes_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	var tracker: RefCounted = scene.progress_tracker
	tracker.save_path = output + "/keyboard.cfg"
	var model: RefCounted = tracker.upgrades
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	scene._open_upgrades()
	var menu: CanvasLayer = scene.upgrade_menu
	await tap(KEY_Q)
	await tap(KEY_END)
	check(menu.category==3 and menu.selected()==4 and menu.list.has_focus() and menu.purchase_button.disabled,"Keyboard reaches locked paint preview")
	await tap(KEY_ENTER)
	check(menu.list.has_focus() and model.livery=="standard","Locked selection never grabs purchase focus")
	for stage in Data.STAGE_CONFIGS: model.claim_stage(stage.id)
	check(tracker.purchase_upgrade("ship_fuel"),"Prepare a real ship module")
	menu.refresh()
	var before: Dictionary = model.snapshot()
	await tap(KEY_E)
	await tap(KEY_Q)
	check(menu.selected()==4 and menu.preview.upcoming.livery=="return" and menu.preview.current.livery=="standard","Returning to paint restores the preview")
	await shot("paint_menu")
	await tap(KEY_ENTER)
	check(menu.purchase_button.has_focus() and model.snapshot()==before,"First Enter only moves focus")
	await tap(KEY_ENTER)
	check(menu.list.has_focus() and model.balance()==before.balance-1700 and model.livery=="return","Second Enter buys and equips one finish")
	check(model.levels==before.levels and model.receipts==before.receipts and model.claimed_stages==before.claimed,"Presentation cannot change upgrades or mission access")
	await tap(KEY_HOME)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	check(model.livery=="standard" and model.balance()==before.balance-1700,"Keyboard switches to standard at zero cost")
	await tap(KEY_END)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	check(model.livery=="return" and model.balance()==before.balance-1700,"Reapplying paid paint stays free")
	await tap(KEY_ESCAPE)
	scene._start_stage(13)
	scene._update_hud()
	check(scene.view_state.flight.livery=="return","Entry receives the equipped paint")
	await shot("paint_entry")
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	scene._set_targets_frozen(true)
	scene._set_selected_beam(6)
	scene._update_hud()
	check(scene.ship_appearance.hull.material is ShaderMaterial and scene.ship_appearance.appearance.livery=="return","Paint persists in recovery through equipment changes")
	check(scene.ship_appearance.appearance.ship_fuel==1 and scene.fuel==model.fuel_capacity(Data.STAGE_CONFIGS[13].fuel),"Fuel and real module still apply")
	await shot("paint_recovery")
	scene._set_stage_phase(Data.PHASE_ESCAPE)
	scene._update_hud()
	check(scene.view_state.flight.livery=="return","Exit keeps the same finish")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	scene._open_upgrades()
	menu=scene.upgrade_menu
	await tap(KEY_Q)
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	check(menu.refund_button.has_focus() and menu.selected()==4,"Reopened tab selects current finish and reaches its return action")
	await tap(KEY_ENTER)
	check(model.balance()==before.balance and model.livery=="standard" and model.level("ship_fuel")==1,"Keyboard return preserves upgrades")
	check(load_tracker(tracker.save_path).upgrades.snapshot()==model.snapshot(),"Keyboard transaction survives restart")
	await tap(KEY_ESCAPE)
	scene._start_stage(13,true)
	check(scene.ship_appearance.hull.material==null,"Returning paint restores the original next-flight hull")
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("LIVERY_CHECKS: ", "PASS" if failures==0 else "FAIL", " checks=",checks)
	quit(0 if failures==0 else 1)
