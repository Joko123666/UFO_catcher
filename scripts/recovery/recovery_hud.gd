extends CanvasLayer

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryVisuals := preload("res://scripts/recovery/recovery_visuals.gd")

const PHASE_ENTRY := 0
const PHASE_RECOVERY := 1
const PHASE_ESCAPE := 2

var target_textures: Array[Texture2D] = []
var static_revision := 1
var static_applied_revision := -1
var style_cache := {}

var fuel_bar: ProgressBar
var hull_bar: ProgressBar
var health_bar: ProgressBar
var fuel_value_label: Label
var hull_value_label: Label
var health_value_label: Label
var mission_label: Label
var beam_label: Label
var target_label: Label
var status_label: Label
var damage_label: Label
var angle_label: Label
var target_preview_rect: TextureRect
var target_icon_frames: Array[PanelContainer] = []
var target_icon_rects: Array[TextureRect] = []
var target_icon_labels: Array[Label] = []
var wind_info_icon: TextureRect
var wind_info_label: Label
var wind_strength_bar: ProgressBar
var wind_strength_value_label: Label
var beam_color_chip: ColorRect
var beam_slot_panels: Array[PanelContainer] = []
var beam_slot_labels: Array[Label] = []
var power_pips: Array[ColorRect] = []


func setup(
	screen_size: Vector2,
	info_x: float,
	info_width: float,
	alien_texture: Texture2D,
	wind_fan_texture: Texture2D,
	loaded_target_textures: Array[Texture2D]
) -> void:
	target_textures = loaded_target_textures

	var info_panel := Control.new()
	info_panel.name = "InfoPanel"
	info_panel.position = Vector2(info_x, 0.0)
	info_panel.size = Vector2(info_width, screen_size.y)
	add_child(info_panel)

	var panel_bg := ColorRect.new()
	panel_bg.color = Color(0.055, 0.075, 0.105, 0.96)
	panel_bg.size = info_panel.size
	info_panel.add_child(panel_bg)

	var divider := ColorRect.new()
	divider.color = Color(0.22, 0.7, 0.85, 0.85)
	divider.position = Vector2(-2.0, 0.0)
	divider.size = Vector2(2.0, screen_size.y)
	info_panel.add_child(divider)

	var portrait := TextureRect.new()
	portrait.texture = alien_texture
	portrait.position = Vector2(20.0, 20.0)
	portrait.size = Vector2(440.0, 220.0)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	info_panel.add_child(portrait)

	_build_mission_panel(info_panel, wind_fan_texture)
	_build_ship_panel(info_panel)


func mark_static_dirty() -> void:
	static_revision += 1


