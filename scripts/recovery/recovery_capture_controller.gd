extends Node

signal capture_completed(index: int)

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const MassProfile := preload("res://scripts/recovery/recovery_mass_profile.gd")

const RECOVERY_STABLE_DURATION := RecoveryData.RECOVERY_STABLE_DURATION
const RECOVERY_MAX_LINEAR_SPEED := RecoveryData.RECOVERY_MAX_LINEAR_SPEED
const RECOVERY_MAX_ANGULAR_SPEED := RecoveryData.RECOVERY_MAX_ANGULAR_SPEED
const RECOVERY_ATTRACT_MARGIN := RecoveryData.RECOVERY_ATTRACT_MARGIN
const RECOVERY_ATTRACT_FORCE := RecoveryData.RECOVERY_ATTRACT_FORCE
const RECOVERY_ATTRACT_MAX_SPEED := RecoveryData.RECOVERY_ATTRACT_MAX_SPEED
const RECOVERY_ATTRACT_DAMPING := RecoveryData.RECOVERY_ATTRACT_DAMPING
const RECOVERY_ZONE_OFFSET := RecoveryData.RECOVERY_ZONE_OFFSET
const RECOVERY_ZONE_SIZE := RecoveryData.RECOVERY_ZONE_SIZE

var ufo: Node2D
var target_states: Array[RecoveryTargetState] = []
var collision_controller: Node2D
var force_controller: Node2D
var recover_hold := 0.0
var stable_hold := 0.0
var completion_pending := false
var available_beams: Array = range(8)
var candidate_index := -1
var intake_status := ""
var capture_hint := "광선으로 파란 회수구에 운반"
var capture_detail := "파란 범위에서 Space 놓기 · 자동 흡인 후 안정 회수"
var approach_brake: Dictionary = {}
var visibility_query: Callable
var slow_recovery_target := -1
var wind_lift_target := -1

func clear_wind_lift() -> void:
	wind_lift_target = -1

func start_wind_lift(index: int) -> void:
	clear_wind_lift()
	if index < 0 or index >= target_states.size(): return
	var state: RecoveryTargetState = target_states[index]
	if state.is_available() and state.health > 0 and not state.body.freeze and state.body.global_position.y > get_recovery_zone_rect().get_center().y + 300:
		wind_lift_target = index

func get_wind_lift_hint(index: int) -> String:
	# Visible advice only: no additional force, support time or field changes.
	if wind_lift_target < 0: return ""
	if index != wind_lift_target or index >= target_states.size():
		clear_wind_lift(); return ""
	var state: RecoveryTargetState = target_states[index]
	if not state.is_available() or state.health <= 0 or state.body.freeze:
		clear_wind_lift(); return ""
	if state.body.global_position.y <= get_recovery_zone_rect().get_center().y + 300:
		clear_wind_lift(); return ""
	return "높이 확보 · Space 유지"


func setup(next_ufo: Node2D, next_target_states: Array[RecoveryTargetState], next_collision_controller: Node2D, next_force_controller: Node2D) -> void:
	ufo = next_ufo
	target_states = next_target_states
	collision_controller = next_collision_controller
	force_controller = next_force_controller


func reset_progress() -> void:
	candidate_index = -1
	intake_status = ""
	capture_hint = "광선으로 파란 회수구에 운반"
	capture_detail = "파란 범위에서 Space 놓기 · 자동 흡인 후 안정 회수"
	recover_hold = 0.0
	stable_hold = 0.0
	completion_pending = false


