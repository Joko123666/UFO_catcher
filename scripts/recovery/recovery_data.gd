extends RefCounted

# Data-only definitions for the recovery prototype. Gameplay code aliases these
# constants to keep the prototype scene stable while data grows.

const Obstacles := preload("res://scripts/recovery/recovery_obstacles.gd")

const PHASE_ENTRY := 0
const PHASE_RECOVERY := 1
const PHASE_ESCAPE := 2
const PHASE_NAMES := ["진입", "회수", "이탈"]
const UFO_Y := -60.0
const ENTRY_START_Y := -470.0
const ESCAPE_TARGET_Y := -500.0
const ENTRY_FUEL_PER_SEC := 0.5
const ESCAPE_FUEL_PER_SEC := 0.65
# Covers the full exit after the last obstacle has left the playfield.
const ESCAPE_FUEL_RESERVE := 11.0

const BEAM_POWER_LABELS := ["낮음", "표준", "높음"]
const BEAM_POWER_FORCE := [0.55, 1.0, 1.55]
const BEAM_POWER_FUEL := [0.55, 1.0, 1.4]
const BEAM_POWER_MAX_SPEED := [0.8, 1.0, 1.3]

# Forces retain full output at low speed, taper near their directional speed
# limit, and get a small boost while braking motion in the opposite direction.
const FORCE_SPEED_FALLOFF_START := 0.65
const FORCE_REVERSE_BOOST := 1.25
const TARGET_MAX_FALL_SPEED := 480.0
const GRAVITY_SPEED_FALLOFF_START := 0.70
const BEAM_FORCE_SCREEN_UP := 1750.0
const BEAM_FORCE_SCREEN_UP_MASS_ASSIST := 400.0
const BEAM_FORCE_SCREEN_UP_MAX_SPEED := 380.0
const BEAM_FORCE_LOCAL_UP := 1900.0
const BEAM_FORCE_LOCAL_UP_MASS_ASSIST := 435.0
const BEAM_FORCE_LOCAL_UP_MAX_SPEED := 360.0
const BEAM_FORCE_HORIZONTAL := 1050.0
const BEAM_FORCE_HORIZONTAL_MASS_ASSIST := 170.0
const BEAM_FORCE_HORIZONTAL_MAX_SPEED := 330.0
const BEAM_FORCE_MAX_ANGULAR_SPEED := 5.0
# Translation acts at COM; these limits apply only to rotation beams.
const BEAM_ROTATION_TORQUE := 65000.0
const BEAM_ROTATION_MAX_SPEED := 1.2
const SLOW_FIELD_INDEX := 6
const ANTIGRAVITY_FIELD_INDEX := 7
const FIELD_MIN_DISTANCE := 120.0
const FIELD_MAX_DISTANCE := 980.0
const WIND_SETUP_SECONDS := 1.5 # One equipment change before lifting through a crosswind.
const FIELD_EDGE_RATIO := 0.15
const FIELD_LINEAR_RETAIN := 0.0003354626 # exp(-8): gravity settles near 85 px/s
const FIELD_ANGULAR_RETAIN := 0.0024787522 # exp(-6)
const FIELD_MAX_BRAKE_ACCELERATION := 1800.0
const ROTATION_RELEASE_DAMPING := 3.0
const FIELD_GRAVITY_SCALE := 0.25
const FIELDS := {
	SLOW_FIELD_INDEX: {"radius": 150.0, "duration": 4.0, "cost": 1.0, "cooldown": 1.0},
	ANTIGRAVITY_FIELD_INDEX: {"radius": 160.0, "duration": 4.0, "cost": 2.0, "cooldown": 1.0},
}
const RECOVERY_DURATION := 1.0
const RECOVERY_STABLE_DURATION := 1.15
const RECOVERY_MAX_LINEAR_SPEED := 135.0
const RECOVERY_MAX_ANGULAR_SPEED := 2.4
const RECOVERY_ATTRACT_MARGIN := 145.0
const RECOVERY_ATTRACT_FORCE := 1150.0
const RECOVERY_ATTRACT_MAX_SPEED := 170.0
const RECOVERY_ATTRACT_DAMPING := 0.992
const WIND_MAX_SPEED := 220.0
const UFO_MAX_HULL := 100.0
const UFO_HULL_HIT_COOLDOWN := 0.45
const UFO_HULL_DAMAGE_SPEED := 85.0
const UFO_HULL_BOUNCE_FORCE := 330.0
const UFO_HULL_BOUNCE_MAX_SPEED := 360.0
const UFO_HULL_BOUNCE_ANGULAR_SPEED := 2.4
const UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED := 3.2
const DAMAGE_FEEDBACK_DURATION := 1.45
const DAMAGE_DEBRIS_GRAVITY := 520.0
const DAMAGE_EFFECT_PARTICLE_LIMIT := 96
const DAMAGE_SCREEN_FLASH_DURATION := 0.24
const MODE_TITLE := 0
const MODE_STAGE_SELECT := 1
const MODE_PLAYING := 2
const MODE_RESULT := 3
const MODE_FIELD_LAB := 4
const MODE_SANDBOX_SETUP := 5
const MODE_UPGRADES := 6
const MODE_TEST_MENU := 7
const TARGET_SPAWNS := [
	Vector2(462.0, 860.0),
	Vector2(720.0, 860.0),
	Vector2(1002.0, 860.0),
]
const UFO_VISIBLE_SIZE := Vector2(900.0, 466.0)
const EMITTER_VISIBLE_SIZE := Vector2(118.0, 108.0)
const EMITTER_PIVOT_OFFSET := Vector2(0.0, 160.0)
const EMITTER_SPRITE_OFFSET := Vector2(0.0, 46.0)
const EMITTER_TIP_DISTANCE := 98.0
const RECOVERY_ZONE_OFFSET := Vector2(-395.0, 165.0)
const RECOVERY_ZONE_SIZE := Vector2(190.0, 148.0)
const RECOVERY_BOX_OFFSETS := [
	Vector2(-430.0, 165.0),
	Vector2(300.0, 165.0),
	Vector2(-520.0, 158.0),
]
const RECOVERY_BOX_HEIGHTS := [122.0, 148.0, 144.0]
const BACKGROUND_TEXTURE_PATH := "res://assets/backgrounds/recovery_island_infographic.png"
const ALIEN_TEXTURE_PATH := "res://assets/ui/alien_pilot_portrait.png"
const UFO_TEXTURE_PATH := "res://assets/sprites/ufo_integrated.png"
const BEAM_EMITTER_TEXTURE_PATH := "res://assets/sprites/beam_nozzle_compact.png"
const RECOVERY_BOX_TEXTURE_PATH := "res://assets/sprites/recovery_box.png"
const TARGET_TEXTURE_PATHS := [
	"res://assets/sprites/light_sample.png",
	"res://assets/sprites/standard_dummy.png",
	"res://assets/sprites/heavy_safe.png",
	"res://assets/sprites/heavy_safe.png",
]
const ROCK_TEXTURE_PATH := "res://assets/sprites/rock.png"
const SPIKE_TEXTURE_PATH := "res://assets/sprites/spike.png"
const WIND_FAN_TEXTURE_PATH := "res://assets/sprites/wind_fan.png"

