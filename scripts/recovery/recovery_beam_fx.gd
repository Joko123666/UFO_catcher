extends Node2D

# A child of BeamLine. All motion uses the simulation clock, including while paused.
const Data := preload("res://scripts/recovery/recovery_data.gd")
const INK := Color(0.025, 0.055, 0.115, 0.86)
const STOP := Color(1.0, 0.65, 0.22)

var kind := -1
var source := Vector2.ZERO
var contact := Vector2.ZERO
var tint := Color.WHITE
var time := 0.0
var hit := false
var blocked := false
var force := Vector2.ZERO
var arrow := PackedVector2Array()
var started := 0.0
var connected := 0.0


func present(index: int, origin: Vector2, tip: Vector2, on_target: bool, obstructed: bool, clock: float) -> void:
	if kind != index or not is_visible_in_tree():
		started = clock
		hit = false
	if on_target and not hit:
		connected = clock
	kind = index
	tint = Data.BEAMS[kind].color
	source = origin
	contact = tip
	time = clock
	hit = on_target
	blocked = obstructed
	force = Vector2.ZERO
	arrow = PackedVector2Array()
	queue_redraw()


# Rail pairs always converge on the true endpoints, including on steep shots.
func rail(side: float) -> PackedVector2Array:
	var span := source.distance_to(contact)
	var normal := source.direction_to(contact).orthogonal()
	var steps := clampi(ceili(span / 10.0), 2, 96)
	var path := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps
		var d := span * t
		var edge := smoothstep(0.0, 34.0, minf(d, span - d))
		var offset := side * 11.0
		match kind:
			1:
				offset = side * (10.0 + 4.5 * sin(d * 0.042 + time * 6.0))
			2, 3:
				var turn := 1.0 if kind == 3 else -1.0
				offset = side * 16.0 * sin(d * 0.053 - turn * time * 6.0)
			4, 5:
				offset = (1.0 if kind == 4 else -1.0) * (14.0 + side * 5.0)
		path.append(source.lerp(contact, t) + normal * offset * edge)
	return path


func _draw() -> void:
	var axis := source.direction_to(contact)
	if axis == Vector2.ZERO:
		return
	var pulse := 0.5 + 0.5 * cos(time * 9.0)
	var brightness := 1.0 if hit else 0.55
	var flare := 1.0 - smoothstep(0.0, 0.17, time - started)
	_lens(source, axis, (9.0 + pulse * 1.5 + flare * 6.0) * brightness)
	if blocked:
		draw_stop(self, contact, axis, time)
	if not hit:
		return
	draw_line(source, contact, Color(Color.WHITE, 0.83), 2.5, true)
	_draw_flow(axis)
	var wave := clampf((time - connected) / 0.3, 0.0, 1.0)
	if wave < 1.0:
		draw_arc(contact, 13.0 + 42.0 * ease(wave, 0.5), 0, TAU, 40, Color(tint, 1.0 - wave), 3.5, true)
	_lens(contact, axis, 7.0 + pulse * 2.0)
	if arrow.size() > 1:
		draw_polyline(arrow, Color(tint, 0.28), 13.0, true)
		draw_polyline(arrow, INK, 8.0, true)


func _lens(point: Vector2, axis: Vector2, size: float) -> void:
	var wing := axis.orthogonal() * size * 2.4
	for i in 6:
		draw_circle(point, size * (2.8 - i * 0.36), Color(tint, 0.045 + i * 0.045))
	draw_line(point - wing, point + wing, Color(tint, 0.9), 2.0, true)
	draw_circle(point, size * 0.73, tint.lightened(0.8), true, -1, true)


func _draw_flow(axis: Vector2) -> void:
	var span := source.distance_to(contact)
	if span < 86.0:
		return
	var travel := span - 56.0
	var count := clampi(roundi(travel / 104.0), 1, 10)
	for i in count:
		var phase := fposmod(time * 1.45 + float(i) * 0.37, 1.0)
		var d := (i + 0.5) * travel / count
		if kind < 2:
			d = fposmod(d - time * 156.0, travel)
		var point := source + axis * (28.0 + d)
		if kind in [2, 3]:
			var turn := 1.0 if kind == 3 else -1.0
			var start := time * turn * 4.0 + i * PI
			draw_arc(point, 19, start, start + PI * 0.8, 18, tint, 2.8, true)
			draw_circle(point + Vector2.from_angle(start + (PI * 0.8 if turn > 0 else 0.0)) * 19, 3.5, Color.WHITE)
		elif force != Vector2.ZERO:
			var alpha := smoothstep(0.0, 22.0, minf(d, travel - d))
			if kind >= 4:
				point += force * lerpf(9, 38, phase)
				alpha *= sin(phase * PI)
			var wing := force.orthogonal() * 12.0
			var mark := PackedVector2Array([point - wing, point + force * 10, point + wing])
			draw_polyline(mark, Color(INK, alpha * 0.83), 7.0, true)
			draw_polyline(mark, Color(tint.lightened(0.67), alpha), 3.8, true)


static func draw_stop(canvas: CanvasItem, point: Vector2, axis: Vector2, clock: float) -> void:
	var normal := axis.orthogonal()
	canvas.draw_line(point - normal * 22, point + normal * 22, INK, 9.0, true)
	canvas.draw_line(point - normal * 22, point + normal * 22, STOP, 4.5, true)
	for sign_value in [-1.0, 1.0]:
		var phase := fposmod(clock * 3.0 + sign_value * 0.25, 1.0)
		var spark: Vector2 = normal * sign_value * 28.0 - axis * 14.0
		canvas.draw_line(point + spark * phase, point + spark * (phase + 0.32), Color(STOP, 1.0 - phase), 3, true)
