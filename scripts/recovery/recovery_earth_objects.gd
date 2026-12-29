extends RefCounted

# New IDs append to the legacy physics fixtures; old saved/test indices remain
# valid. Mass uses the existing normalized gameplay scale, not real-world kg.
const FIRST_INDEX := 16
# Part position and size describe mass distribution. Optional convex hulls
# follow the visible outline in body-local pixels (origin at image center).
const OBJECTS := [
	{"id":"milk_can","name":"우유통","label":"우유통","description":"뚜껑이 위쪽 · 세워서 운반","earth_object":true,"mass":1.15,"health":85.0,"fragility":1.05,"shape":"polygon","points":[Vector2(-19,-18), Vector2(-13,-37), Vector2(-1,-45), Vector2(1,-45), Vector2(13,-37), Vector2(19,-18), Vector2(18.5,40), Vector2(13,44), Vector2(-13,44), Vector2(-18.5,40)],"size":Vector2(45,92),"color":Color("b4cbd1"),"detail":Color("546f7a"),"recovery_width":94.0},
	{"id":"scarecrow","name":"허수아비","label":"허수아비","description":"넓은 팔과 긴 기둥 · 자세를 맞춰 회수","earth_object":true,"mass":2.4,"health":100.0,"fragility":1.05,"shape":"box","size":Vector2(104,124),"color":Color("c89853"),"detail":Color("5d4933"),"recovery_width":144.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(0,-38), "size":Vector2(55,40), "mass":0.5,
				"hulls":[[Vector2(-18,-44), Vector2(-14,-54), Vector2(-7,-61), Vector2(7,-61), Vector2(15,-54), Vector2(19,-44), Vector2(11,-17), Vector2(-10,-17)],
				         [Vector2(-36,-36), Vector2(-26,-43), Vector2(-17,-47), Vector2(18,-47), Vector2(26,-45), Vector2(37,-36), Vector2(32,-28), Vector2(11,-20), Vector2(-10,-20), Vector2(-33,-28)]]},
			{"position":Vector2(0,-7), "size":Vector2(98,18), "mass":0.5,
				"hulls":[[Vector2(-50,-12), Vector2(-47,-16), Vector2(48,-16), Vector2(50,-8), Vector2(47,-2), Vector2(32,1), Vector2(-32,1), Vector2(-48,-2)]]},
			{"position":Vector2(0,9), "size":Vector2(38,44), "mass":0.9,
				"hulls":[[Vector2(-22,30), Vector2(-12,-19), Vector2(12,-19), Vector2(22,30), Vector2(13,33), Vector2(-15,33)]]},
			{"position":Vector2(0,46), "size":Vector2(9,31), "mass":0.5,
				"hulls":[[Vector2(-4,31), Vector2(5,31), Vector2(5,58), Vector2(3,61), Vector2(-4,61)]]}
		]},
	{"id":"safe","name":"금고","label":"금고","description":"단단하고 무거운 본체 · 속도를 조절해 운반","earth_object":true,"mass":5.4,"health":170.0,"fragility":0.65,"shape":"box","size":Vector2(84,76),"color":Color("687c86"),"detail":Color("2f424e"),"recovery_width":118.0},
	{"id":"washing_machine","name":"세탁기","label":"세탁기","description":"오른쪽 모터에 무게 집중 · 문과 상단을 확인","earth_object":true,"mass":2.4,"health":110.0,"fragility":1.05,"shape":"box","size":Vector2(96,66),"color":Color("d8e2dd"),"detail":Color("4c7681"),"recovery_width":118.0,
		"mass_parts":[{"position":Vector2(-24,0),"size":Vector2(48,66),"mass":.6},{"position":Vector2(24,0),"size":Vector2(48,66),"mass":1.8}]},
	{"id":"hay_bale","name":"건초 더미","label":"건초","description":"둥근 건초 묶음 · 굴러가는 움직임 주의","earth_object":true,"mass":.8,"health":95.0,"fragility":0.85,"shape":"circle","size":Vector2(68,68),"color":Color("d3ac55"),"detail":Color("806027"),"recovery_width":100.0},
	{"id":"gas_cylinder","name":"가스통","label":"가스통","description":"아래쪽 본체가 무거운 통 · 밸브가 위쪽","earth_object":true,"mass":1.4,"health":130.0,"fragility":0.85,"shape":"capsule","size":Vector2(34,132),"color":Color("c27954"),"detail":Color("584034"),"recovery_width":156.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(0,7), "size":Vector2(33,106), "mass":0.9,
				"hulls":[[Vector2(-16.5,-32), Vector2(-14,-40), Vector2(-7,-46), Vector2(7,-46), Vector2(14,-40), Vector2(16.5,-32), Vector2(16.5,54), Vector2(12,62), Vector2(-12,62), Vector2(-16.5,54)]]},
			{"position":Vector2(0,-55), "size":Vector2(14,22), "mass":0.1,
				"hulls":[[Vector2(-10,-62), Vector2(-2,-65), Vector2(12,-60), Vector2(12,-55), Vector2(5,-44), Vector2(-5,-44)]]},
			{"position":Vector2(0,63), "size":Vector2(21,5), "mass":0.4}
		]},
	{"id":"bench","name":"공원 벤치","label":"벤치","description":"등받이와 다리 사이 빈 공간 · 가로 자세 확인","earth_object":true,"mass":3.2,"health":120.0,"fragility":0.9,"shape":"box","size":Vector2(144,80),"color":Color("a97b4d"),"detail":Color("423c35"),"recovery_width":166.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(0,-26), "size":Vector2(130,29), "mass":1.2,
				"hulls":[[Vector2(-65,-35), Vector2(-61,-40), Vector2(61,-40), Vector2(65,-35), Vector2(65,-26), Vector2(59,-24), Vector2(-59,-24), Vector2(-65,-26)],
				         [Vector2(-65,-20), Vector2(-59,-22), Vector2(59,-22), Vector2(65,-20), Vector2(65,-11), Vector2(59,-8), Vector2(-59,-8), Vector2(-65,-11)]]},
			{"position":Vector2(0,5), "size":Vector2(144,19), "mass":1,
				"hulls":[[Vector2(-72,5), Vector2(-62,-4), Vector2(62,-4), Vector2(72,5), Vector2(71,14), Vector2(-71,14)]]},
			{"position":Vector2(-52,25), "size":Vector2(17,27), "mass":0.5,
				"hulls":[[Vector2(-60,14), Vector2(-44,14), Vector2(-44,40), Vector2(-60,40)],
				         [Vector2(-52,-25), Vector2(-41,-25), Vector2(-41,0), Vector2(-52,0)]]},
			{"position":Vector2(52,25), "size":Vector2(17,27), "mass":0.5,
				"hulls":[[Vector2(44,14), Vector2(60,14), Vector2(60,40), Vector2(44,40)],
				         [Vector2(41,-25), Vector2(52,-25), Vector2(52,0), Vector2(41,0)]]}
		]},
	{"id":"road_sign","name":"삼각 도로 표지판","label":"표지판","description":"아래로 치우친 중심 · 꼭짓점과 넓은 면 확인","earth_object":true,"mass":2.0,"health":125.0,"fragility":0.8,"shape":"polygon","points":[Vector2(-43,32), Vector2(-3,-43), Vector2(3,-43), Vector2(43,32), Vector2(43,39), Vector2(38,43), Vector2(-38,43), Vector2(-43,39)],"size":Vector2(88,88),"color":Color("dc644f"),"detail":Color("f2e4bc"),"recovery_width":116.0},
	{"id":"chair","name":"나무 의자","label":"의자","description":"등받이와 앞다리 사이 빈 공간 · 기울기 확인","earth_object":true,"mass":2.8,"health":90.0,"fragility":1.2,"shape":"box","size":Vector2(104,112),"color":Color("ae8153"),"detail":Color("5c402e"),"recovery_width":138.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(-34,1), "size":Vector2(21,110), "mass":1.3,
				"hulls":[[Vector2(-52,-51), Vector2(-47,-55), Vector2(-35,-55), Vector2(-32,-52), Vector2(-23,-6), Vector2(-24,20), Vector2(-42,20)],
				         [Vector2(-47,55), Vector2(-42,8), Vector2(-22,8), Vector2(-23,21), Vector2(-31,55)]]},
			{"position":Vector2(12,11), "size":Vector2(69,27), "mass":1,
				"hulls":[[Vector2(-25,-6), Vector2(47,-6), Vector2(51,-3), Vector2(51,6), Vector2(43,21), Vector2(-25,21)]]},
			{"position":Vector2(34,38), "size":Vector2(17,34), "mass":0.5,
				"hulls":[[Vector2(20,10), Vector2(44,10), Vector2(44,52), Vector2(41,55), Vector2(29,55)]]}
		]},
	{"id":"table","name":"식탁","label":"식탁","description":"넓은 상판과 두 다리 · 가로 방향으로 회수","earth_object":true,"mass":3.0,"health":110.0,"fragility":1.0,"shape":"box","size":Vector2(120,108),"color":Color("bd935c"),"detail":Color("64462c"),"recovery_width":146.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(0,-37), "size":Vector2(119,34), "mass":1.8,
				"hulls":[[Vector2(-59,-48), Vector2(-53,-54), Vector2(53,-54), Vector2(59,-48), Vector2(59,-27), Vector2(-59,-27)],
				         [Vector2(-50,-27), Vector2(50,-27), Vector2(50,-12), Vector2(-50,-12)]]},
			{"position":Vector2(-41,14), "size":Vector2(21,79), "mass":0.6,
				"hulls":[[Vector2(-51,-27), Vector2(-29,-27), Vector2(-29,40), Vector2(-36,53), Vector2(-49,53), Vector2(-51,50)]]},
			{"position":Vector2(41,14), "size":Vector2(21,79), "mass":0.6,
				"hulls":[[Vector2(29,-27), Vector2(51,-27), Vector2(51,50), Vector2(49,53), Vector2(36,53), Vector2(29,40)]]}
		]},
	{"id":"barbell","name":"바벨","label":"바벨","description":"양쪽 원판에 무게 집중 · 회전 관성 확인","earth_object":true,"mass":4.0,"health":160.0,"fragility":0.65,"shape":"box","size":Vector2(124,64),"color":Color("8b949b"),"detail":Color("3c4651"),"recovery_width":148.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(-40,0), "size":Vector2(32,61), "mass":1.8,
				"hulls":[[Vector2(-57,-16), Vector2(-47,-28), Vector2(-36,-31), Vector2(-28,-30), Vector2(-25,-14), Vector2(-25,14), Vector2(-28,31), Vector2(-46,29), Vector2(-57,19)],
				         [Vector2(-62,-4), Vector2(-55,-6), Vector2(-55,6), Vector2(-62,4)]]},
			{"position":Vector2(0,0), "size":Vector2(52,11), "mass":0.4,
				"hulls":[[Vector2(-26,-11), Vector2(-20,-10), Vector2(-19,10), Vector2(-26,11)],
				         [Vector2(-20,-5), Vector2(20,-5), Vector2(20,5), Vector2(-20,5)],
				         [Vector2(19,10), Vector2(20,-10), Vector2(26,-11), Vector2(26,11)]]},
			{"position":Vector2(40,0), "size":Vector2(32,61), "mass":1.8,
				"hulls":[[Vector2(25,-14), Vector2(28,-30), Vector2(36,-31), Vector2(47,-28), Vector2(57,-16), Vector2(57,19), Vector2(46,29), Vector2(28,31), Vector2(25,14)],
				         [Vector2(55,-6), Vector2(62,-4), Vector2(62,4), Vector2(55,6)]]}
		]},
	{"id":"statue","name":"청동 동상","label":"동상","description":"받침에 무게 집중 · 머리와 팔까지 안쪽에 정렬","earth_object":true,"mass":5.0,"health":145.0,"fragility":0.85,"shape":"box","size":Vector2(104,136),"color":Color("789c83"),"detail":Color("3f6051"),"recovery_width":166.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(-1,-54), "size":Vector2(21,25), "mass":0.5,
				"hulls":[[Vector2(-12,-47), Vector2(-10,-62), Vector2(-5,-67), Vector2(3,-67), Vector2(8,-63), Vector2(10,-47), Vector2(9,-41), Vector2(-10,-41)]]},
			{"position":Vector2(0,-14), "size":Vector2(26,44), "mass":1.4,
				"hulls":[[Vector2(-13,-38), Vector2(13,-38), Vector2(13,8), Vector2(-13,8)]]},
			{"position":Vector2(0,-34), "size":Vector2(90,13), "mass":0.4,
				"hulls":[[Vector2(-51,-37), Vector2(-45,-39), Vector2(-12,-42), Vector2(12,-42), Vector2(45,-39), Vector2(51,-37), Vector2(51,-34), Vector2(34,-29), Vector2(14,-26), Vector2(-14,-26), Vector2(-34,-29), Vector2(-51,-34)]]},
			{"position":Vector2(-11,26), "size":Vector2(12,41), "mass":0.25,
				"hulls":[[Vector2(-17,45), Vector2(-16,-3), Vector2(0,-3), Vector2(0,8), Vector2(-8,45)]]},
			{"position":Vector2(11,26), "size":Vector2(12,41), "mass":0.25,
				"hulls":[[Vector2(0,-3), Vector2(16,-3), Vector2(16,45), Vector2(8,45), Vector2(0,8)]]},
			{"position":Vector2(0,58), "size":Vector2(75,19), "mass":2.2,
				"hulls":[[Vector2(-38,67), Vector2(-37,53), Vector2(-26,45), Vector2(26,45), Vector2(37,53), Vector2(38,67)],
				         [Vector2(-26,45), Vector2(-16,37), Vector2(-9,37), Vector2(-9,45)],
				         [Vector2(9,37), Vector2(16,37), Vector2(26,45), Vector2(9,45)]]}
		]},
	{"id":"wooden_crate","name":"목재 상자","label":"상자","description":"위쪽 취급 표시 · 기본 운반과 짧은 회전","earth_object":true,"mass":2.4,"health":100.0,"fragility":1.0,"shape":"box","size":Vector2(64,72),"color":Color("bd9258"),"detail":Color("6d472d"),"recovery_width":96.0,"direction_marker":true},
	{"id":"cow","name":"젖소","label":"젖소","description":"몸통·머리·다리의 다른 무게 · 머리와 발굽까지 회수","earth_object":true,"mass":3.2,"health":80.0,"fragility":1.2,"shape":"box","size":Vector2(112,104),"color":Color("e7e3d5"),"detail":Color("3b4144"),"recovery_width":138.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(-9,-7), "size":Vector2(78,51), "mass":1.9,
				"hulls":[[Vector2(-51,-19), Vector2(-48,-29), Vector2(-36,-34), Vector2(20,-34), Vector2(33,-9), Vector2(21,19), Vector2(-20,22), Vector2(-46,16)]]},
			{"position":Vector2(36,-24), "size":Vector2(34,34), "mass":0.8,
				"hulls":[[Vector2(15,-34), Vector2(23,-40), Vector2(45,-41), Vector2(55,-19), Vector2(55,-13), Vector2(47,-6), Vector2(30,-10)]]},
			{"position":Vector2(-36,33), "size":Vector2(18,37), "mass":0.2,
				"hulls":[[Vector2(-46,13), Vector2(-26,13), Vector2(-25,50), Vector2(-41,51), Vector2(-45,43)],
				         [Vector2(-29,16), Vector2(-10,16), Vector2(-19,29), Vector2(-28,30)]]},
			{"position":Vector2(14,34), "size":Vector2(15,35), "mass":0.2,
				"hulls":[[Vector2(4,17), Vector2(22,17), Vector2(22,50), Vector2(8,50)]]},
			{"position":Vector2(32,-45), "size":Vector2(6,12), "mass":0.05,
				"hulls":[[Vector2(28,-39), Vector2(31,-51), Vector2(34,-51), Vector2(35,-40)],
				         [Vector2(39,-40), Vector2(43,-51), Vector2(46,-51), Vector2(46,-40)]]},
			{"position":Vector2(-51,4), "size":Vector2(7,47), "mass":0.05,
				"hulls":[[Vector2(-55,16), Vector2(-51,-22), Vector2(-47,-22), Vector2(-46,24), Vector2(-52,30)]]}
		]},
	{"id":"tractor","name":"트랙터","label":"트랙터","description":"큰 뒷바퀴와 높은 운전석 · 우회 뒤 자세 정렬","earth_object":true,"mass":4.0,"health":155.0,"fragility":0.75,"shape":"box","size":Vector2(160,112),"color":Color("c26c45"),"detail":Color("35444a"),"recovery_width":180.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(27,14), "size":Vector2(90,47), "mass":1.5,
				"hulls":[[Vector2(-8,-22), Vector2(45,-22), Vector2(65,-19), Vector2(73,-13), Vector2(74,22), Vector2(67,32), Vector2(-8,32)],
				         [Vector2(31,-21), Vector2(34,-47), Vector2(45,-47), Vector2(45,-21)]]},
			{"position":Vector2(-23,-27), "size":Vector2(62,53), "mass":0.8,
				"hulls":[[Vector2(-57,-20), Vector2(-51,-51), Vector2(-46,-55), Vector2(7,-55), Vector2(16,-17), Vector2(12,8), Vector2(-57,6)],
				         [Vector2(-76,-4), Vector2(-68,-15), Vector2(-54,-21), Vector2(-44,-14), Vector2(-45,12), Vector2(-72,4)]]},
			{"position":Vector2(-40,22), "size":Vector2(68,68), "mass":1.1, "shape":"circle"},
			{"position":Vector2(54,30), "size":Vector2(52,52), "mass":0.6, "shape":"circle"}
		]},
	{"id":"car","name":"소형 자동차","label":"자동차","description":"앞쪽 엔진에 무게 집중 · 차체와 바퀴까지 회수","earth_object":true,"mass":5.0,"health":135.0,"fragility":0.9,"shape":"box","size":Vector2(160,96),"color":Color("73a3c7"),"detail":Color("30434d"),"recovery_width":180.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(-10,8), "size":Vector2(131,45), "mass":1.3,
				"hulls":[[Vector2(-79,21), Vector2(-77,-3), Vector2(-54,-17), Vector2(37,-18), Vector2(64,-14), Vector2(76,-8), Vector2(79,20), Vector2(74,27), Vector2(28,31), Vector2(-27,31), Vector2(-76,26)]]},
			{"position":Vector2(-9,-30), "size":Vector2(78,29), "mass":1,
				"hulls":[[Vector2(-55,-16), Vector2(-40,-41), Vector2(-13,-47), Vector2(20,-44), Vector2(26,-40), Vector2(38,-16)]]},
			{"position":Vector2(54,4), "size":Vector2(43,34), "mass":1.8},
			{"position":Vector2(-43,29), "size":Vector2(37,37), "mass":0.45, "shape":"circle"},
			{"position":Vector2(47,29), "size":Vector2(37,37), "mass":0.45, "shape":"circle"}
		]},
	{"id":"ceramic_vase","name":"도자기 화병","label":"화병","description":"충격에 약한 도자기 · 낮은 속도로 운반","earth_object":true,"mass":1.2,"health":60.0,"fragility":1.5,"shape":"box","size":Vector2(56,92),"color":Color("d9c4a4"),"detail":Color("4b8393"),"recovery_width":98.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(0,9), "size":Vector2(53,52), "mass":0.9,
				"hulls":[[Vector2(-27,4), Vector2(-24,-5), Vector2(-12,-21), Vector2(12,-21), Vector2(25,-3), Vector2(27,9), Vector2(22,25), Vector2(14,36), Vector2(-14,36), Vector2(-25,19)]]},
			{"position":Vector2(0,-27), "size":Vector2(21,17), "mass":0.15},
			{"position":Vector2(0,-41), "size":Vector2(29,10), "mass":0.05,
				"hulls":[[Vector2(-16,-42), Vector2(-8,-45), Vector2(9,-45), Vector2(16,-42), Vector2(11,-34), Vector2(-11,-34)]]},
			{"position":Vector2(0,40), "size":Vector2(29,9), "mass":0.1}
		]},
	{"id":"potted_tree","name":"화분 나무","label":"화분","description":"흙과 화분에 무게 집중 · 넓은 가지까지 회수","earth_object":true,"mass":2.4,"health":95.0,"fragility":1.1,"shape":"box","size":Vector2(80,132),"color":Color("71945c"),"detail":Color("a16d4b"),"recovery_width":160.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(0,-26), "size":Vector2(78,78), "mass":0.35, "shape":"circle"},
			{"position":Vector2(0,19), "size":Vector2(12,18), "mass":0.25},
			{"position":Vector2(0,45), "size":Vector2(42,41), "mass":1.8,
				"hulls":[[Vector2(-24,27), Vector2(-6,23), Vector2(6,23), Vector2(24,27), Vector2(24,36), Vector2(16,62), Vector2(8,65), Vector2(-8,65), Vector2(-16,62), Vector2(-24,36)]]}
		]},
	{"id":"floor_lamp","name":"장스탠드","label":"스탠드","description":"무거운 조명갓이 위쪽 · 흔들림과 충격에 주의","earth_object":true,"mass":1.8,"health":65.0,"fragility":1.35,"shape":"box","size":Vector2(84,128),"color":Color("d6bd7b"),"detail":Color("637a7c"),"recovery_width":158.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(0,-37), "size":Vector2(64,45), "mass":1.2,
				"hulls":[[Vector2(-42,-23), Vector2(-23,-61), Vector2(-4,-63), Vector2(5,-63), Vector2(22,-61), Vector2(42,-23), Vector2(32,-18), Vector2(7,-15), Vector2(-7,-15), Vector2(-32,-18)]]},
			{"position":Vector2(0,14), "size":Vector2(12,62), "mass":0.25},
			{"position":Vector2(0,54), "size":Vector2(52,17), "mass":0.35,
				"hulls":[[Vector2(-27,50), Vector2(-9,45), Vector2(9,45), Vector2(27,50), Vector2(27,59), Vector2(4,64), Vector2(-4,64), Vector2(-27,59)]]}
		]},
	{"id":"wheelbarrow","name":"외바퀴 손수레","label":"손수레","description":"왼쪽 적재함과 바퀴에 무게 집중 · 긴 손잡이까지 회수","earth_object":true,"mass":3.6,"health":135.0,"fragility":.8,"shape":"box","size":Vector2(160,80),"color":Color("6e997a"),"detail":Color("465857"),"recovery_width":180.0,"geometry_visual":true,
		"mass_parts":[
			{"position":Vector2(-20,-10), "size":Vector2(88,39), "mass":2.6,
				"hulls":[[Vector2(-74,-23), Vector2(-70,-29), Vector2(24,-29), Vector2(31,-26), Vector2(26,-5), Vector2(15,12), Vector2(-34,12)]]},
			{"position":Vector2(55,-19), "size":Vector2(51,10), "mass":0.15,
				"hulls":[[Vector2(39,-24), Vector2(76,-24), Vector2(79,-21), Vector2(79,-16), Vector2(76,-14), Vector2(42,-14)],
				         [Vector2(15,11), Vector2(20,-19), Vector2(40,-24), Vector2(49,-23), Vector2(44,-14)],
				         [Vector2(44,-37), Vector2(56,-39), Vector2(77,-39), Vector2(79,-35), Vector2(77,-30), Vector2(44,-30)],
				         [Vector2(23,-23), Vector2(42,-36), Vector2(52,-38), Vector2(48,-29), Vector2(32,-13)]]},
			{"position":Vector2(9,24), "size":Vector2(8,25), "mass":0.2,
				"hulls":[[Vector2(-15,12), Vector2(-7,12), Vector2(9,34), Vector2(2,36)],
				         [Vector2(4,36), Vector2(6,12), Vector2(15,12), Vector2(12,34), Vector2(8,37)]]},
			{"position":Vector2(-53,18), "size":Vector2(50,43), "mass":0.65,
				"hulls":[[Vector2(-79,15), Vector2(-73,3), Vector2(-62,-2), Vector2(-44,-4), Vector2(-30,7), Vector2(-28,21), Vector2(-33,31), Vector2(-46,39), Vector2(-60,39), Vector2(-74,31)]]}
		]},
]

static func indices() -> Array:
	return range(FIRST_INDEX,FIRST_INDEX+OBJECTS.size())