const BEAMS := [
	{
		"name": "상승광선",
		"short": "상승",
		"description": "화면 기준 위로 끌어올림",
		"fuel": 3.5,
		"color": Color(0.45, 0.9, 1.0),
	},
	{
		"name": "위로광선",
		"short": "위로",
		"description": "대상 기준 위쪽으로 밀어올림",
		"fuel": 2.5,
		"color": Color(0.35, 1.0, 0.55),
	},
	{
		"name": "반시계광선",
		"short": "반시계",
		"description": "대상을 반시계 방향으로 회전",
		"fuel": 1.4,
		"color": Color(1.0, 0.85, 0.25),
	},
	{
		"name": "시계광선",
		"short": "시계",
		"description": "대상을 시계 방향으로 회전",
		"fuel": 1.4,
		"color": Color(1.0, 0.62, 0.2),
	},
	{
		"name": "좌로광선",
		"short": "좌로",
		"description": "왼쪽 이동 · 명중 중 수직 관성 제동",
		"fuel": 2.4,
		"color": Color(0.7, 0.55, 1.0),
	},
	{
		"name": "우로광선",
		"short": "우로",
		"description": "오른쪽 이동 · 명중 중 수직 관성 제동",
		"fuel": 2.4,
		"color": Color(1.0, 0.48, 0.72),
	},
	{
		"name": "감속장",
		"short": "감속장",
		"description": "옆 이동·회전·낙하 제동 · 상승 유지",
		"fuel": FIELDS[SLOW_FIELD_INDEX]["cost"],
		"color": Color(0.62, 0.82, 1.0),
	},
	{
		"name": "반중력장",
		"short": "반중력",
		"description": "범위 안 중력 25% · 이동·회전 속도 유지",
		"fuel": FIELDS[ANTIGRAVITY_FIELD_INDEX]["cost"],
		"color": Color(0.86, 0.60, 1.0),
	},
]

