extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Policy := preload("res://scripts/verify_unlock_human_policy.gd")
const Vision := preload("res://scripts/verify_human_vision.gd")
var output := "res://build/field_recommendation_checks"
var checks: Array = []
var budgets: Dictionary = {}
var failures := 0
var scene: Node

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok: failures += 1; push_error(label)

func settle() -> void:
	await process_frame; await process_frame; await process_frame

func tap(code: Key) -> void:
	var event := InputEventKey.new(); event.keycode = code; event.physical_keycode = code; event.pressed = true
	root.push_input(event); event = event.duplicate(); event.pressed = false; root.push_input(event)
	await settle()

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle(); await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/"+label+".png")

func run() -> void:
	for stage in range(15):
		check(Model.stage_targets(stage).keys().all(func(id):return not Model.is_field_upgrade(id)),"Field use never mandates buying upgrades M%d" % (stage+1))
	var partial := Model.new()
	for stage in range(10): partial.record_clear(Data.STAGE_CONFIGS[stage].id)
	partial.credit(10000); partial.levels["beam_0_effect"] = partial.rank_cap("beam_0_effect")
	check(partial.maintenance_catalog(10).any(func(item):return item.get("recommended",false) and not Model.is_field_upgrade(item.id) and partial.purchase_cost(item.id)>0),"When the planned transport is capped, other transport upgrades still precede the optional field")
	var all := Model.new()
	for stage in Data.STAGE_CONFIGS: all.record_clear(stage.id)
	all.credit(20000)
	for item in Model.catalog():
		if not Model.is_field_upgrade(item.id): all.levels[item.id] = 5
	var fallback := all.maintenance_catalog(100)
	check(fallback.all(func(item):return not item.get("recommended",false)),"Exhausted transport recommendations do not automatically promote fields")
	check(all.purchase("beam_6_effect") and all.purchase("beam_7_efficiency"),"Optional field effects and efficiency remain manually purchasable")
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); scene.mission_briefing_enabled = false; root.add_child(scene); scene.set_physics_process(false)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	for stage in range(10): scene.progress_tracker.upgrades.claim_stage(Data.STAGE_CONFIGS[stage].id)
	scene.recovery_menu._select_menu_stage(10,true); scene._open_upgrades(); await settle()
	var menu = scene.upgrade_menu
	check(menu.items[menu.selected()].id == "beam_0_effect","Keyboard starts on an unmet transport effect before optional fuel and slow upgrades")
	var field_row := -1
	for i in range(menu.items.size()):
		if menu.items[i].id == "beam_6_effect": field_row = i
	check(field_row >= 0 and menu.list.get_item_text(field_row).begins_with("선택 · "),"Field suggestion is visibly optional")
	for step in menu.items.size():
		if menu.selected() == field_row: break
		var previous: int = menu.selected()
		await tap(KEY_DOWN)
		if menu.selected() != previous+1:
			check(false, "Down must move one row from %d towards field row %d" % [previous,field_row])
			break
	check(menu.items[menu.selected()].id == "beam_6_effect" and menu.description.text.contains("흔들림이 남을 때") and menu.detail.text.contains("제동"),"Keyboard reaches the conditional field explanation and numeric comparison")
	await shot("optional_field_upgrade")
	var cash: int = scene.progress_tracker.upgrades.balance()
	await tap(KEY_TAB); await tap(KEY_ENTER)
	check(scene.progress_tracker.upgrades.level("beam_6_effect") == 1 and scene.progress_tracker.upgrades.balance() == cash-160,"Keyboard can still buy the optional field at its original price")
	await tap(KEY_ESCAPE)
	check(not is_instance_valid(scene.upgrade_menu),"Esc closes maintenance after the optional purchase")
	scene._start_recovery_practice(10); scene.set_physics_process(false)
	var body: RigidBody2D = scene.target
	body.freeze = false; body.position = Vector2(552,380); body.rotation = 0
	body.linear_velocity = Vector2(-220,0); body.angular_velocity = 0
	scene._set_selected_beam(6); scene._update_hud()
	check(scene.recovery_hud.status_label.text == "설치 생략 · 운반 계속","Armed slow field explicitly allows skipping installation in the automatic braking lane")
	await shot("skip_installation")
	var policy := Policy.new(); policy.profile = Policy.PROFILES.learning
	policy.focus = 0; policy.observed[0] = {"mass":3.2}; policy.seen_phase = 1; policy.seen_lesson = ""
	policy.preparing_field = 6
	var shown := Vision.capture(scene,1,policy.profile)
	check(policy.decide(shown).kind != "install","A delayed visible cancellation ends the old installation plan")
	policy.skipped_slow_targets.clear() # Independent preparation fixture below.
	body.rotation = deg_to_rad(35); scene._update_hud(); shown = Vision.capture(scene,1.1,policy.profile)
	check(scene.recovery_hud.status_label.text.contains("Space 한 번") and policy.decide(shown).kind == "install","A tilted nearby approach retains preparation when the brief drift cue disappears")
	body.position.y = 650; scene._arm_field_target(); scene._update_hud(); shown = Vision.capture(scene,1.2,policy.profile)
	var low_command: Dictionary = policy.decide(shown)
	check(scene.recovery_hud.status_label.text.contains("상승 먼저") and low_command.kind == "beam" and low_command.beam == 0,"A low cargo position explicitly prioritizes lift before late slowdown setup")
	body.position.y = 380; body.rotation = 0; scene._arm_field_target()
	body.linear_velocity = Vector2(0,250); scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("Space 한 번"),"Automatic horizontal braking alone does not imply a fast fall is stable")
	body.linear_velocity = Vector2.ZERO
	body.angular_velocity = 2.8; scene._update_hud(); shown = Vision.capture(scene,1.3,policy.profile)
	check(policy.decide(shown).kind != "install","The delayed policy completes transport instead of repeatedly restarting a skipped installation for the same cargo")
	policy.skipped_slow_targets.clear() # Independent persistent-spin fixture.
	check(policy.decide(shown).kind == "install","A visible persistent spin cue can still request installation")
	body.angular_velocity = 0; body.linear_velocity = Vector2.ZERO; scene._update_hud()
	var before: float = scene.fuel
	check(scene._get_field_preview().valid and scene.field_controller.deploy(6,body.position,scene.fuel),"No recommendation never blocks intentional placement")
	check(is_equal_approx(before-scene.fuel,1),"Manual installation retains its exact original fuel cost")
	scene._clear_fields()
	scene.beam_executor.last_hit_index = 0; scene.beam_executor.last_hit_beam = 0
	scene.beam_executor.update_transfer_support(.35,true)
	check(is_equal_approx(scene.beam_executor.transfer_remaining,2.4) and scene.beam_executor.begin_handoff(0) and is_equal_approx(scene.beam_executor.transfer_remaining,6),"Qualified support and one-time preparation reserve remain 2.4/6 seconds")
	scene.queue_free(); await process_frame
	FileAccess.open(output+"/field_recommendation_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"assumed_first_clear_budgets":budgets},"\t"))
	print("FIELD_RECOMMENDATION_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
