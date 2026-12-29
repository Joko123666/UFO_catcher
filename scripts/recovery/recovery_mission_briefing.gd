extends CanvasLayer

signal departure_requested
signal cancelled

const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const DeploymentMap := preload("res://scripts/recovery/recovery_deployment_map.gd")
const LiftDiagram := preload("res://scripts/recovery/recovery_lift_diagram.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
const Equipment := preload("res://scripts/recovery/recovery_equipment_progression.gd")
const MIN_READ_SECONDS := 2.0
const PICTURES := [
	preload("res://assets/ui/flight/entry.svg"),
	preload("res://assets/ui/flight/recovery.svg"),
	preload("res://assets/ui/flight/escape.svg"),
]
var ui: Control
var start_button: Button
var read_progress: ProgressBar
var elapsed := 0.0
var sites: Array = []
var selected_site := 0
var site_label: Label
var deployment_map: Control
var required_tools: Array = []
var checked_tools: Array = []
var tool_labels: Dictionary = {}
var key_slots: Array = Equipment.SLOT_ORDER
var departure_blocked := false
var departure_error_text := ""

func ready_to_depart() -> bool:
	return not departure_blocked and elapsed >= MIN_READ_SECONDS and checked_tools.size() == required_tools.size()

func refresh_departure() -> void:
	if not is_instance_valid(start_button): return
	start_button.disabled = not ready_to_depart()
	if not departure_error_text.is_empty():
		start_button.text = departure_error_text
	else:
		start_button.text = "출발 · Enter" if ready_to_depart() else ("좌우 키를 확인하세요" if elapsed >= MIN_READ_SECONDS else "잠시 확인하세요")
	if ready_to_depart(): start_button.grab_focus()

func show_departure_error(error: Error, writable: bool) -> void:
	departure_blocked = not writable or error == ERR_ALREADY_IN_USE
	if error == ERR_ALREADY_IN_USE:
		departure_error_text = "저장 파일 변경됨 · 게임 다시 실행"
	elif departure_blocked:
		departure_error_text = "저장 파일 확인 필요"
	else:
		departure_error_text = "저장 실패 · Enter로 출발 재시도"
	refresh_departure()

func setup(stage_title: String, mission_hint := "", stage: Dictionary = {}, lesson_cargo: Texture2D = null) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	ui = Scenes.SCREEN.instantiate(); add_child(ui)
	var panel := (Scenes.PANEL.instantiate() as PanelContainer); panel.position = Vector2(240, 105); panel.size = Vector2(1440, 870); ui.add_child(panel)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 20); panel.add_child(box)
	box.add_child(_label("출발 전 확인", 36, UI.ACCENT))
	box.add_child(_label(stage_title, 24, UI.MUTED))
	sites = stage.get("deployment_sites", []).duplicate(true)
	if not sites.is_empty():
		box.add_theme_constant_override("separation",14)
		box.add_child(_label("A / D · 회수 거점 선택",25,UI.TEXT))
		deployment_map = DeploymentMap.new(); deployment_map.stage = stage.duplicate(true)
		deployment_map.custom_minimum_size.y = 280; deployment_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(deployment_map)
		site_label = _label("",26,UI.ACCENT); box.add_child(site_label); select_site(0)
		box.add_child(_label("진입·이탈: W/A/S/D로 장애물 피하기  /  회수: Space 광선",23,UI.TEXT))
	else:
		var steps := HBoxContainer.new(); steps.size_flags_vertical = Control.SIZE_EXPAND_FILL; steps.add_theme_constant_override("separation", 16); box.add_child(steps)
		var titles := ["1  진입", "2  회수", "3  이탈"]
		var actions := ["W / A / S / D · 이동", "대상을 파란 회수구로", "W / A / S / D · 이동"]
		var recovery_detail := mission_hint + "\n" + str(stage.get("briefing_followup", "Space 유지 발사 · 놓고 회수"))
		recovery_detail = recovery_detail.format({"lift":key_slots.find(0)+1, "slow":key_slots.find(6)+1, "anti":key_slots.find(7)+1,
			"up":key_slots.find(1)+1, "ccw":key_slots.find(2)+1, "left":key_slots.find(4)+1, "right":key_slots.find(5)+1})
		var details := ["누르는 동안 이동\n장애물을 지나면 자동 도착", recovery_detail, "마지막 장애물 뒤 자동 귀환\n충돌 시 화물 손상"]
		for i in range(3):
			if i > 0: steps.add_child(_label("›", 42, UI.MUTED))
			var card := Scenes.MISSION_STEP.instantiate() as PanelContainer; steps.add_child(card)
			if i == 0:
				var style := UI.panel_style(16); style.border_color = UI.ACCENT; style.set_border_width_all(2); card.add_theme_stylebox_override("panel", style)
			card.get_node("%Title").text = titles[i]
			card.get_node("%Title").add_theme_color_override("font_color", UI.ACCENT if i == 0 else UI.TEXT)
			var picture := card.get_node("%Picture") as TextureRect
			if i == 1 and lesson_cargo != null and (stage.get("turntable",false) or stage.get("id") in ["horizontal_intro","screen_lift_intro","screen_lift_practice","observatory","slow_intro","relay","anti_intro","anti_practice","anti_combo"]):
				var diagram := LiftDiagram.new()
				picture.add_child(diagram)
				diagram.setup(stage,lesson_cargo,key_slots)
			else:
				picture.texture = PICTURES[i]
			card.get_node("%Action").text = actions[i]
			card.get_node("%Detail").text = details[i]
		if mission_hint.is_empty():
			box.add_child(_label("회수 위치에 도착하면 기체가 멈추고 광선을 조작합니다.", 24, UI.TEXT))
	# First-use keyboard rehearsal happens while the normal briefing pauses
	# the world, before any cargo lift or finite transfer reserve can begin.
	required_tools = stage.get("briefing_tools", []).duplicate()
	if not required_tools.is_empty():
		var tools := HBoxContainer.new(); tools.add_theme_constant_override("separation", 32); box.add_child(tools)
		for beam in required_tools:
			var label := _label("%d  %s" % [key_slots.find(beam) + 1, "← 좌로" if beam == 4 else "우로 →"], 28, UI.ACCENT)
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.custom_minimum_size = Vector2(280,44)
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tools.add_child(label); tool_labels[beam] = label
	read_progress = ProgressBar.new(); read_progress.custom_minimum_size.y = 8; read_progress.max_value = MIN_READ_SECONDS; read_progress.show_percentage = false; box.add_child(read_progress)
	start_button = Button.new(); start_button.text = "잠시 확인하세요"; start_button.custom_minimum_size.y = 64; start_button.disabled = true; UI.primary(start_button); box.add_child(start_button)
	start_button.pressed.connect(func():
		if ready_to_depart(): departure_requested.emit()
	)
	box.add_child(_label("Esc · 임무 선택", 22, UI.MUTED))

