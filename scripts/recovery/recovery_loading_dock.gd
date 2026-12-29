extends Node2D

# Draw the solid cargo deck in local coordinates. Its top and side edges
# coincide with the box collider. The chevrons lead to the lift marker.
var size: Vector2
var is_rail := false

func _draw() -> void:
	var edge := Color("618398")
	var dark := Color("112737")
	var light := Color("6bf5c4")
	var panel := Rect2(Vector2.ZERO, size)
	draw_rect(panel, dark)
	draw_rect(panel.grow(-2), edge, false, 4)
	if is_rail:
		draw_rect(Rect2(0,0,6,size.y),light)
		for y in range(7,int(size.y)-8,14):
			draw_line(Vector2(9,y+7),Vector2(size.x-3,y),Color("68bba9"),5)
		return
	draw_rect(Rect2(0,0,size.x,16), Color("368574"))
	draw_line(Vector2(0,2),Vector2(size.x,2),light,4)
	for i in range(10, int(size.x) - 10, 24):
		draw_line(Vector2(i,5),Vector2(i-6,13),dark,6)
	var bay := Rect2(26,114,size.x-52,size.y-138)
	draw_rect(bay, Color("1e3a50"))
	draw_rect(bay.grow(-10), dark, false, 6)
	for x in [bay.position.x, bay.end.x]:
		draw_line(Vector2(x,bay.position.y),Vector2(bay.get_center().x,bay.end.y),dark,23)
		draw_line(Vector2(x,bay.position.y),Vector2(bay.get_center().x,bay.end.y),edge,4)
		for y in [30,96,122,size.y-32]:
			draw_circle(Vector2(x,y),5,dark)
			draw_circle(Vector2(x,y),3,edge)
	for i in 4:
		var p := Vector2(54 + 36*i,64)
		draw_polyline(PackedVector2Array([p+Vector2(0,-15),p+Vector2(15,0),p+Vector2(0,15)]),Color(light,0.4+0.2*i),8,true)
	var lift := Vector2(size.x * 0.7,64)
	draw_circle(lift,35,Color("194963"))
	draw_arc(lift,34,0,TAU,48,Color("71cdff"),3,true)
	draw_line(lift+Vector2(0,18),lift+Vector2(0,-13),light,7)
	draw_polyline(PackedVector2Array([lift+Vector2(-16,0),lift+Vector2(0,-16),lift+Vector2(16,0)]),light,7,true)
