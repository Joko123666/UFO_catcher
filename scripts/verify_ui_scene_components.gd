extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
var output := "res://build/ui_scene_refactor_20261018/checks"
var contract_path := "res://scripts/test_data/ui_scene_contract_v1.json"
var capture_only := false
var scene: Node
var checks: Array = []
var failures := 0
var captures: Dictionary = {}
var baseline: Dictionary = {}

func scene_instances(node: Node, path: String) -> int:
	var count := 1 if node.scene_file_path == path else 0
	for child in node.get_children(): count += scene_instances(child,path)
	return count

func component_checks() -> void:
	var widgets = load("res://scripts/recovery/recovery_ui_scenes.gd")
	for packed in [widgets.PANEL, widgets.FRAME, widgets.SCREEN, widgets.DIALOGUE, widgets.HELP, widgets.MISSION_CARD, widgets.MISSION_STEP]:
		var detached: Node = packed.instantiate()
		check(detached is Control and not detached.is_inside_tree(), "Widget can be authored without a game session: " + packed.resource_path)
		detached.free()
	var first: Control = widgets.DIALOGUE.instantiate(); var second: Control = widgets.DIALOGUE.instantiate()
	var original: String = second.get_node("%Text").text
	first.get_node("%Text").text = "독립된 대사"
	check(second.get_node("%Text").text == original, "Dialogue instances do not share text state")
	first.free(); second.free()
	var ui = load("res://scripts/recovery/recovery_ui_style.gd")
	var theme: Theme = ui.theme(); var other_theme: Theme = ui.theme()
	var original_color: Color = other_theme.get_stylebox("panel","PanelContainer").bg_color
	theme.get_stylebox("panel","PanelContainer").bg_color = Color.RED
	check(other_theme.get_stylebox("panel","PanelContainer").bg_color == original_color and ui.panel_style().bg_color == original_color, "Runtime theme edits do not mutate another screen or its source asset")
	var panel_a: Control = widgets.PANEL.instantiate(); var panel_b: Control = widgets.PANEL.instantiate()
	var local_style: StyleBoxFlat = ui.panel_style(28); local_style.bg_color = Color.RED
	panel_a.add_theme_stylebox_override("panel",local_style)
	check(panel_b.get_theme_stylebox("panel").bg_color == original_color, "A local panel variant leaves the shared scene style unchanged")
	panel_a.free(); panel_b.free()
	var screen_a: Control = widgets.SCREEN.instantiate(); var screen_b: Control = widgets.SCREEN.instantiate()
	screen_a.theme.get_stylebox("panel","PanelContainer").bg_color = Color.RED
	screen_a.theme.get_stylebox("normal","Button").bg_color = Color.RED
	check(screen_b.theme.get_stylebox("panel","PanelContainer").bg_color == original_color and screen_b.theme.get_stylebox("normal","Button").bg_color != Color.RED and ui.panel_style().bg_color == original_color, "Native screen scenes isolate their editable theme resources")
	screen_a.free(); screen_b.free()

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		if arg.begins_with("--contract="): contract_path = arg.trim_prefix("--contract=")
		if arg == "--capture-only": capture_only = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok, "check":label})
	if not ok: failures += 1; push_error(label)

func settle(frames := 5) -> void:
	for frame in range(frames): await physics_frame

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new(); event.keycode = code; event.physical_keycode = code; event.pressed = pressed
	Input.parse_input_event(event); Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code); await settle(2); key(code,false); await settle(2)

func controls(node: Node, result: Array) -> void:
	if node is Control and node.is_visible_in_tree():
		var rect: Rect2 = node.get_global_rect()
		var row: Array = [node.get_class(), snappedf(rect.position.x,0.01), snappedf(rect.position.y,0.01),
			snappedf(rect.size.x,0.01), snappedf(rect.size.y,0.01), node.focus_mode, node.mouse_filter,
			node.size_flags_horizontal, node.size_flags_vertical]
		if node is Label or node is Button: row.append(node.text)
		if node is Button: row.append(node.disabled); row.append(node.button_pressed)
		result.append(row)
	for child in node.get_children(): controls(child,result)

