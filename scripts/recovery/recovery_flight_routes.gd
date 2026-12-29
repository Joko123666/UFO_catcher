extends RefCounted

# Each obstacle is (seconds at the starting ship height, left x, width, height).
# Negative left edges and extra width keep moving shutters anchored beyond the screen.
const TRAINING := {"label": "훈련 표지", "motif": "buoy", "intro": true,
	"entry": [Vector4(4.90, 464, 192, 50)], "exit": [Vector4(4.90, 480, 170, 50)]}
const ROUTES := {
	"tutorial": {"label": "회수장 표지", "motif": "buoy", "intro": true,
		"entry": [Vector4(5.50, 445, 225, 50)], "exit": [Vector4(5.50, 467, 200, 50)]},
	"ranch": {"label": "목장 풍향기", "motif": "rotor", "intro": true,
		# Show the blocked right side first. One left move clears both encounters.
		"entry": [Vector4(5.50, 410, 215, 72)], "exit": [Vector4(5.68, 748, 332, 64), Vector4(8.35, 514, 184, 48)]},
	"resort": {"label": "리조트 간판", "motif": "sign", "intro": true,
		"entry": [Vector4(5.50, 455, 230, 60), Vector4(8.35, 685, 395, 65)],
		"exit": [Vector4(5.68, 408, 194, 52), Vector4(8.35, 50, 420, 65)]},
	"horizontal_intro": {"label": "하역 크레인", "motif": "frame",
		"entry": [Vector4(5.71, 574, 646, 46), Vector4(9.83, -100, 642, 49)],
		"exit": [Vector4(5.94, -100, 643, 52), Vector4(10.13, 568, 652, 56)]},
	"horizontal_wind": {"label": "창고 운반대", "motif": "frame", "drift": 5.0,
		"entry": [Vector4(5.74, -100, 647, 53), Vector4(5.74, 980, 240, 48), Vector4(9.86, 579, 641, 43)],
		"exit": [Vector4(5.97, 579, 641, 46), Vector4(5.97, -100, 240, 48), Vector4(10.16, -100, 642, 49)]},
	"transport_combo": {"label": "농장 풍력기", "motif": "rotor", "drift": 7.0,
		"entry": [Vector4(5.68, 568, 652, 47), Vector4(9.80, -100, 661, 51)],
		# Allow a late turn after the second pickup. Keep both turns and the exit duration.
		"exit": [Vector4(6.01, -100, 636, 53), Vector4(10.10, 548, 672, 43)]},
	"screen_lift_intro": {"label": "공사장 철골", "motif": "frame", "drift": 6.0,
		"entry": [Vector4(5.71, -100, 664, 54), Vector4(5.71, 980, 240, 48), Vector4(9.83, 530, 690, 45)],
		"exit": [Vector4(5.94, 540, 680, 47), Vector4(5.94, -100, 240, 48), Vector4(10.13, -100, 662, 51)]},
	"screen_lift_practice": {"label": "작업장 차폐판", "motif": "screen", "drift": 8.0,
		"entry": [Vector4(5.74, 554, 666, 48), Vector4(9.86, -100, 672, 52)],
		"exit": [Vector4(5.97, -100, 673, 54), Vector4(10.16, 560, 660, 45)]},
	"observatory": {"label": "관측소 반사판", "motif": "dish", "drift": 8.0,
		"entry": [Vector4(5.68, -100, 659, 55), Vector4(9.80, 557, 663, 46)],
		"exit": [Vector4(5.91, 570, 650, 48), Vector4(10.10, -100, 673, 52)]},
	"slow_intro": {"label": "감속장 표지", "motif": "buoy", "drift": 5.0,
		"entry": [Vector4(5.71, 543, 677, 49), Vector4(5.71, -100, 240, 48), Vector4(9.83, -100, 670, 53)],
		"exit": [Vector4(5.94, -100, 676, 55), Vector4(5.94, 980, 240, 48), Vector4(10.13, 555, 665, 46)]},
	"relay": {"label": "중계 안테나", "motif": "dish", "drift": 10.0,
		"entry": [Vector4(5.74, -100, 660, 56), Vector4(9.86, 538, 682, 47)],
		"exit": [Vector4(5.97, 544, 676, 49), Vector4(10.16, -100, 690, 53), Vector4(14.35, 525, 695, 43)]},
	"anti_intro": {"label": "부유 실험체", "motif": "debris", "drift": 6.0,
		"entry": [Vector4(5.68, 579, 641, 50), Vector4(5.68, -100, 240, 48), Vector4(9.80, -100, 652, 54)],
		"exit": [Vector4(5.91, -100, 669, 56), Vector4(5.91, 980, 240, 48), Vector4(10.10, 555, 665, 47)]},
	"anti_practice": {"label": "편중 화물 잔해", "motif": "debris", "drift": 9.0,
		"entry": [Vector4(5.71, -100, 642, 44), Vector4(9.83, 554, 666, 48), Vector4(13.95, -100, 677, 52)],
		"exit": [Vector4(5.94, 555, 665, 50), Vector4(10.13, -100, 616, 54), Vector4(14.32, 511, 709, 45)]},
	"anti_combo": {"label": "필드 차폐판", "motif": "screen", "drift": 10.0,
		"entry": [Vector4(5.74, 562, 658, 51), Vector4(9.86, -100, 700, 55), Vector4(13.98, 528, 692, 46)],
		"exit": [Vector4(5.97, -100, 661, 44), Vector4(10.16, 517, 703, 48), Vector4(14.35, -100, 648, 52)]},
	"anti_advanced": {"label": "구조 구역 잔해", "motif": "debris", "drift": 11.0,
		"entry": [Vector4(5.68, -100, 679, 45), Vector4(9.80, 529, 691, 49), Vector4(13.92, -100, 694, 53)],
		"exit": [Vector4(5.91, 528, 692, 51), Vector4(10.10, -100, 693, 55), Vector4(14.29, 505, 715, 46)]},
}


static func for_stage(stage_id: String) -> Dictionary:
	return ROUTES.get(stage_id, TRAINING)
