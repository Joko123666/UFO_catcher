extends Control

# A small, code-native diagram contrasts the current action. All geometry is
# illustrative; gameplay outcomes still come from the normal physics world.
const UI:=preload("res://scripts/recovery/recovery_ui_style.gd")
var lesson:=""
var active:=false
var background: StyleBoxFlat=UI.panel_style(0)

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func arrow(from: Vector2, to: Vector2, color: Color) -> void:
	draw_line(from,to,color,3,true)
	var direction: Vector2=(to-from).normalized()
	draw_line(to,to-direction.rotated(0.55)*12,color,3,true)
	draw_line(to,to-direction.rotated(-0.55)*12,color,3,true)

func _draw() -> void:
	var center:=size*Vector2(0.5,0.55)
	var ink:=UI.ACCENT if active else UI.TEXT
	draw_style_box(background,Rect2(Vector2.ZERO,size))
	if lesson in ["aim","snap","precision","target"]:
		draw_circle(Vector2(size.x*0.5,28),9,ink)
		var left:=center+Vector2(-85,35)
		var right:=center+Vector2(85,35)
		draw_rect(Rect2(left-Vector2(16,16),Vector2(32,32)),UI.MUTED,false,2)
		draw_rect(Rect2(right-Vector2(16,16),Vector2(32,32)),UI.WARNING,false,3)
		if lesson=="target":
			draw_dashed_line(Vector2(size.x*0.5,38),left,UI.MUTED,2,7)
			arrow(left-Vector2(0,35),right-Vector2(0,35),ink)
			draw_circle(right,28,UI.WARNING,false,3,true)
		else:
			draw_dashed_line(Vector2(size.x*0.5,38),left,UI.MUTED,2,7)
			arrow(Vector2(size.x*0.5,38),right,ink)
	elif lesson in ["select_cw","turn_cw","select_ccw","turn_ccw"]:
		draw_rect(Rect2(center-Vector2(24,28),Vector2(48,56)),UI.WARNING,false,3)
		arrow(center+Vector2(0,16),center-Vector2(0,16),UI.WARNING)
		var clockwise:=lesson in ["select_cw","turn_cw"]
		var start:=-2.5 if clockwise else -0.65
		var end:=2.1 if clockwise else -5.25
		draw_arc(center,62,start,end,40,ink,4,true)
		var tip:=center+Vector2.from_angle(end)*62
		arrow(tip-Vector2.from_angle(end+(PI/2 if clockwise else -PI/2))*15,tip,ink)
	elif lesson=="observe":
		draw_rect(Rect2(center-Vector2(33,36),Vector2(66,72)),UI.MUTED,false,2)
		var diamond:=PackedVector2Array([center+Vector2(0,-9),center+Vector2(9,0),center+Vector2(0,9),center+Vector2(-9,0),center+Vector2(0,-9)])
		draw_polyline(diamond,UI.TEXT,3,true);draw_circle(center,31,Color("69cfff"),false,2,true)
		for i in range(3): draw_circle(Vector2(size.x*(0.3+i*0.2),size.y-20),8,[Color("69cfff"),UI.WARNING,Color("ffa056")][i])
	elif lesson=="first_load":
		var intake := Vector2(size.x * 0.36, 38)
		var cargo := Vector2(intake.x, size.y - 34)
		var emitter := Vector2(size.x * 0.68, 38)
		draw_rect(Rect2(intake-Vector2(35,20),Vector2(70,40)), Color("69cfff"),false,3)
		draw_dashed_line(emitter,cargo,UI.ACCENT,2,7)
		draw_circle(emitter,9,UI.ACCENT)
		draw_rect(Rect2(cargo-Vector2(16,18),Vector2(32,36)),UI.WARNING,false,3)
		arrow(cargo-Vector2(0,24),intake+Vector2(0,26),ink)
	elif lesson in ["power","lift","capture"]:
		var crate:=Vector2(size.x*0.7,size.y*0.75)
		draw_rect(Rect2(crate-Vector2(16,18),Vector2(32,36)),UI.WARNING,false,3)
		if lesson=="power":
			for i in range(3):
				var bar:=Rect2(Vector2(60+i*60,95-i*25),Vector2(35,35+i*25))
				if i==1: draw_rect(bar,ink)
				else: draw_rect(bar,ink,false,2)
		else:
			var goal:=Vector2(size.x*0.35,45)
			draw_rect(Rect2(goal-Vector2(38,20),Vector2(76,40)),Color("69cfff"),false,3)
			arrow(crate-Vector2(0,25),Vector2(crate.x,goal.y),ink)
			arrow(Vector2(crate.x-5,goal.y),goal+Vector2(42,0),ink)
			if lesson=="capture": draw_circle(goal,8,UI.ACCENT)
