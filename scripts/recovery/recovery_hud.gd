extends CanvasLayer

const Guidance := preload("res://scripts/recovery/recovery_ui_guidance.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryVisuals := preload("res://scripts/recovery/recovery_visuals.gd")
const RecoveryViewState := preload("res://scripts/recovery/recovery_view_state.gd")
const Observation := preload("res://scripts/recovery/recovery_observation_controller.gd")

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
var help_label: Label
var beam_slots: GridContainer
var power_row: HBoxContainer
var fuel_marker: ColorRect
var cargo_title: Label

var phase_label: Label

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
	info_panel.theme = UI.theme()
	info_panel.name = "InfoPanel"
	info_panel.position = Vector2(info_x, 0.0)
	info_panel.size = Vector2(info_width, screen_size.y)
	add_child(info_panel)

	var frame := (Scenes.FRAME.instantiate() as Control)
	frame.compact = true
	frame.size = info_panel.size
	info_panel.add_child(frame)
	phase_label = Label.new()
	phase_label.position = Vector2(36, 42)
	phase_label.add_theme_font_size_override("font_size", 28)
	phase_label.add_theme_color_override("font_color", UI.MUTED)
	info_panel.add_child(phase_label)

	_build_mission_panel(info_panel, wind_fan_texture)
	_build_ship_panel(info_panel)


func mark_static_dirty() -> void:
	static_revision += 1


func update_view(state: RecoveryViewState) -> void:
	if fuel_bar == null:
		return

	var fuel := state.fuel
	var hull := state.ufo_hull
	var target_health := state.target_health
	var target_max_health := state.target_max_health
	fuel_bar.max_value = maxf(state.fuel_capacity, 1.0)
	fuel_bar.value = fuel
	var reserve_ratio := clampf(state.minimum_fuel_line / fuel_bar.max_value, 0.0, 1.0)
	fuel_marker.anchor_left = reserve_ratio
	fuel_marker.anchor_right = reserve_ratio
	hull_bar.max_value = state.max_hull
	hull_bar.value = hull
	health_bar.max_value = target_max_health
	health_bar.value = target_health
	hull_value_label.text = "%.0f / %.0f" % [hull, state.max_hull]
	health_value_label.text = "%.0f/%.0f" % [target_health, target_max_health]

	var selected_beam := clampi(state.selected_beam, 0, RecoveryData.BEAMS.size() - 1)
	var beam: Dictionary = RecoveryData.BEAMS[selected_beam]
	var target_data: Dictionary = state.target_data
	var stage: Dictionary = state.stage
	var phase := state.phase
	phase_label.text = "[진입]" if phase == PHASE_ENTRY else ("[회수]" if phase == PHASE_RECOVERY else "[이탈]")
	var power_index := state.beam_power_index
	var target_count := state.target_count
	var empty_practice := state.recovery_practice and target_count == 0
	target_preview_rect.get_parent().visible = not empty_practice
	health_bar.get_parent().visible = not empty_practice

	if static_applied_revision != static_revision:
		static_applied_revision = static_revision
		var type_index := state.selected_target_type_index
		if target_preview_rect != null and type_index >= 0 and type_index < target_textures.size():
			target_preview_rect.texture = target_textures[type_index]
		var chip_color: Color = beam["color"]
		chip_color.a = 1.0
		beam_color_chip.color = chip_color
		for i in range(power_pips.size()):
			var pip_color: Color = beam["color"]
			pip_color.a = 1.0 if i <= power_index else 0.18
			power_pips[i].color = pip_color
		_update_beam_slots(selected_beam, state.available_beams, state.beam_key_slots)
		_update_mission_icons(state)
		var progress := "회수 %d/%d" % [state.recovered_count, target_count]
		var practice := "회수 연습 %d/%d · 기록 제외" % [state.recovered_count, target_count] if state.recovery_practice else "실습 연습 · 기록 제외"
		if empty_practice:
			practice = "자유 연습 · 기록 제외"
		mission_label.text = "%s\n%s" % [stage.get("title", ""), practice if state.practice_mode else progress]

	var recovery := phase == PHASE_RECOVERY
	_update_wind(state.wind_force)
	beam_slots.visible = recovery
	power_row.visible = recovery and not state.field_mode and not state.observation_active
	beam_color_chip.visible = recovery
	beam_color_chip.color = Observation.BEAM_COLOR if state.observation_active else Color(beam["color"], 1.0)
	fuel_marker.visible = phase != PHASE_ESCAPE
	fuel_value_label.text = "%.1f / %.0f%s" % [fuel, state.fuel_capacity, " · 잔량 주의" if fuel <= state.minimum_fuel_line else ""]
	cargo_title.text = "화물 보존" if phase == PHASE_ESCAPE else "대상 내구도"
	var cargo_percent := target_health / maxf(target_max_health, 1.0) * 100.0
	var condition := "미세 손상" if target_health < target_max_health and cargo_percent > 99.5 else "%.0f%%" % cargo_percent
	health_value_label.text = condition
	target_label.text = str(target_data.get("name", ""))
	if empty_practice:
		target_label.text = "소품 연습 · 회수 대상 없음" if stage.has("props") else "회수 대상 없음"
	if phase == PHASE_ESCAPE:
		target_label.text = "회수 화물"
	if recovery:
		beam_label.text = "%s · %s\n초당 연료 %.2f" % [beam.get("name", ""), RecoveryData.BEAM_POWER_LABELS[power_index], state.beam_fuel_cost]
		angle_label.text = "각도 %.1f° · %s" % [state.beam_angle, "정밀 조준 중" if state.precision_aim else "Shift 정밀 조준"]
		if state.field_mode:
			var field: Dictionary = RecoveryData.FIELDS[selected_beam]
			beam_label.text = "%s · %.1f초\n설치 연료 %.2f · 같은 종류 1개" % [beam["name"], state.field_preview.get("duration", field["duration"]), state.field_preview.get("cost", field["cost"])]
			angle_label.text = "각도 %.1f° · 설치 거리 %.0f" % [state.beam_angle, state.field_distance]
			if state.field_preview.get("lift_slot",0) > 0:
				beam_label.text = "%s · 설치 완료\n횡풍 입구에서 제동" % beam.name
				angle_label.text = ""
		if state.observation_active:
			beam_label.text = "관찰 광선 · V 유지\n연료 소모 없음"
			angle_label.text = "각도 %.1f° · %s" % [state.beam_angle, "정밀 조준 중" if state.precision_aim else "Shift 정밀 조준"]
	damage_label.text = ""
	if recovery and not state.active_fields.is_empty():
		var summaries: Array[String] = []
		for field in state.active_fields:
			summaries.append("%s %.1f초" % [RecoveryData.BEAMS[int(field["kind"])]["short"], field["remaining"]])
		damage_label.text = "유지 중: " + " · ".join(summaries)
	if state.observation_active and not empty_practice and not state.observation_ray.has("prop_label"):
		damage_label.text = "파랑 경량 · 노랑 표준 · 주황 중량"
	var guidance := Guidance.resolve(state)
	status_label.text = guidance.text
	beam_label.visible = recovery
	angle_label.visible = recovery and (state.field_mode or state.precision_aim) and not angle_label.text.is_empty()
	var urgent: bool = guidance.kind in ["warning", "release", "blocked"]
	status_label.add_theme_color_override("font_color", UI.WARNING if urgent else UI.ACCENT)
	help_label.text = "F 재조준 · H 도움말" if recovery else "H 도움말 · Esc 일시정지"
	if recovery and not urgent and guidance.kind not in ["tutorial", "field", "observation"]:
		help_label.text = "Space 유지 발사 · F 재조준\nH 도움말"
	if guidance.kind == "tutorial" and guidance.text.begins_with("Enter"):
		help_label.text = "H 도움말"
	if recovery and state.field_mode and not urgent:
		help_label.text = "A/D 각도 · W/S 거리\nH 도움말"
	if recovery and state.active_fields.is_empty() and not state.observation_active: damage_label.text = ""
	if urgent: help_label.text = "H 도움말"
	elif state.observation_active: help_label.text = "A/D 조준 · H 도움말"
	elif empty_practice and not state.field_mode: help_label.text = "Shift 정밀 조준 · V 관찰\nH 도움말"
	elif recovery and (not state.cargo_guide.is_empty() or state.intake_index >= 0 or (guidance.kind=="capture" and guidance.text.contains("Space 놓고"))):
		# A short pulse, switch or release cue must not say to keep firing.
		help_label.text = "H 도움말"
	damage_label.visible = not urgent and not damage_label.text.is_empty()


func _build_mission_panel(info_panel: Control, wind_fan_texture: Texture2D) -> void:
	var mission_panel := _make_panel(Vector2(20.0, 116.0), Vector2(440.0, 304.0))
	mission_panel.name = "MissionPanel"
	info_panel.add_child(mission_panel)
	var mission_box := VBoxContainer.new()
	mission_box.add_theme_constant_override("separation", 5)
	mission_panel.add_child(mission_box)
	mission_box.add_child(_make_title("대상"))
	mission_label = _make_label()
	mission_label.add_theme_font_size_override("font_size", 20)
	mission_box.add_child(mission_label)

	var target_row := HBoxContainer.new()
	target_row.add_theme_constant_override("separation", 12)
	mission_box.add_child(target_row)
	var target_preview_frame := (Scenes.PANEL.instantiate() as PanelContainer)
	target_preview_frame.add_theme_stylebox_override("panel", UI.panel_style(6))
	target_preview_frame.custom_minimum_size = Vector2(96.0, 96.0)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		target_preview_frame.add_theme_constant_override(side, 8)
	target_row.add_child(target_preview_frame)
	target_preview_rect = TextureRect.new()
	target_preview_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	target_preview_rect.custom_minimum_size = Vector2(78.0, 78.0)
	target_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	target_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	target_preview_frame.add_child(target_preview_rect)
	target_label = _make_label()
	target_label.add_theme_font_size_override("font_size", 20)
	target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_row.add_child(target_label)

	var target_strip := HBoxContainer.new()
	target_strip.add_theme_constant_override("separation", 7)
	mission_box.add_child(target_strip)
	var max_targets := 0
	for stage in RecoveryData.STAGE_CONFIGS:
		max_targets = maxi(max_targets, stage["target_types"].size())
	for i in range(max_targets):
		var icon_slot := (Scenes.PANEL.instantiate() as PanelContainer)
		icon_slot.add_theme_stylebox_override("panel", UI.panel_style(4))
		icon_slot.custom_minimum_size = Vector2(128.0, 48.0)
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
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon_rect.custom_minimum_size = Vector2(34.0, 34.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_row.add_child(icon_rect)
		target_icon_rects.append(icon_rect)
		var icon_label := Label.new()
		icon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_label.add_theme_font_size_override("font_size", 16)
		icon_row.add_child(icon_label)
		target_icon_labels.append(icon_label)

	var wind_panel := (Scenes.PANEL.instantiate() as PanelContainer)
	wind_panel.custom_minimum_size = Vector2(0.0, 46.0)
	wind_panel.add_theme_constant_override("margin_left", 7)
	wind_panel.add_theme_constant_override("margin_right", 7)
	wind_panel.add_theme_constant_override("margin_top", 5)
	wind_panel.add_theme_constant_override("margin_bottom", 5)
	wind_panel.add_theme_stylebox_override("panel", _make_flat_style(UI.SURFACE, UI.BORDER, 1, 5))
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
	wind_info_label.add_theme_font_size_override("font_size", 18)
	wind_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wind_header.add_child(wind_info_label)
	wind_strength_value_label = Label.new()
	wind_strength_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wind_strength_value_label.add_theme_font_size_override("font_size", 18)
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
	var ship_panel := _make_panel(Vector2(20.0, 452.0), Vector2(440.0, 460.0))
	ship_panel.name = "ShipPanel"
	info_panel.add_child(ship_panel)
	var ship_box := VBoxContainer.new()
	ship_box.add_theme_constant_override("separation", 5)
	ship_panel.add_child(ship_box)
	ship_box.add_child(_make_title("장비"))

	var fuel_meter := _make_meter("연료", Color(0.45, 0.95, 1.0))
	ship_box.add_child(fuel_meter["root"])
	fuel_bar = fuel_meter["bar"]
	fuel_value_label = fuel_meter["value"]
	fuel_marker = ColorRect.new()
	fuel_marker.color = Color(1.0, 0.8, 0.3)
	fuel_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuel_bar.add_child(fuel_marker)
	fuel_marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fuel_marker.offset_right = 3.0
	var hull_meter := _make_meter("선체", Color(1.0, 0.68, 0.22))
	ship_box.add_child(hull_meter["root"])
	hull_bar = hull_meter["bar"]
	hull_value_label = hull_meter["value"]
	var target_meter := _make_meter("대상 내구도", Color(0.34, 1.0, 0.55))
	ship_box.add_child(target_meter["root"])
	health_bar = target_meter["bar"]
	health_value_label = target_meter["value"]
	cargo_title = target_meter["title"]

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
	beam_label.add_theme_font_size_override("font_size", 20)
	beam_status_box.add_child(beam_label)
	power_row = HBoxContainer.new()
	power_row.add_theme_constant_override("separation", 6)
	beam_status_box.add_child(power_row)
	for i in range(RecoveryData.BEAM_POWER_LABELS.size()):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(44.0, 8.0)
		power_row.add_child(pip)
		power_pips.append(pip)

	beam_slots = GridContainer.new()
	beam_slots.columns = 4
	beam_slots.add_theme_constant_override("h_separation", 4)
	beam_slots.add_theme_constant_override("v_separation", 4)
	ship_box.add_child(beam_slots)
	for i in range(RecoveryData.BEAMS.size()):
		var slot := (Scenes.PANEL.instantiate() as PanelContainer)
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
		slot_label.add_theme_font_size_override("font_size", 18)
		slot.add_child(slot_label)
		beam_slot_labels.append(slot_label)

	angle_label = Label.new()
	angle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	angle_label.add_theme_font_size_override("font_size", 20)
	ship_box.add_child(angle_label)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 21)
	var action_panel := (Scenes.PANEL.instantiate() as PanelContainer)
	action_panel.add_theme_stylebox_override("panel", UI.panel_style(8))
	action_panel.add_child(status_label)
	status_label.add_theme_color_override("font_color", UI.ACCENT)
	ship_box.add_child(action_panel)
	damage_label = Label.new()
	damage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	damage_label.add_theme_font_size_override("font_size", 20)
	damage_label.add_theme_color_override("font_color", UI.MUTED)
	ship_box.add_child(damage_label)
	help_label = Label.new()
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.add_theme_font_size_override("font_size", 22)
	help_label.add_theme_color_override("font_color", UI.MUTED)
	help_label.text = ""
	var help_panel := _make_panel(Vector2(20.0, 928.0), Vector2(440.0, 132.0))
	help_panel.name = "HelpPanel"
	info_panel.add_child(help_panel)
	help_panel.add_child(help_label)


func _update_mission_icons(state: RecoveryViewState) -> void:
	var type_indices: Array[int] = state.target_type_indices
	var recovered_targets: Array[bool] = state.target_recovered
	var selected_target := state.selected_target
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
		target_icon_labels[i].text = "%d\n%s" % [i + 1, "완료" if recovered else ""]
		target_icon_labels[i].add_theme_color_override("font_color", Color(0.62, 1.0, 0.7) if recovered else Color(0.92, 0.98, 1.0))
		var bg_color := Color("23564d") if selected else UI.SURFACE
		var border_color := UI.ACCENT if selected else UI.BORDER
		target_icon_frames[i].add_theme_stylebox_override("panel", _make_flat_style(bg_color, border_color, 2 if selected else 1, 5))


func _update_wind(wind_force: Vector2) -> void:
	wind_info_icon.pivot_offset = wind_info_icon.size * 0.5
	var wind_strength := wind_force.length()
	var strength_ratio := clampf(wind_strength / 900.0, 0.0, 1.0)
	wind_info_icon.modulate = Color(1.0, 1.0, 1.0, 0.35 if wind_strength < 1.0 else 1.0)
	wind_info_icon.rotation = wind_force.angle() if wind_strength >= 1.0 else 0.0
	wind_strength_bar.value = strength_ratio * 100.0
	wind_strength_value_label.text = "무풍" if wind_strength < 1.0 else "%.0f%%" % [strength_ratio * 100.0]
	wind_info_label.text = "바람 없음" if wind_strength < 1.0 else "풍향 %s / 세기 %.0f" % [RecoveryVisuals.format_wind_direction(wind_force), wind_strength]


func _update_beam_slots(selected_beam: int, available_beams: Array, key_slots: Array) -> void:
	for order in range(key_slots.size()):
		beam_slots.move_child(beam_slot_panels[int(key_slots[order])], order)
	for i in range(beam_slot_panels.size()):
		if i >= RecoveryData.BEAMS.size():
			continue
		var beam: Dictionary = RecoveryData.BEAMS[i]
		var color: Color = beam["color"]
		var selected := i == selected_beam
		var available := available_beams.has(i)
		var bg_color := color.darkened(0.45) if selected else UI.SURFACE
		if not available:
			bg_color = Color(0.055, 0.06, 0.07, 0.78)
		bg_color.a = 0.96 if selected else 0.72
		var border_color := color.lightened(0.2) if selected else UI.BORDER
		if not available:
			border_color = Color(0.14, 0.15, 0.17, 0.72)
		beam_slot_panels[i].add_theme_stylebox_override("panel", _make_flat_style(bg_color, border_color, 2 if selected else 1, 5))
		var label := beam_slot_labels[i]
		beam_slot_panels[i].visible = available
		label.text = "%d %s" % [key_slots.find(i)+1, beam["short"]]
		var label_color := Color.WHITE if selected else Color(0.7, 0.78, 0.82)
		if not available:
			label_color = Color("8295a0")
		label.add_theme_color_override("font_color", label_color)


func _make_panel(pos: Vector2, panel_size: Vector2) -> PanelContainer:
	var panel := (Scenes.PANEL.instantiate() as PanelContainer)
	panel.position = pos
	panel.size = panel_size
	panel.custom_minimum_size = panel_size
	var panel_style := UI.panel_style(12)
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.add_theme_constant_override("margin_right", 12)
	panel.add_theme_constant_override("margin_top", 10)
	panel.add_theme_constant_override("margin_bottom", 10)
	return panel


func _make_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", UI.ACCENT)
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
	return {"root": root, "bar": bar, "value": value_label, "title": title_label}


func _make_flat_style(bg_color: Color, border_color: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d" % [bg_color.to_html(true), border_color.to_html(true), border_width, radius]
	if not style_cache.has(key):
		style_cache[key] = RecoveryVisuals.make_flat_style(bg_color, border_color, border_width, radius)
	return style_cache[key]
