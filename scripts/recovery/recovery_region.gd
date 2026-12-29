extends Node2D

# Art keys are explicit in the campaign. Sandbox layouts inherit the selected key.
const EDGES := ["75e5a6","f0c681","55dedf","ffae58","f2ba62","e6cb6e","ff8846","ff735b",
	"bc9dff","92e9ff","ff9a70","4eeedd","ebbf7e","a7e880","ff636d","75bdff"]
var region := -1
var location := ""
var hint := ""
var edge: Color


static func edge_for(stage: Dictionary) -> Color:
	var key := 15 if stage.get("training",false) else int(stage.get("region", -1))
	return Color(EDGES[key]) if key >= 0 else Color.WHITE


func rebuild(background: Sprite2D, stage: Dictionary, fallback: Texture2D) -> void:
	region = 15 if stage.get("training", false) else int(stage.get("region", -1))
	visible = region >= 0
	if not visible:
		background.texture = fallback
		background.modulate = Color.WHITE
	else:
		location = stage.get("location", "궤도 훈련장")
		hint = stage.get("terrain_hint", "")
		edge = edge_for(stage)
		var atlas := AtlasTexture.new()
		atlas.atlas = load("res://assets/backgrounds/field_regions_%d.png" % (1 + floori(region / 4.0)))
		var tile := atlas.atlas.get_size() * 0.5
		atlas.region = Rect2(Vector2(region % 2, (region % 4) >> 1) * tile, tile).grow(-3)
		atlas.filter_clip = true
		background.texture = atlas
		background.modulate = Color(0.79, 0.82, 0.89)
		background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if background.texture:
		background.scale = Vector2(1440,1080) / background.texture.get_size()
	queue_redraw()


func _draw() -> void:
	if region < 0:
		return
	# Dim only the near horizon behind props. The hard edge is the collider top.
	for i in 20:
		draw_rect(Rect2(0, 720 + i * 14, 1440, 14), Color(0.015,0.045,0.105,0.42 * pow(i / 19.0, 1.6)))
	var base := Color("0b1a2c")
	draw_rect(Rect2(0,1000,1440,80),base)
	draw_rect(Rect2(0,1000,1440,15),base.lerp(edge,0.4))
	draw_rect(Rect2(0,1000,1440,4),edge)
	if region in [0,1,5,13]:
		for i in 90:
			var x := i * 16
			draw_rect(Rect2(x,1005,16,4+(i*17)%11),edge.darkened(0.42+(i%3)*0.07))
	elif region in [2,3,4,6,7]:
		for x in range(0,1440,48):
			draw_line(Vector2(x,1013),Vector2(x+10,1004),base,6)
	else:
		for x in range(8,1440,96):
			draw_rect(Rect2(x,1007,68,4),base)
			draw_rect(Rect2(x+74,1007,12,4),edge)
	for x in range(0,1440,144):
		draw_rect(Rect2(x+2,1021,140,54),base.lightened(0.05))
		for side in [12,132]:
			draw_circle(Vector2(x+side,1030),3,Color(edge,0.45))
		for j in 5:
			draw_rect(Rect2(x+46+j*11,1038,6,23),base)
	var title := location if hint.is_empty() else location + "    /    " + hint
	var width := ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x + 64
	var plate := Rect2((1440-width)*0.5,1020,width,55)
	draw_rect(plate,base)
	for x in [plate.position.x,plate.end.x-4]:
		draw_rect(Rect2(x,1030,4,35),edge)
	draw_string(ThemeDB.fallback_font,Vector2(plate.position.x,1056),title,HORIZONTAL_ALIGNMENT_CENTER,width,22,edge.lightened(0.35))
