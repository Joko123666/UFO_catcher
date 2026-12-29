extends "res://scripts/verify_human_playtest.gd"

# Output-only diagnosis for a rendered replay that diverged from headless.
# Never restores keys or changes the frozen decision policy/game.
var disagreements: Array = []
var consecutive: Dictionary = {}
var focus_events: Array = []
var no_focus := false


func _initialize() -> void:
	no_focus = "--no-focus" in OS.get_cmdline_user_args()
	if no_focus:
		# Avoid native focus changes cancelling synthetic held inputs. This is a
		# background test window; no keys are restored or injected on focus loss.
		# SceneTree's main Window does not apply this flag through set_flag.
		# Set/query the native DisplayServer window directly instead.
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		print("INPUT_FOCUS_MODE: ", DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS))
		if not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS):
			push_error("Native no-focus flag was not applied; do not interpret this as a gameplay trial")
			quit(1)
			return
	if root.has_signal("focus_exited"):
		root.connect("focus_exited", func(): focus_events.append({"time": time, "event": "focus_exited", "held": held.duplicate()}))
	if root.has_signal("focus_entered"):
		root.connect("focus_entered", func(): focus_events.append({"time": time, "event": "focus_entered"}))
	super._initialize()


func evaluate_tick() -> void:
	if milestones.is_empty():
		disagreements.clear(); consecutive.clear(); focus_events.clear()
	super.evaluate_tick()
	for action in held:
		if not InputMap.has_action(action): continue
		var actual := Input.is_action_pressed(action)
		if actual != bool(held[action]):
			consecutive[action] = int(consecutive.get(action, 0)) + 1
			# Ignore ordinary one-tick input buffering. Capture persistent loss.
			if consecutive[action] == 3:
				disagreements.append({"time": time, "action": action, "declared": held[action], "actual": actual, "duration_lower_bound": 3.0 / 60})
		else: consecutive[action] = 0


func final_targets() -> Array:
	var file := FileAccess.open(output + "/input_sync_stage%d.json" % scene.view_state.active_stage, FileAccess.WRITE)
	file.store_string(JSON.stringify({"disagreements": disagreements, "focus_events": focus_events, "no_focus_requested": no_focus, "no_focus_active": DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS), "information": "diagnostics only, no key restoration", "seconds": time}, "\t"))
	file.close()
	return super.final_targets()
