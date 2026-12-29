extends Node

signal phase_change_requested(next_phase: int)
signal stage_finish_requested(success: bool, message: String)
signal fuel_spend_requested(amount: float)
signal ufo_damage_requested(amount: float)
signal stage_message_requested(message: String)
signal damage_message_requested(message: String)

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryRules := preload("res://scripts/recovery/recovery_rules.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")

const PHASE_ENTRY := RecoveryData.PHASE_ENTRY
const PHASE_RECOVERY := RecoveryData.PHASE_RECOVERY
const PHASE_ESCAPE := RecoveryData.PHASE_ESCAPE
const PHASE_NAMES := RecoveryData.PHASE_NAMES
const ENTRY_START_Y := RecoveryData.ENTRY_START_Y
const UFO_Y := RecoveryData.UFO_Y
const ESCAPE_TARGET_Y := RecoveryData.ESCAPE_TARGET_Y
const ENTRY_FUEL_PER_SEC := RecoveryData.ENTRY_FUEL_PER_SEC
const ESCAPE_FUEL_PER_SEC := RecoveryData.ESCAPE_FUEL_PER_SEC
const FlightDodge := preload("res://scripts/recovery/recovery_flight_dodge.gd")
const FlightRoutes := preload("res://scripts/recovery/recovery_flight_routes.gd")
const ENTRY_HIT_DAMAGE := 4.0
const ESCAPE_HIT_DAMAGE := 3.0
const ESCAPE_CARGO_HIT_DAMAGE := 3.0

var ufo: Node2D
var target_states: Array[RecoveryTargetState] = []
var play_size := Vector2.ZERO
var selected_stage := 0
var phase := PHASE_ENTRY
var phase_time := 0.0
var escape_cargo_integrity := 100.0
var steer_multiplier := 1.0
var deployment_anchor := Vector2.ZERO
var deployment_label := ""
var has_deployment := false
var flight := FlightDodge.new()
var flight_route: Dictionary = FlightRoutes.TRAINING
var training := false
var escape_requested := false


func configure_flight(stage_id: String) -> void:
	training = stage_id == "flight_training"
	flight_route = FlightRoutes.for_stage(stage_id)


func configure_deployment(sites: Array, index := 0) -> void:
	has_deployment = not sites.is_empty()
	deployment_anchor = Vector2.ZERO; deployment_label = ""
	if has_deployment:
		var site: Dictionary = sites[clampi(index,0,sites.size()-1)]
		deployment_anchor = site.anchor; deployment_label = site.label


func setup(next_ufo: Node2D, next_target_states: Array[RecoveryTargetState], next_play_size: Vector2) -> void:
	ufo = next_ufo
	target_states = next_target_states
	play_size = next_play_size


func reset_stage(stage_index: int) -> void:
	selected_stage = clampi(stage_index, 0, RecoveryData.STAGE_CONFIGS.size() - 1)
	configure_deployment([])
	phase = PHASE_ENTRY
	escape_requested = false
	phase_time = 0.0
	escape_cargo_integrity = 100.0


func enter_phase(next_phase: int) -> void:
	phase = clampi(next_phase, PHASE_ENTRY, PHASE_ESCAPE)
	escape_requested = false
	phase_time = 0.0
	match phase:
		PHASE_ENTRY:
			flight.reset(flight_route, false)
			if ufo != null:
				ufo.global_position = Vector2(get_stage_corridor_center(), ENTRY_START_Y)
		PHASE_RECOVERY:
			if ufo != null:
				ufo.global_position = deployment_anchor if has_deployment else Vector2(get_stage_corridor_center(), UFO_Y)
		PHASE_ESCAPE:
			flight.reset(flight_route, true)
			if ufo != null:
				ufo.global_position = Vector2(clampf(ufo.global_position.x, 160.0, play_size.x - 160.0), UFO_Y)


func update_entry(delta: float, steer: Vector2) -> void:
	_update_flight(delta, steer, false)


