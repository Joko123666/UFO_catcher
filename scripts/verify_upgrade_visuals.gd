extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Tracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const Visuals := preload("res://scripts/recovery/recovery_upgrade_visuals.gd")
const Preview := preload("res://scripts/recovery/recovery_upgrade_preview.gd")
var output := "res://build/upgrade_visuals_20261023/checks"
var scene: Node
var checks: Array = []
var failures := 0
var shots := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks.append({"passed":ok,"check":message})
	if not ok: failures += 1; push_error(message)

func settle() -> void:
	for i in range(5): await process_frame

func key(code: Key) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = true
	Input.parse_input_event(e); Input.flush_buffered_events(); await settle()
	e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); Input.flush_buffered_events(); await settle()

func select(id: String) -> void:
	var menu: CanvasLayer = scene.upgrade_menu
	for i in range(menu.items.size()):
		if menu.items[i].id == id:
			menu.list.select(i); menu.list.ensure_current_is_visible(); menu.refresh(); return
	check(false,"Selectable upgrade exists: "+id)

func bounds(node: Node) -> void:
	if node is Control and node.is_visible_in_tree() and node is not ItemList:
		var rect: Rect2 = node.get_global_rect()
		check(Rect2(-1,-1,1922,1082).encloses(rect),"Visible maintenance control fits canvas: "+str(node.get_path()))
		if node is Label and node.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(node.size.x+1 >= node.get_minimum_size().x,"Label retains readable width: "+node.text)
	for child in node.get_children(): bounds(child)

func shot(name: String) -> void:
	if is_instance_valid(scene): scene._update_hud()
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/"+name+".png"); shots += 1

