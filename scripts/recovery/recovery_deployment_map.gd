extends Control

const Data := preload("res://scripts/recovery/recovery_data.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
var stage: Dictionary = {}
var selected := 0
var target_textures: Array = []

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_textures = preload("res://scripts/recovery/recovery_assets.gd").load_all().targets
	resized.connect(queue_redraw)

func project_point(point: Vector2) -> Vector2:
	return Vector2(30 + point.x / 1440.0 * (size.x-60), 36 + (point.y+220)/1260.0*(size.y-72))

func _draw() -> void:
	if stage.is_empty(): return
	draw_style_box(UI.panel_style(0), Rect2(Vector2.ZERO, size))
	# Quiet instrument grid: symbols remain the brightest layer.
	for x in range(30, int(size.x-30), 80):
		draw_line(Vector2(x, 24), Vector2(x, size.y-24), Color(UI.BORDER, 0.18), 1)
	for y in range(24, int(size.y-24), 64):
		draw_line(Vector2(30, y), Vector2(size.x-30, y), Color(UI.BORDER, 0.18), 1)
	var ground := project_point(Vector2(0,1000))
	draw_rect(Rect2(Vector2(30, ground.y), Vector2(size.x-60, maxf(0, size.y-24-ground.y))), Color(UI.BORDER, 0.14))
	draw_line(Vector2(30,ground.y), Vector2(size.x-30,ground.y), Color(UI.MUTED, 0.65), 2)
	for x in range(30, int(size.x-30), 40):
		draw_line(Vector2(x, ground.y), Vector2(x, ground.y+6), Color(UI.MUTED, 0.35), 1)
	for obstacle in stage.get("obstacles", []):
		var p: Vector2 = project_point(obstacle.pos)
		var extent: Vector2 = obstacle.size * Vector2((size.x-60)/1440.0,(size.y-72)/1260.0)
		var terrain := Rect2(p-extent/2, extent)
		draw_rect(terrain, Color(UI.MUTED, 0.35))
		draw_line(terrain.position, terrain.position+Vector2(extent.x, 0), UI.MUTED, 2)
	for wind in stage.get("winds", []):
		var p: Vector2 = project_point(wind.pos)
		var extent: Vector2 = wind.size * Vector2((size.x-60)/1440.0,(size.y-72)/1260.0)
		draw_rect(Rect2(p-extent/2, extent), Color(UI.WARNING, 0.07))
		var direction := Vector2(wind.force).normalized()
		var end := p + direction*56
		draw_line(p, end, UI.WARNING, 3, true)
		draw_line(end, end-direction*12+direction.orthogonal()*7, UI.WARNING, 3, true)
		draw_line(end, end-direction*12-direction.orthogonal()*7, UI.WARNING, 3, true)
		draw_rect(Rect2(p+Vector2(-14,-48), Vector2(64,30)), UI.SURFACE)
		draw_string(ThemeDB.fallback_font, p+Vector2(-10,-24), "바람", HORIZONTAL_ALIGNMENT_LEFT, 100, 22, UI.WARNING)
	for i in range(stage.target_types.size()):
		var object: Dictionary = Data.RECOVERY_OBJECTS[int(stage.target_types[i])]
		var p: Vector2 = project_point(stage.target_spawns[i])
		var color: Color = object.color
		var dimensions: Vector2 = object.size
		var glyph_size := dimensions/maxf(dimensions.x, dimensions.y)*34
		if object.get("earth_object",false) and not target_textures.is_empty():
			var thumbnail := dimensions/maxf(dimensions.x, dimensions.y)*42
			draw_texture_rect(target_textures[int(stage.target_types[i])],Rect2(p-thumbnail*.5,thumbnail),false)
		elif object.shape == "circle":
			draw_circle(p, 17, Color(color, 0.12))
			draw_circle(p, 13, color)
			draw_arc(p, 13, 0, TAU, 32, Color(UI.TEXT, 0.65), 1.5, true)
		else:
			draw_rect(Rect2(p-glyph_size/2-Vector2(3,3), glyph_size+Vector2(6,6)), Color(color, 0.12))
			draw_rect(Rect2(p-glyph_size/2, glyph_size), color)
			draw_rect(Rect2(p-glyph_size/2, glyph_size), Color(UI.TEXT, 0.65), false, 1.5)
			if object.get("direction_marker",false):
				draw_line(p+Vector2(0,8), p+Vector2(0,-8), UI.TEXT, 2)
				draw_line(p+Vector2(0,-8), p+Vector2(-5,-2), UI.TEXT, 2)
				draw_line(p+Vector2(0,-8), p+Vector2(5,-2), UI.TEXT, 2)
		draw_string(ThemeDB.fallback_font, p+Vector2(-70,-28), object.name.trim_prefix("연습용 "), HORIZONTAL_ALIGNMENT_CENTER, 140, 21, UI.TEXT)
	var sites: Array = stage.deployment_sites
	# Inactive sites first, so selected markers remain in front.
	for i in range(sites.size()):
		if i != selected: _draw_site(sites[i], false)
	_draw_site(sites[selected], true)

func _draw_site(site: Dictionary, active: bool) -> void:
	var ship: Vector2 = project_point(site.anchor)
	var center: Vector2 = project_point(site.anchor + Data.RECOVERY_ZONE_OFFSET + Data.RECOVERY_ZONE_SIZE/2)
	var color := UI.ACCENT if active else Color(UI.MUTED, 0.45)
	draw_dashed_line(ship, center, Color(color, 0.8 if active else 0.3), 2, 8)
	if active:
		draw_circle(ship, 36, Color(color, 0.06))
		draw_arc(ship, 36, 0, TAU, 64, Color(color, 0.4), 1.5, true)
		for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(ship+direction*32, ship+direction*40, color, 2, true)
		draw_rect(Rect2(ship+Vector2(-56,-70), Vector2(112,34)), Color(color, 0.12))
	_draw_ship_icon(ship, color)
	var pod := Rect2(center-Vector2(24,15), Vector2(48,30))
	draw_rect(pod, Color(color, 0.12 if active else 0.03))
	draw_rect(pod, color, false, 2)
	draw_line(pod.position+Vector2(8,8), pod.position+Vector2(40,8), Color(color, 0.5), 2)
	if active:
		for offset in [-1.0, 1.0]:
			var corner := center+Vector2(offset*30, 21)
			draw_line(corner, corner-Vector2(offset*10,0), color, 2)
			draw_line(corner, corner-Vector2(0,10), color, 2)
		draw_string(ThemeDB.fallback_font, center+Vector2(-58,49), "회수구", HORIZONTAL_ALIGNMENT_CENTER, 116, 22, color)
	draw_string(ThemeDB.fallback_font, ship+Vector2(-48,-45), site.label, HORIZONTAL_ALIGNMENT_CENTER, 96, 24, color)

func _draw_ship_icon(center: Vector2, color: Color) -> void:
	var dome := center+Vector2(0,-5)
	draw_circle(dome, 10, Color(UI.BACKGROUND, 0.95))
	draw_arc(dome, 10, PI, TAU, 24, color, 2, true)
	var hull := PackedVector2Array([center+Vector2(-25,0), center+Vector2(-15,-5), center+Vector2(15,-5), center+Vector2(25,0), center+Vector2(15,7), center+Vector2(-15,7)])
	draw_colored_polygon(hull, Color(UI.BACKGROUND, 0.95))
	draw_polyline(PackedVector2Array([hull[0],hull[1],hull[2],hull[3],hull[4],hull[5],hull[0]]), color, 2, true)
	for x in [-12, 0, 12]:
		draw_circle(center+Vector2(x,2), 1.8, color)