func shot(label: String) -> void:
	await settle()
	var visible: Array = []; controls(scene,visible); captures[label] = visible
	if not capture_only:
		var expected: Array = baseline.get(label,[]).duplicate(true)
		# Accept the approved flight copy and fuel threshold, retaining all
		# unrelated geometry, control flags and strings.
		for row in expected:
			if label.ends_with("_mission_last") and row[0] == "Label":
				row[9] = str(row[9]).replace("견적 527 우주달러 · 초회 +380", "견적 527 우주달러 · 초회 +160")
			if row[0] == "Label" and row[9] == "↑↓ 임무 · Tab 버튼 · Enter 실행 · H 도움말 · Esc 뒤로":
				row[9] = "↑↓ 임무 · Tab 버튼 · Enter 실행 · G 회수 도감 · H 도움말 · Esc 뒤로"
			if label.ends_with("_briefing") or label.ends_with("_pause"):
				if row[0] == "ColorRect" and row.slice(1, 5) == [1558.67, 531.0, 3.0, 18.0]:
					row[1] = 1510.13
			if label.ends_with("_dialogue") and row[0]=="Label" and row[9]=="통신 양호. 회수 구역에 도착했습니다.":
				row[9]="통신 양호. 첫 회수 임무를 준비합니다."
			if row[0] == "Button" and (str(row[9]).begins_with("스테이지 7 -") or str(row[9]).begins_with("스테이지 8 -") or str(row[9]).begins_with("스테이지 10 -") or str(row[9]).begins_with("스테이지 12 -")):
				row[9] = str(row[9]).replace("대상 1 ·", "대상 2 ·")
			if row[0] in ["Label","Button","OptionButton"]:
				row[9] = str(row[9]).replace("스테이지 13 - 탐사 장치 회수","스테이지 13 - 편중 화물 회수").replace("연습용 방향 블록","목재 상자").replace("편중 갈고리, 비대칭 탐사 장치","청동 동상, 소형 자동차")
				if label.ends_with("_sandbox"):
					var replacements := {"구형 캡슐":"목재 상자","L형 블록":"젖소","편중 망치":"소형 자동차","기본 · 0.80":"기본 · 2.40","질량 0.80":"질량 2.40 · 내구 100\n보통 · 중심 균형 · 난도 2","기본 · 2.80":"기본 · 3.20","질량 2.80":"질량 3.20 · 내구 80\n취약 · 중심 균형 · 난도 3","질량 5.00":"질량 5.00 · 내구 135\n튼튼 · 우측 중심 · 난도 4","대상 3 · 총질량 8.60 · 연료 240":"대상 3 · 총질량 10.60 · 연료 240"}
					if replacements.has(row[9]): row[9] = replacements[row[9]]
		if label.ends_with("_sandbox"):
			# Four switches share the original row. Props are opt-in in free mode.
			var first := expected.find_custom(func(row): return row[0] == "CheckButton" and row[9] == "대상")
			if first >= 0:
				for slot in 3:
					expected[first + slot][1] = 240.0 + 280.0 * slot
					expected[first + slot][3] = 255.0
				var props: Array = expected[first + 2].duplicate()
				props[1] = 1080.0
				props[9] = "소품"
				expected.insert(first + 3, props)
		var compared: Array = JSON.parse_string(JSON.stringify(visible))
		if label.ends_with("_title"):
			var additions: Array = compared.filter(func(row):return row[0] == "Button" and row[9] == "개발자모드 OFF · F2")
			check(additions.size() == 1,"Main menu adds exactly one developer mode control: "+label)
			compared = compared.filter(func(row):return not (row[0] == "Button" and row[9] == "개발자모드 OFF · F2"))
		if label.ends_with("_test_room"):
			var training: Array=compared.filter(func(row):return row[0]=="Button" and row[9]=="비행 훈련")
			check(training.size()==1 and training[0].slice(1,5)==[270.0,526.0,420.0,60.0] and not training[0][10],"Test room adds exactly one enabled training entry without moving existing controls: "+label)
			compared=compared.filter(func(row):return not (row[0]=="Button" and row[9]=="비행 훈련"))
		if label.ends_with("_maintenance"):
			check(is_instance_valid(scene.upgrade_menu.preview) and scene.upgrade_menu.category_buttons.size() == 4 and scene.upgrade_menu.list.has_focus(), "Maintenance uses comparison preview, four categories and initial keyboard focus: " + label)
		if compared != expected:
			for index in mini(compared.size(),expected.size()):
				if compared[index] != expected[index]:
					print("UI_DIFF ",label," row ",index," expected ",expected[index]," actual ",compared[index])
					break
		check(compared == expected, "Geometry, text and controls including approved cargo counts, maintenance and title toggle: " + label)
	if DisplayServer.get_name() != "headless":
		await process_frame; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output + "/" + label + ".png")