func run() -> void:
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var model := Model.new()
	for stage in Data.STAGE_CONFIGS: model.record_clear(stage.id)
	model.credit(50000)
	var preview := Preview.new(); root.add_child(preview)
	for item in Model.catalog():
		check(Visuals.icon(item.id) != null,"Shared icon exists: "+item.id)
		var last := {}
		for rank in range(6):
			model.levels[item.id] = rank
			var before := model.snapshot()
			preview.configure(model,item.id)
			check(model.snapshot() == before,"Preview never spends, unlocks or changes saved ranks: %s/%d" % [item.id,rank])
			check(preview.can_preview == (rank<5),"Maximum rank never previews a nonexistent sixth rank: %s/%d" % [item.id,rank])
			var state: Dictionary = preview.current
			check(rank == 0 or state != last,"Each installed rank changes the shared appearance: %s/%d" % [item.id,rank])
			last = state.duplicate()
		model.levels.erase(item.id)
	preview.queue_free(); await settle()
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); scene.mission_briefing_enabled = false; scene.event_scenes_enabled = false
	root.add_child(scene); scene.set_physics_process(false)
	var tracker: RefCounted = scene.progress_tracker
	tracker.save_path = output+"/test_records.cfg"
	for stage in Data.STAGE_CONFIGS: tracker.upgrades.record_clear(stage.id)
	tracker.upgrades.credit(50000)
	for id in ["ship_fuel","ship_hull","ship_efficiency","ship_speed","beam_1_effect","beam_1_efficiency","beam_6_effect","beam_6_efficiency","beam_7_effect","beam_7_efficiency"]:
		for rank in range(3): check(tracker.purchase_upgrade(id),"Valid saved visual upgrade: "+id)
	var saved: Dictionary = tracker.upgrades.snapshot()
	var restored := Tracker.new(); restored.setup(Data.get_stage_ids(),tracker.save_path)
	check(restored.upgrades.snapshot() == saved,"Visuals derive from existing save fields without migration or balance loss")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._open_upgrades(); await settle()
	check(scene.upgrade_menu.list.has_focus(),"Maintenance starts at the upgrade list")
	await key(KEY_E); check(scene.upgrade_menu.category == 1 and scene.upgrade_menu.items.all(func(i):return i.id.begins_with("beam_")),"E selects only available beam upgrades")
	select("beam_7_efficiency")
	await key(KEY_E); check(scene.upgrade_menu.category == 2 and scene.upgrade_menu.items.size() == 4,"E selects four ship modules")
	await key(KEY_Q)
	check(scene.upgrade_menu.items[scene.upgrade_menu.selected()].id == "beam_7_efficiency" and scene.upgrade_menu.list.get_v_scroll_bar().value > 0,"Returning to a category restores selection and scrolls it into view")
	await key(KEY_E)
	select("ship_fuel")
	await key(KEY_DOWN); check(scene.upgrade_menu.items[scene.upgrade_menu.selected()].id != "ship_fuel","Down changes selection without buying")
	var before_enter: Dictionary = tracker.upgrades.snapshot()
	await key(KEY_ENTER); check(tracker.upgrades.snapshot() == before_enter,"Enter on the list does not purchase")
	select("ship_fuel"); scene.upgrade_menu.list.grab_focus()
	await key(KEY_H); check(is_instance_valid(scene.help_overlay),"H opens keyboard help from maintenance")
	await key(KEY_ESCAPE); check(scene.upgrade_menu.list.has_focus(),"Help returns exact list focus")
	await key(KEY_TAB); check(root.gui_get_focus_owner() == scene.upgrade_menu.purchase_button,"Tab reaches explicit purchase button")
	var price: int = tracker.upgrades.purchase_cost("ship_fuel")
	var cash: int = tracker.upgrades.balance()
	await key(KEY_ENTER)
	check(tracker.upgrades.level("ship_fuel") == 4 and tracker.upgrades.balance() == cash-price,"Enter purchases one rank at the existing price")
	check(scene.upgrade_menu.preview.current.ship_fuel == 4 and scene.upgrade_menu.preview.upcoming.ship_fuel == 5,"Successful purchase immediately refreshes both images")
	check(not scene.upgrade_menu.status.text.is_empty(),"Purchase confirmation stays visible")
	for resolution in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size = resolution
		for id in ["ship_fuel","beam_1_effect","beam_7_effect"]:
			scene.upgrade_menu.set_category(0); select(id); await settle(); bounds(scene.upgrade_menu.ui)
			await shot(str(resolution.x)+"_"+id)
		tracker.upgrades.wallet_balance = 0; scene.upgrade_menu.refresh()
		check(scene.upgrade_menu.purchase_button.disabled and scene.upgrade_menu.status.text == "잔액 부족","Insufficient cash disables the explicit purchase action")
		await shot(str(resolution.x)+"_poor"); tracker.upgrades.wallet_balance = cash-price
		tracker._writes_allowed = false; scene.upgrade_menu.save_blocked = true; scene.upgrade_menu.refresh()
		check(scene.upgrade_menu.purchase_button.disabled and scene.upgrade_menu.refund_button.disabled,"Save restriction blocks purchases and refunds")
		await shot(str(resolution.x)+"_blocked")
		tracker._writes_allowed = true; scene.upgrade_menu.save_blocked = false; scene.upgrade_menu.refresh()
	root.size = Vector2i(1920,1080)
	scene._start_stage(9); scene._set_stage_phase(1); scene._set_targets_frozen(true)
	check(scene.ship_appearance.appearance.ship_fuel == 4,"Next mission shows the purchased tank rank")
	scene._set_selected_beam(6)
	check(scene.ship_appearance.emitter.appearance.effect == 3 and scene.ship_appearance.emitter.appearance.beam == 6,"Equipment switching selects the matching installed emitter")
	check(scene.field_controller.deploy(6,Vector2(800,630),1000),"Upgraded slow field can deploy")
	var field: Node2D = scene.field_controller.fields[6]
	check(field.visual_effect_rank == 3 and field.visual_efficiency_rank == 3 and is_equal_approx(field.radius,tracker.upgrades.field_config(6).radius),"Field markings reflect ranks without changing the actual radius")
	await shot("gameplay_upgraded")
	# Purchases use the saved model; an already started mission owns its snapshot.
	scene._set_ui_mode(Data.MODE_RESULT); scene._open_upgrades()
	check(tracker.purchase_upgrade("beam_1_effect"),"Prepare a post-mission effect purchase")
	check(scene.beam_loadout.upgrades.level("beam_1_effect") == 3,"Mission performance snapshot is not mutated by maintenance")
	scene.upgrade_menu.refund_button.grab_focus(); await key(KEY_ENTER)
	check(tracker.upgrades.installed_levels() == 0 and scene.upgrade_menu.preview.current.ship_fuel == 0,"Refund restores the current base appearance")
	check(scene.upgrade_menu.list.has_focus(),"A disabled refund button returns focus to the list")
	var reload := Tracker.new(); reload.setup(Data.get_stage_ids(),tracker.save_path)
	check(reload.upgrades.snapshot() == tracker.upgrades.snapshot(),"Refund persists money and base appearance")
	scene._start_stage(9); scene._set_stage_phase(1); scene._set_targets_frozen(true)
	check(scene.ship_appearance.appearance == Visuals.state(null,scene.beam_loadout.selected_beam),"Next mission resets every cosmetic module after refund")
	await shot("gameplay_base")
	# Fresh saves keep equipment locks and training caps in the presentation.
	tracker.setup(Data.get_stage_ids()); tracker.upgrades.credit(500)
	scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._open_upgrades(); await settle()
	check(scene.upgrade_menu.items.size() == 10,"Fresh maintenance excludes five locked tools")
	select("ship_fuel"); check(tracker.purchase_upgrade("ship_fuel"),"Prepare fresh rank cap")
	scene.upgrade_menu.refresh()
	check(not scene.upgrade_menu.preview.can_preview and scene.upgrade_menu.preview.current == scene.upgrade_menu.preview.upcoming and scene.upgrade_menu.purchase_button.disabled,"Training cap shows installed image instead of unavailable next rank")
	await shot("training_cap")
	scene.queue_free(); await settle()
	FileAccess.open(output+"/upgrade_visual_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"captures":shots},"\t"))
	print("UPGRADE_VISUAL_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size()," captures=",shots)
	quit(0 if failures==0 else 1)
