extends Node2D

# The hatch is scenery behind the cargo. Keep the intake's physical rectangle
# and the stability readout separate so the entire approach remains visible.
const CYAN := Color("72e9ff")
const GREEN := Color("7af6b7")
const AMBER := Color("ffcd76")
const INK := Color("071b2bf2")
const PANEL_SIZE := Vector2(196, 66)
var texture: Texture2D
var zone := Rect2()
var module := Rect2()
var panel := Rect2()
var status := ""
var progress := 0.0

func present(rect: Rect2, module_rect: Rect2, label: String, stable: float, sandbox: bool) -> void:
	var x := module_rect.position.x - PANEL_SIZE.x - 94.0
	if x < 20.0:
		# In free practice the emitter sits directly to the right of the hatch.
		var fits_left := module_rect.position.x >= 20.0 + PANEL_SIZE.x + 16.0
		x = 20.0 if sandbox and fits_left else module_rect.end.x + 46.0
	if rect == zone and module_rect == module and label == status and stable == progress and panel.position.x == x: return
	zone = rect
	module = module_rect
	status = label
	progress = clampf(stable, 0.0, 1.0)
	panel = Rect2(Vector2(x, zone.get_center().y - PANEL_SIZE.y * 0.5), PANEL_SIZE)
	queue_redraw()

func _draw() -> void:
	if not zone.has_area(): return
	if texture != null: draw_texture_rect(texture, module, false)
	else: draw_rect(zone.grow(9), INK)
	var color := CYAN
	if status == "안정": color = GREEN
	elif status in ["회전 필요", "감속 중"]: color = AMBER
	draw_rect(zone, Color(color, 0.09))
	draw_rect(zone, Color(color, 0.52), false, 2)
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var start: Vector2 = zone.position + zone.size * corner
		var inward: Vector2 = Vector2.ONE - corner * 2
		draw_line(start, start + Vector2(24 * inward.x, 0), color, 5, true)
		draw_line(start, start + Vector2(0, 24 * inward.y), color, 5, true)
	var direction := signf(zone.get_center().x-panel.get_center().x)
	var start := panel.get_center() + Vector2(direction * panel.size.x * 0.5, 0)
	var end := zone.get_center() - Vector2(direction * (zone.size.x * 0.5 + 5),0)
	draw_line(start, end, Color(color,0.75), 2,true)
	draw_circle(end,4,color)
	var box := panel.grow(-1)
	draw_rect(box,INK)
	draw_rect(box,Color(color,0.65),false,2)
	draw_rect(Rect2(box.position,Vector2(5,box.size.y)),color)
	var caption := status if not status.is_empty() else "회수구"
	if progress > 0: caption += "  %.0f%%" % (progress * 100)
	var y := 35 if progress > 0 else 42
	draw_string(ThemeDB.fallback_font, panel.position + Vector2(5,y), caption, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x-10, 24, color)
	if progress > 0:
		var track := Rect2(panel.position+Vector2(16,46),Vector2(panel.size.x-32,8))
		draw_rect(track,Color("254658"))
		track.size.x *= progress
		draw_rect(track,color)
