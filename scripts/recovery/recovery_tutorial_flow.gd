extends Node

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")

const PHASE_ENTRY := RecoveryData.PHASE_ENTRY
const PHASE_RECOVERY := RecoveryData.PHASE_RECOVERY
const TUTORIAL_STAGE_INDEX := 0
const SLOW_FIELD_INDEX := RecoveryData.SLOW_FIELD_INDEX
const RECOVERY_HINTS := ["1/5 · F 조준 → V 유지로 무게 확인","2/5 · 3 시계 + Space 짧게","3/5 · 2 반시계 + Space 짧게","4/5 · 1 위로 + Space로 운반","5/5 · 파란 회수구 · Space 놓고 대기"]
const LESSON_NAMES := ["무료 관찰", "시계 회전", "반시계 회전", "위로 운반", "안정 회수"]
const LESSON_BEAMS := [1, 3, 2, 1, 1]
var key_slots: Array = [1,2,3,4,5,0,6,7]
var rotation_start := 0.0

var stage_index := TUTORIAL_STAGE_INDEX
var phase := PHASE_ENTRY
var step := 0
var waiting := false
var hit_hold := 0.0
var active_hit_beam := -1
var lift_start_y := 0.0
var transport_start_x := 0.0
var transport_used := false
var slow_deployed := false
var slow_exposure := 0.0
var slow_sample: RecoveryTargetState
var slow_speed_start := 0.0
var slow_spin_start := 0.0
var sampled_target: RecoveryTargetState
var completed: Array[bool] = [false, false, false, false, false]
var _resumed_complete := false


func reset_for_stage(next_stage_index: int) -> void:
	stage_index = next_stage_index
	step = 0
	waiting = false
	hit_hold = 0.0
	active_hit_beam = -1
	transport_used = false
	slow_deployed = false
	slow_exposure = 0.0
	slow_sample = null
	sampled_target = null
	completed.fill(false)
	_resumed_complete = false


func enter_phase(next_stage_index: int, next_phase: int, wait_for_recovery := false) -> void:
	stage_index = next_stage_index
	phase = next_phase
	waiting = stage_index == TUTORIAL_STAGE_INDEX and (phase != PHASE_RECOVERY or wait_for_recovery)


func continue_from_wait() -> bool:
	if not waiting:
		return false
	waiting = false
	return true


func update_progress(delta: float, _beam_angle: float, hit_beam: int, state: RecoveryTargetState) -> void:
	if waiting or stage_index != TUTORIAL_STAGE_INDEX or phase != PHASE_RECOVERY:
		return
	if state == null or not state.is_available() or state.health <= 0.0:
		hit_hold = 0.0
		active_hit_beam = -1
		return
	if sampled_target != state:
		sampled_target = state
		transport_start_x = state.body.position.x
		transport_used = false
		active_hit_beam = -1
	# The prompt selects the next unfinished lesson; it is never a prerequisite
	# for credit. Sample each actual contact from its own starting pose so prior
	# drift, movement on another target, or another beam cannot complete a task.
	if active_hit_beam != hit_beam:
		active_hit_beam = hit_beam
		hit_hold = 0.0
		rotation_start = state.body.rotation
		lift_start_y = state.body.position.y
	if state.observed:
		completed[0] = true
	if hit_beam in [1, 2, 3]:
		hit_hold += maxf(0.0, delta)
		var turn := wrapf(state.body.rotation - rotation_start, -PI, PI)
		if hit_beam == 3 and hit_hold >= 0.1 and turn >= deg_to_rad(4.0):
			completed[1] = true
		elif hit_beam == 2 and hit_hold >= 0.1 and turn <= -deg_to_rad(4.0):
			completed[2] = true
		elif hit_beam == 1 and hit_hold >= 0.2 and lift_start_y - state.body.position.y >= 20.0:
			completed[3] = true
	else:
		hit_hold = 0.0
	_select_next_lesson()


func _select_next_lesson() -> void:
	step = completed.find(false)
	if step < 0:
		step = 4



func get_hint() -> String:
	if stage_index != TUTORIAL_STAGE_INDEX:
		return ""
	if waiting:
		if phase == PHASE_RECOVERY:
			return "Enter로 실습 시작 · F 조준 → V 무료 관찰"
		return "Enter로 출발 · W/A/S/D 이동"
	if phase != PHASE_RECOVERY:
		return "W/A/S/D 이동" if phase==PHASE_ENTRY else "W/A/S/D로 장애물을 피하세요"
	var hints := [
		"1/5 · F 조준 → V 유지로 무게 확인",
		"2/5 · %d 시계 + Space 짧게" % (key_slots.find(3)+1),
		"3/5 · %d 반시계 + Space 짧게" % (key_slots.find(2)+1),
		"4/5 · %d 위로 + Space로 운반" % (key_slots.find(1)+1),
		"5/5 · 파란 회수구 · Space 놓고 대기"]
	return hints[clampi(step,0,hints.size()-1)]


func notify_field_deployed(kind: int) -> void:
	if kind == SLOW_FIELD_INDEX:
		slow_deployed = true
		slow_exposure = 0.0
		slow_sample = null


func observe_field_slowdown(_state: RecoveryTargetState, _delta: float, _speed_before: float, _spin_before: float) -> void:
	pass


func missing_lessons() -> Array[String]:
	var missing: Array[String] = []
	for i in range(completed.size()):
		if not completed[i]:
			missing.append(LESSON_NAMES[i])
	return missing


func lesson_beam() -> int:
	return LESSON_BEAMS[clampi(step, 0, LESSON_BEAMS.size() - 1)]


func earned_all_this_attempt() -> bool:
	# A failed 5/5 retry must still recover cargo safely. A newly completed
	# checklist can finish without repeating a previously credited capture.
	return not _resumed_complete and not completed.has(false)


func resume_lessons(checkpoint: Array[bool]) -> void:
	completed.assign(checkpoint)
	_resumed_complete = not completed.has(false)
	sampled_target = null
	active_hit_beam = -1
	hit_hold = 0.0
	_select_next_lesson()
