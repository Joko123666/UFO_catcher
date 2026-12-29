extends CanvasLayer

signal closed
signal stage_changed(index: int)
signal recovery_requested(index: int)
signal sandbox_requested
signal lab_requested
signal lesson_requested
signal training_requested
signal event_requested(id: String)

const Data := preload("res://scripts/recovery/recovery_data.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
var ui: Control
var stage_picker: OptionButton
var recovery_button: Button
var sandbox_button: Button
var lab_button: Button
var lesson_button: Button
var training_button: Button
var back_button: Button
var event_picker: OptionButton
var event_button: Button
var event_items: Array=[]

func setup(stage_index: int, resume_lesson: bool, focus_key: String,events: Array=[]) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	ui = Scenes.SCREEN.instantiate(); add_child(ui)
	var panel := (Scenes.PANEL.instantiate() as PanelContainer); panel.position = Vector2(230, 80); panel.size = Vector2(1460, 920); ui.add_child(panel)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 24); panel.add_child(box)
	box.add_child(_label("테스트룸", 38, UI.ACCENT))
	box.add_child(_label("기록·보상 제외", 22, UI.WARNING))
	var row := HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation", 20); box.add_child(row)
	var recovery := _card(row, "회수 연습", "진입·이탈 없이 임무 연습")
	stage_picker = OptionButton.new(); stage_picker.custom_minimum_size.y = 60; stage_picker.fit_to_longest_item = false
	for stage in Data.STAGE_CONFIGS: stage_picker.add_item(stage.title)
	stage_picker.select(clampi(stage_index, 0, Data.STAGE_CONFIGS.size() - 1))
	stage_picker.item_selected.connect(func(index: int): stage_changed.emit(index))
	recovery.add_child(stage_picker)
	recovery_button = _button(recovery, "연습 시작", func(): recovery_requested.emit(stage_picker.selected))
	UI.primary(recovery_button)
	lesson_button = _button(recovery, "남은 실습", func(): lesson_requested.emit())
	lesson_button.visible = resume_lesson
	training_button = _button(recovery, "비행 훈련", func(): training_requested.emit())
	var sandbox := _card(row, "자유 구성", "형태·무게·지형·바람")
	sandbox_button = _button(sandbox, "구성하기", func(): sandbox_requested.emit())
	var lab := _card(row, "장비 비교", "감속장·반중력장")
	lab_button = _button(lab, "비교하기", func(): lab_requested.emit())
	event_items=events.duplicate(true)
	if not event_items.is_empty():
		lab.add_child(HSeparator.new());lab.add_child(_label("이벤트",26,UI.ACCENT))
		event_picker=OptionButton.new();event_picker.custom_minimum_size.y=56;event_picker.fit_to_longest_item=false
		for item in event_items:event_picker.add_item(item.title)
		lab.add_child(event_picker)
		event_button=_button(lab,"미리보기",func():event_requested.emit(event_items[event_picker.selected].id))
	box.add_child(_label("Tab 이동 · Enter 실행 · H 도움말 · Esc 뒤로", 22, UI.MUTED))
	back_button = _button(box, "임무로 돌아가기", func(): closed.emit())
	var initial: Button = sandbox_button if focus_key == "sandbox" else (lab_button if focus_key == "lab" else recovery_button)
	initial.grab_focus()

func _card(parent: Control, title: String, description: String) -> VBoxContainer:
	var panel := (Scenes.PANEL.instantiate() as PanelContainer); panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL; parent.add_child(panel)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 20); panel.add_child(box)
	box.add_child(_label(title, 30, UI.ACCENT))
	box.add_child(_label(description, 22, UI.MUTED))
	return box

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new(); label.text = text; label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size); label.add_theme_color_override("font_color", color)
	return label

func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new(); button.text = text; button.custom_minimum_size.y = 60; button.pressed.connect(action)
	parent.add_child(button); return button

func handle_key(event: InputEventKey) -> bool:
	if stage_picker.get_popup().visible: return false
	if is_instance_valid(event_picker) and event_picker.get_popup().visible:return false
	if event.keycode == KEY_ESCAPE: closed.emit(); return true
	return false
