extends Control

# Draw the same object, tilt and tool numbers as the upcoming mission.
const Data := preload("res://scripts/recovery/recovery_data.gd")
const SIZE := Vector2(400,300)
const INK := Color("071725")
var cargo: Texture2D
var tilt: float
var slots: Array
var field_lesson: bool
var turn_lesson := false
var dock_lesson := false
var side_transfer := false
var shield_lesson := false
var wind_lesson := false
var prepare_slow := false


func setup(stage: Dictionary, texture: Texture2D, key_slots: Array) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cargo = texture
	tilt = stage.target_angles[stage.get("briefing_target",0)]
	slots = key_slots
	field_lesson = stage.id in ["anti_intro","anti_practice"]
	side_transfer = stage.id in ["observatory","anti_practice"]
	shield_lesson = stage.id == "screen_lift_practice"
	wind_lesson = stage.id in ["slow_intro","relay","anti_combo"]
	prepare_slow = wind_lesson and stage.get("field_planning",false)
	turn_lesson = stage.get("turntable",false)
	dock_lesson = stage.id == "horizontal_intro"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var scale_factor := minf(size.x / SIZE.x,size.y / SIZE.y)
	var canvas := Transform2D(0.0,Vector2.ONE * scale_factor,0.0,(size - SIZE * scale_factor) * 0.5)
	draw_set_transform_matrix(canvas)
	draw_rect(Rect2(Vector2.ZERO,SIZE),INK)
	if turn_lesson:
		_draw_turn(canvas)
	elif wind_lesson:
		_draw_wind(canvas)
	elif shield_lesson:
		_draw_load(canvas,Vector2(289,190),96)
		draw_rect(Rect2(35,16,128,40),Data.BEAMS[0].color,false,4)
		draw_rect(Rect2(207,80,164,24),Color("398ba8"))
		for x in range(222,367,28):
			draw_line(Vector2(x-9,101),Vector2(x+9,83),Color("a5efef"),5,true)
		_arrow(Vector2(221,190),Vector2.LEFT,122,Data.BEAMS[4].color)
		_arrow(Vector2(99,164),Vector2.UP,98,Data.BEAMS[0].color)
		_key(4,Vector2(163,228))
		_key(0,Vector2(54,116))
	elif side_transfer:
		var center := Vector2(112,186)
		if field_lesson:
			var tone: Color = Data.BEAMS[7].color
			draw_circle(center,93,Color(tone,0.14))
			draw_arc(center,93,0,TAU,80,tone,4,true)
			_key(7,Vector2(60,80))
		_draw_load(canvas,center,126 if field_lesson else 88)
		draw_rect(Rect2(237,16,128,40),Data.BEAMS[0].color,false,4)
		_arrow(Vector2(199,186),Vector2.RIGHT,102,Data.BEAMS[5].color)
		_arrow(Vector2(301,160),Vector2.UP,94,Data.BEAMS[0].color)
		_key(5,Vector2(248,225))
		_key(0,Vector2(346,116))
	elif dock_lesson:
		var center := Vector2(94,186)
		_draw_load(canvas,center,80)
		draw_line(Vector2(35,236),Vector2(342,236),Color("539f86"),8)
		draw_rect(Rect2(224,16,128,40),Data.BEAMS[0].color,false,4)
		_arrow(Vector2(150,186),Vector2.RIGHT,139,Data.BEAMS[5].color)
		_arrow(Vector2(288,161),Vector2.UP,96,Data.BEAMS[1].color)
		_key(5,Vector2(207,148))
		_key(1,Vector2(334,113))
	elif field_lesson:
		var center := Vector2(200,186)
		var purple: Color = Data.BEAMS[7].color
		draw_circle(center,98,Color(purple,0.14))
		draw_arc(center,98,0,TAU,80,purple,4,true)
		draw_arc(center,98*(1.0-Data.FIELD_EDGE_RATIO),0,TAU,80,Color(purple,0.38),2,true)
		_draw_load(canvas,center,126)
		_key(7,Vector2(58,186))
		draw_line(Vector2(82,186),Vector2(102,186),purple,3)
		var blue: Color = Data.BEAMS[0].color
		draw_rect(Rect2(138,16,124,41),Color(blue,0.16))
		draw_rect(Rect2(138,16,124,41),blue,false,4)
		_arrow(Vector2(200,131),Vector2.UP,63,blue)
		_key(0,Vector2(273,82))
	else:
		draw_line(Vector2(200,26),Vector2(200,274),Color("345464"),2)
		for beam: int in [1,0]:
			var center := Vector2(98 if beam == 1 else 302,183)
			var up := Vector2.UP.rotated(tilt) if beam == 1 else Vector2.UP
			_draw_load(canvas,center,85)
			_arrow(center+up*40,up,94,Data.BEAMS[beam].color)
			_key(beam,Vector2(center.x,270))


