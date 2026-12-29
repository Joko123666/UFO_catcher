extends Node2D

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Fields := preload("res://scripts/recovery/recovery_field_controller.gd")
var area: Area2D
var size: Vector2
var base_force: Vector2
var kind: String
var elapsed := 0.0
var offset := 0.0
var force: Vector2
var throttled := false


func setup(parent: Area2D, spec: Dictionary) -> void:
	area = parent
	size = spec.size
	base_force = spec.force
	force = base_force
	kind = spec.airflow
	area.add_child(self)


func advance(delta: float, recovered: int, fields: Fields, _targets: Array, _props: Node2D) -> void:
	elapsed += delta
	force = base_force
	match kind:
		"breeze":
			force *= 0.75 + 0.5 * sin(elapsed * TAU / 5.0)
		"gust":
			if recovered > 0:
				force *= 0.95 + 0.35 * sin(elapsed * TAU / 4.0)
		"reverse":
			if recovered > 0:
				force.x = -base_force.x
		"valve":
			# The marked lower intake is where the slow field lesson aims.
			var inlet := global_position + Vector2.DOWN * size.y * 0.42
			var brake := fields.get_strength(Data.SLOW_FIELD_INDEX, inlet)
			throttled = brake > 0.05
			force *= 1.0 - 0.36 * brake
	area.set_meta("force",force)
	offset = fposmod(offset + signf(force.x) * (42 + absf(force.x) * 0.19) * delta,size.x)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(-size*0.5,size)
	var tint := Color("80ffcc") if throttled else Color("85e8ff")
	draw_rect(rect,Color("0b30487d"))
	draw_rect(rect,Color(tint,0.7),false,2.0)
	for i in 7:
		var y := (i-3) * size.y * 0.118
		var x := fposmod(73*i + offset,size.x) - size.x * 0.5
		var alpha := smoothstep(0,32,size.x*0.5-absf(x))
		var p := Vector2(x,y)
		var axis := force.normalized()
		var light := Color(tint,alpha*0.85)
		draw_line(p-axis*minf(26,size.x*0.14),p,light,3,true)
		for side in [-1,1]:
			draw_line(p-axis.rotated(0.67*side)*9,p,light,3,true)
	if kind == "valve":
		var p := Vector2(0,size.y*0.42)
		draw_circle(p,14,Color("0a202e"))
		draw_arc(p,13,0,TAU,24,tint,2,true)
		for x in [-4,4]:
			draw_line(p+Vector2(x,-6),p+Vector2(x,6),tint,4)
