extends Control

const Visuals := preload("res://scripts/recovery/recovery_upgrade_visuals.gd")
const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
var current: Dictionary = Visuals.state(null, 1)
var upcoming: Dictionary = current.duplicate()
var item_id := "ship_fuel"
var can_preview := false
var limit_label := "구매 상한"
var hulls: Array[Sprite2D] = []
var fittings: Array[Node2D] = []

func _ready() -> void:
	for i in 2:
		var hull := Sprite2D.new()
		hull.texture = Visuals.SHIP
		add_child(hull)
		hulls.append(hull)
		var overlay := Node2D.new()
		add_child(overlay)
		overlay.draw.connect(_draw_fittings.bind(i))
		fittings.append(overlay)
	resized.connect(_layout_hulls)
	_layout_hulls()

func _layout_hulls() -> void:
	var painting := Visuals.Liveries.OPTIONS.has(item_id)
	var width := size.x * 0.5
	var zoom := minf(0.42 if painting else 0.26, maxf(0.0, width-40) / Data.UFO_VISIBLE_SIZE.x)
	for i in hulls.size():
		var state := current if i == 0 else upcoming
		var shown := painting or item_id.begins_with("ship_")
		hulls[i].visible = shown
		fittings[i].visible = shown
		if not shown: continue
		hulls[i].material = Visuals.paint_material(state.livery)
		hulls[i].position = Vector2(width * (i + 0.5), (144.0 if painting else 100.0) * size.y / 270.0)
		hulls[i].scale = Data.UFO_VISIBLE_SIZE * zoom / Visuals.SHIP.get_size()
		fittings[i].position = hulls[i].position
		fittings[i].scale = Vector2.ONE * zoom
		fittings[i].queue_redraw()
	queue_redraw()

func _draw_fittings(i: int) -> void:
	var state := current if i == 0 else upcoming
	Visuals.draw_ship_fittings(fittings[i], state)
	if item_id.begins_with("ship_"):
		var zoom := maxf(0.01, fittings[i].scale.x)
		for anchor in Visuals.module_anchors(item_id):
			var box := Visuals.module_rect(item_id, state[item_id])
			box.position += anchor
			fittings[i].draw_rect(box.grow(4.0/zoom), UI.WARNING, false, 2.0/zoom, true)

func configure(model: RefCounted, id: String) -> void:
	item_id = id
	var beam := int(id.split("_")[1]) if id.begins_with("beam_") else 1
	current = Visuals.state(model, beam)
	if Visuals.Liveries.OPTIONS.has(id):
		upcoming = current.duplicate()
		upcoming.livery = id
		can_preview = model.livery != id
		_layout_hulls()
		return
	# Simulate a single legal next rank on an isolated model. Never debit money.
	can_preview = model.purchase_cost(id) > 0
	limit_label = "최대 단계" if model.level(id) >= Model.MAX_LEVEL else "구매 상한"
	var next_model := Model.new()
	next_model.restore(model.snapshot())
	if can_preview: next_model.levels[id] = model.level(id)+1
	upcoming = Visuals.state(next_model, beam)
	_layout_hulls()

func _draw() -> void:
	var half := size.x*0.5
	var sy := size.y/270.0
	for i in range(2):
		var rect := Rect2(i*half+4, 4, half-8, size.y-8)
		draw_style_box(UI.panel_style(0), rect)
		var s: Dictionary = current if i == 0 else upcoming
		if Visuals.Liveries.OPTIONS.has(item_id):
			var finish: Dictionary = Visuals.Liveries.OPTIONS[s.livery]
			var label := "현재" if i == 0 else "미리보기"
			draw_string(get_theme_default_font(), rect.position + Vector2(18,30), label + " · " + finish.title, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x-36, 22, UI.MUTED if i == 0 else UI.ACCENT)
			draw_line(Vector2(rect.position.x + 14,rect.end.y - 6),Vector2(rect.end.x - 14,rect.end.y - 6),finish.paint,4,true)
			continue
		var level: int = s[item_id] if item_id.begins_with("ship_") else (s.effect if item_id.ends_with("effect") else s.efficiency)
		var caption := "현재" if i == 0 else ("구매 후" if can_preview else limit_label)
		draw_string(get_theme_default_font(), rect.position+Vector2(18,30), "%s · %d단계" % [caption,level], HORIZONTAL_ALIGNMENT_LEFT, rect.size.x-36, 22, UI.MUTED if i == 0 else UI.ACCENT)
		var added := i == 1 and can_preview
		var highlight := ("effect" if item_id.ends_with("effect") else "efficiency") if added else ""
		var center := Vector2(rect.get_center().x,100*sy)
		if item_id.begins_with("ship_"):
			var inset := Rect2(rect.position.x+18,175*sy,rect.size.x-36,80*sy)
			draw_style_box(UI.panel_style(0),inset)
			draw_set_transform(inset.get_center(),0,Vector2.ONE*minf(1.4,(inset.size.x-24)/150))
			Visuals.draw_ship_module(self,item_id,level,added)
			draw_set_transform(Vector2.ZERO)
		elif s.beam >= 6:
			draw_set_transform(Vector2(center.x,150*sy))
			var radius: float = 80.0+s.effect*5.0
			var color: Color = Data.BEAMS[s.beam].color
			draw_circle(Vector2.ZERO,radius,Color(color,0.06))
			draw_arc(Vector2.ZERO,radius,0,TAU,64,color,2,true)
			Visuals.draw_field_marks(self,s.beam,radius,s.effect,s.efficiency,highlight)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_set_transform(Vector2(center.x,65*sy),0,Vector2.ONE*1.4*sy)
			draw_texture_rect(Visuals.NOZZLE,Rect2(-59,-8,118,108),false)
			Visuals.draw_emitter_modules(self,s,highlight)
			draw_set_transform(Vector2.ZERO)
			var color: Color = Data.BEAMS[s.beam].color
			draw_line(Vector2(center.x,215*sy),Vector2(center.x,247*sy),Color(color,0.3),8,true)
			draw_line(Vector2(center.x,215*sy),Vector2(center.x,247*sy),color,2,true)
