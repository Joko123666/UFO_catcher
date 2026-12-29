extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Assets := preload("res://scripts/recovery/recovery_assets.gd")
const Difficulty := preload("res://scripts/recovery/recovery_object_difficulty.gd")
var output := "res://build/earth20_20261021/gallery.png"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var canvas := Control.new(); canvas.size = Vector2(1920,1080); root.add_child(canvas)
	var bg := ColorRect.new(); bg.color = Color("101e2b"); bg.size = canvas.size; canvas.add_child(bg)
	var textures: Array = Assets.load_all().targets
	var types: Array = Data.EarthObjects.indices()
	for i in range(types.size()):
		var type: int = types[i]
		var origin := Vector2(22+ (i%5)*384, 20+ (i/5)*265)
		var card := ColorRect.new(); card.position=origin; card.size=Vector2(340,245);card.color=Color("192f40");canvas.add_child(card)
		var texture := TextureRect.new(); texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;texture.texture=textures[type]
		texture.position=origin+Vector2(50,18);texture.size=Vector2(240,150);canvas.add_child(texture)
		var label:=Label.new();label.text=Data.RECOVERY_OBJECTS[type].name;label.position=origin+Vector2(10,180);label.size=Vector2(320,34)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.add_theme_font_size_override("font_size",24);canvas.add_child(label)
		var p := Difficulty.profile(Data.RECOVERY_OBJECTS[type])
		var detail := Label.new();detail.text="%s · %s · 난도 %d" % [p.durability,p.center_label,p.difficulty]
		detail.position=origin+Vector2(4,215);detail.size=Vector2(332,26);detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		detail.add_theme_font_size_override("font_size",18);detail.modulate=Color("a9c4c5");canvas.add_child(detail)
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output)
	print("TARGET_GALLERY: ",output);quit(0)
