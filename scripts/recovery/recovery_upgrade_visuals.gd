extends RefCounted

# A presentation-only vocabulary shared by the hangar preview and the world.
const Data := preload("res://scripts/recovery/recovery_data.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const SHIP := preload("res://assets/sprites/ufo_integrated.png")
const NOZZLE := preload("res://assets/sprites/beam_nozzle_compact.png")
const Liveries := preload("res://scripts/recovery/recovery_liveries.gd")
const PAINT_SHADER := preload("res://scripts/recovery/recovery_livery.gdshader")
static var paints := {}
static var icons: Dictionary = {}

static func paint_material(id: String) -> ShaderMaterial:
	if id == Liveries.STANDARD: return null
	if not paints.has(id):
		var finish: Dictionary = Liveries.OPTIONS[id]
		var material := ShaderMaterial.new()
		material.shader = PAINT_SHADER
		material.set_shader_parameter("paint",finish.paint)
		material.set_shader_parameter("lamps",finish.light)
		material.set_shader_parameter("bands", 2.0 if id == "return" else (1.0 if id == "sunset" else 0.0))
		paints[id] = material
	return paints[id]

static func rank(model: RefCounted, id: String) -> int:
	return clampi(model.level(id), 0, 5) if model != null else 0

static func state(model: RefCounted, beam: int) -> Dictionary:
	var result := {"beam": clampi(beam, 0, 7)}
	result["livery"] = model.livery if model != null else Liveries.STANDARD
	for id in ["ship_fuel", "ship_hull", "ship_efficiency", "ship_speed"]:
		result[id] = rank(model, id)
	result["effect"] = rank(model, "beam_%d_effect" % result.beam)
	result["efficiency"] = rank(model, "beam_%d_efficiency" % result.beam)
	return result

static func plate(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	var metal := StyleBoxFlat.new()
	metal.bg_color = Color("243b4b")
	metal.border_color = color.darkened(0.2)
	metal.set_border_width_all(2)
	metal.set_corner_radius_all(int(minf(7,rect.size.y*0.2)))
	canvas.draw_style_box(metal,rect)
	canvas.draw_line(rect.position+Vector2(5,3),rect.position+Vector2(rect.size.x-5,3),Color(color,0.45),1,true)

static func pips(canvas: CanvasItem, start: Vector2, count: int, color: Color, step := Vector2(13, 0)) -> void:
	for i in range(5):
		canvas.draw_rect(Rect2(start + step * i, Vector2(8, 6)), color if i < count else Color("29414e"))

static func module_anchors(id: String) -> Array[Vector2]:
	# Recovery parks the ship at y=-60. All installed modules stay below y=70
	# in ship space, inside the original silhouette bounds and the viewport.
	match id:
		"ship_hull": return [Vector2(-350,95),Vector2(350,95)]
		"ship_fuel": return [Vector2(-220,149),Vector2(220,149)]
		"ship_speed": return [Vector2(-350,183),Vector2(350,183)]
	return [Vector2(0,116)]

static func module_rect(id: String, level: int) -> Rect2:
	var dimensions := Vector2(112+level*4,38)
	match id:
		"ship_hull": dimensions = Vector2(112+level*6,50)
		"ship_fuel": dimensions = Vector2(104+level*6,54)
		"ship_speed": dimensions = Vector2(70+level*7,42)
	return Rect2(-dimensions*0.5,dimensions)

static func draw_ship_module(canvas: CanvasItem, id: String, level: int, added := false) -> void:
	var rect := module_rect(id,level)
	var color := Color("c8d9df") if id == "ship_hull" else (Color("91bfff") if id == "ship_speed" else UI.ACCENT)
	plate(canvas,rect,color if level>0 else UI.BORDER)
	if level == 0:
		for side in [-1,1]:
			canvas.draw_circle(Vector2(side*(rect.size.x*0.5-9),0),3,UI.MUTED)
		return
	if level >= 3:
		for side in [-1,1]:
			canvas.draw_line(Vector2(side*(rect.size.x*0.5-5),rect.position.y+8),Vector2(side*(rect.size.x*0.5-5),rect.end.y-8),color,4,true)
	if level == 5:
		canvas.draw_line(rect.position+Vector2(8,5),Vector2(rect.end.x-8,rect.position.y+5),UI.WARNING,3,true)
	for i in range(5):
		var x := (i-2)*18.0
		var lit := i < level
		var tint := (UI.WARNING if added and i == level-1 else color) if lit else Color("172b38")
		if id == "ship_fuel":
			canvas.draw_rect(Rect2(x-6,-16,12,32),tint)
		elif id == "ship_hull":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(x-6,-10),Vector2(x+6,-10),Vector2(x+6,6),Vector2(x,13),Vector2(x-6,6)]),tint)
		elif id == "ship_speed":
			var narrow_x := (i-2)*14.0
			canvas.draw_line(Vector2(narrow_x-4,-9),Vector2(narrow_x+4,0),tint,4,true)
			canvas.draw_line(Vector2(narrow_x+4,0),Vector2(narrow_x-4,9),tint,4,true)
		else:
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(x,-10),Vector2(x+7,0),Vector2(x,10),Vector2(x-7,0)]),tint)

static func draw_ship_modules(canvas: CanvasItem, s: Dictionary) -> void:
	for id in ["ship_hull","ship_fuel","ship_efficiency","ship_speed"]:
		if int(s[id]) == 0: continue
		for anchor in module_anchors(id):
			canvas.draw_set_transform(anchor)
			draw_ship_module(canvas,id,int(s[id]))
		canvas.draw_set_transform(Vector2.ZERO)

