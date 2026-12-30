extends OptionButton

# Each test-room picker owns its cursor. A closed popup is resumable only
# until the user confirms, cancels, or moves focus to another control.
var _cursor := -1


func _init() -> void:
	# Opening on key-down lets a held Enter immediately confirm the row.
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	fit_to_longest_item = false
	var popup := get_popup()
	popup.about_to_popup.connect(func(): _cursor = selected)
	popup.window_input.connect(_track_input)
	popup.index_pressed.connect(func(_index: int): _cursor = -1)
	focus_exited.connect(func(): _cursor = -1)


func _track_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var popup := get_popup()
	if event.is_action_pressed(&"ui_cancel"):
		_cursor = -1
	elif popup.visible and popup.get_focused_item() >= 0:
		_cursor = popup.get_focused_item()


func resume_navigation(event: InputEventKey) -> bool:
	var popup := get_popup()
	if _cursor < 0 or popup.visible or disabled or not has_focus():
		return false
	var cursor := _cursor
	_cursor = -1
	if event.keycode == KEY_ESCAPE:
		return true
	if event.keycode not in [KEY_HOME, KEY_END, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN]:
		return false
	# An embedded popup can disappear on a window focus change. Route the
	# first key back to the popup before the form moves focus to another row.
	show_popup()
	if popup.visible:
		popup.set_focused_item(cursor)
		get_viewport().push_input(event)
	return true
