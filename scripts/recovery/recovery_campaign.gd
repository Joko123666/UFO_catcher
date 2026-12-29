extends RefCounted

# Stable IDs preserve saves; display numbers are one-based.
const RETIRED_RECENT := {"island":"tutorial","slow_practice":"relay"}
const BONUS_ALIASES := {"tutorial":["island"],"relay":["slow_practice"]}
const STAGES := [
	{
		"id": "tutorial",
		"region": 0, "location": "솔빛 계곡", "terrain_hint": "착지 완충",
		"growth": {"recommended": ["beam_1_effect", "ship_fuel"]},
		"title": "스테이지 1 - 첫 회수",
		"summary": "관찰·양방향 회전·위로·안정 회수",
		"mission": "F·V 이후 입력 해제와 Space 놓기",
		"briefing_hint": "F 조준 · 회전 → 위로 → Space 놓고 회수",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3],
		"required_beams": [1, 2, 3],
		"reward_value": 240,
		"first_clear_bonus": 80,
		"target_types": [28],
		"target_masses": [1.2],
		"target_spawns": [Vector2(550, 916)],
		"target_angles": [0.0],
		"obstacle_level": 0,
		"obstacles": [
			{"pos": Vector2(550, 979), "size": Vector2(440, 42), "label": "완충대", "damage_scale": 0.0, "device": "pad"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 120.0,
		"route_offset": 0.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"repeat_rate": 0.65,
	},
	{
		"id": "ranch",
		"region": 1, "location": "설산 목장", "terrain_hint": "회전대 아래 미끄럼 방지",
		"growth": {"recommended": ["beam_1_efficiency", "beam_3_effect"]},
		"title": "스테이지 2 - 기울어진 화물",
		"summary": "자세에 따른 위로 힘의 방향",
		"mission": "짧은 회전·짧은 발사·놓고 확인",
		"briefing_hint": "F 조준 · {ccw} 반시계 · Space 짧게",
		"briefing_followup": "뚜껑이 위로 향하면 {up} · Space",
		"turntable": true,
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3],
		"required_beams": [1, 2, 3],
		"reward_value": 260,
		"first_clear_bonus": 100,
		"target_types": [16],
		"target_masses": [1.8],
		"target_spawns": [Vector2(530, 865)],
		"target_angles": [PI * 13.5 / 180.0],
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"obstacle_level": 0,
		"obstacles": [
			{"pos": Vector2(530, 973), "size": Vector2(240, 54), "label": "미끄럼 방지대", "damage_scale": 0.0, "device": "grip"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 120.0,
		"route_offset": 0.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"repeat_rate": 0.65,
	},
	{
		"id": "resort",
		"region": 2, "location": "산호만 리조트", "terrain_hint": "양쪽 벨트가 중앙으로",
		"growth": {"recommended": ["beam_4_effect", "beam_5_effect"], "unlocks": [4, 5], "unlock_hint": "방향 운반 완료", "global_cap": 2},
		"title": "스테이지 3 - 방향 운반",
		"summary": "미리 자세를 만들고 짧게 운반",
		"mission": "기본 3종으로 처음부터 회수까지",
		"briefing_hint": "세탁기 윗면을 수평으로",
		"briefing_followup": "짧게 회전 → {up} 위로",
		"turntable": true,
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3],
		"required_beams": [1, 2, 3],
		"reward_value": 340,
		"first_clear_bonus": 160,
		"target_types": [19],
		"target_masses": [2.4],
		"target_spawns": [Vector2(580, 865)],
		"target_angles": [PI * -11.0 / 180.0],
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"obstacle_level": 0,
		"obstacles": [
			{"pos": Vector2(380, 978), "size": Vector2(196, 44), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": 65},
			{"pos": Vector2(780, 978), "size": Vector2(196, 44), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": -65}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 135.0,
		"route_offset": 0.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"repeat_rate": 0.65,
	},
	{
		"id": "horizontal_intro",
		"region": 3, "location": "야간 부두", "terrain_hint": "부두 옆 탄성 발판",
		"props": [{"kind": "cone", "x": 760}],
		"growth": {"recommended": ["beam_4_effect", "beam_5_effect"], "trains": [4, 5]},
		"title": "스테이지 4 - 좌우 화물장",
		"summary": "상자·표지판으로 좌우 운반",
		"mission": "상자는 우로 · 표지판은 좌로",
		"briefing_hint": "먼저 상자를 오른쪽으로",
		"briefing_followup": "{right} 우로 · Space 짧게 → {up} 위로",
		"briefing_tools": [4, 5],
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5],
		"required_beams": [1, 2, 3, 4, 5],
		"reward_value": 360,
		"first_clear_bonus": 180,
		"target_types": [28, 23],
		"target_masses": [2.4, 2.4],
		"target_spawns": [Vector2(388, 588), Vector2(935, 950)],
		"target_angles": [0.0, 0.0],
		"obstacle_level": 0,
		"obstacles": [
			{"pos":Vector2(480, 812), "size":Vector2(340, 376), "label":"운반대", "damage_scale":0.0, "loading_dock":true},
			{"pos":Vector2(638, 589), "size":Vector2(24, 70), "label":"완충 난간", "damage_scale":0.0, "dock_rail":true},
			{"pos": Vector2(1120, 959), "size": Vector2(210, 82), "label": "탄성대", "damage_scale": 0.0, "device": "spring"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 190.0,
		"route_offset": 0.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"introduces_beams": [4, 5],
		"repeat_rate": 0.65,
	},
	{
		"id": "horizontal_wind",
		"region": 4, "location": "자동 분류 창고", "terrain_hint": "첫 회수 후 좌측 이송",
		"props": [{"kind": "cone", "x": 605}, {"kind": "bottle", "x": 930}],
		"growth": {"recommended": ["beam_1_effect", "beam_1_efficiency"], "trains": [4, 5]},
		"title": "스테이지 5 - 분류 창고",
		"summary": "다른 질량의 대상과 Tab 선택",
		"mission": "한 대상씩 관찰·운반·안정화",
		"briefing_hint": "가벼운 대상은 S · 낮은 출력",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5],
		"required_beams": [1, 2, 3, 4, 5],
		"reward_value": 440,
		"first_clear_bonus": 200,
		"target_types": [29, 32],
		"target_masses": [2.4, 1.2],
		"target_spawns": [Vector2(460, 942), Vector2(820, 926)],
		"target_angles": [0.0, 0.0],
		"obstacle_level": 1,
		"obstacles": [
			{"pos": Vector2(720, 976), "size": Vector2(60, 48), "label": "낮은 벽", "damage_scale": 0.25},
			{"pos": Vector2(826, 989), "size": Vector2(150, 22), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": -13, "after_first": true}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 180.0,
		"route_offset": 0.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"repeat_rate": 0.65,
	},
	{
		"id": "transport_combo",
		"region": 5, "location": "풍차 농장", "terrain_hint": "주기적으로 부는 바람",
		"props": [{"kind": "bottle", "x": 590}, {"kind": "wheel", "x": 965}],
		"growth": {"recommended": ["beam_0_effect", "beam_0_efficiency"], "unlocks": [0], "unlock_hint": "운반 조합 완료", "global_cap": 3, "trains": [4, 5]},
		"title": "스테이지 6 - 바람 농장",
		"summary": "허수아비·건초의 형태와 바람",
		"mission": "위험 진입 전 경로 선택·전환",
		"briefing_hint": "허수아비는 세워서 · 바람 전에 높이 확보",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5],
		"required_beams": [1, 2, 3, 4, 5],
		"reward_value": 520,
		"first_clear_bonus": 240,
		"target_types": [17, 20],
		"target_masses": [2.4, 1.2],
		"target_spawns": [Vector2(460, 932), Vector2(820, 908)],
		"target_angles": [0.0, 0.0],
		"obstacle_level": 1,
		"obstacles": [
			{"pos": Vector2(315, 971), "size": Vector2(158, 58), "label": "미끄럼 방지대", "damage_scale": 0.0, "device": "grip"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [{"airflow": "breeze", "pos": Vector2(820, 620), "size": Vector2(170, 150), "force": Vector2(60, -10), "damage_per_second": 0.0}],
		"fuel": 190.0,
		"route_offset": 0.0,
		"safe_half_width": 240.0,
		"hazard_hint": "약한 바람",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"repeat_rate": 0.65,
	},
	{
		"id": "screen_lift_intro",
		"region": 6, "location": "고층 공사장", "terrain_hint": "경사대 아래 탄성 발판",
		"props": [{"kind": "cone", "x": 700}, {"kind": "wheel", "x": 980}],
		"growth": {"recommended": ["beam_0_effect", "beam_0_efficiency"], "trains": [4, 5, 0]},
		"title": "스테이지 7 - 기울어진 구조물",
		"summary": "위로와 화면 상승의 차이",
		"mission": "상승으로 높이 확보·위로로 연비 절약",
		"briefing_hint": "기울어도 {lift} 상승은 수직",
		"briefing_followup": "곧게 선 가스통은 {up} 위로",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0],
		"required_beams": [1, 2, 3, 4, 5, 0],
		"reward_value": 220,
		"first_clear_bonus": 210,
		"target_types": [19, 21],
		"target_masses": [2.4, 1.2],
		"target_spawns": [Vector2(574, 758.4), Vector2(820, 856)],
		"target_angles": [PI * 30.0 / 180.0, 0.0],
		"obstacle_level": 0,
		"obstacles": [
			{"pos": Vector2(550, 800), "size": Vector2(210, 20), "rotation": PI/6, "label": "기울임 받침", "damage_scale": 0.0},
			{"pos": Vector2(540, 968), "size": Vector2(232, 64), "label": "탄성대", "damage_scale": 0.0, "device": "spring"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 175.0,
		"route_offset": 0.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"introduces_beams": [0],
		"repeat_rate": 0.65,
	},
	{
		"id": "screen_lift_practice",
		"region": 7, "location": "제강 작업장", "terrain_hint": "첫 회수 후 차단판 아래 이송",
		"props": [{"kind": "barricade", "x": 180}, {"kind": "bottle", "x": 1250}],
		"growth": {"recommended": ["beam_4_effect", "beam_5_effect"], "trains": [0]},
		"title": "스테이지 8 - 차폐 작업장",
		"summary": "벤치 회수 후 차단판 우회",
		"mission": "차단판 앞에서 좌우 우회 후 상승",
		"briefing_hint": "벤치 회수 후 금고 운반",
		"briefing_followup": "차단판 아래서 {left} 좌로 → {lift} 상승",
		"briefing_target": 1,
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0],
		"required_beams": [1, 2, 3, 4, 5, 0],
		"reward_value": 300,
		"first_clear_bonus": 150,
		"target_types": [22, 18],
		"target_masses": [1.8, 2.4],
		"target_spawns": [Vector2(520, 930), Vector2(1040, 932)],
		"target_angles": [0.0, 0.0],
		"obstacle_level": 3,
		"obstacles": [
			{"pos": Vector2(1030, 470), "size": Vector2(100, 28), "label": "차단판", "damage_scale": 0.35, "blocks_beam": true},
			{"pos": Vector2(1040, 988), "size": Vector2(194, 24), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": -24, "after_first": true}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 200.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "차단판 우회",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"repeat_rate": 0.65,
	},
	{
		"id": "observatory",
		"region": 8, "location": "은하 관측소", "terrain_hint": "두 받침 아래 중앙 이송",
		"props": [{"kind": "wheel", "x": 525}, {"kind": "barricade", "x": 935}, {"kind": "bottle", "x": 683}],
		"growth": {"recommended": ["ship_efficiency", "beam_0_efficiency"], "unlocks": [6], "unlock_hint": "관측소 완료", "global_cap": 4, "trains": [0]},
		"title": "스테이지 9 - 폐쇄된 관측소",
		"summary": "형태 전체와 무게중심을 따로 보기",
		"mission": "동상은 우로 · 화분은 좌로",
		"briefing_hint": "동상 · {right} 우로 → {lift} 수직 상승",
		"briefing_followup": "팔·가지 끝까지 회수구 안에",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0],
		"required_beams": [1, 2, 3, 4, 5, 0],
		"reward_value": 360,
		"first_clear_bonus": 100,
		"target_types": [27, 33],
		"target_masses": [3.2, 2.4],
		"target_spawns": [Vector2(364, 548), Vector2(752, 546)],
		"target_angles": [PI / 8, 0.0],
		"obstacle_level": 2,
		"obstacles": [
			{"pos": Vector2(334, 621), "size": Vector2(190, 20), "rotation": PI / 8, "label": "동상 받침", "damage_scale": 0.0},
			{"pos": Vector2(752, 624), "size": Vector2(138, 20), "label": "화분 받침", "damage_scale": 0.0},
			{"pos": Vector2(1130, 690), "size": Vector2(40, 180), "label": "우회 기둥", "damage_scale": 0.35},
			{"pos": Vector2(333, 967), "size": Vector2(276, 66), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": 63},
			{"pos": Vector2(752, 977), "size": Vector2(282, 46), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": -58}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 220.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"repeat_rate": 0.65,
	},
	{
		"id": "slow_intro",
		"region": 9, "location": "빙하 풍동", "terrain_hint": "감속장으로 횡풍 약화",
		"props": [{"kind": "bottle", "x": 680}, {"kind": "cone", "x": 925}],
		"growth": {"recommended": ["beam_0_effect", "beam_6_effect"], "trains": [0, 6]},
		"title": "스테이지 10 - 감속 실습장",
		"summary": "식탁은 횡풍 대비 · 의자는 바로 상승",
		"mission": "식탁을 올리기 전 횡풍 입구에 감속장 설치",
		"briefing_hint": "식탁 · {slow} → Space 한 번",
		"briefing_followup": "감속장 설치 후 {lift} 상승",
		"field_planning": true,
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0, 6],
		"required_beams": [1, 2, 3, 4, 5, 0, 6],
		"reward_value": 260,
		"first_clear_bonus": 200,
		"target_types": [25, 24],
		"target_masses": [3.2, 1.8],
		"target_spawns": [Vector2(820, 940), Vector2(550, 896)],
		"target_angles": [0.0, 0.0],
		"obstacle_level": 0,
		"obstacles": [
			{"pos": Vector2(1000, 690), "size": Vector2(30, 580), "label": "완충 난간", "damage_scale": 0},
			{"pos": Vector2(445, 940), "size": Vector2(30, 108), "label": "완충 난간", "damage_scale": 0},
			{"pos": Vector2(555, 979), "size": Vector2(170, 42), "label": "완충대", "damage_scale": 0.0, "device": "pad"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [{"airflow": "valve", "pos": Vector2(820, 720), "size": Vector2(330, 190), "force": Vector2(520, -20), "damage_per_second": 0.0}],
		"fuel": 200.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "식탁 위 횡풍",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"introduces_beams": [6],
		"selective_slowdown": true,
		"field_lesson_distance": 800.0,
		"repeat_rate": 0.65,
	},
	{
		"id": "relay",
		"region": 10, "location": "사막 중계소", "terrain_hint": "첫 회수 후 돌풍 주의",
		"props": [{"kind": "barricade", "x": 672}, {"kind": "wheel", "x": 916}],
		"growth": {"recommended": ["beam_0_efficiency", "ship_fuel"], "unlocks": [7], "unlock_hint": "중계 기지 완료", "global_cap": 5, "trains": [6]},
		"title": "스테이지 11 - 중계 기지",
		"summary": "튼튼한 바벨·취약한 스탠드 구별",
		"mission": "안정된 대상에는 설치 생략",
		"briefing_hint": "약한 바람 · 먼저 {lift} 상승",
		"briefing_followup": "안정되면 감속장 생략",
		"wind_transfer_guidance": true,
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0, 6],
		"required_beams": [1, 2, 3, 4, 5, 0, 6],
		"reward_value": 380,
		"first_clear_bonus": 110,
		"target_types": [26, 34],
		"target_masses": [3.2, 2.4],
		"target_spawns": [Vector2(520, 892), Vector2(820, 930)],
		"target_angles": [0.0, 0.0],
		"obstacle_level": 1,
		"obstacles": [
			{"pos": Vector2(1000, 690), "size": Vector2(30, 580), "label": "완충 난간", "damage_scale": 0},
			{"pos": Vector2(517, 965), "size": Vector2(174, 70), "label": "미끄럼 방지대", "damage_scale": 0.0, "device": "grip"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [{"airflow": "gust", "pos": Vector2(820, 650), "size": Vector2(330, 190), "force": Vector2(300, -20), "damage_per_second": 0.0}],
		"fuel": 230.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "약한 바람",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"selective_slowdown": true,
		"repeat_rate": 0.65,
	},
	{
		"id": "anti_intro",
		"region": 11, "location": "중력 연구소", "terrain_hint": "반중력장으로 상승대 가동",
		"props": [{"kind": "wheel", "x": 435}, {"kind": "bottle", "x": 697}, {"kind": "cone", "x": 976}],
		"growth": {"recommended": ["beam_0_efficiency", "beam_7_effect"], "trains": [7]},
		"title": "스테이지 12 - 반중력 실습장",
		"summary": "반중력으로 자동차 기울기 줄이기",
		"mission": "경사대에서 반중력장 설치 후 상승",
		"briefing_hint": "기울기 완화 · {anti} → Space 한 번",
		"briefing_followup": "{lift} 상승 · Space 유지",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"required_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"reward_value": 300,
		"first_clear_bonus": 200,
		"target_types": [31, 16],
		"target_masses": [5.0, 1.2],
		"target_spawns": [Vector2(584, 541.1), Vector2(820, 864)],
		"target_angles": [PI * 30.0 / 180.0, 0.0],
		"obstacle_level": 0,
		"obstacles": [
			{"pos": Vector2(550, 600), "size": Vector2(210, 20), "rotation": PI/6, "label": "기울임 받침", "damage_scale": 0.0, "device": "lift"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 210.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"introduces_beams": [7],
		"field_lesson_distance": 600.0,
		"repeat_rate": 0.65,
		"field_planning": true,
	},
	{
		"id": "anti_practice",
		"region": 12, "location": "달 채석장", "terrain_hint": "반중력장으로 우측 이송",
		"props": [{"kind": "barricade", "x": 640}, {"kind": "cone", "x": 962}, {"kind": "bottle", "x": 533}],
		"growth": {"recommended": ["beam_0_effect", "beam_6_effect"], "trains": [7]},
		"title": "스테이지 13 - 편중 화물 회수",
		"summary": "무거운 비대칭 물체의 운반 순서",
		"mission": "반중력장 안에서 손수레를 우로",
		"briefing_hint": "손수레 · {anti} 반중력으로 기울기 완화",
		"briefing_followup": "{right} 우로 → {lift} 상승",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"required_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"reward_value": 480,
		"first_clear_bonus": 100,
		"target_types": [35, 28],
		"target_masses": [5.0, 2.4],
		"target_spawns": [Vector2(424, 536), Vector2(830, 884)],
		"target_angles": [deg_to_rad(30.0), 0.0],
		"obstacle_level": 1,
		"obstacles": [
			{"pos": Vector2(406, 593), "size": Vector2(166, 20), "rotation": deg_to_rad(24.0), "label": "하역 경사대", "damage_scale": 0.0, "device": "drive"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [],
		"fuel": 250.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "열린 회수 경로",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"repeat_rate": 0.65,
		"field_planning": true,
	},
	{
		"id": "anti_combo",
		"region": 13, "location": "궤도 농장", "terrain_hint": "감속 풍동 · 반중력 상승대",
		"props": [{"kind": "bottle", "x": 681}, {"kind": "wheel", "x": 780}, {"kind": "barricade", "x": 960}],
		"growth": {"recommended": ["ship_efficiency", "ship_fuel"], "trains": [6, 7]},
		"title": "스테이지 14 - 필드 운용 구역",
		"summary": "젖소와 트랙터의 운반 경로 비교",
		"mission": "횡풍에는 감속장 · 기울어져 낙하하면 반중력장",
		"briefing_hint": "젖소 · 횡풍 전에 감속장",
		"briefing_followup": "트랙터 · 바람 위로 {left} 좌로",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"required_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"reward_value": 540,
		"first_clear_bonus": 140,
		"target_types": [29, 30],
		"target_masses": [3.2, 5.0],
		"target_spawns": [Vector2(520, 942), Vector2(1040, 548)],
		"target_angles": [0.0, 0.0],
		"obstacle_level": 3,
		"obstacles": [
			{"pos": Vector2(1040, 350), "size": Vector2(100, 28), "label": "차단판", "damage_scale": 0.35, "blocks_beam": true},
			{"pos": Vector2(1040, 615), "size": Vector2(198, 20), "label": "트랙터 받침", "damage_scale": 0.0, "device": "lift"}
		],
		"rocks": [],
		"spikes": [],
		"winds": [{"airflow": "valve", "pos": Vector2(540, 720), "size": Vector2(260, 185), "force": Vector2(860, -20), "damage_per_second": 0.0}],
		"fuel": 270.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "차단판 우회",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"selective_slowdown": true,
		"repeat_rate": 0.65,
		"field_planning": true,
	},
	{
		"id": "anti_advanced",
		"region": 14, "location": "황혼 전초기지", "terrain_hint": "첫 회수 후 풍향 반전",
		"props": [{"kind": "cone", "x": 490}, {"kind": "barricade", "x": 690}, {"kind": "bottle", "x": 856}, {"kind": "wheel", "x": 1190}],
		"growth": {"recommended": ["ship_fuel", "ship_efficiency"], "trains": [6, 7]},
		"title": "스테이지 15 - 최종 구조 임무",
		"summary": "양쪽 차단판 사이로 동상과 자동차 회수",
		"mission": "관찰→경로→장비→회수→안전 이탈",
		"briefing_hint": "동상은 우로 · 자동차는 좌로 · 중앙에서 상승",
		"anchor_x": 850.0,
		"available_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"required_beams": [1, 2, 3, 4, 5, 0, 6, 7],
		"reward_value": 620,
		"first_clear_bonus": 160,
		"target_types": [27, 31],
		"target_masses": [3.2, 5.0],
		"target_spawns": [Vector2(346, 914.8), Vector2(1040, 912.3)],
		"target_angles": [PI * 15.0 / 180.0, PI * 30.0 / 180.0],
		"obstacle_level": 3,
		"obstacles": [
			{"pos": Vector2(1030, 470), "size": Vector2(100, 28), "label": "차단판", "damage_scale": 0.35, "blocks_beam": true},
			{"pos": Vector2(330, 550), "size": Vector2(128, 28), "label": "차단판", "damage_scale": 0.35, "blocks_beam": true},
			{"pos": Vector2(173, 972), "size": Vector2(110, 56), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": 57},
			{"pos": Vector2(1281, 972), "size": Vector2(82, 56), "label": "이송대", "damage_scale": 0.0, "device": "belt", "speed": -57}
		],
		"rocks": [],
		"spikes": [],
		"winds": [{"airflow": "reverse", "pos": Vector2(740, 650), "size": Vector2(140, 130), "force": Vector2(100, -20), "damage_per_second": 0.0}],
		"fuel": 280.0,
		"route_offset": 80.0,
		"safe_half_width": 240.0,
		"hazard_hint": "차단판 우회",
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"selective_slowdown": true,
		"campaign_final": true,
		"central_lift_guidance": true,
		"repeat_rate": 0.65,
		"field_planning": true,
	},
]


# Stage IDs own growth rules, so reorderings keep recommendations attached.
static func recommendations(stages: Array = STAGES) -> Array:
	var result: Array = []
	for stage in stages: result.append(stage.growth.get("recommended", []).duplicate())
	return result

static func unlocks() -> Dictionary:
	var result: Dictionary = {}
	for stage in STAGES:
		if stage.growth.has("unlocks"): result[stage.id] = stage.growth.unlocks.duplicate()
	return result

static func global_caps() -> Dictionary:
	var result: Dictionary = {}
	for stage in STAGES:
		if stage.growth.has("global_cap"): result[stage.id] = stage.growth.global_cap
	return result

static func training() -> Dictionary:
	var result: Dictionary = {}
	for stage in STAGES:
		for beam in stage.growth.get("trains", []):
			if not result.has(beam): result[beam] = []
			result[beam].append(stage.id)
	return result

static func unlock_hint(beam: int) -> String:
	for stage in STAGES:
		if beam in stage.growth.get("unlocks", []): return stage.growth.get("unlock_hint", "기본 장비")
	return "기본 장비"

static func validate_growth(upgrade_ids: Array, stages: Array = STAGES) -> Array[String]:
	var errors: Array[String] = []
	var seen: Dictionary = {}
	var available: Array = [1, 2, 3]
	var previous_cap := 1
	for stage in stages:
		if not stage is Dictionary or not stage.get("id") is String or not stage.id.is_valid_identifier():
			errors.append("Invalid stage id"); continue
		var id: String = stage.id
		if seen.has(id): errors.append(id + ": duplicate stage id")
		seen[id] = true
		if not stage.get("growth") is Dictionary:
			errors.append(id + ": missing growth object"); continue
		var growth: Dictionary = stage.growth
		for key in growth:
			if key not in ["recommended", "unlocks", "unlock_hint", "global_cap", "trains"]:
				errors.append(id + ": unknown growth field " + str(key))
		var recommended: Variant = growth.get("recommended")
		if not recommended is Array:
			errors.append(id + ": expected recommendation array")
		else:
			var unique: Dictionary = {}
			for item in recommended:
				if item not in upgrade_ids or unique.has(item): errors.append(id + ": invalid recommendation")
				unique[item] = true
		var cap: Variant = growth.get("global_cap", previous_cap)
		if not cap is int or cap < previous_cap or cap > 5: errors.append(id + ": invalid global cap")
		else: previous_cap = cap
		if not growth.get("unlock_hint", "") is String: errors.append(id + ": invalid unlock hint")
		for key in ["unlocks", "trains"]:
			var beams: Variant = growth.get(key, [])
			if not beams is Array:
				errors.append(id + ": invalid " + key); continue
			var unique: Dictionary = {}
			for beam in beams:
				if not beam is int or beam not in [0, 4, 5, 6, 7] or unique.has(beam):
					errors.append(id + ": invalid beam in " + key); continue
				unique[beam] = true
				if key == "unlocks":
					if available.has(beam): errors.append(id + ": duplicate unlock")
					else: available.append(beam)
				elif not available.has(beam): errors.append(id + ": training before unlock")
	return errors
