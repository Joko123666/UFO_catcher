extends CanvasLayer

const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")

signal features_changed(features: Dictionary)
signal closed
signal start_requested(selection: Array)
signal selection_changed(selection: Array)

const Data := preload("res://scripts/recovery/recovery_data.gd")
const TestObjects := preload("res://scripts/recovery/recovery_test_objects.gd")
const Difficulty := preload("res://scripts/recovery/recovery_object_difficulty.gd")
var features: Dictionary = TestObjects.DEFAULT_FEATURES.duplicate()
var feature_toggles: Dictionary = {}
var ui: Control
var count_picker: OptionButton
var obstacle_picker: OptionButton
var preset_picker: OptionButton
var _preset_cursor := -1
var cards: Array[Control] = []
var type_pickers: Array[OptionButton] = []
var mass_pickers: Array[OptionButton] = []
var angle_pickers: Array[OptionButton] = []
var previews: Array[TextureRect] = []
var details: Array[Label] = []
var start_button: Button
var random_button: Button
var summary_label: Label
var textures: Array[Texture2D] = []
var choices: Array[Dictionary] = []
var fuel_capacity := 240.0
var count := 3
var rng := RandomNumberGenerator.new()


func setup(target_textures: Array[Texture2D], menu_theme: Theme, selection: Array, initial_features: Dictionary = {}, actual_fuel := 240.0) -> void:
	layer = 30
	fuel_capacity = actual_fuel
	rng.randomize()
	features = TestObjects.normalize_features(initial_features)
	textures = target_textures
	choices = TestObjects.normalize_selection(selection)
	count = choices.size()
	while choices.size() < TestObjects.MAX_TARGETS:
		choices.append({"type": 28, "mass_option": 0, "angle_option": 0})
	ui = Control.new()
	ui.size = Vector2(1920, 1080)
	ui.theme = menu_theme
	add_child(ui)
	_panel(Vector2.ZERO, Vector2(1920, 1080), Color(0.02, 0.045, 0.07))
	_label("자유 구성", Vector2(240, 60), Vector2(710, 60), 38)
	_label("배치", Vector2(950, 80), Vector2(225, 42), 23)
	preset_picker = _picker(Vector2(1185, 70), Vector2(495, 52))
	# Opening on key-down lets a held Enter immediately confirm the first row.
	preset_picker.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	var popup := preset_picker.get_popup()
	popup.about_to_popup.connect(func(): _preset_cursor = preset_picker.selected)
	popup.window_input.connect(_track_preset_input)
	popup.index_pressed.connect(func(_index: int): _preset_cursor = -1)
	preset_picker.focus_exited.connect(func(): _preset_cursor = -1)
	preset_picker.add_item(TestObjects.FREE_LAYOUT)
	for stage in TestObjects.Data.STAGE_CONFIGS:
		preset_picker.add_item(stage.title)
	preset_picker.select(int(features["layout_stage"]) + 1 if features.has("layout_stage") else 0)
	preset_picker.item_selected.connect(_apply_preset)
	_label("모든 장비 · 기록 제외 · H 도움말", Vector2(240, 132), Vector2(1440, 42), 24)
	_label("대상 수", Vector2(240, 196), Vector2(190, 45), 25)
	count_picker = _picker(Vector2(435, 190), Vector2(180, 50))
	for i in range(1, 4):
		count_picker.add_item("%d개" % i)
	count_picker.select(count - 1)
	count_picker.item_selected.connect(func(index: int):
		count = index + 1
		_refresh()
	)
	_label("장애물 단계", Vector2(660, 196), Vector2(270, 45), 23)
	obstacle_picker = _picker(Vector2(945, 190), Vector2(360, 50))
	for title in TestObjects.Obstacles.LEVEL_NAMES:
		obstacle_picker.add_item(title)
	obstacle_picker.select(int(features.get("obstacle_level", 0)))
	obstacle_picker.item_selected.connect(func(index: int):
		features.erase("layout_stage")
		preset_picker.select(0)
		if index == 0:
			features.erase("obstacle_level")
		else:
			features["obstacle_level"] = index
		_refresh()
	)
	_label("Tab 이동 · Enter 선택", Vector2(1325, 197), Vector2(355, 40), 21)
	for i in range(TestObjects.MAX_TARGETS):
		var x := 240.0 + 490 * i
		var panel := _panel(Vector2(x, 270), Vector2(460, 560), Color(0.045, 0.095, 0.14))
		cards.append(panel)
		_label("대상 %d" % (i + 1), Vector2(x + 24, 288), Vector2(410, 42), 28)
		var preview := TextureRect.new()
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		preview.position = Vector2(x + 145, 343)
		preview.size = Vector2(170, 170)
		preview.pivot_offset = Vector2(85, 85)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ui.add_child(preview)
		previews.append(preview)
		var type_picker := _picker(Vector2(x + 24, 535), Vector2(412, 52))
		for data in Data.RECOVERY_OBJECTS:
			type_picker.add_item(("" if data.get("earth_object",false) else "실험 · ")+str(data["name"]))
		type_picker.item_selected.connect(func(index: int, slot := i): _change(slot, "type", index))
		type_pickers.append(type_picker)
		_label("무게", Vector2(x + 24, 604), Vector2(78, 42), 24)
		var mass_picker := _picker(Vector2(x + 106, 600), Vector2(330, 48))
		for mass in TestObjects.MASS_OPTIONS:
			mass_picker.add_item("기본" if mass == 0 else "질량 %.2f" % mass)
		mass_picker.item_selected.connect(func(index: int, slot := i): _change(slot, "mass_option", index))
		mass_pickers.append(mass_picker)
		_label("각도", Vector2(x + 24, 665), Vector2(78, 42), 24)
		var angle_picker := _picker(Vector2(x + 106, 661), Vector2(330, 48))
		for angle in TestObjects.ANGLE_OPTIONS:
			angle_picker.add_item(("%.0f°" if angle == roundf(angle) else "%.1f°") % angle)
		angle_picker.item_selected.connect(func(index: int, slot := i): _change(slot, "angle_option", index))
		angle_pickers.append(angle_picker)
		details.append(_label("", Vector2(x + 24, 729), Vector2(412, 96), 21))
	for entry in [["objects", "대상"], ["terrain", "지형"], ["wind", "바람"], ["props", "소품"]]:
		var toggle := CheckButton.new()
		toggle.text = entry[1]
		toggle.position = Vector2(240 + feature_toggles.size() * 280, 840)
		toggle.size = Vector2(255, 44)
		toggle.button_pressed = features[entry[0]]
		ui.add_child(toggle)
		feature_toggles[entry[0]] = toggle
		toggle.toggled.connect(func(value: bool, feature: String = entry[0]):
			features[feature] = value
			_refresh()
		)
	_label("기본 지면 유지", Vector2(1390, 846), Vector2(290, 38), 22)
	summary_label = _label("", Vector2(240, 910), Vector2(1440, 36), 22)
	start_button = _button("연습 시작", Vector2(240, 960), Vector2(580, 60), func(): start_requested.emit(get_selection()))
	random_button = _button("무작위 구성", Vector2(840, 960), Vector2(360, 60), randomize_selection)
	_button("테스트룸 · Esc", Vector2(1220, 960), Vector2(460, 60), func(): closed.emit())
	_refresh()
	UI.primary(start_button)
	start_button.grab_focus()


