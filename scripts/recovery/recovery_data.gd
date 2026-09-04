extends RefCounted

# Data-only definitions for the recovery prototype. Gameplay code aliases these
# constants to keep the prototype scene stable while data grows.

const BEAM_POWER_LABELS := ["정밀", "표준", "과출력"]
const BEAM_POWER_FORCE := [0.55, 1.0, 1.55]
const BEAM_POWER_FUEL := [0.65, 1.0, 1.65]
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
const BEAM_ROTATION_TORQUE := 65000.0
const BEAM_ROTATION_MAX_SPEED := 4.5
const UPRIGHT_ASSIST_TORQUE_PER_MASS := 2300.0
const UPRIGHT_ASSIST_MAX_ANGULAR_SPEED := 2.2
const UPRIGHT_ASSIST_DEADZONE := 0.035
const SLOW_BEAM_INDEX := 6
const SLOW_BEAM_DURATION := 2.8
const SLOW_BEAM_LINEAR_DAMP := 0.42
const SLOW_BEAM_ANGULAR_DAMP := 0.32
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
]
const ROCK_TEXTURE_PATH := "res://assets/sprites/rock.png"
const SPIKE_TEXTURE_PATH := "res://assets/sprites/spike.png"
const WIND_FAN_TEXTURE_PATH := "res://assets/sprites/wind_fan.png"

const BEAMS := [
	{
		"name": "1 상승광선",
		"short": "상승",
		"description": "화면 기준 위로 끌어올림",
		"fuel": 18.0,
		"color": Color(0.45, 0.9, 1.0),
	},
	{
		"name": "2 위로광선",
		"short": "위로",
		"description": "대상 기준 위쪽으로 밀어올림",
		"fuel": 14.0,
		"color": Color(0.35, 1.0, 0.55),
	},
	{
		"name": "3 반시계광선",
		"short": "반시계",
		"description": "대상을 반시계 방향으로 회전",
		"fuel": 8.0,
		"color": Color(1.0, 0.85, 0.25),
	},
	{
		"name": "4 시계광선",
		"short": "시계",
		"description": "대상을 시계 방향으로 회전",
		"fuel": 8.0,
		"color": Color(1.0, 0.62, 0.2),
	},
	{
		"name": "5 좌로광선",
		"short": "좌로",
		"description": "화면 기준 왼쪽으로 이동",
		"fuel": 13.0,
		"color": Color(0.7, 0.55, 1.0),
	},
	{
		"name": "6 우로광선",
		"short": "우로",
		"description": "화면 기준 오른쪽으로 이동",
		"fuel": 13.0,
		"color": Color(1.0, 0.48, 0.72),
	},
	{
		"name": "7 둔화광선",
		"short": "둔화",
		"description": "대상에 둔화 상태를 부여해 잠시 속도와 회전을 낮춤",
		"fuel": 11.0,
		"color": Color(0.62, 0.82, 1.0),
	},
]

const RECOVERY_OBJECTS := [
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
]

const STAGE_CONFIGS := [
	{
		"id": "tutorial",
		"title": "튜토리얼 - 연습용 무인도",
		"summary": "위로광선과 회전광선으로 자세 제어를 익히는 안전한 섬",
		"mission": "목표: 연습용 더미 1개 회수\n장비: 위로, 반시계, 시계, 둔화\n학습: 자세를 만들고 대상 기준 위쪽 힘으로 운반",
		"available_beams": [1, 2, 3, 6],
		"target_types": [1],
		"target_spawns": [Vector2(720.0, 860.0)],
		"rocks": [
			{"pos": Vector2(500.0, 966.0), "size": Vector2(92.0, 62.0)},
			{"pos": Vector2(955.0, 970.0), "size": Vector2(116.0, 58.0)},
		],
		"spikes": [],
		"winds": [],
		"fuel": 100.0,
	},
	{
		"id": "island",
		"title": "스테이지 1 - 작은 섬",
		"summary": "좌우 보정광선으로 회전 조작의 빈틈을 메우는 첫 실전",
		"mission": "목표: 열매 샘플과 나무 더미 회수\n장비 추가: 좌로, 우로\n특징: 가벼운 대상은 튀고 회전하기 쉬움",
		"available_beams": [1, 2, 3, 4, 5, 6],
		"target_types": [0, 1],
		"target_spawns": [Vector2(590.0, 860.0), Vector2(850.0, 860.0)],
		"rocks": [
			{"pos": Vector2(418.0, 962.0), "size": Vector2(92.0, 68.0)},
			{"pos": Vector2(1110.0, 970.0), "size": Vector2(118.0, 60.0)},
		],
		"spikes": [],
		"winds": [
			{"pos": Vector2(250.0, 772.0), "size": Vector2(220.0, 105.0), "force": Vector2(420.0, -90.0)},
		],
		"fuel": 100.0,
	},
	{
		"id": "ranch",
		"title": "스테이지 2 - 목장",
		"summary": "상승광선까지 열어 여러 대상을 순차 회수하는 임무",
		"mission": "목표: 목장 대상 3개 회수\n장비 추가: 상승\n특징: 서로 다른 무게의 반응 차이 확인",
		"available_beams": [0, 1, 2, 3, 4, 5, 6],
		"target_types": [0, 1, 2],
		"target_spawns": [Vector2(455.0, 860.0), Vector2(720.0, 860.0), Vector2(995.0, 860.0)],
		"rocks": [
			{"pos": Vector2(340.0, 966.0), "size": Vector2(86.0, 62.0)},
			{"pos": Vector2(1122.0, 968.0), "size": Vector2(126.0, 63.0)},
		],
		"spikes": [
			{"pos": Vector2(1320.0, 942.0), "size": Vector2(75.0, 118.0)},
		],
		"winds": [
			{"pos": Vector2(245.0, 760.0), "size": Vector2(260.0, 121.0), "force": Vector2(540.0, -135.0)},
		],
		"fuel": 100.0,
	},
	{
		"id": "resort",
		"title": "스테이지 3 - 해변 리조트",
		"summary": "불균형 대상과 위험 구간을 함께 다루는 초중반 스테이지",
		"mission": "목표: 리조트 물품 3개 회수\n위험: 가시 블록, 바위, 강한 바람\n특징: 무거운 대상은 느리고 가벼운 대상은 크게 흔들림",
		"available_beams": [0, 1, 2, 3, 4, 5, 6],
		"target_types": [0, 2, 1],
		"target_spawns": [Vector2(430.0, 860.0), Vector2(745.0, 860.0), Vector2(1050.0, 860.0)],
		"rocks": [
			{"pos": Vector2(300.0, 968.0), "size": Vector2(82.0, 60.0)},
			{"pos": Vector2(1160.0, 970.0), "size": Vector2(130.0, 65.0)},
		],
		"spikes": [
			{"pos": Vector2(1328.0, 934.0), "size": Vector2(87.0, 132.0)},
			{"pos": Vector2(610.0, 956.0), "size": Vector2(68.0, 95.0)},
		],
		"winds": [
			{"pos": Vector2(246.0, 760.0), "size": Vector2(260.0, 121.0), "force": Vector2(660.0, -190.0)},
		],
		"fuel": 95.0,
	},
]

