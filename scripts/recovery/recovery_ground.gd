extends StaticBody2D

const Landforms := preload("res://scripts/recovery/recovery_landforms.gd")
const BOTTOM := 1020.0
const INK := Color("091729")
const MATERIALS := preload("res://assets/backgrounds/terrain_materials.png")
# Atlas rows: soil, ice, sandstone / basalt, dock truss, reactor plating.
const TILES := [0,1,2,4,4,0,4,4,3,1,2,5,3,0,4,5]
var surface := CollisionPolygon2D.new()
var contour := PackedVector2Array()
var index := -1
var accent: Color
var width: float
var floor_y: float


func setup(play_width: float, base_y: float) -> void:
	name = "Ground"
	z_index = -60
	width = play_width
	floor_y = base_y
	add_child(surface)
	rebuild({},Color.WHITE)


func rebuild(stage: Dictionary, edge: Color) -> void:
	index = Landforms.region(stage)
	contour = Landforms.outline(index)
	accent = edge
	if index in [1,8,9]: accent = Color("c6efff")
	if index == 2: accent = Color("ffcc81")
	var solid := contour.duplicate()
	if solid.is_empty():
		solid = PackedVector2Array([Vector2(0,floor_y),Vector2(width,floor_y)])
	solid.append(Vector2(width,floor_y+76))
	solid.append(Vector2(0,floor_y+76))
	surface.polygon = solid
	queue_redraw()


func _draw() -> void:
	if contour.is_empty(): return
	var rng := RandomNumberGenerator.new()
	rng.seed = 3181 + index
	for i in range(1,contour.size()):
		var a := contour[i-1]
		var b := contour[i]
		if a.x != b.x:
			_draw_face(a,b)
	for i in range(1,contour.size()):
		var a := contour[i-1]
		var b := contour[i]
		if a.x == b.x:
			_draw_wall(a,b)
		else:
			_draw_rim(a,b,rng)


func _draw_face(a: Vector2, b: Vector2) -> void:
	# Reflect every other tile at the seam. UVs depend only on world position,
	# so the pattern continues across all slope changes, including steep walls.
	var tile: int = TILES[index]
	var cell := Vector2(tile%3, floori(tile/3.0))
	var scale_x := 360.0 if tile >= 4 else 480.0
	var start := a
	while start.x < b.x:
		var column := floori(start.x / scale_x)
		var end_x := minf(b.x,(column+1)*scale_x)
		var end := Vector2(end_x,lerpf(a.y,b.y,(end_x-a.x)/(b.x-a.x)))
		var points := PackedVector2Array([start,end,Vector2(end.x,BOTTOM),Vector2(start.x,BOTTOM)])
		var uv := PackedVector2Array()
		for p in points:
			var u := p.x / scale_x - column
			if column%2 == 1: u = 1.0-u
			var v := clampf((p.y-440)/580.0,0,1)
			uv.append((cell + Vector2(0.01,0.01) + Vector2(u,v)*0.98)/Vector2(3,2))
		var shade := Color(0.81,0.84,0.91)
		var base := Color(0.43,0.48,0.61)
		draw_polygon(points,PackedColorArray([shade,shade,base,base]),uv,MATERIALS)
		start = end


func _draw_wall(a: Vector2,b: Vector2) -> void:
	var inside := Vector2.LEFT if b.y > a.y else Vector2.RIGHT
	draw_line(a+inside*6,b+inside*6,INK,12)
	draw_line(a+inside*3,b+inside*3,accent.darkened(0.14),5)
	for y in range(int(minf(a.y,b.y))+18,int(maxf(a.y,b.y))-14,37):
		draw_rect(Rect2(Vector2(a.x-2,y)+inside*8,Vector2(4,12)),accent)


func _draw_rim(a: Vector2,b: Vector2,rng: RandomNumberGenerator) -> void:
	var down := Vector2(0,9)
	draw_colored_polygon(PackedVector2Array([a,b,b+down*1.65,a+down*1.65]),INK)
	draw_colored_polygon(PackedVector2Array([a,b,b+down,a+down]),accent.darkened(0.24))
	draw_line(a,b,INK,5,true)
	draw_line(a+Vector2.DOWN,b+Vector2.DOWN,accent.lightened(0.23),3,true)
	if TILES[index] >= 4:
		for k in range(12,int(a.distance_to(b))-5,23):
			var p := a.move_toward(b,k)
			draw_line(p+Vector2(0,3),p+Vector2(-5,8),INK,3,true)
	elif index in [0,1,5,8,9,13]:
		for k in range(6,int(b.x-a.x)-5,9):
			var p := a.lerp(b,k/(b.x-a.x)) + Vector2(0,7)
			var tip := p+Vector2(1,rng.randf_range(4,15))
			draw_colored_polygon(PackedVector2Array([p+Vector2(-5,0),p+Vector2(5,0),tip]),accent.darkened(0.27))
