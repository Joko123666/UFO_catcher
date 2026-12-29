extends CanvasLayer

signal finished(skipped: bool)
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
var event_data: Dictionary={}
var step_index:=0
var elapsed:=0.0
var release_required:=true
var closed:=false
var ui: Control
var art: TextureRect
var portrait: TextureRect
var speaker_label: Label
var text_label: Label
var counter: Label
var hint: Label
var scroll: ScrollContainer
var audio: AudioStreamPlayer
var scene_slot: Control
var custom_content: Control
var preview_mode:=false

func setup(data: Dictionary, preview:=false) -> void:
	event_data=data.duplicate(true)
	preview_mode=preview
	process_mode=Node.PROCESS_MODE_ALWAYS;layer=80
	ui = Scenes.DIALOGUE.instantiate(); add_child(ui)
	ui.get_node("%Title").text = str(data.get("title", "통신"))
	ui.get_node("%Preview").visible = preview
	counter = ui.get_node("%Counter")
	art = ui.get_node("%Art")
	scene_slot = ui.get_node("%SceneSlot")
	portrait = ui.get_node("%Portrait")
	speaker_label = ui.get_node("%Speaker")
	scroll = ui.get_node("%Scroll")
	text_label = ui.get_node("%Text")
	hint = ui.get_node("%Hint")
	audio=AudioStreamPlayer.new();audio.process_mode=Node.PROCESS_MODE_ALWAYS;add_child(audio)
	show_step()

func show_step() -> void:
	if step_index>=event_data.steps.size():finish(false);return
	if is_instance_valid(custom_content):custom_content.hide();custom_content.queue_free()
	custom_content=null
	elapsed=0;release_required=true;scroll.scroll_vertical=0;audio.stop()
	var step: Dictionary=event_data.steps[step_index]
	counter.text="%d / %d" % [step_index+1,event_data.steps.size()]
	speaker_label.text=step.get("speaker","");speaker_label.visible=not speaker_label.text.is_empty()
	text_label.text=step.get("text","")
	var image_path: String=step.get("image","")
	art.visible=step.type!="scene" and not image_path.is_empty();scene_slot.visible=step.type=="scene"
	art.texture=load(image_path) as Texture2D if not image_path.is_empty() else null
	var portrait_path: String=step.get("portrait","")
	portrait.texture=load(portrait_path) as Texture2D if not portrait_path.is_empty() else null
	portrait.visible=portrait.texture!=null
	var sound_path: String=step.get("sound","")
	if not sound_path.is_empty():
		audio.stream=load(sound_path) as AudioStream
		# Headless verification validates the asset without starting a dummy mixer.
		if DisplayServer.get_name()!="headless":audio.play()
	hint.text="수신 중 · Esc 건너뛰기" if step.type in ["wait","scene"] else "Enter / Space 다음 · Esc 건너뛰기 · ↑↓ 스크롤"
	if step.type=="scene":
		custom_content=(load(step.scene) as PackedScene).instantiate()
		custom_content.preview_mode=preview_mode
		custom_content.process_mode=Node.PROCESS_MODE_ALWAYS
		var source: Control=custom_content
		custom_content.completed.connect(func():
			if is_instance_valid(source) and source==custom_content and not closed:
				step_index+=1;show_step()
		,CONNECT_DEFERRED)
		scene_slot.add_child(custom_content);custom_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	if closed:return
	elapsed+=delta
	if not Input.is_key_pressed(KEY_ENTER) and not Input.is_key_pressed(KEY_KP_ENTER) and not Input.is_key_pressed(KEY_SPACE):release_required=false
	var step: Dictionary=event_data.steps[step_index]
	if step.type=="wait" and elapsed>=float(step.get("duration",0.5)):
		step_index+=1;show_step()

func handle_key(event: InputEventKey) -> void:
	if closed or not event.pressed or event.echo:return
	if event.keycode==KEY_ESCAPE:finish(true);return
	if event.keycode in [KEY_UP,KEY_PAGEUP]:scroll.scroll_vertical-=140;return
	if event.keycode in [KEY_DOWN,KEY_PAGEDOWN]:scroll.scroll_vertical+=140;return
	if event.keycode not in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or release_required:return
	var step: Dictionary=event_data.steps[step_index]
	if step.type in ["wait","scene"] or elapsed<float(step.get("min_seconds",0.2)):return
	step_index+=1;show_step()

func finish(skipped: bool) -> void:
	if closed:return
	closed=true;audio.stop();finished.emit(skipped)

func _exit_tree() -> void:
	if is_instance_valid(audio):audio.stop();audio.stream=null
