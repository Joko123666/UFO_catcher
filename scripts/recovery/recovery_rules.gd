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


static func phase_safe_half_width(stage_index: int, is_escape_phase: bool) -> float:
	var width := 310.0 - float(stage_index) * 28.0
	if is_escape_phase:
		width -= 30.0
	return clampf(width, 190.0, 330.0)


static func corridor_danger(ufo_x: float, center: float, safe_half_width: float, play_width: float) -> float:
	var distance := absf(ufo_x - center)
	var danger_width := maxf(1.0, play_width * 0.5 - safe_half_width)
	return clampf((distance - safe_half_width) / danger_width, 0.0, 1.0)


static func update_entry_observation(
	current: float,
	danger: float,
	gain_per_second: float,
	decay_per_second: float,
	delta: float
) -> float:
	return clampf(
		current + danger * gain_per_second * delta - (1.0 - danger) * decay_per_second * delta,
		0.0,
		100.0
	)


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
