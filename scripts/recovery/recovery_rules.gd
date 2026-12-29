extends RefCounted

const FAILURE_FUEL := "실패: 연료가 소진되었습니다. R로 다시 시작할 수 있습니다."
const FAILURE_HULL := "실패: UFO 선체가 파손되었습니다. R로 다시 시작할 수 있습니다."
const FAILURE_TARGET_DESTROYED := "실패: 회수 대상이 파괴되었습니다. R로 다시 시작할 수 있습니다."
const FAILURE_TARGET_LOST := "실패: 회수 대상을 놓쳤습니다. R로 다시 시작할 수 있습니다."

const SCORE_HULL_WEIGHT := 35.0
const SCORE_CARGO_WEIGHT := 65.0
const RANK_THREE_THRESHOLD := 84
const RANK_TWO_THRESHOLD := 58
const PERFECT_HEALTH_EPSILON := 0.01
const PERFECT_ESCAPE_INTEGRITY := 99.0


static func stage_corridor_center(stage_index: int, play_width: float) -> float:
	var offset := (float(stage_index) - 1.5) * 52.0
	return clampf(play_width * 0.5 + offset, 260.0, play_width - 260.0)


static func find_failure_reason(
	fuel: float,
	ufo_hull: float,
	target_healths: Array[float],
	target_recovered: Array[bool],
	target_positions: Array[Vector2],
	target_position_valid: Array[bool],
	lost_target_y: float
) -> String:
	if fuel <= 0.0:
		return FAILURE_FUEL
	if ufo_hull <= 0.0:
		return FAILURE_HULL

	for i in range(target_healths.size()):
		if _is_recovered(target_recovered, i):
			continue
		if target_healths[i] <= 0.0:
			return FAILURE_TARGET_DESTROYED

	for i in range(target_positions.size()):
		if _is_recovered(target_recovered, i):
			continue
		if i < target_position_valid.size() and target_position_valid[i] and target_positions[i].y > lost_target_y:
			return FAILURE_TARGET_LOST

	return ""


static func average_cargo_condition(
	target_count: int,
	target_healths: Array[float],
	target_max_healths: Array[float],
	escape_cargo_integrity: float
) -> float:
	if target_count <= 0:
		return 1.0

	var total_condition := 0.0
	for i in range(target_count):
		if i >= target_healths.size() or i >= target_max_healths.size() or target_max_healths[i] <= 0.0:
			continue
		total_condition += clampf(target_healths[i] / target_max_healths[i], 0.0, 1.0)
	var recovery_condition := total_condition / float(target_count)
	return recovery_condition * clampf(escape_cargo_integrity / 100.0, 0.0, 1.0)


static func is_perfect_recovery(
	stage_success: bool,
	target_count: int,
	target_recovered: Array[bool],
	target_healths: Array[float],
	target_max_healths: Array[float],
	escape_cargo_integrity: float
) -> bool:
	if not stage_success:
		return false

	for i in range(target_count):
		if not _is_recovered(target_recovered, i):
			return false
		if i >= target_healths.size() or i >= target_max_healths.size():
			return false
		if target_healths[i] < target_max_healths[i] - PERFECT_HEALTH_EPSILON:
			return false
	return escape_cargo_integrity >= PERFECT_ESCAPE_INTEGRITY


static func calculate_result(
	stage_success: bool,
	ufo_hull: float,
	ufo_max_hull: float,
	target_count: int,
	target_recovered: Array[bool],
	target_healths: Array[float],
	target_max_healths: Array[float],
	escape_cargo_integrity: float
) -> Dictionary:
	if not stage_success:
		return {"score": 0, "rank": 0, "perfect": false}

	var hull_condition := clampf(ufo_hull / maxf(ufo_max_hull, 1.0), 0.0, 1.0)
	var cargo_condition := average_cargo_condition(
		target_count,
		target_healths,
		target_max_healths,
		escape_cargo_integrity
	)
	var score := int(round(hull_condition * SCORE_HULL_WEIGHT + cargo_condition * SCORE_CARGO_WEIGHT))
	var rank := 1
	if score >= RANK_THREE_THRESHOLD:
		rank = 3
	elif score >= RANK_TWO_THRESHOLD:
		rank = 2
	var perfect := is_perfect_recovery(
		stage_success,
		target_count,
		target_recovered,
		target_healths,
		target_max_healths,
		escape_cargo_integrity
	)
	return {"score": score, "rank": rank, "perfect": perfect}


static func _is_recovered(target_recovered: Array[bool], index: int) -> bool:
	return index >= 0 and index < target_recovered.size() and target_recovered[index]


static func damage_percent_text(percent: float) -> String:
	if percent > 0.0 and percent < 0.05:
		return "0.1% 미만"
	return "%.1f%%" % maxf(0.0, percent)


static func perfect_failure_reasons(success: bool, states: Array, escape_integrity: float) -> Array[String]:
	var reasons: Array[String] = []
	if not success:
		reasons.append("임무 미완료")
	for i in range(states.size()):
		var state = states[i]
		if not state.recovered:
			reasons.append("대상 %d 미회수" % (i + 1))
		if state.health < state.max_health - PERFECT_HEALTH_EPSILON:
			var source := " · ".join(state.damage_sources) if not state.damage_sources.is_empty() else "대상 손상"
			reasons.append("대상 %d 손상 %s (%s)" % [i + 1, damage_percent_text((1.0 - state.health / state.max_health) * 100.0), source])
	if escape_integrity < PERFECT_ESCAPE_INTEGRITY:
		# Floor here so a value just below 99 never appears to satisfy the threshold.
		reasons.append("이탈 보존율 %.2f%% < 99%% (장애물 충돌)" % (floorf(escape_integrity * 100.0) / 100.0))
	return reasons
