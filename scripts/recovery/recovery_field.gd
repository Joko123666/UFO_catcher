extends Node2D

const Data := preload("res://scripts/recovery/recovery_data.gd")
const UpgradeVisuals := preload("res://scripts/recovery/recovery_upgrade_visuals.gd")
var visual_effect_rank := 0
var visual_efficiency_rank := 0

var kind := Data.SLOW_FIELD_INDEX
var remaining := 0.0
var duration := 4.0
var radius := 150.0
var slow_multiplier := 1.0
var gravity_scale := Data.FIELD_GRAVITY_SCALE


func configure(index: int, center: Vector2, config: Dictionary = {}) -> void:
	kind = index
	position = center
	if config.is_empty(): config = Data.FIELDS[kind]
	duration = float(config["duration"])
	remaining = duration
	radius = float(config["radius"])
	slow_multiplier = float(config.get("slow_multiplier", 1.0))
	gravity_scale = float(config.get("gravity_scale", Data.FIELD_GRAVITY_SCALE))
	z_index = 4
	queue_redraw()


func strength_at(point: Vector2) -> float:
	if remaining <= 0.0:
		return 0.0
	var normalized_distance := global_position.distance_to(point) / radius
	return 1.0 - smoothstep(1.0 - Data.FIELD_EDGE_RATIO, 1.0, normalized_distance)


func _draw() -> void:
	var color: Color = Data.BEAMS[kind]["color"]
	var age := duration - remaining
	var life := clampf(remaining / duration, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.07))
	# The boundary is active immediately. Only the inner wave expands on deployment.
	if age < 0.36:
		var phase := ease(age / 0.36, 0.52)
		draw_arc(Vector2.ZERO, radius * phase, 0, TAU, 80, Color(color, 0.84 * (1 - phase)), 7, true)
	var intensity := smoothstep(0.0, 0.4, remaining)
	if kind == Data.SLOW_FIELD_INDEX:
		_draw_brakes(color, age, intensity)
	else:
		_draw_suspension(color, age, intensity)
	draw_arc(Vector2.ZERO, radius * (1.0 - Data.FIELD_EDGE_RATIO), 0, TAU, 72, Color(color, 0.15), 1.0)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 80, Color(color, 0.35), 2.0)
	var end := -PI / 2 + TAU * life
	draw_arc(Vector2.ZERO, radius, -PI / 2, end, 80, Color(color, 0.24), 10.0, true)
	draw_arc(Vector2.ZERO, radius, -PI / 2, end, 80, Color(color, 0.9), 4.0, true)
	draw_circle(Vector2.from_angle(end) * radius, 5.0, Color.WHITE, true, -1, true)
	draw_circle(Vector2.ZERO, 9, Color(0.025, 0.04, 0.08, 0.9))
	if kind == Data.SLOW_FIELD_INDEX:
		for x in [-3, 3]:
			draw_line(Vector2(x, -5), Vector2(x, 5), color, 2.0)
	else:
		draw_arc(Vector2.ZERO, 5, 0, TAU, 24, color, 2.0)
		draw_line(Vector2(-11, 0), Vector2(11, 0), color, 2.0)
	UpgradeVisuals.draw_field_marks(self, kind, radius, visual_effect_rank, visual_efficiency_rank)


func _draw_brakes(color: Color, age: float, intensity: float) -> void:
	for i in 2:
		var phase := fposmod(age * 0.64 + i * 0.5, 1.0)
		var r := radius * lerpf(0.96, 0.31, ease(phase, 0.58))
		var alpha := intensity * sin(PI * phase)
		for j in 8:
			var angle := TAU * j / 8
			draw_arc(Vector2.ZERO, r, angle - 0.26, angle + 0.26, 12, Color(color, 0.53 * alpha), 2.5, true)
			var axis := Vector2.from_angle(angle)
			for offset in [0, 7]:
				var p: Vector2 = axis * (r + offset)
				draw_line(p - axis.orthogonal() * 7, p + axis.orthogonal() * 7, Color(color, alpha), 3, true)


func _draw_suspension(color: Color, age: float, intensity: float) -> void:
	for i in 5:
		var t := fposmod(age * 0.24 + i * 0.2, 1.0)
		var y := radius * lerpf(0.83, -0.83, t)
		var half_width := sqrt(radius * radius - y * y) * 0.88
		var alpha := intensity * sin(PI * t)
		var points := PackedVector2Array()
		for j in 25:
			var x := j / 12.0 - 1.0
			points.append(Vector2(x * half_width, y + 11.0 * (1.0 - x * x)))
		draw_polyline(points, Color(color, 0.43 * alpha), 2.4, true)
		for side in [-1.0, 1.0]:
			var bubble := Vector2(half_width * side * (0.74 + 0.1 * sin(age * 2.0 + i)), y - 9.0)
			draw_arc(bubble, 4 + i % 3, 0, TAU, 18, Color(color.lightened(0.35), 0.83 * alpha), 2.0, true)
