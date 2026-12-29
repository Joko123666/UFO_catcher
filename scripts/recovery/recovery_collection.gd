extends CanvasLayer

signal closed(stage: int)
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
const COLS := 5
var items: Array[Dictionary] = []
var cards: Array[PanelContainer] = []
var cursor := 0
var collected := 0
var info := Label.new()
var route := Label.new()

func setup(tracker: RefCounted, textures: Array[Texture2D], selected: int) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 80
	var shade := ColorRect.new()
	shade.color = Color(UI.BACKGROUND, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	# A cleared mission always requires every listed object. Deriving the
	# gallery from stable IDs restores old saves without a second inventory.
	var by_type := {}
	for i in Data.STAGE_CONFIGS.size():
		var stage: Dictionary = Data.STAGE_CONFIGS[i]
		for kind in stage.target_types:
			if not by_type.has(kind):
				by_type[kind] = items.size()
				items.append({"kind":kind, "stages":[], "found":false, "perfect":false})
			var item := items[by_type[kind]]
			item.stages.append(i)
			if stage.id in tracker.upgrades.claimed_stages:
				item.found = true
				item.perfect = item.perfect or tracker.stage_perfect_marks[i]
	cursor = by_type.get(Data.STAGE_CONFIGS[selected].target_types[0], 0)
	var panel := Scenes.PANEL.instantiate() as PanelContainer
	panel.theme = UI.theme()
	panel.position = Vector2(220, 60)
	panel.size = Vector2(1480, 960)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var heading := Label.new()
	_label(box, heading, 36, UI.ACCENT)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for item in items:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(258, 155)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		cards.append(card)
		var face := VBoxContainer.new()
		card.add_child(face)
		var art := TextureRect.new()
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.custom_minimum_size.y = 94
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture = textures[item.kind]
		art.self_modulate = Color.WHITE if item.found else Color(0.16,0.23,0.29)
		face.add_child(art)
		var caption := Label.new()
		_label(face, caption, 21, UI.WARNING if item.perfect else UI.TEXT)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.text = Data.RECOVERY_OBJECTS[item.kind].name if item.found else "미회수"
		if item.found: collected += 1
		if item.perfect: caption.text += "  P"
	heading.text = "회수 도감   %02d / %02d      ·      특송   %02d / %02d" % [collected, items.size(), tracker.commissions.count(true), tracker.commissions.size()]
	_label(box, info, 24, UI.TEXT)
	_label(box, route, 21, UI.ACCENT)
	var footer := Label.new()
	_label(box, footer, 20, UI.MUTED)
	footer.text = "방향키 선택     Enter 첫 등장 임무 보기     G / Esc 닫기"
	_refresh()

func _label(parent: Node, label: Label, pixels: int, tint: Color) -> void:
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)

func _refresh() -> void:
	for i in cards.size():
		var style := UI.panel_style(8)
		style.bg_color = Color("183f50") if i==cursor else UI.SURFACE
		style.border_color = UI.ACCENT if i==cursor else UI.BORDER
		style.set_border_width_all(3 if i==cursor else 1)
		cards[i].add_theme_stylebox_override("panel", style)
	var item := items[cursor]
	var data: Dictionary = Data.RECOVERY_OBJECTS[item.kind]
	info.text = "%s   ·   %s" % [data.name, data.description] if item.found else "임무를 완료하면 물건의 특징이 표시됩니다."
	var missions := PackedStringArray()
	for index in item.stages: missions.append("%02d" % (index + 1))
	route.text = "등장 임무   " + " / ".join(missions) + ("      ·      완전 회수" if item.perfect else "")

func handle_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_ESCAPE, KEY_G: closed.emit(-1); return
		KEY_ENTER, KEY_KP_ENTER: closed.emit(items[cursor].stages[0]); return
		KEY_LEFT: cursor = wrapi(cursor-1, 0, items.size())
		KEY_RIGHT: cursor = wrapi(cursor+1, 0, items.size())
		KEY_UP: cursor = wrapi(cursor-COLS, 0, items.size())
		KEY_DOWN: cursor = wrapi(cursor+COLS, 0, items.size())
		_: return
	_refresh()
