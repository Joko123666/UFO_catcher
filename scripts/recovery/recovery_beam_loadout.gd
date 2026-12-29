extends Node

signal equipment_changed(previous: int, current: int)
signal static_state_changed
signal locked_beam_requested(beam_name: String)

const Progression := preload("res://scripts/recovery/recovery_equipment_progression.gd")
const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")

const ANGLE_SPEED := 95.0
const PRECISION_ANGLE_SPEED := 30.0
const MAX_BEAM_ANGLE := 72.0
const BEAMS := RecoveryData.BEAMS
const STAGE_CONFIGS := RecoveryData.STAGE_CONFIGS
const BEAM_POWER_FORCE := RecoveryData.BEAM_POWER_FORCE
const BEAM_POWER_FUEL := RecoveryData.BEAM_POWER_FUEL
const BEAM_POWER_MAX_SPEED := RecoveryData.BEAM_POWER_MAX_SPEED
const BEAM_POWER_LABELS := RecoveryData.BEAM_POWER_LABELS

var stage_index := 0
var selected_beam := 1
var free_equipment := false
var power_index := 1
var angle := 0.0
var field_distance := 650.0
var field_distance_initialized := false
var feedback := ""
var feedback_remaining := 0.0
var upgrades: RefCounted


func reset_for_stage(next_stage_index: int) -> void:
	stage_index = clampi(next_stage_index, 0, STAGE_CONFIGS.size() - 1)
	selected_beam = get_first_available_beam()
	power_index = clampi(1, 0, BEAM_POWER_LABELS.size() - 1)
	angle = 0.0
	field_distance = 650.0
	field_distance_initialized = false
	feedback = ""
	feedback_remaining = 0.0
	static_state_changed.emit()


func get_available_beams() -> Array:
	if free_equipment:
		return range(BEAMS.size()) if upgrades != null and upgrades.legacy_keys else Progression.SLOT_ORDER.duplicate()
	return upgrades.available_beams() if upgrades != null else Progression.INITIAL_BEAMS.duplicate()


func key_slots() -> Array:
	return range(BEAMS.size()) if upgrades != null and upgrades.legacy_keys else Progression.SLOT_ORDER.duplicate()


func is_beam_available(index: int) -> bool:
	return get_available_beams().has(index)


func get_first_available_beam() -> int:
	var available := get_available_beams()
	if available.is_empty():
		return 0
	return int(available[0])


func format_available_beams() -> String:
	var names: Array[String] = []
	for beam_index in get_available_beams():
		var index := int(beam_index)
		if index >= 0 and index < BEAMS.size():
			names.append(str(BEAMS[index]["short"]))
	return ", ".join(names)


func select_next_available(direction: int) -> void:
	var available := get_available_beams()
	if available.is_empty():
		set_selected_beam(0)
		return

	var current_slot := available.find(selected_beam)
	if current_slot < 0:
		set_selected_beam(int(available[0]))
		return
	set_selected_beam(int(available[wrapi(current_slot + direction, 0, available.size())]))


func select_available_beam(index: int) -> bool:
	if is_beam_available(index):
		set_selected_beam(index)
		return true
	if index >= 0 and index < BEAMS.size():
		locked_beam_requested.emit(str(BEAMS[index]["short"]))
	return false


func set_selected_beam(index: int) -> void:
	if index < 0 or index >= BEAMS.size() or selected_beam == index:
		return
	var previous := selected_beam
	feedback = ""
	feedback_remaining = 0.0
	selected_beam = index
	equipment_changed.emit(previous, index)
	static_state_changed.emit()


func ensure_selected_available() -> void:
	if not is_beam_available(selected_beam):
		set_selected_beam(get_first_available_beam())


func step_power(direction: int) -> void:
	var next_power := clampi(power_index + direction, 0, BEAM_POWER_LABELS.size() - 1)
	if next_power == power_index:
		return
	power_index = next_power
	static_state_changed.emit()


func apply_angle_input(direction: float, delta: float, precision := false) -> void:
	if is_zero_approx(direction):
		return
	var speed := PRECISION_ANGLE_SPEED if precision else ANGLE_SPEED
	angle = clampf(angle - direction * speed * delta, -MAX_BEAM_ANGLE, MAX_BEAM_ANGLE)


func reset_angle() -> void:
	angle = 0.0


func get_power_force() -> float:
	return float(BEAM_POWER_FORCE[clampi(power_index, 0, BEAM_POWER_FORCE.size() - 1)]) * (upgrades.effect(selected_beam) if upgrades != null else 1.0)


func get_power_fuel(index: int = selected_beam) -> float:
	return float(BEAM_POWER_FUEL[clampi(power_index, 0, BEAM_POWER_FUEL.size() - 1)]) * (upgrades.beam_fuel(index) if upgrades != null else 1.0)

func global_fuel() -> float:
	return upgrades.global_fuel() if upgrades != null else 1.0

func actual_fuel_cost(index: int = selected_beam) -> float:
	var multiplier := get_power_fuel(index)
	if RecoveryData.FIELDS.has(index):
		multiplier = upgrades.beam_fuel(index) if upgrades != null else 1.0
	return float(BEAMS[index].fuel) * multiplier * global_fuel()


func get_power_max_speed() -> float:
	return float(BEAM_POWER_MAX_SPEED[clampi(power_index, 0, BEAM_POWER_MAX_SPEED.size() - 1)])


func is_field() -> bool:
	return RecoveryData.FIELDS.has(selected_beam)


func apply_distance_input(direction: float, delta: float, precision := false) -> void:
	var speed := 100.0 if precision else 300.0
	field_distance = clampf(field_distance + direction * speed * delta, RecoveryData.FIELD_MIN_DISTANCE, RecoveryData.FIELD_MAX_DISTANCE)


func notify(message: String) -> void:
	feedback = message
	feedback_remaining = 2.5


func advance_feedback(delta: float) -> void:
	feedback_remaining = maxf(0.0, feedback_remaining - delta)
	if feedback_remaining <= 0.0:
		feedback = ""