const LEGACY_RECOVERY_OBJECTS := [
	{
		"name": "경량 샘플",
		"label": "가벼움",
		"description": "잘 움직이지만 충격에 약함",
		"mass": 1.15,
		"health": 75.0,
		"fragility": 1.35,
		"shape": "capsule",
		"size": Vector2(45.0, 92.0),
		"color": Color(0.95, 0.82, 0.46),
		"detail": Color(1.0, 0.57, 0.3),
		"recovery_width": 94.0,
	},
	{
		"name": "표준 더미",
		"label": "보통",
		"description": "기본 회수 감각 확인용",
		"mass": 2.4,
		"health": 100.0,
		"fragility": 1.0,
		"shape": "capsule",
		"size": Vector2(53.0, 113.0),
		"color": Color(0.86, 0.78, 0.53),
		"detail": Color(0.9, 0.68, 0.42),
		"recovery_width": 98.0,
	},
	{
		"name": "중량 금고",
		"label": "무거움",
		"description": "잘 버티지만 들어올리기 어려움",
		"mass": 5.4,
		"health": 150.0,
		"fragility": 0.72,
		"shape": "box",
		"size": Vector2(84.0, 76.0),
		"color": Color(0.48, 0.58, 0.62),
		"detail": Color(0.25, 0.32, 0.35),
		"recovery_width": 118.0,
	},
	{
		"name": "편중 운송함",
		"label": "편중",
		"description": "오른쪽 칸에 무게 집중 · V로 부위와 중심 확인",
		"mass": 2.4,
		"mass_parts": [
			{"position": Vector2(-24, 0), "size": Vector2(48, 66), "mass": 0.6},
			{"position": Vector2(24, 0), "size": Vector2(48, 66), "mass": 1.8},
		],
		"health": 100.0,
		"fragility": 1.0,
		"shape": "box",
		"size": Vector2(96, 66),
		"color": Color(0.42, 0.78, 0.75),
		"detail": Color(0.18, 0.4, 0.38),
		"recovery_width": 118.0,
	},
	{"name": "구형 캡슐", "label": "구형", "description": "굴러가는 원형 · 같은 형태의 무게 차이 비교", "mass": 0.8, "health": 100.0, "fragility": 1.0, "shape": "circle", "size": Vector2(68, 68), "color": Color(0.4, 0.8, 1), "detail": Color(0.15, 0.4, 0.55), "recovery_width": 100.0, "test_object": true},
	{"name": "장대형 캡슐", "label": "장대", "description": "가늘고 긴 형태 · 회전과 세로 진입 연습", "mass": 1.4, "health": 100.0, "fragility": 1.0, "shape": "capsule", "size": Vector2(34, 132), "color": Color(0.5, 0.9, 0.65), "detail": Color(0.2, 0.45, 0.3), "recovery_width": 156.0, "test_object": true},
	{"name": "넓은 판", "label": "판형", "description": "넓고 낮은 형태 · 수평 자세로 회수", "mass": 3.2, "health": 100.0, "fragility": 1.0, "shape": "box", "size": Vector2(144, 36), "color": Color(1, 0.75, 0.4), "detail": Color(0.5, 0.3, 0.1), "recovery_width": 166.0, "test_object": true},
	{"name": "삼각 쐐기", "label": "삼각", "description": "아래쪽으로 치우친 중심 · 꼭짓점 접촉 비교", "mass": 2.0, "health": 100.0, "fragility": 1.0, "shape": "polygon", "points": [Vector2(0, -44), Vector2(44, 44), Vector2(-44, 44)], "size": Vector2(88, 88), "color": Color(0.95, 0.55, 0.45), "detail": Color(0.45, 0.2, 0.15), "recovery_width": 116.0, "test_object": true},
	{"name": "L형 블록", "label": "L형", "description": "빈 모서리가 있는 형태 · 비대칭 접촉과 중심 확인", "mass": 2.8, "health": 100.0, "fragility": 1.0, "shape": "box", "size": Vector2(104, 112), "color": Color(0.7, 0.65, 1), "detail": Color(0.3, 0.25, 0.5), "recovery_width": 138.0, "test_object": true,
		"mass_parts": [{"position": Vector2(-36, 0), "size": Vector2(32, 112), "mass": 1.6}, {"position": Vector2(16, 40), "size": Vector2(72, 32), "mass": 1.2}]},
	{"name": "T형 블록", "label": "T형", "description": "상단이 넓은 형태 · 무게중심과 자세 제어", "mass": 3.0, "health": 100.0, "fragility": 1.0, "shape": "box", "size": Vector2(120, 108), "color": Color(0.35, 0.85, 0.85), "detail": Color(0.1, 0.4, 0.4), "recovery_width": 146.0, "test_object": true,
		"mass_parts": [{"position": Vector2(0, -40), "size": Vector2(120, 28), "mass": 1.5}, {"position": Vector2(0, 14), "size": Vector2(28, 80), "mass": 1.5}]},
	{"name": "아령형 블록", "label": "아령", "description": "양 끝에 무게 집중 · 회전 관성 비교", "mass": 4.0, "health": 100.0, "fragility": 1.0, "shape": "box", "size": Vector2(124, 64), "color": Color(0.85, 0.6, 0.85), "detail": Color(0.4, 0.2, 0.4), "recovery_width": 148.0, "test_object": true,
		"mass_parts": [{"position": Vector2(-44, 0), "size": Vector2(36, 64), "mass": 1.8}, {"position": Vector2(0, 0), "size": Vector2(52, 18), "mass": 0.4}, {"position": Vector2(44, 0), "size": Vector2(36, 64), "mass": 1.8}]},
	{"name": "편중 망치", "label": "망치", "description": "머리에 무게 집중 · 관찰 후 힘을 가할 위치 비교", "mass": 5.0, "health": 100.0, "fragility": 1.0, "shape": "box", "size": Vector2(80, 124), "color": Color(0.9, 0.75, 0.45), "detail": Color(0.4, 0.3, 0.15), "recovery_width": 148.0, "test_object": true,
		"mass_parts": [{"position": Vector2(0, -44), "size": Vector2(80, 36), "mass": 4.2}, {"position": Vector2(0, 18), "size": Vector2(24, 88), "mass": 0.8}]},
	{"name": "연습용 방향 블록", "label": "연습", "description": "짧은 대칭형 · 화살표로 위쪽 확인", "mass": 2.4, "health": 100.0, "fragility": 1.0, "shape": "box", "size": Vector2(64, 72), "color": Color(0.45, 0.85, 0.7), "detail": Color(0.1, 0.4, 0.3), "recovery_width": 96.0, "test_object": true, "direction_marker": true},
	# Compound geometry shares part masses with physics and the observation beam.
	{"name": "편중 갈고리", "label": "갈고리", "description": "아래 팔에 무게 집중 · 열린 틈과 중심 확인", "mass": 3.2, "health": 125.0, "fragility": 0.8, "shape": "box", "size": Vector2(112, 104), "color": Color(0.48, 0.82, 0.72), "detail": Color(0.15, 0.4, 0.32), "recovery_width": 138.0, "geometry_visual": true,
		"mass_parts": [{"position": Vector2(-40, 0), "size": Vector2(32, 104), "mass": 0.6}, {"position": Vector2(16, -36), "size": Vector2(80, 32), "mass": 0.5}, {"position": Vector2(16, 36), "size": Vector2(80, 32), "mass": 2.1}]},
	{"name": "계단형 전력 모듈", "label": "계단형", "description": "오른쪽 기둥에 무게 집중 · 서로 다른 높이의 팔", "mass": 4.0, "health": 140.0, "fragility": 0.75, "shape": "box", "size": Vector2(128, 112), "color": Color(0.6, 0.7, 0.95), "detail": Color(0.2, 0.3, 0.5), "recovery_width": 150.0, "geometry_visual": true,
		"mass_parts": [{"position": Vector2(0, 40), "size": Vector2(128, 32), "mass": 0.8}, {"position": Vector2(-48, -16), "size": Vector2(32, 80), "mass": 0.6}, {"position": Vector2(32, -4), "size": Vector2(32, 56), "mass": 2.6}]},
	{"name": "비대칭 탐사 장치", "label": "복합형", "description": "오른쪽 추와 아래 장치에 무게 집중 · 기울어진 팔은 회전해 회수", "mass": 5.0, "health": 160.0, "fragility": 0.7, "shape": "box", "size": Vector2(160, 112), "color": Color(0.9, 0.7, 0.45), "detail": Color(0.5, 0.3, 0.15), "recovery_width": 180.0, "geometry_visual": true,
		"mass_parts": [{"position": Vector2(0, 0), "size": Vector2(64, 48), "mass": 1.0}, {"position": Vector2(-56, 0), "size": Vector2(48, 28), "mass": 0.35}, {"position": Vector2(56, 0), "size": Vector2(48, 44), "mass": 2.25}, {"position": Vector2(0, -40), "size": Vector2(24, 32), "mass": 0.3}, {"position": Vector2(0, 40), "size": Vector2(40, 32), "mass": 1.1}]},

]

