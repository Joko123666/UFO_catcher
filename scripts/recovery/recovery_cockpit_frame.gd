@tool
extends Control

const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
@export var compact := false:
	set(value):
		compact = value
		if is_inside_tree(): _rebuild()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	resized.connect(_rebuild)

func _rebuild() -> void:
	for child in get_children():
		remove_child(child); child.queue_free()
	_build()

func _build() -> void:
	# Static geometry stays stable across viewport scaling, pause and hide/show.
	# Decorative Controls always ignore pointer input.
	if compact:
		_rect(Rect2(Vector2.ZERO, size), Color("18232c"))
		_rect(Rect2(Vector2(12, 12), size - Vector2(24, 24)), UI.BACKGROUND)
		_border(Rect2(Vector2(12, 12), size - Vector2(24, 24)), Color("537080"), 3)
		return
	_rect(Rect2(Vector2.ZERO, size), Color("101923"))
	var screen := Rect2(190, 44, 1540, 988)
	for side in [0, 1]:
		var x := 36.0 if side == 0 else size.x - 180.0
		var points := PackedVector2Array([Vector2(x, 90), Vector2(x + 104, 24), Vector2(x + 144, 52), Vector2(x + 144, 1026), Vector2(x + 98, 1056), Vector2(x, 982)])
		_polygon(points, Color("293944"))
		var outline := Line2D.new(); outline.points = points + PackedVector2Array([points[0]])
		outline.width = 3; outline.default_color = Color("526672"); outline.antialiased = true; add_child(outline)
		for y in [132, 948]:
			_circle(Vector2(x + 52, y), 9, Color("0a141e"))
			_rect(Rect2(x + 47, y - 1, 10, 2), Color("8394a0"))
		for i in range(5): _rect(Rect2(x + 34, 425 + i * 24, 54, 7), Color("0b1821"))
	var bezel := UI.panel_style(0); bezel.bg_color = Color("233643"); bezel.border_color = Color("637f8c")
	bezel.set_border_width_all(3); bezel.set_corner_radius_all(24)
	_panel(screen.grow(14), bezel)
	_rect(screen, UI.BACKGROUND)
	_border(screen, Color("305967"), 2)
	for i in range(3): _circle(Vector2(890 + i * 34, 1056), 5, UI.ACCENT if i == 0 else Color("405461"))
	_rect(Rect2(256, 1054, 560, 4), Color("4b5f6b"))
	_rect(Rect2(1028, 1054, 636, 4), Color("4b5f6b"))

func _rect(rect: Rect2, color: Color) -> void:
	var fill := ColorRect.new(); fill.position = rect.position; fill.size = rect.size
	fill.color = color; fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(fill)

func _border(rect: Rect2, color: Color, width: int) -> void:
	var style := StyleBoxFlat.new(); style.bg_color = Color.TRANSPARENT
	style.border_color = color; style.set_border_width_all(width); _panel(rect, style)

func _panel(rect: Rect2, style: StyleBoxFlat) -> void:
	var panel := Panel.new(); panel.position = rect.position; panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; panel.add_theme_stylebox_override("panel", style); add_child(panel)

func _polygon(points: PackedVector2Array, color: Color) -> void:
	var polygon := Polygon2D.new(); polygon.polygon = points; polygon.color = color; add_child(polygon)

func _circle(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(24): points.append(center + Vector2.from_angle(TAU * i / 24) * radius)
	_polygon(points, color)