func update_view(state: Dictionary) -> void:
	if fuel_bar == null:
		return

	var fuel := float(state.get("fuel", 0.0))
	var hull := float(state.get("hull", 0.0))
	var target_health := float(state.get("target_health", 0.0))
	var target_max_health := float(state.get("target_max_health", 100.0))
	fuel_bar.value = fuel
	hull_bar.value = hull
	health_bar.max_value = target_max_health
	health_bar.value = target_health
	fuel_value_label.text = "%.0f%%" % fuel
	hull_value_label.text = "%.0f%%" % hull
	health_value_label.text = "%.0f/%.0f" % [target_health, target_max_health]

	var selected_beam := clampi(int(state.get("selected_beam", 0)), 0, RecoveryData.BEAMS.size() - 1)
	var beam: Dictionary = RecoveryData.BEAMS[selected_beam]
	var target_data: Dictionary = state.get("target_data", RecoveryData.RECOVERY_OBJECTS[0])
	var stage: Dictionary = state.get("stage", {})
	var phase := int(state.get("phase", PHASE_ENTRY))
	var power_index := int(state.get("beam_power_index", 0))
	var target_count := int(state.get("target_count", 0))

	if static_applied_revision != static_revision:
		static_applied_revision = static_revision
		var type_index := int(state.get("selected_target_type_index", -1))
		if target_preview_rect != null and type_index >= 0 and type_index < target_textures.size():
			target_preview_rect.texture = target_textures[type_index]
		var chip_color: Color = beam["color"]
		chip_color.a = 1.0
		beam_color_chip.color = chip_color
		for i in range(power_pips.size()):
			var pip_color: Color = beam["color"]
			pip_color.a = 1.0 if i <= power_index else 0.18
			power_pips[i].color = pip_color
		_update_beam_slots(selected_beam, state.get("available_beams", []))
		_update_mission_icons(state, stage)
		mission_label.text = "%s\n단계: %s\n회수 %d/%d\n장비: %s" % [
			stage.get("title", ""),
			state.get("phase_name", ""),
			int(state.get("recovered_count", 0)),
			target_count,
			state.get("available_beam_names", ""),
		]

	var cargo_percent := 0.0
	if target_max_health > 0.0:
		cargo_percent = target_health / target_max_health * 100.0
	if phase == PHASE_ESCAPE:
		target_label.text = "회수 화물\n보존율 %.0f%% / 이탈 항로 유지" % cargo_percent
		beam_label.text = "이탈 조작\nA/D 항로 보정 / Space 안정화"
		angle_label.text = "이탈 위험 %.0f%% / 목표 고도 %.0f" % [
			float(state.get("escape_danger", 0.0)) * 100.0,
			float(state.get("escape_target_y", 0.0)),
		]
	elif phase == PHASE_ENTRY:
		target_label.text = "%s\n진입 후 회수 대상 / 내구 %.0f%%" % [target_data.get("name", ""), cargo_percent]
		beam_label.text = "진입 조작\nA/D 수평 보정 / Space 빠른 강하"
		angle_label.text = "관측 %.0f%% / 안전 항로 폭 %.0f" % [
			float(state.get("entry_observation", 0.0)),
			float(state.get("safe_corridor_width", 0.0)),
		]
	else:
		target_label.text = "%s\n질량 %.1f / 내구 %.0f%%" % [target_data.get("name", ""), float(target_data.get("mass", 0.0)), cargo_percent]
		beam_label.text = "%s\n출력 %s / 초당 연료 %.1f" % [
			beam.get("name", ""),
			RecoveryData.BEAM_POWER_LABELS[power_index],
			float(beam.get("fuel", 0.0)) * float(state.get("beam_power_fuel", 1.0)),
		]
		angle_label.text = "발사각 %.0f도 / 힘 %.0fx / 최소 연료선 %.0f%%" % [
			float(state.get("beam_angle", 0.0)),
			float(state.get("beam_power_force", 1.0)),
			float(state.get("minimum_fuel_line", 0.0)),
		]

	if phase == PHASE_ENTRY:
		damage_label.text = "진입 팁: 안전 항로 안에서는 관측이 감소합니다."
	elif phase == PHASE_ESCAPE:
		damage_label.text = "이탈 팁: Space 안정화는 위험을 줄이지만 연료를 더 씁니다."
	else:
		damage_label.text = state.get("last_damage_message", "")

	var stage_message := str(state.get("stage_message", ""))
	if bool(state.get("stage_finished", false)):
		status_label.text = stage_message
		return

	var notice := "%s\n" % stage_message if not stage_message.is_empty() else ""
	match phase:
		PHASE_ENTRY:
			status_label.text = "%s연료 %.0f%% / 선체 %.0f%%\n진입 %.0f%% / 관측 %.0f%%" % [
				notice,
				fuel,
				hull,
				float(state.get("entry_progress", 0.0)) * 100.0,
				float(state.get("entry_observation", 0.0)),
			]
		PHASE_ESCAPE:
			status_label.text = "%s연료 %.0f%% / 선체 %.0f%%\n이탈 %.0f%% / 화물 %.0f%%" % [
				notice,
				fuel,
				hull,
				float(state.get("escape_progress", 0.0)) * 100.0,
				float(state.get("escape_cargo_integrity", 0.0)),
			]
		_:
			var hold_text := ""
			var recover_hold := float(state.get("recover_hold", 0.0))
			if recover_hold > 0.0:
				hold_text = " / 흡입 정렬 %.0f%%" % [recover_hold * 100.0]
			status_label.text = "%s연료 %.0f%% / 선체 %.0f%% / 대상 %.0f/%.0f\n회수 %d/%d%s" % [
				notice,
				fuel,
				hull,
				target_health,
				target_max_health,
				int(state.get("recovered_count", 0)),
				target_count,
				hold_text,
			]


