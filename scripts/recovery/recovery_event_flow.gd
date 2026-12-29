extends Node

const Catalog:=preload("res://scripts/recovery/recovery_event_catalog.gd")
const Player:=preload("res://scripts/recovery/recovery_event_player.gd")
var catalog:=Catalog.new()
var screens: Node
var suspension_token := 0
var tracker: RefCounted
var player: CanvasLayer
var queue: Array[Dictionary]=[]
var continuation: Callable
var preview:=false

func setup(owner_node: Node,progress: RefCounted) -> void:
	screens=owner_node;tracker=progress;process_mode=Node.PROCESS_MODE_ALWAYS
	screens.transition_started.connect(func(_mode: int):cancel())
	catalog.load_file()
	for error in catalog.errors:push_warning(error)

func is_active() -> bool:
	return suspension_token != 0

func play_hook(trigger: String,stage_id: String,after: Callable=Callable()) -> bool:
	return begin(catalog.for_hook(trigger,stage_id,tracker),false,after)

func play(id: String,as_preview:=false,after: Callable=Callable()) -> bool:
	var event:=catalog.find(id)
	if event.is_empty():return false
	if not as_preview and (not event.enabled or (event.once and tracker.is_event_seen(id))):return false
	var entries: Array[Dictionary]=[event]
	return begin(entries,as_preview,after)

func begin(entries: Array[Dictionary],as_preview: bool,after: Callable) -> bool:
	if is_active() or entries.is_empty():return false
	queue=entries.duplicate(true);preview=as_preview;continuation=after
	suspension_token=screens.suspend(&"event",handle_key)
	next_event()
	return true

func next_event() -> void:
	if queue.is_empty():close(true);return
	player=Player.new();add_child(player);player.setup(queue[0],preview)
	var source: CanvasLayer=player
	player.finished.connect(func(skipped: bool):complete(source,skipped))

func complete(source: CanvasLayer,_skipped: bool) -> void:
	if not is_active() or source!=player:return
	if not preview:tracker.mark_event_seen(queue[0].id)
	discard_player();queue.pop_front();next_event()

func discard_player() -> void:
	if is_instance_valid(player):player.hide();player.queue_free()
	player=null

func cancel() -> void:
	if is_active():close(false)

func close(resume: bool) -> void:
	var token:=suspension_token;var callback:=continuation
	discard_player();queue.clear();suspension_token=0;continuation=Callable()
	if token==0:return
	screens.resume(token)
	if resume and callback.is_valid():callback.call()

func handle_key(event: InputEventKey) -> void:
	if is_instance_valid(player):player.handle_key(event)

func _exit_tree() -> void:
	if is_active():
		if is_instance_valid(screens) and screens.is_inside_tree():screens.resume(suspension_token,false)
		discard_player();queue.clear();suspension_token=0;continuation=Callable()
