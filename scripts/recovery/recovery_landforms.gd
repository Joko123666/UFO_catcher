extends RefCounted

# Ordered (x, y) pairs in recovery world coordinates. Duplicate x makes a
# vertical face. Flat runs are intentional landing shelves for cargo and props.
const PROFILES := [
	# Valley grass, alpine pasture, and beach. Easy returns into the first bay.
	[0,816, 64,821, 118,849, 201,927, 260,971, 330,1000, 770,1000, 842,978, 932,923, 1010,897, 1080,900, 1198,945, 1270,942, 1354,893, 1440,861],
	[0,685, 88,700, 147,753, 188,830, 270,908, 410,1000, 650,1000, 747,956, 891,862, 965,836, 1062,836, 1160,869, 1228,852, 1288,805, 1355,718, 1440,684],
	[0,837, 64,827, 122,853, 219,940, 282,1000, 878,1000, 954,937, 1038,911, 1110,918, 1195,955, 1241,949, 1325,862, 1382,827, 1440,818],
	# Port, sorter, wheat hills, construction site, smelter.
	[0,533, 100,533, 100,652, 216,652, 216,798, 310,798, 310,1000, 650,1000, 691,949, 793,949, 844,1000, 1225,1000, 1225,875, 1340,875, 1340,661, 1440,661],
	[0,610, 132,610, 132,768, 222,768, 222,917, 288,917, 360,1000, 980,1000, 1104,855, 1248,855, 1248,688, 1350,688, 1350,495, 1440,495],
	[0,768, 66,790, 112,832, 176,944, 236,1000, 526,1000, 561,963, 620,963, 665,988, 740,948, 886,948, 910,968, 965,1000, 1052,1000, 1103,977, 1204,876, 1284,843, 1350,848, 1440,889],
	[0,475, 103,475, 103,692, 209,692, 209,815, 300,815, 424,1000, 734,1000, 734,928, 899,928, 934,1000, 1070,1000, 1254,771, 1372,771, 1372,536, 1440,536],
	# Steel shop floor meets the belt top. Keep the motor recessed and props on side shelves.
	[0,570, 108,570, 108,815, 250,815, 367,976, 943,976, 943,1000, 1137,1000, 1220,890, 1280,890, 1280,645, 1380,645, 1380,476, 1440,476],
	# Observatory rock, glacial wind tunnel and red sandstone relay.
	[0,605, 54,627, 95,734, 120,872, 195,1000, 1044,1000, 1082,890, 1110,780, 1195,780, 1240,697, 1295,657, 1349,526, 1440,502],
	[0,571, 74,553, 133,635, 161,778, 221,820, 302,947, 430,994, 460,994, 470,1000, 985,1000, 985,980, 1048,980, 1110,876, 1140,690, 1232,674, 1290,555, 1359,490, 1440,506],
	[0,565, 115,565, 138,694, 211,694, 246,838, 311,858, 371,963, 430,1000, 985,1000, 985,980, 1058,980, 1150,850, 1174,810, 1280,810, 1280,724, 1360,724, 1360,598, 1440,598],
	# Gravity lab, quarry, terraced farm, and ruined outpost.
	[0,466, 115,466, 115,728, 264,728, 351,849, 351,1000, 598,1000, 665,916, 886,916, 950,1000, 1052,1000, 1155,884, 1155,754, 1335,754, 1335,499, 1440,499],
	[0,677, 94,677, 128,782, 200,782, 248,915, 325,1000, 724,1000, 770,926, 894,926, 942,1000, 1050,1000, 1102,924, 1139,900, 1202,790, 1294,790, 1334,634, 1440,634],
	[0,591, 78,588, 126,686, 215,686, 255,805, 320,805, 373,927, 414,1000, 625,1000, 656,947, 710,947, 752,980, 826,980, 878,888, 1056,888, 1107,828, 1196,828, 1266,712, 1360,712, 1403,605, 1440,602],
	[0,542, 72,542, 72,710, 118,710, 118,1000, 565,1000, 617,982, 764,982, 814,1000, 1322,1000, 1322,780, 1374,780, 1374,450, 1440,450],
	# Training hangar. Keep the two practice spawns on level ground.
	[0,688, 86,688, 86,865, 146,865, 224,1000, 1060,1000, 1205,838, 1340,838, 1340,688, 1440,688],
]


static func region(stage: Dictionary) -> int:
	if not stage.get("sandbox_features",{}).get("terrain",true):
		return -1
	return 15 if stage.get("training",false) else int(stage.get("region",-1))


static func outline(index: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	if index >= 0:
		var values: Array = PROFILES[index]
		for i in range(0, values.size(), 2):
			line.append(Vector2(values[i], values[i+1]))
	return line


# Highest surface under the entire footprint, including both sides of steps.
static func floor_y(line: PackedVector2Array, left: float, right: float, base := 1000.0) -> float:
	var result := base
	for i in range(1,line.size()):
		var a := line[i-1]
		var b := line[i]
		if a.x > right: break
		if b.x < left: continue
		if a.x == b.x:
			result = minf(result,minf(a.y,b.y))
		else:
			var x := maxf(left,a.x) if a.y <= b.y else minf(right,b.x)
			result = minf(result,lerpf(a.y,b.y,(x-a.x)/(b.x-a.x)))
	return result


static func flat_slot(line: PackedVector2Array, left: float, right: float, base: float) -> float:
	if line.is_empty(): return base
	for i in range(1,line.size()):
		var a := line[i-1]
		var b := line[i]
		if a.x <= left and right <= b.x and a.y == b.y:
			return a.y
	return INF