static func draw_emitter_modules(canvas: CanvasItem, s: Dictionary, highlight := "") -> void:
	var color: Color = Data.BEAMS[s.beam].color
	for i in range(int(s.effect)):
		var y := 14.0 + i * 12.0
		plate(canvas, Rect2(-52, y, 104, 9), UI.WARNING if highlight == "effect" and i == int(s.effect)-1 else color)
	if s.effect >= 3:
		for side in [-1,1]: canvas.draw_line(Vector2(side*58,12),Vector2(side*58,76),color,4,true)
	if s.effect == 5: canvas.draw_arc(Vector2(0,78),45,0,PI,28,color,4,true)
	if s.efficiency > 0:
		for side in [-1, 1]:
			plate(canvas, Rect2(side*66-10, 11, 20, 78), UI.ACCENT.darkened(0.2))
			for i in range(int(s.efficiency)):
				var tint := UI.WARNING if highlight == "efficiency" and i == int(s.efficiency)-1 else UI.ACCENT
				canvas.draw_circle(Vector2(side*66, 21+i*13),5,tint)

static func draw_ship_fittings(canvas: CanvasItem, s: Dictionary) -> void:
	draw_ship_modules(canvas, s)
	canvas.draw_set_transform(Vector2(0, 160))
	canvas.draw_texture_rect(NOZZLE, Rect2(-59, -8, 118, 108), false)
	draw_emitter_modules(canvas, s)
	canvas.draw_set_transform(Vector2.ZERO)

static func draw_field_marks(canvas: CanvasItem, kind: int, radius: float, effect: int, efficiency: int, highlight := "") -> void:
	var color: Color = Data.BEAMS[kind].color
	for i in range(effect):
		var angle := -PI/2 + i*TAU/5
		var a := Vector2.from_angle(angle)
		canvas.draw_line(a*(radius-11), a*(radius-2), color, 5.0, true)
	# Contrast backing keeps ranks readable over cargo and wind graphics.
	plate(canvas,Rect2(-48,-33,96,70),color)
	if kind == Data.SLOW_FIELD_INDEX:
		for x in [-4,4]: canvas.draw_line(Vector2(x,-26),Vector2(x,-12),color,4,true)
	else:
		canvas.draw_arc(Vector2(0,-19),7,0,TAU,24,color,2,true)
		canvas.draw_line(Vector2(-12,-19),Vector2(12,-19),color,3,true)
	for i in range(5):
		var x := (i-2)*15.0
		var effect_color := (UI.WARNING if highlight == "effect" and i == effect-1 else color) if i<effect else Color("172b38")
		var efficiency_color := (UI.WARNING if highlight == "efficiency" and i == efficiency-1 else UI.ACCENT) if i<efficiency else Color("172b38")
		canvas.draw_rect(Rect2(x-5,-1,10,8),effect_color)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x,13),Vector2(x+5,18),Vector2(x,23),Vector2(x-5,18)]),efficiency_color)

static func icon(id: String) -> Texture2D:
	if icons.has(id): return icons[id]
	var color := UI.ACCENT
	var glyph := "<rect x='11' y='13' width='26' height='22' rx='5' fill='none' stroke='%s' stroke-width='3'/>"
	if id.begins_with("beam_"):
		var beam := clampi(int(id.split("_")[1]), 0, 7)
		color = Data.BEAMS[beam].color
		var shapes := ["M16 32L24 15L32 32M24 15V36", "M14 29L24 15L34 29M24 15V36", "M32 17C13 8 11 34 29 34M13 14L13 24L23 23", "M16 17C35 8 37 34 19 34M35 14L35 24L25 23", "M32 15L17 24L32 33M17 24H37", "M16 15L31 24L16 33M31 24H11", "M19 14V34M29 14V34", "M14 24H34M24 14V34"]
		glyph = "<circle cx='24' cy='24' r='19' fill='none' stroke='%s' stroke-width='2'/><path d='"+shapes[beam]+"' fill='none' stroke='%s' stroke-width='3' stroke-linecap='round' stroke-linejoin='round'/>"
	elif Liveries.OPTIONS.has(id):
		color = Liveries.OPTIONS[id].paint
		glyph = "<path d='M24 4L38 23C50 47 0 47 10 23Z' fill='%s'/><path d='M14 28Q16 35 22 35' fill='none' stroke='#10283a' stroke-width='3'/>"
	elif id == "ship_fuel": glyph = "<path d='M16 10H30V38H12V18H16ZM30 18L37 23V34H33' fill='none' stroke='%s' stroke-width='3'/>"
	elif id == "ship_hull": glyph = "<path d='M24 8L38 14V25Q38 34 24 40Q10 34 10 25V14Z' fill='none' stroke='%s' stroke-width='3'/>"
	elif id == "ship_speed": glyph = "<path d='M13 10L29 24L13 38M25 10L41 24L25 38' fill='none' stroke='%s' stroke-width='3'/>"
	var hex := "#"+color.to_html(false)
	glyph = glyph % ([hex, hex] if id.begins_with("beam_") else [hex])
	if id.ends_with("efficiency"): glyph += "<circle cx='38' cy='38' r='7' fill='#10283a' stroke='#79edca' stroke-width='2'/><path d='M39 32L35 38H40L37 44' fill='none' stroke='#79edca' stroke-width='2'/>"
	var image := Image.new()
	if image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' viewBox='0 0 48 48'>"+glyph+"</svg>") != OK: return null
	var texture := ImageTexture.create_from_image(image)
	icons[id] = texture
	return texture
