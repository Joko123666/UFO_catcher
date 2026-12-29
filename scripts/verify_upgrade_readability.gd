extends "res://scripts/verify_upgrade_visuals.gd"

var pixel_rows: Array = []
var representative := ["ship_fuel","ship_hull","ship_efficiency","ship_speed","beam_1_effect","beam_1_efficiency","beam_6_effect","beam_7_efficiency"]

func _initialize() -> void:
	output = "res://build/upgrade_readability_20261023/checks"
	super._initialize()

func shift_tab() -> void:
	var e := InputEventKey.new(); e.keycode = KEY_TAB; e.physical_keycode = KEY_TAB; e.shift_pressed = true; e.pressed = true
	Input.parse_input_event(e); Input.flush_buffered_events(); await settle()
	e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); Input.flush_buffered_events(); await settle()

func held_key(code: Key) -> void:
	var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = true
	Input.parse_input_event(e); Input.flush_buffered_events(); await settle()
	for i in range(6):
		var repeated: InputEventKey = e.duplicate(); repeated.echo = true
		Input.parse_input_event(repeated); Input.flush_buffered_events(); await settle()
	e.pressed = false; Input.parse_input_event(e); Input.flush_buffered_events(); await settle()

func screen_crop(rect: Rect2) -> Image:
	await settle(); await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var factor := Vector2(frame.get_size()) / Vector2(1920,1080)
	return frame.get_region(Rect2i(Vector2i(rect.position*factor),Vector2i(rect.size*factor)))

func changed_pixels(a: Image, b: Image) -> int:
	check(a.get_size() == b.get_size(),"Pixel comparison uses equal viewports")
	var count := 0
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			var ca := a.get_pixel(x,y); var cb := b.get_pixel(x,y)
			if maxf(absf(ca.r-cb.r),maxf(absf(ca.g-cb.g),absf(ca.b-cb.b))) > 0.06: count += 1
	return count

func world_region(id: String) -> Rect2:
	if id.begins_with("ship_"):
		var anchor: Vector2 = Visuals.module_anchors(id)[-1]
		var local := Visuals.module_rect(id,5).grow(5)
		return Rect2(scene.ufo.global_position+anchor+local.position,local.size)
	if int(id.split("_")[1]) >= 6: return Rect2(1050,520,100,80)
	return Rect2(scene.beam_emitter_pivot.global_position+Vector2(-80,2),Vector2(160,100))

