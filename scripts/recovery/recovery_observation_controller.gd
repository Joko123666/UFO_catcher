extends Node

const TargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const SCAN_DURATION := 0.2
const BEAM_COLOR := Color(0.45, 0.85, 1.0)

var target_states: Array[TargetState] = []
var active := false
var hit_index := -1
var hit_hold := 0.0
var ray: Dictionary = {}


func setup(states: Array[TargetState]) -> void:
	target_states = states


func update_scan(delta: float, scanning: bool, aim: Dictionary) -> void:
	for state in target_states:
		state.refresh_mass_snapshot()
	if not scanning:
		stop()
		return
	active = true
	ray = {"origin": aim["origin"], "position": aim["position"], "blocked": aim.get("blocked", false)}
	if aim.has("prop"):
		ray["prop_id"] = aim.prop.get_instance_id()
		ray["prop_label"] = aim.prop_label
		ray["fragile"] = aim.fragile
		ray["center"] = aim.center
		ray["mass"] = aim.prop.mass
	var next_index := int(aim["index"])
	if not _available(next_index):
		next_index = -1
	if next_index != hit_index:
		hit_hold = 0.0
	hit_index = next_index
	if hit_index < 0:
		hit_hold = 0.0
		return
	hit_hold = minf(SCAN_DURATION, hit_hold + maxf(delta, 0.0))
	var state := target_states[hit_index]
	if hit_hold + 0.000001 >= SCAN_DURATION and state.mass_snapshot_valid:
		state.observed = true


func stop() -> void:
	active = false
	hit_index = -1
	hit_hold = 0.0
	ray = {}


func clear() -> void:
	stop()
	for state in target_states:
		state.clear_observation()


func get_display(aim_index: int, selected_index: int) -> Dictionary:
	var index := hit_index if active else aim_index
	if not active and not _known(index):
		index = selected_index
	if not _available(index) or (not active and not _known(index)):
		return {}
	var state := target_states[index]
	var known := _known(index)
	var parts: Array[Dictionary] = []
	if known:
		for part in state.body.get_meta("mass_parts", []):
			parts.append({"position": state.body.to_global(part["position"]), "mass": part["mass"]})
	return {"index": index, "known": known, "center": state.body.global_position,
		"parts": parts,
		"mass_center": state.body.to_global(state.center_of_mass_local) if known else state.body.global_position,
		"mass": state.observed_mass if known else 0.0,
		"progress": hit_hold / SCAN_DURATION if active else 1.0}


func _available(index: int) -> bool:
	return index >= 0 and index < target_states.size() and target_states[index].is_available() and target_states[index].health > 0.0


func _known(index: int) -> bool:
	return _available(index) and target_states[index].observed and target_states[index].mass_snapshot_valid


static func mass_color(mass: float) -> Color:
	# Shared absolute scale: fields alter gravity/velocity, never this mass scale.
	if mass <= 1.5:
		return Color(0.3, 0.72, 1.0)
	if mass <= 3.0:
		return Color(1.0, 0.84, 0.35)
	return Color(1.0, 0.54, 0.2)


static func mass_label(mass: float) -> String:
	return "경량" if mass <= 1.5 else ("표준" if mass <= 3.0 else "중량")
