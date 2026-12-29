extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Assets := preload("res://scripts/recovery/recovery_assets.gd")
const Difficulty := preload("res://scripts/recovery/recovery_object_difficulty.gd")
var output := "res://build/earth_campaign20_20261021/campaign_overview.png"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")

func label(parent: Control, text: String, at: Vector2, extent: Vector2, font_size: int, color: Color) -> void:
	var item := Label.new();item.text=text;item.position=at;item.size=extent
	item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;item.add_theme_font_size_override("font_size",font_size);item.modulate=color;parent.add_child(item)

func run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	root.content_scale_size=Vector2i(1920,1080);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var canvas := ColorRect.new();canvas.color=Color("101e2b");canvas.size=Vector2(1920,1080);root.add_child(canvas)
	label(canvas,"지구 회수품 · 15개 임무 / 20종",Vector2(20,3),Vector2(1880,40),28,Color("bde5d8"))
	var textures: Array = Assets.load_all().targets
	var seen: Array = []
	for stage in range(Data.STAGE_CONFIGS.size()):
		var config: Dictionary = Data.STAGE_CONFIGS[stage]
		var card := ColorRect.new();card.color=Color("192f40");card.position=Vector2(12+(stage%3)*640,50+(stage/3)*205);card.size=Vector2(616,195);canvas.add_child(card)
		label(card,config.title,Vector2(10,3),Vector2(596,30),22,Color("d6e6e3"))
		for slot in range(config.target_types.size()):
			var type: int = config.target_types[slot]
			var data: Dictionary = Data.RECOVERY_OBJECTS[type]
			var fresh := not seen.has(data.id)
			seen.append(data.id)
			var center_x := 308.0 if config.target_types.size() == 1 else 158.0+slot*300.0
			var picture := TextureRect.new();picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.texture=textures[type];picture.position=Vector2(center_x-60,35);picture.size=Vector2(120,86);card.add_child(picture)
			var p := Difficulty.profile(data,float(config.target_masses[slot]))
			label(card,data.name,Vector2(center_x-145,121),Vector2(290,29),21,Color("e7ede2"))
			label(card,"%s · %s · %s" % ["신규" if fresh else "복습",p.durability,p.center_label],Vector2(center_x-145,155),Vector2(290,27),17,Color("8dd6b6") if fresh else Color("8fa9b7"))
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output)
	print("CAMPAIGN_OVERVIEW: ",output);quit(0)