func _build_mission_panel(info_panel: Control, wind_fan_texture: Texture2D) -> void:
	var mission_panel := _make_panel(Vector2(20.0, 260.0), Vector2(440.0, 315.0))
	info_panel.add_child(mission_panel)
	var mission_box := VBoxContainer.new()
	mission_box.add_theme_constant_override("separation", 5)
	mission_panel.add_child(mission_box)
	mission_box.add_child(_make_title("MISSION"))
	mission_label = _make_label()
	mission_label.add_theme_font_size_override("font_size", 16)
	mission_box.add_child(mission_label)

	var target_row := HBoxContainer.new()
	target_row.add_theme_constant_override("separation", 12)
	mission_box.add_child(target_row)
	var target_preview_frame := PanelContainer.new()
	target_preview_frame.custom_minimum_size = Vector2(96.0, 96.0)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		target_preview_frame.add_theme_constant_override(side, 8)
	target_row.add_child(target_preview_frame)
	target_preview_rect = TextureRect.new()
	target_preview_rect.custom_minimum_size = Vector2(78.0, 78.0)
	target_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	target_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	target_preview_frame.add_child(target_preview_rect)
	target_label = _make_label()
	target_label.add_theme_font_size_override("font_size", 16)
	target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_row.add_child(target_label)

	var target_strip := HBoxContainer.new()
	target_strip.add_theme_constant_override("separation", 7)
	mission_box.add_child(target_strip)
	for i in range(RecoveryData.RECOVERY_OBJECTS.size()):
		var icon_slot := PanelContainer.new()
		icon_slot.custom_minimum_size = Vector2(130.0, 48.0)
		icon_slot.add_theme_constant_override("margin_left", 5)
		icon_slot.add_theme_constant_override("margin_right", 5)
		icon_slot.add_theme_constant_override("margin_top", 4)
		icon_slot.add_theme_constant_override("margin_bottom", 4)
		target_strip.add_child(icon_slot)
		target_icon_frames.append(icon_slot)
		var icon_row := HBoxContainer.new()
		icon_row.add_theme_constant_override("separation", 4)
		icon_slot.add_child(icon_row)
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(34.0, 34.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_row.add_child(icon_rect)
		target_icon_rects.append(icon_rect)
		var icon_label := Label.new()
		icon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_label.add_theme_font_size_override("font_size", 13)
		icon_row.add_child(icon_label)
		target_icon_labels.append(icon_label)

	var wind_panel := PanelContainer.new()
	wind_panel.custom_minimum_size = Vector2(416.0, 46.0)
	wind_panel.add_theme_constant_override("margin_left", 7)
	wind_panel.add_theme_constant_override("margin_right", 7)
	wind_panel.add_theme_constant_override("margin_top", 5)
	wind_panel.add_theme_constant_override("margin_bottom", 5)
	wind_panel.add_theme_stylebox_override("panel", _make_flat_style(Color(0.12, 0.14, 0.16, 0.84), Color(0.25, 0.3, 0.34, 0.72), 1, 5))
	mission_box.add_child(wind_panel)
	var wind_row := HBoxContainer.new()
	wind_row.add_theme_constant_override("separation", 9)
	wind_panel.add_child(wind_row)
	wind_info_icon = TextureRect.new()
	wind_info_icon.texture = wind_fan_texture
	wind_info_icon.custom_minimum_size = Vector2(34.0, 34.0)
	wind_info_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wind_info_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wind_row.add_child(wind_info_icon)
	var wind_text_box := VBoxContainer.new()
	wind_text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wind_text_box.add_theme_constant_override("separation", 4)
	wind_row.add_child(wind_text_box)
	var wind_header := HBoxContainer.new()
	wind_header.add_theme_constant_override("separation", 6)
	wind_text_box.add_child(wind_header)
	wind_info_label = Label.new()
	wind_info_label.add_theme_font_size_override("font_size", 14)
	wind_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wind_header.add_child(wind_info_label)
	wind_strength_value_label = Label.new()
	wind_strength_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wind_strength_value_label.add_theme_font_size_override("font_size", 14)
	wind_strength_value_label.custom_minimum_size = Vector2(70.0, 0.0)
	wind_header.add_child(wind_strength_value_label)
	wind_strength_bar = ProgressBar.new()
	wind_strength_bar.min_value = 0.0
	wind_strength_bar.max_value = 100.0
	wind_strength_bar.show_percentage = false
	wind_strength_bar.custom_minimum_size = Vector2(0.0, 10.0)
	wind_strength_bar.add_theme_stylebox_override("background", _make_flat_style(Color(0.09, 0.12, 0.14, 0.95), Color(0.09, 0.12, 0.14, 0.0), 0, 4))
	wind_strength_bar.add_theme_stylebox_override("fill", _make_flat_style(Color(0.35, 0.85, 1.0, 0.95), Color(0.35, 0.85, 1.0, 0.0), 0, 4))
	wind_text_box.add_child(wind_strength_bar)


func _build_ship_panel(info_panel: Control) -> void:
	var ship_panel := _make_panel(Vector2(20.0, 620.0), Vector2(440.0, 440.0))
	info_panel.add_child(ship_panel)
	var ship_box := VBoxContainer.new()
	ship_box.add_theme_constant_override("separation", 5)
	ship_panel.add_child(ship_box)
	ship_box.add_child(_make_title("BEAM / SHIP"))

	var fuel_meter := _make_meter("FUEL", Color(0.45, 0.95, 1.0))
	ship_box.add_child(fuel_meter["root"])
	fuel_bar = fuel_meter["bar"]
	fuel_value_label = fuel_meter["value"]
	var hull_meter := _make_meter("HULL", Color(1.0, 0.68, 0.22))
	ship_box.add_child(hull_meter["root"])
	hull_bar = hull_meter["bar"]
	hull_value_label = hull_meter["value"]
	var target_meter := _make_meter("CARGO", Color(0.34, 1.0, 0.55))
	ship_box.add_child(target_meter["root"])
	health_bar = target_meter["bar"]
	health_value_label = target_meter["value"]

	var beam_status := HBoxContainer.new()
	beam_status.add_theme_constant_override("separation", 10)
	ship_box.add_child(beam_status)
	beam_color_chip = ColorRect.new()
	beam_color_chip.custom_minimum_size = Vector2(42.0, 42.0)
	beam_status.add_child(beam_color_chip)
	var beam_status_box := VBoxContainer.new()
	beam_status_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beam_status_box.add_theme_constant_override("separation", 4)
	beam_status.add_child(beam_status_box)
	beam_label = Label.new()
	beam_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	beam_label.add_theme_font_size_override("font_size", 16)
	beam_status_box.add_child(beam_label)
	var power_row := HBoxContainer.new()
	power_row.add_theme_constant_override("separation", 6)
	beam_status_box.add_child(power_row)
	for i in range(RecoveryData.BEAM_POWER_LABELS.size()):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(44.0, 8.0)
		power_row.add_child(pip)
		power_pips.append(pip)

	var beam_slots := GridContainer.new()
	beam_slots.columns = 4
	beam_slots.add_theme_constant_override("h_separation", 4)
	beam_slots.add_theme_constant_override("v_separation", 4)
	ship_box.add_child(beam_slots)
	for i in range(RecoveryData.BEAMS.size()):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(0.0, 28.0)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.add_theme_constant_override("margin_left", 3)
		slot.add_theme_constant_override("margin_right", 3)
		slot.add_theme_constant_override("margin_top", 4)
		slot.add_theme_constant_override("margin_bottom", 4)
		beam_slots.add_child(slot)
		beam_slot_panels.append(slot)
		var slot_label := Label.new()
		slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_label.add_theme_font_size_override("font_size", 12)
		slot.add_child(slot_label)
		beam_slot_labels.append(slot_label)

	angle_label = Label.new()
	angle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	angle_label.add_theme_font_size_override("font_size", 16)
	ship_box.add_child(angle_label)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 16)
	ship_box.add_child(status_label)
	damage_label = Label.new()
	damage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	damage_label.add_theme_font_size_override("font_size", 14)
	damage_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.48))
	ship_box.add_child(damage_label)
	var help_label := Label.new()
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.add_theme_font_size_override("font_size", 15)
	help_label.text = "진입/이탈: A/D 항로  Space 보정\n회수: A/D 각도  Q/E 빔  W/S 출력\n1~7 선택  Space 발사  Tab 대상  R 재시작"
	ship_box.add_child(help_label)


