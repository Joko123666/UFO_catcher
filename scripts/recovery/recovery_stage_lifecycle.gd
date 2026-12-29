extends RefCounted

# One coordinator per scene. All signals are synchronous so the world is
# frozen before settlement and the result is visible before the event hook.
signal configure_equipment(stage: Dictionary, upgrades: Upgrades)
signal stage_stopped
signal result_ready(retried: bool)

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Rules := preload("res://scripts/recovery/recovery_rules.gd")
const Upgrades := preload("res://scripts/recovery/recovery_upgrades.gd")
const Progress := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const Practice := preload("res://scripts/recovery/recovery_practice_progress.gd")
const Mission := preload("res://scripts/recovery/recovery_mission_state.gd")
const Flight := preload("res://scripts/recovery/recovery_stage_flow.gd")
const Tutorial := preload("res://scripts/recovery/recovery_tutorial_flow.gd")
const Targets := preload("res://scripts/recovery/recovery_target_controller.gd")
const Resources := preload("res://scripts/recovery/recovery_resource_state.gd")
const View := preload("res://scripts/recovery/recovery_view_state.gd")

var selected_stage := 0
var practice_mode := false
var recovery_practice := false
var custom_stage: Dictionary = {}
var field_contact := false
var briefing_pending_attempt := false

var _progress: Progress
var _practice: Practice
var _mission: Mission
var _flight: Flight
var _tutorial: Tutorial
var _targets: Targets


func _init(progress: Progress, practice: Practice, mission: Mission, flight: Flight,
		tutorial: Tutorial, targets: Targets) -> void:
	_progress = progress
	_practice = practice
	_mission = mission
	_flight = flight
	_tutorial = tutorial
	_targets = targets


func active_stage() -> Dictionary:
	return custom_stage if not custom_stage.is_empty() else Data.STAGE_CONFIGS[selected_stage]


func intro_stage_id(index: int, as_practice: bool, stage_override: Dictionary) -> String:
	if as_practice or not stage_override.is_empty():
		return ""
	var next := clampi(index, 0, Data.STAGE_CONFIGS.size() - 1)
	return Data.STAGE_CONFIGS[next].id if _progress.upgrades.can_start_stage(next) else ""


func start(index: int, as_practice: bool, stage_override: Dictionary,
		briefing_enabled: bool, resources: Resources) -> bool:
	field_contact = false
	briefing_pending_attempt = false
	custom_stage = stage_override.duplicate(true)
	practice_mode = as_practice or not custom_stage.is_empty()
	recovery_practice = false
	selected_stage = clampi(index, 0, Data.STAGE_CONFIGS.size() - 1)
	if not practice_mode and not _progress.upgrades.can_start_stage(selected_stage):
		return false
	# A briefing is still cancellable. Count its attempt only on departure.
	if not practice_mode and not briefing_enabled:
		if _commit_departure() != OK:
			return false
	else:
		_progress.reset_result()

	var stage := active_stage()
	_tutorial.reset_for_stage(selected_stage)
	var upgrades := Upgrades.new()
	upgrades.restore(_progress.upgrades.snapshot())
	configure_equipment.emit(stage, upgrades)
	_flight.steer_multiplier = upgrades.ship_speed()
	resources.reset_for_stage(upgrades.fuel_capacity(float(stage.fuel)), upgrades.max_hull(), upgrades.global_fuel())
	_mission.reset()
	_flight.reset_stage(selected_stage)
	_flight.configure_flight(stage.id)
	_flight.configure_deployment(stage.get("deployment_sites", []) if not practice_mode else [])
	briefing_pending_attempt = briefing_enabled and not practice_mode
	return true


func _commit_departure() -> Error:
	var error := _progress.begin_stage(selected_stage)
	if error == OK:
		_practice.confirm_departure(selected_stage)
	return error


func depart_after_briefing(site: int) -> Error:
	if not briefing_pending_attempt:
		return ERR_UNCONFIGURED
	var error := _commit_departure()
	if error != OK:
		return error
	briefing_pending_attempt = false
	_flight.configure_deployment(active_stage().get("deployment_sites", []), site)
	_flight.enter_phase(Data.PHASE_ENTRY)
	return OK


func finish(success: bool, message: String, resources: Resources, training: bool) -> void:
	if not _mission.finish(success, message):
		return
	stage_stopped.emit()
	if not training:
		_settle(resources, false)


func retry_settlement(mode: int, resources: Resources) -> void:
	if mode != Data.MODE_RESULT or practice_mode or not _mission.finished or not _mission.success:
		return
	if _progress.can_retry_settlement():
		_settle(resources, true)


func _settle(resources: Resources, retried: bool) -> void:
	if practice_mode:
		_progress.reset_result()
	else:
		_progress.calculate_and_record_result(
			selected_stage, _mission.success, resources.ufo_hull, resources.max_hull,
			_targets.get_target_count(), _targets.get_recovered_flags(),
			_targets.get_health_values(), _targets.get_max_health_values(),
			_flight.escape_cargo_integrity,
			{"fuel_ratio": resources.fuel / maxf(resources.fuel_capacity, 1.0), "field_contact": field_contact}
		)
	result_ready.emit(retried)


func result_hook() -> String:
	if practice_mode or not _mission.finished:
		return ""
	if not _mission.success:
		return "after_failure"
	return "after_clear" if _progress.last_settlement.get("status", "") == "paid" else ""


func fill_result(view: View, resources: Resources) -> void:
	var integrity := _flight.escape_cargo_integrity
	var count := _targets.get_target_count()
	var condition := _progress.get_average_cargo_condition(
		count, _targets.get_health_values(), _targets.get_max_health_values(), integrity)
	view.unlock_beams = _progress.last_unlocks.duplicate()
	view.stage_success = _mission.success
	view.result_rank = _progress.result_rank
	view.result_score = _progress.result_score
	view.result_perfect = _progress.result_perfect
	view.ufo_hull = resources.ufo_hull
	view.max_hull = resources.max_hull
	view.cargo_damage = (1.0 - condition) * 100.0
	view.escape_cargo_integrity = integrity
	view.phase_name = _flight.get_phase_name()
	view.failure_reason = _mission.failure_reason
	view.recovered_count = _mission.recovered_count
	view.target_count = count
	view.perfect_reasons = Rules.perfect_failure_reasons(_mission.success, _targets.target_states, integrity)
	view.tutorial_result = selected_stage == Tutorial.TUTORIAL_STAGE_INDEX and not _practice.training_mastered and not recovery_practice
	view.tutorial_missing.assign(_tutorial.missing_lessons() if view.tutorial_result else [])
