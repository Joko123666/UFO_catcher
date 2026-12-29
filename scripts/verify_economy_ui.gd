extends "res://scripts/verify_liveries.gd"

# UI fixtures use real keyboard events, settlement, and an isolated save.
# Stage completions below are authored end states, not playtest results.
func run() -> void:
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
	var path := output + "/settlement.cfg"
	tracker.save_path = path
	var model: RefCounted = tracker.upgrades
	check(model.transport_plan(0).cost==0 and model.transport_plan(14).cost==80,"No locked purchases or unattainable ranks in a new wallet")
	for i in 6: model.record_clear(Data.STAGE_CONFIGS[i].id)
	check(model.transport_plan(6).cost==720,"Each attainable transport rank counted once")
	model.credit(898)
	for id in Model.stage_targets(6):
		for rank in Model.stage_targets(6)[id]:
			check(model.purchase(id),"Prepare M7 transport "+id)
	scene._start_stage(6)
	for state in scene.target_states:
		state.body.freeze = true
		state.recovered = true
	scene.target_states[1].health *= 0.5
	scene.recovered_count = 2
	scene.escape_cargo_integrity = 80
	tracker.save_path = output + "/missing/records.cfg"
	scene._finish_stage(true,"Settlement fixture")
	var summary: Label = scene.recovery_menu.result_summary_label
	check(tracker.can_retry_settlement() and model.balance()==178 and not model.livery_unlocked("sunset") and not summary.text.contains("노을"),"Save failure cannot unlock a finish")
	tracker.save_path = path
	await tap(KEY_R)
	check(tracker.last_money_reward==322 and model.balance()==500 and summary.text.contains("초회 +210"),"Condition, escape and first bonus paid once")
	check(summary.text.contains("도색 노을") and summary.text.contains("U 정비"),"Successful retry announces new paint")
	await shot("result")
	await tap(KEY_H)
	check(is_instance_valid(scene.help_overlay) and scene._help_text().contains("회수품 112"),"Detailed settlement keeps cargo value separate")
	await tap(KEY_ESCAPE)
	await tap(KEY_U)
	var menu: CanvasLayer = scene.upgrade_menu
	await tap(KEY_Q)
	check(menu.list.has_focus() and menu.items[menu.selected()].id=="sunset" and model.livery=="standard","U Q previews the new finish without equipping it")
	check(menu.heading.text.contains("임무 8") and menu.transport.cost==220 and menu.status.text.contains("170 부족") and not menu.purchase_button.disabled,"Paint warns about transport budget but stays available")
	for resolution in [Vector2i(1280,720), Vector2i(1366,768), Vector2i(1920,1080)]:
		root.size = resolution
		for frame in 4: await process_frame
		check(menu.heading.get_global_rect().end.x <= menu.wallet_label.get_global_rect().position.x and root.get_visible_rect().encloses(menu.purchase_button.get_global_rect()),"Heading and actions fit %d" % resolution.x)
		if resolution.x == 1280: await shot("paint_budget")
	root.size = Vector2i(1280,720)
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check(model.balance()==50 and model.livery=="sunset","Deliberate purchase is allowed")
	await tap(KEY_F)
	check(menu.category==0 and menu.items[menu.selected()].id=="beam_0_effect" and menu.purchase_button.disabled and menu.status.text.contains("도색 반환"),"Recoverable deficit points back to paint")
	await tap(KEY_Q)
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	check(menu.refund_button.has_focus(),"Refund is keyboard accessible")
	await tap(KEY_ENTER)
	await tap(KEY_F)
	check(menu.list.has_focus() and model.balance()==500 and menu.transport.cost==220 and not menu.status.text.contains("부족"),"F only navigates and transport spending is not counted twice")
	await shot("transport")
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	check(model.balance()==280 and menu.transport.cost==0 and not menu.heading.text.contains("F 찾기"),"Purchase clears the live recommendation")
	await tap(KEY_ESCAPE)
	check(summary.text.contains("보유 280") and tracker.last_money_reward==322 and load_tracker(path).upgrades.snapshot()==model.snapshot(),"Returning refreshes balance without duplicate credit")
	scene._start_stage(6)
	for state in scene.target_states: state.recovered = true
	scene.recovered_count = 2
	scene._finish_stage(true,"Repeat fixture")
	check(not summary.text.contains("노을") and not summary.text.contains("초회"),"Repeat clears do not announce old unlocks")
	await tap(KEY_U)
	menu = scene.upgrade_menu
	var cash: int = model.balance()
	await tap(KEY_E)
	menu.refund_button.grab_focus()
	await tap(KEY_ENTER)
	check(model.invested==0 and model.balance()==cash+940 and menu.transport.cost==940,"Reset returns the actual payments and restores every missing rank")
	await tap(KEY_F)
	check(menu.category==0 and menu.items[menu.selected()].id=="beam_0_effect" and menu.list.has_focus(),"F finds the current lesson after reset")
	await tap(KEY_F)
	check(menu.items[menu.selected()].id=="beam_4_effect" and model.balance()==cash+940,"F cycles to a missed earlier lesson without spending")
	await tap(KEY_ESCAPE)
	for id in ["nebula","aurora","return"]:
		var idx: int = Paint.OPTIONS[id].mission-1
		check(model.new_livery_for_clear(Data.STAGE_CONFIGS[idx].id)==id,"Correct finish for mission %d" % (idx+1))
	for stage in Data.STAGE_CONFIGS: model.record_clear(stage.id)
	check(model.transport_plan(15).cost==0,"No phantom sixteenth mission")
	await check_routes(scene)
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("ECONOMY_UI: ", "PASS" if failures==0 else "FAIL", " checks=",checks)
	quit(0 if failures==0 else 1)

