extends RefCounted

# Shared visual vocabulary for the recovery ship's consoles.
const BACKGROUND := Color("081524")
const SURFACE := Color("10283a")
const BORDER := Color("31576b")
const TEXT := Color("e8f5f3")
const MUTED := Color("a3c3cd")
const ACCENT := Color("79edca")
const WARNING := Color("ffd078")
const DANGER := Color("ff927c")

static func panel_style(margin := 20.0) -> StyleBoxFlat:
	var style := preload("res://assets/ui/themes/cockpit_panel.tres").duplicate() as StyleBoxFlat
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style

static func theme() -> Theme:
	var result := preload("res://assets/ui/themes/cockpit_theme.tres").duplicate(true) as Theme
	# External style resources are retained by duplicate(true); copy this one too.
	result.set_stylebox("panel", "PanelContainer", panel_style())
	return result

static func primary(button: Button) -> void:
	var style := preload("res://assets/ui/themes/primary_button.tres").duplicate() as StyleBoxFlat
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_color_override("font_color", Color("e8fff5"))

static func surface(parent: Control, pos: Vector2, dimensions: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = pos; panel.size = dimensions
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", panel_style(0))
	parent.add_child(panel)
	return panel