# Advice only. No force, capture limit, support timer or field activation changes.
# Intake's lateral brake already handles horizontal motion in its clear lane;
# only remaining spin or fast lateral motion outside that lane merits a field.
func get_selective_slowdown_hint(index: int, already_slowed := false, controlled_transfer := false) -> String:
	if not available_beams.has(6): return ""
	if index < 0 or index >= target_states.size(): return ""
	var state: RecoveryTargetState = target_states[index]
	if not state.is_available() or state.health <= 0 or state.body.freeze: return ""
	var body := state.body
	var bounds: Rect2 = collision_controller.get_target_world_bounds(index)
	var safe_in_intake := get_recovery_zone_rect().encloses(bounds) and body.linear_velocity.length() <= RECOVERY_MAX_LINEAR_SPEED and absf(body.angular_velocity) <= RECOVERY_MAX_ANGULAR_SPEED
	if safe_in_intake: return ""
	var goal := get_recovery_zone_rect().get_center()
	# Offer a field before intake assistance has already solved the drift.
	if body.global_position.distance_to(goal) >= 800: return ""
	if already_slowed: return "감속 중 · 상승으로 운반"
	# Ground transfers already brake on release. Wind preparation has its own cue.
	if bounds.end.y >= force_controller.ground_y - 10.0:
		return "Space 놓고 좌우 제동" if absf(body.linear_velocity.x) >= 110 else ""
	if absf(body.angular_velocity) >= 1.2: return "회전 흔들림 · 7 → Space 제동"
	# The silhouette can enter suction before the center reaches the brake
	# lane. Inward motion during this handoff isn't uncontrolled drift.
	var moving_inward := (goal.x - body.global_position.x) * body.linear_velocity.x > 0
	var entering := candidate_index == index and moving_inward
	var automatic_braking := entering or get_approach_rect().has_point(body.global_position)
	if automatic_braking and visibility_query.is_valid():
		automatic_braking = visibility_query.call(goal, body.global_position)
	if absf(body.linear_velocity.x) >= 110 and not automatic_braking and not (controlled_transfer and moving_inward):
		return "좌우 흔들림 · 7 → Space 제동"
	return ""


func get_field_approach_detail(index: int, selective := false) -> String:
	if not available_beams.has(6): return ""
	if index < 0 or index >= target_states.size(): return ""
	var state: RecoveryTargetState = target_states[index]
	if not state.is_available() or state.health <= 0: return ""
	var zone := get_recovery_zone_rect()
	if state.body.global_position.distance_to(zone.get_center()) >= 300 or zone.encloses(collision_controller.get_target_world_bounds(index)): return ""
	return "자동 감속 구간 · 흔들릴 때만 7" if selective else "흔들리면 7 → Space 제동 · 정렬 후 운반"


func get_slowdown_setup_hint(index: int) -> String:
	# Absence of an instantaneous drift cue is not proof of stable cargo.
	# Keep deliberate preparation for a tilted approach; cancel only when a
	# clear automatic lane handles it, or altitude must be recovered first.
	if index < 0 or index >= target_states.size(): return ""
	var state: RecoveryTargetState = target_states[index]
	if not state.is_available() or state.health <= 0 or state.body.freeze: return ""
	var body := state.body
	var goal := get_recovery_zone_rect().get_center()
	if body.global_position.y > goal.y + 430:
		return "상승 먼저 · 감속은 가까이서"
	var automatic := get_approach_rect().has_point(body.global_position)
	if automatic and visibility_query.is_valid(): automatic = visibility_query.call(goal,body.global_position)
	if automatic and absf(wrapf(body.rotation,-PI,PI)) < deg_to_rad(25) and absf(body.angular_velocity) < 1.2 and body.linear_velocity.y <= RECOVERY_MAX_LINEAR_SPEED:
		return "설치 생략 · 운반 계속"
	return "Space 한 번 · 흔들림 제동"


func clear_slow_recovery() -> void:
	slow_recovery_target = -1


func start_slow_recovery(index: int) -> void:
	clear_slow_recovery()
	if get_slowdown_setup_hint(index).begins_with("상승 먼저"):
		# Cancelling on a resting load does not require altitude recovery.
		var body: RigidBody2D = target_states[index].body
		if body.linear_velocity.length() <= 40 and collision_controller.get_target_world_bounds(index).end.y >= force_controller.ground_y - 10.0:
			return
		slow_recovery_target = index


func get_slow_recovery_hint(index: int) -> String:
	# Presentation only. Remember why installation was cancelled until altitude
	# is actually recovered; predicted lateral travel is not recovered height.
	if slow_recovery_target < 0: return ""
	if index != slow_recovery_target or index >= target_states.size():
		clear_slow_recovery(); return ""
	var state: RecoveryTargetState = target_states[index]
	if not state.is_available() or state.health <= 0 or state.body.freeze:
		clear_slow_recovery(); return ""
	if state.body.global_position.y <= get_recovery_zone_rect().get_center().y + 350:
		clear_slow_recovery(); return ""
	return "상승 복구 · Space 유지"


func get_center_lift_hint(index: int) -> String:
	# Check this cargo's clear lane each frame, including after a delivery.
	if index < 0 or index >= target_states.size(): return ""
	var state: RecoveryTargetState = target_states[index]
	if not state.is_available() or state.health <= 0 or state.body.freeze: return ""
	var zone := get_recovery_zone_rect()
	var pos := state.body.global_position
	if pos.y <= zone.get_center().y + 350 or pos.x < zone.position.x or pos.x > zone.end.x: return ""
	if visibility_query.is_valid() and not visibility_query.call(zone.get_center(), pos): return ""
	return "중앙 정렬 · 상승 복구 · Space 유지"