func _update_mission_icons(state: Dictionary, stage: Dictionary) -> void:
	var type_indices: Array = state.get("target_type_indices", [])
	var recovered_targets: Array = state.get("target_recovered", [])
	var selected_target := int(state.get("selected_target", -1))
	for i in range(target_icon_frames.size()):
		var has_target := i < type_indices.size()
		target_icon_frames[i].visible = has_target
		if not has_target:
			continue
		var type_index := int(type_indices[i])
		if type_index >= 0 and type_index < target_textures.size():
			target_icon_rects[i].texture = target_textures[type_index]
		var recovered := i < recovered_targets.size() and bool(recovered_targets[i])
		var selected := i == selected_target and not recovered
		target_icon_rects[i].modulate = Color(1.0, 1.0, 1.0, 0.35 if recovered else 1.0)
		target_icon_labels[i].text = "%d\n%s" % [i + 1, "OK" if recovered else RecoveryData.RECOVERY_OBJECTS[type_index]["label"]]
		target_icon_labels[i].add_theme_color_override("font_color", Color(0.62, 1.0, 0.7) if recovered else Color(0.92, 0.98, 1.0))
		var bg_color := Color(0.15, 0.24, 0.22, 0.96) if selected else Color(0.12, 0.14, 0.16, 0.84)
		var border_color := Color(0.42, 1.0, 0.75, 0.95) if selected else Color(0.25, 0.3, 0.34, 0.72)
		target_icon_frames[i].add_theme_stylebox_override("panel", _make_flat_style(bg_color, border_color, 2 if selected else 1, 5))

	var wind_force := RecoveryVisuals.strongest_wind_force(stage)
	var wind_strength := wind_force.length()
	var strength_ratio := clampf(wind_strength / 900.0, 0.0, 1.0)
	wind_info_icon.modulate = Color(1.0, 1.0, 1.0, 0.35 if wind_strength < 1.0 else 1.0)
	wind_info_icon.rotation = wind_force.angle() if wind_strength >= 1.0 else 0.0
	wind_strength_bar.value = strength_ratio * 100.0
	wind_strength_value_label.text = "무풍" if wind_strength < 1.0 else "%.0f%%" % [strength_ratio * 100.0]
	wind_info_label.text = "바람 없음" if wind_strength < 1.0 else "풍향 %s / 세기 %.0f" % [RecoveryVisuals.format_wind_direction(wind_force), wind_strength]