func run() -> void:
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280,720)
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); scene.mission_briefing_enabled = false; scene.event_scenes_enabled = false
	root.add_child(scene); scene.set_physics_process(false)
	var model: RefCounted = scene.progress_tracker.upgrades
	for stage in Data.STAGE_CONFIGS: model.record_clear(stage.id)
	model.credit(50000)
	scene._start_stage(9); scene._set_stage_phase(1); scene._set_targets_frozen(true)
	var rendered := DisplayServer.get_name() != "headless"
	for item in Model.catalog():
		var last_preview: Image
		var last_world: Image
		for level in range(6):
			# Synthetic visual fixtures only; no saves or physical control policy.
			model.levels[item.id] = level
			scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._open_upgrades(); select(item.id)
			await settle()
			var before: Dictionary = model.snapshot()
			check(scene.upgrade_menu.preview.current == Visuals.state(model, int(item.id.split("_")[1]) if item.id.begins_with("beam_") else 1),"Selected comparison reflects the installed fixture: %s/%d" % [item.id,level])
			var preview_rect := Rect2(scene.upgrade_menu.preview.global_position+Vector2(8,38),Vector2(scene.upgrade_menu.preview.size.x*0.5-16,scene.upgrade_menu.preview.size.y-46))
			var preview_image: Image
			if rendered: preview_image = await screen_crop(preview_rect)
			check(model.snapshot() == before,"Visual inspection does not change money or ranks")
			scene._set_ui_mode(Data.MODE_PLAYING)
			var beam := int(item.id.split("_")[1]) if item.id.begins_with("beam_") else 1
			scene._set_selected_beam(beam); scene.ship_appearance.apply(model,beam)
			if beam >= 6:
				scene.field_controller.upgrades = model
				check(scene.field_controller.deploy(beam,Vector2(1100,550),1000),"Render the installed field fixture")
			scene._update_hud()
			var region := world_region(item.id)
			check(Rect2(0,0,1440,1080).encloses(region),"Installed component stays completely in the recovery viewport: %s/%d" % [item.id,level])
			if rendered:
				var world_image := await screen_crop(region)
				if level > 0:
					var ui_delta := changed_pixels(last_preview,preview_image)
					var world_delta := changed_pixels(last_world,world_image)
					check(ui_delta >= 12,"Adjacent ranks change preview artwork beyond text: %s/%d (%d pixels)" % [item.id,level,ui_delta])
					check(world_delta >= 12,"Adjacent ranks change visible world artwork: %s/%d (%d pixels)" % [item.id,level,world_delta])
					pixel_rows.append({"id":item.id,"from":level-1,"to":level,"preview_pixels":ui_delta,"world_pixels":world_delta})
				if level in [0,3,5] and item.id in representative:
					preview_image.save_png(output+"/"+item.id+"_"+str(level)+"_preview.png")
					world_image.save_png(output+"/"+item.id+"_"+str(level)+"_world.png")
				last_preview = preview_image; last_world = world_image
		model.levels.erase(item.id)
	# Real key events: safe two-step accept, quick return, stable focus order.
	scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._open_upgrades(); select("beam_1_effect")
	await settle()
	await key(KEY_END); check(scene.upgrade_menu.selected() == scene.upgrade_menu.items.size()-1,"End reaches the final upgrade")
	await key(KEY_DOWN); check(scene.upgrade_menu.selected() == scene.upgrade_menu.items.size()-1 and scene.upgrade_menu.list.has_focus(),"Down stops at the final upgrade")
	await key(KEY_HOME); check(scene.upgrade_menu.selected() == 0,"Home restores the first upgrade")
	await key(KEY_UP); check(scene.upgrade_menu.selected() == 0 and scene.upgrade_menu.list.has_focus(),"Up stops at the first upgrade")
	await key(KEY_DOWN); check(scene.upgrade_menu.selected() == 1,"Down advances exactly one row")
	await key(KEY_UP); check(scene.upgrade_menu.selected() == 0,"Up restores the previous row")
	await held_key(KEY_DOWN); check(scene.upgrade_menu.selected()==7,"Initial press and six echoes advance seven rows")
	await key(KEY_HOME)
	await key(KEY_PAGEDOWN); check(scene.upgrade_menu.selected()>0,"PageDown advances a visible page of upgrades")
	await key(KEY_PAGEDOWN); check(scene.upgrade_menu.list.get_v_scroll_bar().value>0,"A further PageDown scrolls the remaining upgrades into view")
	var last_page: int = scene.upgrade_menu.selected()
	await key(KEY_PAGEUP); check(scene.upgrade_menu.selected()<last_page,"PageUp returns toward the earlier upgrades")
	select("beam_1_effect"); scene.upgrade_menu.list.grab_focus()
	await key(KEY_RIGHT); check(scene.upgrade_menu.purchase_button.has_focus(),"Right reaches purchase without walking the tab chain")
	await key(KEY_LEFT); check(scene.upgrade_menu.list.has_focus(),"Left returns to the same selected upgrade")
	var cash: int = model.balance()
	await key(KEY_ENTER)
	check(scene.upgrade_menu.purchase_button.has_focus() and model.balance() == cash,"First Enter selects the purchase action without spending")
	await key(KEY_ENTER); check(model.level("beam_1_effect") == 1,"A released second Enter buys one rank")
	await held_key(KEY_ENTER); check(model.level("beam_1_effect") == 2,"Held Enter echoes cannot buy extra ranks")
	await held_key(KEY_SPACE); check(model.level("beam_1_effect") == 3,"Held Space echoes cannot buy extra ranks")
	await key(KEY_TAB); check(scene.upgrade_menu.back_button.has_focus(),"Tab after purchase reaches return before refund")
	await shift_tab(); check(scene.upgrade_menu.purchase_button.has_focus(),"Shift+Tab reverses the same focus order")
	await key(KEY_LEFT)
	var focused := root.gui_get_focus_owner()
	await key(KEY_H); await key(KEY_ESCAPE)
	check(root.gui_get_focus_owner() == focused,"Help restores the exact focused control")
	var focus_style: StyleBoxFlat = scene.upgrade_menu.list.get_theme_stylebox("focus")
	check(focus_style.border_color == Color("ffd078") and focus_style.border_width_left>=3,"Keyboard focus has an amber border distinct from selection")
	model.wallet_balance = 0; scene.upgrade_menu.refresh(); scene.upgrade_menu.list.grab_focus()
	await key(KEY_TAB); check(scene.upgrade_menu.back_button.has_focus(),"Tab skips an unaffordable purchase instead of trapping focus")
	model.wallet_balance = cash-model.invested; scene.upgrade_menu.refresh()
	for resolution in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size = resolution
		for id in ["ship_hull","beam_1_effect","beam_6_efficiency"]:
			select(id); scene.upgrade_menu.list.grab_focus(); await settle(); bounds(scene.upgrade_menu.ui)
			await shot(str(resolution.x)+"_"+id)
		# A fully installed ship at its actual recovery position.
		for id in ["ship_fuel","ship_hull","ship_efficiency","ship_speed"]: model.levels[id] = 5
		scene._start_stage(9); scene._set_stage_phase(1); scene._set_targets_frozen(true)
		await shot(str(resolution.x)+"_world_max")
		for id in ["ship_fuel","ship_hull","ship_efficiency","ship_speed"]: model.levels.erase(id)
		scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._open_upgrades()
	scene.queue_free(); await settle()
	FileAccess.open(output+"/readability_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"captures":shots,"pixel_pairs":pixel_rows,"pixel_threshold_scope":"Detects missing/clipped/static art at 1280x720, not human recognition or success rates."},"\t"))
	print("UPGRADE_READABILITY_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size()," captures=",shots," pixel_pairs=",pixel_rows.size())
	quit(0 if failures==0 else 1)