func check_routes(scene: Node) -> void:
	scene._start_recovery_practice(3)
	scene.target_controller.select_index(0)
	scene._set_selected_beam(1)
	scene._update_hud()
	check(scene.view_state.capture_hint == "F 조준 → 5 우로","Aim at the crate before pushing right")
	await shot("dock")
	await tap(KEY_F)
	scene._update_hud()
	check(scene.view_state.capture_hint=="5 우로 · Space 짧게","Aligned aim permits a short push")
	var capture: Node = scene.capture_controller
	scene.target.position.x = capture.get_recovery_zone_rect().get_center().x
	scene._update_hud()
	check(scene.view_state.capture_hint.contains("1 위로"),"Center switches the cue to vertical")
	scene.target_controller.select_index(1)
	scene._update_hud()
	check(scene.view_state.capture_hint.contains("1 위로"),"Ground cargo needs altitude before the rail")
	scene.target.position.y = 560
	scene._update_hud()
	check(scene.view_state.capture_hint.contains("1 위로"),"The bottom must clear the bumper first")
	scene.target.position.y = 460
	scene._update_hud()
	check(scene.view_state.capture_hint.contains("4 좌로"),"Elevated sign teaches the reverse push")
	scene.set_physics_process(true)
	await tap(KEY_4)
	scene.set_physics_process(false)
	check(scene.beam_loadout.selected_beam==4,"Rehearsed key selects left during recovery")
	scene._start_recovery_practice(14)
	scene.target_controller.select_index(1)
	var goal: Vector2 = capture.get_recovery_zone_rect().get_center()
	scene.target.position = Vector2(goal.x,960)
	scene.target.rotation = 0
	scene.target.linear_velocity = Vector2(140,0)
	check(not capture.get_selective_slowdown_hint(1).contains("흔들림"),"No slowdown prompt while coasting along ground")
	scene.target.position.y = goal.y+450
	check(capture.get_selective_slowdown_hint(1).contains("흔들림") and capture.get_center_lift_hint(1).contains("상승 복구"),"Real airborne drift still qualifies for a field")
	scene.target.position.x += 400
	check(capture.get_center_lift_hint(1).is_empty(),"Stay clear of shielded side cargo")
	scene.target.position = goal+Vector2(0,290)
	check(capture.get_center_lift_hint(1).is_empty(),"Give the approach and rotation cues back at height")