func _update_beam_slots(selected_beam: int, available_beams: Array) -> void:
	for i in range(beam_slot_panels.size()):
		if i >= RecoveryData.BEAMS.size():
			continue
		var beam: Dictionary = RecoveryData.BEAMS[i]
		var color: Color = beam["color"]
		var selected := i == selected_beam
		var available := available_beams.has(i)
		var bg_color := color.darkened(0.45) if selected else Color(0.12, 0.14, 0.16, 0.92)
		if not available:
			bg_color = Color(0.055, 0.06, 0.07, 0.78)
		bg_color.a = 0.96 if selected else 0.72
		var border_color := color.lightened(0.2) if selected else Color(0.25, 0.3, 0.34, 0.72)
		if not available:
			border_color = Color(0.14, 0.15, 0.17, 0.72)
		beam_slot_panels[i].add_theme_stylebox_override("panel", _make_flat_style(bg_color, border_color, 2 if selected else 1, 5))
		var label := beam_slot_labels[i]
		label.text = "%d%s" % [i + 1, beam["short"]] if available else "%d잠김" % [i + 1]
		var label_color := Color.WHITE if selected else Color(0.7, 0.78, 0.82)
		if not available:
			label_color = Color(0.34, 0.38, 0.42)
		label.add_theme_color_override("font_color", label_color)


func _make_panel(pos: Vector2, panel_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.size = panel_size
	panel.custom_minimum_size = panel_size
	panel.add_theme_constant_override("margin_left", 12)
	panel.add_theme_constant_override("margin_right", 12)
	panel.add_theme_constant_override("margin_top", 10)
	panel.add_theme_constant_override("margin_bottom", 10)
	return panel


func _make_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color(0.56, 0.95, 1.0))
	return label


func _make_label() -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 20)
	return label


func _make_meter(title: String, color: Color) -> Dictionary:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 3)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)
	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 15)
	title_label.add_theme_color_override("font_color", color.lightened(0.25))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var value_label := Label.new()
	value_label.text = "100%"
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_font_size_override("font_size", 15)
	value_label.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	value_label.custom_minimum_size = Vector2(92.0, 0.0)
	header.add_child(value_label)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 18.0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.18, 0.2, 0.96)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	root.add_child(bar)
	return {"root": root, "bar": bar, "value": value_label}


func _make_flat_style(bg_color: Color, border_color: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d" % [bg_color.to_html(true), border_color.to_html(true), border_width, radius]
	if not style_cache.has(key):
		style_cache[key] = RecoveryVisuals.make_flat_style(bg_color, border_color, border_width, radius)
	return style_cache[key]