func run() -> void:
	if not capture_only:
		var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(contract_path))
		check(source is Dictionary, "Pre-refactor UI contract is available")
		if not source is Dictionary: quit(1); return
		baseline = source
		# Removing the duplicate instruction gives the picture cards more height.
		# The panel is identical across resolutions. Keep the original HUD rows.
		var panel: Array = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/test_data/ui_briefing_panel_v2.json"))
		for key in baseline:
			if not str(key).ends_with("_briefing"): continue
			var index: int = baseline[key].find_custom(func(row): return row.slice(0,3)==["PanelContainer",240.0,105.0])
			check(index >= 0 and panel.size()==28,"Briefing panel contract is complete: "+str(key))
			baseline[key] = baseline[key].slice(0,index) + panel
		var upgrades: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/test_data/ui_upgrade_contract_v4.json"))
		for key in upgrades:
			check(str(key).ends_with("_maintenance") or str(key).ends_with("_help"), "Upgrade UI contract has no unrelated screens: "+str(key))
			baseline[key] = upgrades[key]
		component_checks()
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for resolution in [Vector2i(1280,720), Vector2i(1366,768), Vector2i(1920,1080)]:
		root.size = resolution
		scene = load("res://scenes/recovery_prototype.tscn").instantiate(); scene.set_meta("test_mode",true); root.add_child(scene)
		scene.set_physics_process(false); scene.event_scenes_enabled = false
		var prefix := str(resolution.x) + "_"
		await shot(prefix + "title")
		scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene.recovery_menu._select_menu_stage(0,true)
		if not capture_only: check(scene.recovery_menu.stage_buttons.all(func(button):return button.scene_file_path == "res://scenes/ui/mission_card.tscn"), "All mission selection cards use the reusable scene: " + prefix)
		await shot(prefix + "mission_first")
		await tap(KEY_DOWN)
		check(scene.recovery_menu.selected_menu_stage == 1 and scene.ui_mode == Data.MODE_STAGE_SELECT, "Mission card Down selects without starting: " + prefix)
		await tap(KEY_ENTER)
		check(scene.ui_mode == Data.MODE_STAGE_SELECT, "Mission card Enter keeps selection semantics: " + prefix)
		scene.recovery_menu._select_menu_stage(14,true); await shot(prefix + "mission_last")
		scene._open_test_menu(); await shot(prefix + "test_room")
		scene._open_test_setup(); await shot(prefix + "sandbox")
		scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene.progress_tracker.upgrades.credit(1234); scene._open_upgrades()
		await shot(prefix + "maintenance")
		var focus: Control = root.gui_get_focus_owner()
		await tap(KEY_H); await shot(prefix + "help")
		await tap(KEY_ESCAPE)
		check(not is_instance_valid(scene.help_overlay) and root.gui_get_focus_owner() == focus, "Help Esc restores the exact keyboard focus: " + prefix)
		scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._start_stage(0)
		scene.mission_briefing.set_process(false); scene.mission_briefing.read_progress.value = 0
		if not capture_only: check(scene_instances(scene.mission_briefing.ui,"res://scenes/ui/mission_step_card.tscn") == 3, "Briefing reuses three picture cards: " + prefix)
		await shot(prefix + "briefing")
		await tap(KEY_ESCAPE)
		check(not is_instance_valid(scene.mission_briefing) and scene.ui_mode == Data.MODE_STAGE_SELECT, "Briefing Esc cancels without consuming an attempt: " + prefix)
		scene.event_flow.play("first_contact",true); scene.event_flow.player.set_process(false)
		if not capture_only: check(scene.event_flow.player.ui.scene_file_path == "res://scenes/ui/dialogue_window.tscn", "Event content is bound into the authored dialogue scene: " + prefix)
		await shot(prefix + "dialogue"); await tap(KEY_ESCAPE)
		check(not scene.event_flow.is_active() and not paused, "Dialogue skip restores the prior screen: " + prefix)
		scene.event_flow.play("recovery_report_example",true)
		scene.event_flow.player.set_process(false); scene.event_flow.player.step_index = 1; scene.event_flow.player.show_step()
		await shot(prefix + "image"); await tap(KEY_ESCAPE)
		scene.event_flow.play("transmission_scene_example",true)
		var content: Control = scene.event_flow.player.custom_content
		content.set_process(false); content.elapsed = 0.4; content.queue_redraw()
		await shot(prefix + "custom"); await tap(KEY_ESCAPE)
		scene._start_recovery_practice(0); scene._set_targets_frozen(true); scene._set_paused(true)
		await shot(prefix + "pause")
		scene.queue_free(); await process_frame; await process_frame
	if capture_only:
		FileAccess.open(output + "/ui_contract.json",FileAccess.WRITE).store_string(JSON.stringify(captures,"\t"))
	else:
		FileAccess.open(output + "/actual_ui_contract.json",FileAccess.WRITE).store_string(JSON.stringify(captures,"\t"))
		FileAccess.open(output + "/ui_scene_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("UI_SCENE_CHECKS: ", "PASS" if failures == 0 else "FAIL", " checks=",checks.size(), " captures=",captures.size())
	quit(0 if failures == 0 else 1)