func update_escape(delta: float, steer: Vector2) -> void:
	_update_flight(delta, steer, true)


func _update_flight(delta: float, steer: Vector2, escaping: bool) -> void:
	var previous_time := flight.elapsed
	var impacts := flight.update(delta, steer, steer_multiplier)
	var travel_time := flight.elapsed - previous_time
	phase_time += travel_time
	fuel_spend_requested.emit((ESCAPE_FUEL_PER_SEC if escaping else ENTRY_FUEL_PER_SEC) * travel_time)
	if impacts > 0:
		var damage := ESCAPE_HIT_DAMAGE if escaping else ENTRY_HIT_DAMAGE
		ufo_damage_requested.emit(damage * impacts)
		if escaping:
			escape_cargo_integrity = maxf(0.0, escape_cargo_integrity - ESCAPE_CARGO_HIT_DAMAGE * impacts)
		damage_message_requested.emit("장애물 충돌 · 화물과 선체 손상" if escaping else "장애물 충돌 · 선체 손상")
	if escaping and flight.complete and ufo != null:
		ufo.global_position.y = ESCAPE_TARGET_Y


func resolve_outcome(fuel: float, ufo_hull: float, lost_target_y: float, pending_success_message: String = "") -> void:
	# Resolve once all movement, resource costs, damage and capture changes for
	# this tick are applied. Reaching the exit never overrides a fatal cost.
	var health_values: Array[float] = []
	var recovered_flags: Array[bool] = []
	var target_positions: Array[Vector2] = []
	var target_position_valid: Array[bool] = []
	for state in target_states:
		health_values.append(state.health)
		recovered_flags.append(state.recovered)
		var valid := state.is_body_valid()
		target_position_valid.append(valid)
		target_positions.append(state.body.global_position if valid else Vector2.ZERO)

	var failure := RecoveryRules.find_failure_reason(
		fuel,
		ufo_hull,
		health_values,
		recovered_flags,
		target_positions,
		target_position_valid,
		lost_target_y
	)
	if not failure.is_empty():
		stage_finish_requested.emit(false, failure)
	elif phase == PHASE_ESCAPE and escape_cargo_integrity <= 0.0:
		stage_finish_requested.emit(false, "실패: 이탈 중 회수 화물이 파손되었습니다.")
	elif not pending_success_message.is_empty():
		stage_finish_requested.emit(true, pending_success_message)
	elif phase == PHASE_ENTRY and flight.complete:
		if training and flight.hits > 0:
			stage_finish_requested.emit(false, "장애물 충돌 · 빈 공간으로 피하세요.")
		else:
			phase_change_requested.emit(PHASE_RECOVERY)
	elif phase == PHASE_RECOVERY and escape_requested:
		phase_change_requested.emit(PHASE_ESCAPE)
	elif phase == PHASE_ESCAPE and flight.complete:
		if training and flight.hits > 0:
			stage_finish_requested.emit(false, "장애물 충돌 · 빈 공간으로 피하세요.")
		else:
			stage_finish_requested.emit(true, "임무 완료: 진입, 회수, 이탈을 모두 완료했습니다.")


func get_stage_corridor_center() -> float:
	return deployment_anchor.x if has_deployment else float(RecoveryData.STAGE_CONFIGS[selected_stage].get("anchor_x", RecoveryRules.stage_corridor_center(selected_stage, play_size.x)))


func get_phase_name() -> String:
	if phase >= 0 and phase < PHASE_NAMES.size():
		return PHASE_NAMES[phase]
	return "알 수 없음"


func get_phase_message() -> String:
	match phase:
		PHASE_ENTRY:
			return "진입 · W/A/S/D로 장애물을 피하세요."
		PHASE_RECOVERY:
			return "회수 단계: 광선으로 모든 대상을 회수 모듈까지 유도하세요."
		PHASE_ESCAPE:
			return "이탈 · W/A/S/D로 장애물을 피하세요."
	return ""
