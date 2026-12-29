extends RefCounted

# Reviewed additions to the original campaign fixture, keyed by save ID.
# Each row contains the atlas index, location, hint and optional prop slots.
const REGIONS := {
	"tutorial": [0, "솔빛 계곡", "착지 완충", []],
	"ranch": [1, "설산 목장", "회전대 아래 미끄럼 방지", []],
	"resort": [2, "산호만 리조트", "양쪽 벨트가 중앙으로", []],
	"horizontal_intro": [3, "야간 부두", "부두 옆 탄성 발판", [["cone",760]]],
	"horizontal_wind": [4, "자동 분류 창고", "첫 회수 후 좌측 이송", [["cone",605],["bottle",930]]],
	"transport_combo": [5, "풍차 농장", "주기적으로 부는 바람", [["bottle",590],["wheel",965]]],
	"screen_lift_intro": [6, "고층 공사장", "경사대 아래 탄성 발판", [["cone",700],["wheel",980]]],
	"screen_lift_practice": [7, "제강 작업장", "첫 회수 후 차단판 아래 이송", [["barricade",180],["bottle",1250]]],
	"observatory": [8, "은하 관측소", "두 받침 아래 중앙 이송", [["wheel",525],["barricade",935],["bottle",683]]],
	"slow_intro": [9, "빙하 풍동", "감속장으로 횡풍 약화", [["bottle",680],["cone",925]]],
	"relay": [10, "사막 중계소", "첫 회수 후 돌풍 주의", [["barricade",672],["wheel",916]]],
	"anti_intro": [11, "중력 연구소", "반중력장으로 상승대 가동", [["wheel",435],["bottle",697],["cone",976]]],
	"anti_practice": [12, "달 채석장", "반중력장으로 우측 이송", [["barricade",640],["cone",962],["bottle",533]]],
	"anti_combo": [13, "궤도 농장", "감속 풍동 · 반중력 상승대", [["bottle",681],["wheel",780],["barricade",960]]],
	"anti_advanced": [14, "황혼 전초기지", "첫 회수 후 풍향 반전", [["cone",490],["barricade",690],["bottle",856],["wheel",1190]]],
}

const AIRFLOW := {
	"transport_combo":"breeze", "slow_intro":"valve", "relay":"gust",
	"anti_combo":"valve", "anti_advanced":"reverse",
}

# Device, center, dimensions, belt speed, gated by first recovery.
const DEVICES := {
	"tutorial": [["pad",550,979,440,42]],
	"ranch": [["grip",530,973,240,54]],
	"resort": [["belt",380,978,196,44,65],["belt",780,978,196,44,-65]],
	"horizontal_intro": [["spring",1120,959,210,82]],
	"horizontal_wind": [["belt",826,989,150,22,-13,true]],
	"transport_combo": [["grip",315,971,158,58]],
	"screen_lift_intro": [["spring",540,968,232,64]],
	"screen_lift_practice": [["belt",1040,988,194,24,-24,true]],
	"observatory": [["belt",333,967,276,66,63],["belt",752,977,282,46,-58]],
	"slow_intro": [["pad",555,979,170,42]],
	"relay": [["grip",517,965,174,70]],
	"anti_advanced": [["belt",173,972,110,56,57],["belt",1281,972,82,56,-57]],
}

static func apply_to(stage: Dictionary) -> void:
	var row: Array = REGIONS[stage.id]
	stage.region = row[0]
	stage.location = row[1]
	stage.terrain_hint = row[2]
	if not row[3].is_empty():
		stage.props = []
		for prop in row[3]:
			stage.props.append({"kind": prop[0], "x": prop[1]})
	if AIRFLOW.has(stage.id):
		stage.winds[0].airflow = AIRFLOW[stage.id]
	match stage.id:
		"anti_intro", "anti_combo": stage.obstacles.back().device = "lift"
		"anti_practice": stage.obstacles.back().device = "drive"
	var labels := {"grip":"미끄럼 방지대", "belt":"이송대", "pad":"완충대", "spring":"탄성대"}
	for spec in DEVICES.get(stage.id, []):
		var device := {"device":spec[0], "pos":Vector2(spec[1],spec[2]), "size":Vector2(spec[3],spec[4]),
			"label":labels[spec[0]], "damage_scale":0.0}
		if spec.size() > 5: device.speed = spec[5]
		if spec.size() > 6: device.after_first = spec[6]
		stage.obstacles.append(device)
