extends "res://scripts/recovery/recovery_event_content.gd"

var elapsed:=0.0

func _process(delta: float) -> void:
	elapsed+=delta;queue_redraw()
	if elapsed>=1.2:complete()

func _draw() -> void:
	var center:=size*.5
	for i in range(4):
		var radius:=55.0+i*40.0
		draw_arc(center,radius,-PI*.5,-PI*.5+TAU*clampf(elapsed/1.2,0,1),64,Color(0.35,0.9,0.95,1.0-i*.18),4.0)
	draw_circle(center,12,Color(0.65,1,1))