func get_antigravity_hint(index: int, supported := false) -> String:
	if not available_beams.has(7) or index<0 or index>=target_states.size(): return ""
	var state: RecoveryTargetState=target_states[index]
	if not state.is_available() or state.health<=0 or state.body.freeze: return ""
	var body:=state.body
	var height:=body.global_position.y-get_recovery_zone_rect().get_center().y
	if height<=200 or height>=430 or absf(body.rotation)<=deg_to_rad(25): return ""
	return "반중력 중 · 회전 후 운반" if supported else "회전 준비 · 8 → Space 낙하 완화"


func update_recovery(delta: float) -> void:
	apply_approach_brake(delta)
	check_recovery(find_candidate(), delta)


func get_approach_rect() -> Rect2:
	if approach_brake.is_empty(): return Rect2()
	var zone := get_recovery_zone_rect()
	var margin := float(approach_brake.margin)
	return Rect2(zone.position - Vector2(margin, 0), zone.size + Vector2(margin * 2, float(approach_brake.depth)))


func apply_approach_brake(delta: float) -> void:
	if approach_brake.is_empty() or delta <= 0.0: return
	var approach := get_approach_rect()
	for state: RecoveryTargetState in target_states:
		if not state.is_available() or state.health <= 0.0 or state.body.freeze: continue
		var body := state.body
		if not approach.has_point(body.global_position): continue
		if visibility_query.is_valid() and not visibility_query.call(get_recovery_zone_rect().get_center(), body.global_position): continue
		# The visible intake approach lane brakes horizontal drift only. It does
		# not lift, steer, teleport or relax the full-body stable capture test.
		var acceleration := clampf(-body.linear_velocity.x * minf(float(approach_brake.strength), 1.0 / delta),
			-float(approach_brake.max_acceleration), float(approach_brake.max_acceleration))
		body.apply_central_force(Vector2(acceleration * body.mass, 0.0))


func find_candidate() -> int:
	var zone := get_recovery_zone_rect()
	var attract := get_recovery_attract_rect(zone)
	# Keep the active object until it leaves the intake influence. Inspection
	# selection and beam hits never interrupt its suction or stability timer.
	if _is_candidate(candidate_index, attract):
		return candidate_index
	var best := -1
	var best_score := INF
	for index in range(target_states.size()):
		if not _is_candidate(index, attract):
			continue
		var bounds: Rect2 = collision_controller.get_target_world_bounds(index)
		var score := bounds.get_center().distance_squared_to(zone.get_center())
		if not zone.encloses(bounds):
			score += 1000000.0
		if score < best_score:
			best = index
			best_score = score
	return best


func _is_candidate(index: int, attract: Rect2) -> bool:
	if index < 0 or index >= target_states.size():
		return false
	var state: RecoveryTargetState = target_states[index]
	return state.is_available() and state.health > 0.0 and attract.intersects(collision_controller.get_target_world_bounds(index))