func _process(delta: float) -> void:
	if elapsed >= MIN_READ_SECONDS: return
	elapsed = minf(MIN_READ_SECONDS, elapsed + delta)
	read_progress.value = elapsed
	if elapsed >= MIN_READ_SECONDS:
		refresh_departure()

func handle_key(event: InputEventKey) -> void:
	if event.echo or not event.pressed: return
	var slot := int(event.keycode) - KEY_1
	if slot >= 0 and slot < key_slots.size() and required_tools.has(key_slots[slot]):
		var beam: int = key_slots[slot]
		if not checked_tools.has(beam):
			checked_tools.append(beam)
			tool_labels[beam].text += "  ✓"
			tool_labels[beam].add_theme_color_override("font_color", UI.MUTED)
		refresh_departure()
	elif not sites.is_empty() and event.keycode in [KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT]:
		select_site(selected_site + (-1 if event.keycode in [KEY_A,KEY_LEFT] else 1))
	elif event.keycode == KEY_ESCAPE:
		cancelled.emit()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and ready_to_depart():
		departure_requested.emit()

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new(); label.text = text; label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; label.add_theme_font_size_override("font_size", font_size); label.add_theme_color_override("font_color", color)
	return label

func select_site(index: int) -> void:
	if sites.is_empty(): return
	selected_site = clampi(index,0,sites.size()-1)
	site_label.text = "%s · %s" % [sites[selected_site].label,sites[selected_site].hint]
	deployment_map.selected = selected_site; deployment_map.queue_redraw()