func _draw_wind(canvas: Transform2D) -> void:
	var blue: Color = Data.BEAMS[0].color
	draw_rect(Rect2(137,14,126,38),Color(blue,0.16))
	draw_rect(Rect2(137,14,126,38),blue,false,4)
	var breeze := Color("86dfe8", 0.8 if prepare_slow else 0.38)
	for y in [114,148]:
		_arrow(Vector2(30,y),Vector2.RIGHT,104 if prepare_slow else 56,breeze)
	if prepare_slow:
		var tone: Color = Data.BEAMS[6].color
		var entry := Vector2(200,185)
		draw_circle(entry,102,Color(tone,0.13))
		draw_arc(entry,102,0,TAU,80,tone,4,true)
		_key(6,Vector2(58,207))
		draw_line(Vector2(80,207),Vector2(100,207),tone,3)
	var width := minf(134.0,90.0*cargo.get_width()/cargo.get_height())
	_draw_load(canvas,Vector2(200,232),width)
	_arrow(Vector2(200,177),Vector2.UP,113,blue)
	_key(0,Vector2(291,87))


func _draw_turn(canvas: Transform2D) -> void:
	var center := Vector2(105,157)
	var width := minf(102.0,120.0*cargo.get_width()/cargo.get_height())
	var beam := 2 if tilt > 0 else 3
	var ink: Color = Data.BEAMS[beam].color
	_draw_load(canvas,center,width)
	var direction := -signf(tilt)
	var end := -PI/2 + direction*0.85
	draw_arc(center,92,-PI/2-direction*0.85,end,36,ink,6,true)
	_arrow(center+Vector2.RIGHT.rotated(end)*92,Vector2.DOWN.rotated(end)*direction,23,ink)
	_key(beam,Vector2(105,266))
	_arrow(Vector2(177,157),Vector2.RIGHT,46,Color("90aabb"))
	_draw_load(canvas,Vector2(297,160),width,0.0)
	_arrow(Vector2(297,90),Vector2.UP,65,Data.BEAMS[1].color)
	_key(1,Vector2(297,266))


func _draw_load(canvas: Transform2D, center: Vector2, width: float, angle := tilt) -> void:
	var dimensions := cargo.get_size() * (width / cargo.get_width())
	draw_set_transform_matrix(canvas * Transform2D(angle,center))
	var base := Vector2(width*0.67,0)
	var offset := Vector2(0,dimensions.y*0.5+4)
	draw_line(offset-base,offset+base,Color("539f86"),7,true)
	draw_texture_rect(cargo,Rect2(-dimensions*0.5,dimensions),false)
	draw_set_transform_matrix(canvas)


func _key(beam: int, center: Vector2) -> void:
	var color: Color = Data.BEAMS[beam].color
	draw_rect(Rect2(center-Vector2(22,18),Vector2(44,36)),color)
	draw_string(ThemeDB.fallback_font,center+Vector2(-22,10),str(slots.find(beam)+1),HORIZONTAL_ALIGNMENT_CENTER,44,28,INK)


func _arrow(start: Vector2, axis: Vector2, length: float, color: Color) -> void:
	var tip := start+axis*length
	var base := tip-axis*21
	draw_line(start,base+axis*3,color,7,true)
	draw_colored_polygon(PackedVector2Array([tip,base+axis.orthogonal()*14,base-axis.orthogonal()*14]),color)