func check_recovery(selected_index: int, delta: float) -> void:
	if completion_pending:
		return
	if candidate_index != selected_index:
		reset_progress()
		candidate_index = selected_index
	if selected_index < 0 or selected_index >= target_states.size():
		reset_progress()
		return

	var state: RecoveryTargetState = target_states[selected_index]
	if not state.is_available() or state.health <= 0.0:
		reset_progress()
		return

	var zone_rect := get_recovery_zone_rect()
	var target_bounds: Rect2 = collision_controller.get_target_world_bounds(selected_index)
	var attract_rect := get_recovery_attract_rect(zone_rect)
	if not attract_rect.intersects(target_bounds):
		reset_progress()
		return

	apply_recovery_suction(state.body, zone_rect, target_bounds, delta)
	var centered_ratio := clampf(
		1.0 - target_bounds.get_center().distance_to(zone_rect.get_center()) / maxf(attract_rect.size.x, attract_rect.size.y),
		0.0,
		1.0
	)
	var stable_in_zone := (
		zone_rect.encloses(target_bounds)
		and state.body.linear_velocity.length() <= RECOVERY_MAX_LINEAR_SPEED
		and absf(state.body.angular_velocity) <= RECOVERY_MAX_ANGULAR_SPEED
	)
	if not zone_rect.encloses(target_bounds):
		var shift := zone_rect.get_center() - target_bounds.get_center()
		intake_status = "흡인 중"
		capture_hint = "Space 놓고 자동 흡인"
		var direction_hint := "위로 운반" if shift.y < 0 else "상승 멈추기"
		if absf(shift.x) > absf(shift.y):
			direction_hint = ("좌로 운반" if shift.x < 0 else "우로 운반") if available_beams.has(4) else "회전·위로로 방향 조정"
		capture_detail = "흡인이 약하면 %s · 대상 전체를 안쪽으로" % direction_hint
		if target_bounds.size.x > zone_rect.size.x or target_bounds.size.y > zone_rect.size.y:
			intake_status = "회전 필요"
			capture_hint = "회전으로 자세 조정"
			capture_detail = "팔 끝까지 회수구에 넣기 · "+("감속장으로 흔들림 제동" if available_beams.has(6) else "짧게 회전한 뒤 광선 놓기")
	elif state.body.linear_velocity.length() > RECOVERY_MAX_LINEAR_SPEED:
		intake_status = "감속 중"
		capture_hint = "감속 필요 · Space 놓고 흡인 유지"
		capture_detail = "흔들림이 계속되면 7 → Space 한 번 설치" if available_beams.has(6) else "광선을 놓고 자동 흡인·제동 기다리기"
	elif absf(state.body.angular_velocity) > RECOVERY_MAX_ANGULAR_SPEED:
		intake_status = "감속 중"
		capture_hint = "회전 감속 · 7 감속장 설치" if available_beams.has(6) else "회전 제동 · Space 놓고 대기"
		capture_detail = "7 → Space 한 번 · 설치 후 기다리세요" if available_beams.has(6) else "회전광선을 놓고 제동을 기다리세요"
	if stable_in_zone:
		intake_status = "안정"
		stable_hold = clampf(stable_hold + delta, 0.0, RECOVERY_STABLE_DURATION)
		capture_hint = "회수 중 · Space 놓고 대기 %.0f%%" % (stable_hold / RECOVERY_STABLE_DURATION * 100.0)
		capture_detail = "대상 전체가 안쪽에서 %.2f초 안정되면 완료" % RECOVERY_STABLE_DURATION
	else:
		stable_hold = maxf(0.0, stable_hold - delta * 0.75)
	capture_hint = "대상 %d · %s" % [selected_index + 1, capture_hint]

	var stable_ratio := stable_hold / RECOVERY_STABLE_DURATION
	recover_hold = maxf(centered_ratio * 0.45, stable_ratio)
	if stable_hold >= RECOVERY_STABLE_DURATION:
		completion_pending = true
		capture_completed.emit(selected_index)


func apply_recovery_suction(target_body: RigidBody2D, zone_rect: Rect2, target_bounds: Rect2, delta: float) -> void:
	var zone_center := zone_rect.get_center()
	# Capture encloses the actual collision silhouette. Asymmetric cargo's origin
	# can be well inside the zone while its base remains outside indefinitely.
	# Aim the silhouette's center; apply the force at COM to preserve its angle.
	var to_center := zone_center - target_bounds.get_center()
	var distance := maxf(1.0, to_center.length())
	var pull_ratio := clampf(
		1.0 - distance / maxf(zone_rect.size.x + RECOVERY_ATTRACT_MARGIN, zone_rect.size.y + RECOVERY_ATTRACT_MARGIN),
		0.18,
		1.0
	)
	var pull_force := to_center.normalized() * RECOVERY_ATTRACT_FORCE * pull_ratio * target_body.mass
	var center_offset := MassProfile.world_center(target_body) - target_body.global_position
	force_controller.apply_speed_limited_force(target_body, pull_force, RECOVERY_ATTRACT_MAX_SPEED, delta, center_offset)
	target_body.linear_velocity *= pow(RECOVERY_ATTRACT_DAMPING, delta * 60.0)
	target_body.angular_velocity *= pow(0.94, delta * 60.0)


func get_recovery_zone_rect() -> Rect2:
	if ufo == null:
		return Rect2(Vector2.ZERO, RECOVERY_ZONE_SIZE)
	return Rect2(ufo.global_position + RECOVERY_ZONE_OFFSET, RECOVERY_ZONE_SIZE)


func get_recovery_attract_rect(zone_rect: Rect2) -> Rect2:
	return zone_rect.grow(RECOVERY_ATTRACT_MARGIN)


func get_recovery_module_rect(zone_rect: Rect2) -> Rect2:
	var module_width := clampf(zone_rect.size.x * 1.7, 270.0, 360.0)
	var module_size := Vector2(module_width, module_width)
	return Rect2(zone_rect.get_center() - module_size * 0.5 + Vector2(0.0, 5.0), module_size)
