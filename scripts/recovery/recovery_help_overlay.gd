extends CanvasLayer

signal closed
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
var ui: Control
var scroll: ScrollContainer
var close_button: Button

func setup(text: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 80
	ui = Scenes.HELP.instantiate(); add_child(ui)
	scroll = ui.get_node("%Scroll")
	ui.get_node("%Text").text = text
	close_button = ui.get_node("%Close")
	close_button.pressed.connect(func(): closed.emit()); close_button.grab_focus()

func handle_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_ESCAPE, KEY_H, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: closed.emit()
		KEY_PAGEUP, KEY_UP: scroll.scroll_vertical -= 220
		KEY_PAGEDOWN, KEY_DOWN: scroll.scroll_vertical += 220