const EarthObjects := preload("res://scripts/recovery/recovery_earth_objects.gd")
const RECOVERY_OBJECTS := LEGACY_RECOVERY_OBJECTS + EarthObjects.OBJECTS

const LEGACY_STAGE_CONFIGS := [
	{
		"id": "tutorial", "reward_value": 240, "first_clear_bonus": 60, "hazard_hint": "조작 배우기", "route_offset": 160.0, "safe_half_width": 230.0,
		"title": "튜토리얼 - 연습용 무인도",
		"summary": "무료 관찰 → 상승 → 좌우 운반 → 감속장 → 안정 회수",
		"mission": "목표: 방향 블록 1개로 기본 조작 익히기\nV 관찰 · F 위치 조준 · 1 상승 · 5/6 운반\n7 감속장: 대상 맞춤 → Space 설치 · 회전은 선택 연습",
		"available_beams": [0, 1, 2, 3, 4, 5, 6],
		"obstacle_level": 0, "obstacles": Obstacles.CAMPAIGN_LAYOUTS[0],
		"target_types": [12], "target_spawns": [Vector2(720, 920)],
		"rocks": [], "spikes": [], "winds": [], "fuel": 120.0,
	},
	{
		"deployment_sites": [{"id":"central","label":"중앙","hint":"블록 조준 가까움","anchor":Vector2(694, -60)}, {"id":"right","label":"우측","hint":"회수구 가까움 · 동체 주의","anchor":Vector2(854, -60)}],
		"id": "island", "reward_value": 280, "first_clear_bonus": 80, "hazard_hint": "낮은 벽", "route_offset": 220.0, "safe_half_width": 210.0,
		"title": "스테이지 1 - 작은 섬",
		"summary": "방향 블록과 경량 샘플 · 낮은 벽과 완충 발판",
		"mission": "목표: 방향 블록과 경량 샘플 회수\nV 무게 확인 · Tab → F 조준 · 1 상승 · 5/6 운반\n장애물 1단계 · 약한 바람은 직접 손상 없음",
		"available_beams": [0, 1, 2, 3, 4, 5, 6],
		"obstacle_level": 1, "obstacles": Obstacles.CAMPAIGN_LAYOUTS[1],
		"target_types": [12, 0], "target_spawns": [Vector2(575, 958), Vector2(865, 948)],
		"rocks": [], "spikes": [],
		"winds": [{"pos": Vector2(1050, 820), "size": Vector2(180, 110), "force": Vector2(120, -30), "damage_per_second": 0.0}],
		"fuel": 120.0,
	},
	{
		"deployment_sites": [{"id":"central","label":"중앙","hint":"경량 회수 가까움","anchor":Vector2(746, -60)}, {"id":"right","label":"우측","hint":"중량 운반 짧음 · 프레임 주의","anchor":Vector2(866, -60)}],
		"id": "ranch", "reward_value": 360, "first_clear_bonus": 100, "hazard_hint": "우회 프레임 · 바람", "route_offset": -270.0, "safe_half_width": 190.0,
		"title": "스테이지 2 - 목장",
		"summary": "서로 다른 무게와 필드 · 광선이 통과하는 우회 프레임",
		"mission": "목표: 경량·표준·중량 대상 3개 회수\n중량 대상은 초록 경로로 상승 · 프레임 쪽 바람 주의\n회수구 아래 점선 구간은 좌우 자동 감속 · 1로 마저 상승",
		"available_beams": [0, 1, 2, 3, 4, 5, 6, 7],
		"obstacle_level": 2, "obstacles": Obstacles.CAMPAIGN_LAYOUTS[2],
		"target_types": [0, 1, 2], "target_spawns": [Vector2(430, 948), Vector2(720, 937.5), Vector2(880, 956)],
		"route_choice": {"target": 2, "bypass": Vector2(880, 915), "label": "프레임 왼쪽 상승 · 1 → 5"},
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"rocks": [], "spikes": [],
		"winds": [{"pos": Vector2(1040, 790), "size": Vector2(190, 150), "force": Vector2(220, -40), "damage_per_second": 0.0}],
		"fuel": 170.0,
	},
	{
		"id": "resort", "reward_value": 400, "first_clear_bonus": 120, "hazard_hint": "광선 차단 · 위험 바람", "route_offset": 300.0, "safe_half_width": 180.0,
		"title": "스테이지 3 - 해변 리조트",
		"summary": "편중 운송함 · 광선 차단판과 위험 바람 우회",
		"mission": "목표: 경량·중량·편중 대상 3개 회수\nV 무게중심 확인 · 5로 왼쪽 이동 후 상승\n장애물 3단계 · 차단판은 모든 광선과 필드 효과를 차단",
		"available_beams": [0, 1, 2, 3, 4, 5, 6, 7],
		"obstacle_level": 3, "obstacles": Obstacles.CAMPAIGN_LAYOUTS[3],
		"target_types": [0, 2, 3], "target_spawns": [Vector2(430, 948), Vector2(745, 956), Vector2(1020, 961)],
		"route_choice": {"target": 2, "bypass": Vector2(800, 780)},
		"rocks": [], "spikes": [],
		"winds": [
			{"pos": Vector2(246, 760), "size": Vector2(260, 121), "force": Vector2(240, -60), "damage_per_second": 0.0},
			{"pos": Vector2(1080, 570), "size": Vector2(260, 190), "force": Vector2(300, -70), "damage_per_second": 0.25},
		], "fuel": 170.0,
	},
	{
		"id": "observatory", "reward_value": 400, "first_clear_bonus": 140, "route_offset": -170.0, "safe_half_width": 200.0,
		"title": "스테이지 4 - 폐쇄된 관측소",
		"summary": "편중 갈고리와 계단형 모듈 · 복합 형태와 무게중심",
		"hazard_hint": "편중 구조물 · 낮은 벽",
		"selective_slowdown": true,
		"briefing_hint": "1 상승 · 5/6 운반 · Space 놓고 회수 · 흔들릴 때만 7",
		"mission": "목표: 갈고리·계단형 구조물 2개 회수\nV로 무게중심 확인 · 1 상승 · 필요하면 3/4 회전\n회수구 안에 팔 끝까지 넣고 Space 놓기",
		"available_beams": [0, 1, 2, 3, 4, 5, 6, 7],
		"obstacle_level": 1, "obstacles": Obstacles.CAMPAIGN_LAYOUTS[4],
		"target_types": [13, 14], "target_spawns": [Vector2(550, 942), Vector2(860, 938)],
		"target_angles": [0.0, 0.0],
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"rocks": [], "spikes": [], "winds": [], "fuel": 190.0,
	},
	{
		"id": "relay", "reward_value": 1000, "first_clear_bonus": 180, "route_offset": 190.0, "safe_half_width": 190.0,
		"title": "스테이지 5 - 중계 기지",
		"summary": "기울어진 복합 장치 3개 · 무게중심과 팔 끝의 자세 제어",
		"hazard_hint": "복합 형태 · 자세 제어 · 우회 프레임",
		"briefing_hint": "V 관찰 → 1로 지면에서 띄우기 → 3/4로 팔 끝까지 회수구 안에 맞추기",
		"mission": "목표: 기울어진 구조물과 탐사 장치 3개 회수\n1로 먼저 띄운 뒤 3/4 회전 · 7 감속장으로 안정화\n팔 끝까지 파란 회수구에 넣기 · 오른쪽 프레임과 바람 주의",
		"available_beams": [0, 1, 2, 3, 4, 5, 6, 7],
		"obstacle_level": 2, "obstacles": Obstacles.CAMPAIGN_LAYOUTS[5],
		"target_types": [13, 14, 15], "target_spawns": [Vector2(420, 917.6), Vector2(730, 930), Vector2(1040, 914)],
		"target_angles": [PI / 4.0, PI / 2.0, PI / 2.0],
		"approach_brake": {"margin": 145.0, "depth": 320.0, "strength": 8.0, "max_acceleration": 1800.0},
		"rocks": [], "spikes": [],
		"winds": [{"pos": Vector2(1250, 640), "size": Vector2(130, 180), "force": Vector2(140, -20), "damage_per_second": 0.0}], "fuel": 230.0,
	},

]


const Campaign := preload("res://scripts/recovery/recovery_campaign.gd")
const STAGE_CONFIGS := Campaign.STAGES


static func get_stage_ids() -> Array[String]:
	var ids: Array[String] = []
	for stage in STAGE_CONFIGS:
		ids.append(str(stage["id"]))
	return ids
