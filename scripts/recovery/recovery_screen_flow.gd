extends Node

# Owns screen lifetimes and suspension contexts; gameplay remains in its controllers.
signal transition_started(next_mode: int)
signal suspension_started

var mode := 0
var paused := false
var input_router: Node
var _layers: Dictionary = {}
var _contexts: Array[Dictionary] = []
var _next_token := 1
var _initial_tree_paused := false
var _transitioning := false

func setup(router: Node) -> void:
	input_router = router
	process_mode = Node.PROCESS_MODE_ALWAYS
	_initial_tree_paused = get_tree().paused
	get_tree().paused = false

func layer(id: StringName) -> Node:
	var entry: Dictionary = _layers.get(id, {})
	var node: Variant = entry.node.get_ref() if not entry.is_empty() else null
	return node if is_instance_valid(node) and not node.is_queued_for_deletion() else null

func track_layer(id: StringName, node: Node, keep_mode: int, close: Callable = Callable()) -> void:
	if node == null:
		discard_layer(id)
		return
	if layer(id) != node: discard_layer(id)
	_layers[id] = {"node": weakref(node), "mode": keep_mode, "close": close}
	if not node.tree_exiting.is_connected(_layer_exiting.bind(id, node.get_instance_id())):
		node.tree_exiting.connect(_layer_exiting.bind(id, node.get_instance_id()), CONNECT_ONE_SHOT)

func _layer_exiting(id: StringName, instance_id: int) -> void:
	var entry: Dictionary = _layers.get(id, {})
	var node: Variant = entry.node.get_ref() if not entry.is_empty() else null
	if not is_instance_valid(node) or node.get_instance_id() != instance_id: return
	# Owner teardown restores the tree in _exit_tree without touching its children.
	if is_inside_tree() and not get_parent().is_queued_for_deletion() and get_parent().is_inside_tree():
		var close: Callable = entry.close
		if close.is_valid(): close.call()
	_layers.erase(id)

func discard_layer(id: StringName) -> void:
	var node := layer(id)
	_layers.erase(id)
	if is_instance_valid(node):
		if node.has_method("hide"): node.hide()
		node.queue_free()

func transition(next_mode: int) -> void:
	if _transitioning: return
	_transitioning = true
	# Events cancel before their originating screen is removed.
	transition_started.emit(next_mode)
	for id in _layers.keys():
		var entry: Dictionary = _layers.get(id, {})
		if entry.is_empty() or entry.mode == next_mode: continue
		var close: Callable = entry.close
		if close.is_valid(): close.call()
		discard_layer(id)
	_contexts.clear()
	mode = next_mode
	paused = false
	get_tree().paused = false
	input_router.require_controls_release()
	_transitioning = false

func set_game_paused(value: bool) -> void:
	if is_suspended(): return
	paused = value
	get_tree().paused = value
	input_router.require_controls_release()
	if value: suspension_started.emit()

func suspend(id: StringName, key_handler: Callable = Callable()) -> int:
	var focus := get_viewport().gui_get_focus_owner()
	var token := _next_token
	_next_token += 1
	_contexts.append({"token": token, "id": id, "key_handler": key_handler, "paused": paused,
		"tree_paused": get_tree().paused, "observation": input_router.observation_enabled,
		"focus": weakref(focus) if focus != null else null})
	if focus != null: focus.release_focus()
	paused = true
	get_tree().paused = true
	input_router.observation_enabled = false
	input_router.require_controls_release()
	suspension_started.emit()
	return token

func resume(token: int, restore_focus := true) -> void:
	for index in range(_contexts.size()):
		if _contexts[index].token != token: continue
		var saved: Dictionary = _contexts[index]
		_contexts.remove_at(index)
		if index < _contexts.size():
			# Removing a covered layer must not unpause the visible modal.
			for key in ["paused", "tree_paused", "observation", "focus"]:
				_contexts[index][key] = saved[key]
			return
		paused = bool(saved.paused)
		get_tree().paused = bool(saved.tree_paused)
		input_router.observation_enabled = bool(saved.observation)
		input_router.require_controls_release()
		var focus: Variant = saved.focus.get_ref() if saved.focus != null else null
		if restore_focus and not _transitioning and is_instance_valid(focus) and focus.is_inside_tree() and focus.is_visible_in_tree() and not focus.is_queued_for_deletion():
			focus.grab_focus()
		return

func is_suspended() -> bool:
	return not _contexts.is_empty()

func route_modal_key(event: InputEventKey) -> bool:
	if not is_suspended(): return false
	var handler: Callable = _contexts.back().key_handler
	if event.pressed and not event.echo and handler.is_valid(): handler.call(event)
	return true

func _exit_tree() -> void:
	# Children may already be gone; restore only the tree, never a host control.
	if get_tree() != null and (paused or is_suspended()): get_tree().paused = _initial_tree_paused
	_contexts.clear()
	_layers.clear()
