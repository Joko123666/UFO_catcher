extends Control

var zone:=Rect2()
var enabled:=false
var approaching:=false

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if not enabled or not zone.has_area(): return
	draw_rect(zone,Color(0.3,0.8,1,0.1))
	draw_rect(zone,Color("69cfff"),false,3)
	var font:=ThemeDB.fallback_font
	# The ship sprite extends beyond its physical intake. Put the caption below
	# the existing stability meter so neither the hull nor the meter masks it.
	var hint := "↑ 파란 회수구" if approaching else "회수구 · Space 놓고 대기"
	draw_string(font,Vector2(zone.position.x,maxf(420,zone.end.y+150)),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("b5eeff"))
