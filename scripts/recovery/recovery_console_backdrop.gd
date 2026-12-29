extends Control

const UI := preload("res://scripts/recovery/recovery_ui_style.gd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.BACKGROUND)
	# Fixed geometry avoids flicker and does not consume gameplay randomness.
	for i in range(72):
		var point := Vector2(fmod(i * 317.0 + 41, size.x), fmod(i * 193.0 + 73, size.y))
		draw_circle(point, 1.0 if i % 4 else 2.0, Color(UI.MUTED, 0.25))
	var center := Vector2(size.x * 0.16, size.y * 0.46)
	for radius in [230.0, 330.0, 430.0]:
		draw_arc(center, radius, -PI * 0.65, PI * 0.7, 96, Color(UI.ACCENT, 0.06), 2.0, true)
	draw_line(Vector2(60, 34), Vector2(size.x - 60, 34), Color(UI.ACCENT, 0.35), 2)
	draw_line(Vector2(60, size.y - 34), Vector2(size.x - 60, size.y - 34), Color(UI.ACCENT, 0.2), 2)