func _panel(pos: Vector2, dimensions: Vector2, _color: Color) -> Control:
	if dimensions == Vector2(1920, 1080):
		var backdrop := (Scenes.FRAME.instantiate() as Control)
		backdrop.position = pos; backdrop.size = dimensions
		ui.add_child(backdrop)
		return backdrop
	return UI.surface(ui, pos, dimensions)


func _label(text: String, pos: Vector2, dimensions: Vector2, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = dimensions
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", UI.ACCENT if size >= 28 else UI.TEXT)
	ui.add_child(label)
	return label


func _picker(pos: Vector2, dimensions: Vector2) -> OptionButton:
	var picker := OptionButton.new()
	picker.position = pos
	picker.size = dimensions
	picker.fit_to_longest_item = false
	ui.add_child(picker)
	return picker


func _button(text: String, pos: Vector2, dimensions: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = pos
	button.size = dimensions
	button.pressed.connect(callback)
	ui.add_child(button)
	return button


func _change(slot: int, property: String, index: int) -> void:
	choices[slot][property] = index
	_refresh()

func _apply_preset(index: int) -> void:
	if index == 0:
		features.erase("layout_stage")
	else:
		var preset := TestObjects.preset(index - 1)
		features = preset["features"]
		choices = TestObjects.normalize_selection(preset["selection"])
		count = choices.size()
		while choices.size() < TestObjects.MAX_TARGETS:
			choices.append({"type": 28, "mass_option": 0, "angle_option": 0})
	for feature in feature_toggles:
		feature_toggles[feature].set_pressed_no_signal(features[feature])
	count_picker.select(count - 1)
	obstacle_picker.select(int(features.get("obstacle_level", 0)))
	_refresh()


func get_selection() -> Array[Dictionary]:
	return TestObjects.normalize_selection(choices.slice(0, count))


func randomize_selection() -> void:
	for i in range(count):
		choices[i] = {"type": rng.randi_range(0, Data.RECOVERY_OBJECTS.size() - 1), "mass_option": rng.randi_range(0, TestObjects.MASS_OPTIONS.size() - 1), "angle_option": rng.randi_range(0, TestObjects.ANGLE_OPTIONS.size() - 1)}
	_refresh()


func _refresh() -> void:
	var wind: CheckButton = feature_toggles.wind
	wind.disabled = not TestObjects.wind_available(features)
	wind.text = "바람 없음" if wind.disabled else "바람"
	if wind.disabled:
		features.wind = false
		wind.set_pressed_no_signal(false)
	var total := 0.0
	for i in range(choices.size()):
		var entry := choices[i]
		var data: Dictionary = Data.RECOVERY_OBJECTS[int(entry["type"])]
		var enabled: bool = i < count and features.objects
		type_pickers[i].select(entry["type"])
		mass_pickers[i].set_item_text(0, "기본 · %.2f" % data["mass"])
		mass_pickers[i].select(entry["mass_option"])
		angle_pickers[i].select(entry["angle_option"])
		for picker in [type_pickers[i], mass_pickers[i], angle_pickers[i]]:
			picker.disabled = not enabled
		previews[i].texture = textures[int(entry["type"])]
		previews[i].rotation_degrees = TestObjects.ANGLE_OPTIONS[int(entry["angle_option"])]
		var angle := previews[i].rotation
		# Keep every rotated corner in the preview area, clear of headings and selectors.
		previews[i].scale = Vector2.ONE / (absf(cos(angle)) + absf(sin(angle)))
		previews[i].modulate.a = 1.0 if enabled else 0.18
		var mass := TestObjects.selected_mass(entry)
		details[i].text = (Difficulty.practice_text(data,mass) if data.get("earth_object",false) else "질량 %.2f" % mass) if enabled else ("대상 꺼짐" if not features.objects else "배치 안 함")
		details[i].tooltip_text = str(data.get("description","")) if enabled else ""
		if enabled:
			total += mass
	count_picker.disabled = not features.objects
	random_button.disabled = not features.objects
	summary_label.text = "대상 %d · 총질량 %.2f · 연료 %.0f" % [count if features.objects else 0, total, fuel_capacity]
	if features.props:
		summary_label.text += " · 소품 회수 제외"
	features_changed.emit(features.duplicate())
	selection_changed.emit(get_selection())


func _track_preset_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var popup := preset_picker.get_popup()
	if event.is_action_pressed(&"ui_cancel"):
		_preset_cursor = -1
	elif popup.visible and popup.get_focused_item() >= 0:
		_preset_cursor = popup.get_focused_item()


func handle_key(event: InputEventKey) -> bool:
	# Let native OptionButton popups own their navigation and Escape first.
	for picker in [count_picker, obstacle_picker, preset_picker] + type_pickers + mass_pickers + angle_pickers:
		if picker.get_popup().visible:
			return false
	# An embedded popup can disappear without a selection or Escape. Resume
	# only while the same picker owns focus, before arrows reach the form.
	if _preset_cursor >= 0 and preset_picker.has_focus():
		var cursor := _preset_cursor
		_preset_cursor = -1
		if event.keycode in [KEY_HOME, KEY_END, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN]:
			var popup := preset_picker.get_popup()
			preset_picker.show_popup()
			if popup.visible:
				popup.set_focused_item(cursor)
				# Route this first key through the embedded window like the rest.
				get_viewport().push_input(event)
			return true
		if event.keycode == KEY_ESCAPE:
			return true
	if event.keycode == KEY_ESCAPE:
		closed.emit()
		return true
	return false
