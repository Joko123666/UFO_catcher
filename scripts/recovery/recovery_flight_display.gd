extends RefCounted

const Flight := preload("res://scripts/recovery/recovery_flight_dodge.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Environments := preload("res://assets/backgrounds/flight_environments.png")
const ObstacleArt := preload("res://assets/sprites/flight_obstacles.png")
const Ship := preload("res://assets/sprites/ufo_integrated.png")
const Liveries := preload("res://scripts/recovery/recovery_liveries.gd")
const Debris := preload("res://assets/sprites/rock.png")
const BOARD := Rect2(Vector2(160, 220), Flight.FIELD_SIZE)
const HAZARD := Color("#ffab76")
const OBSTACLE_REGIONS := {
	"buoy": Rect2(90, 65, 332, 425),
	"rotor": Rect2(533, 7, 466, 496),
	"sign": Rect2(1037, 107, 487, 347),
	"frame": Rect2(8, 670, 485, 269),
	"screen": Rect2(521, 639, 493, 276),
	"dish": Rect2(1127, 527, 387, 471),
}


static func draw(canvas: CanvasItem, flight: Dictionary, stage_id: String, escaping: bool, waiting: bool, destination: String, play_size: Vector2) -> void:
	var clock: float = flight.animation_time
	var progress: float = flight.progress
	var position: Vector2 = flight.position
	var direction := -1.0 if escaping else 1.0
	var ship := BOARD.position + position
	var ship_color := HAZARD if flight.impact else UI.ACCENT
	var font := ThemeDB.fallback_font

	canvas.draw_rect(Rect2(Vector2.ZERO, play_size), UI.BACKGROUND)
	_draw_environment(canvas, stage_id, position, progress, clock, direction)
	for warning: Vector2 in flight.warnings:
		_draw_warning(canvas, warning, escaping, clock)
	for obstacle: Rect2 in flight.obstacles:
		_draw_obstacle(canvas, Rect2(BOARD.position + obstacle.position, obstacle.size), flight.motif, clock)
	if flight.impact:
		_draw_impact(canvas, BOARD.position + Vector2(flight.impact_position), flight.impact_age)
	if escaping and clock < 0.55 and not waiting:
		var pulse := clock / 0.55
		canvas.draw_arc(ship, 44 + pulse * 48, 0, TAU, 48, Color(UI.ACCENT, 1.0 - pulse), 4, true)
	var livery: String = flight.get("livery", Liveries.STANDARD)
	var palette: Dictionary = Liveries.OPTIONS[livery]
	var lights: Color = ship_color if flight.impact or livery == Liveries.STANDARD else palette.light
	_draw_ship(canvas, ship, flight.movement, clock, direction, lights, palette.paint)
	_draw_frame(canvas, progress, clock)

	var heading := ("↑ 이탈" if escaping else "↓ 진입") + "  /  " + str(flight.label)
	canvas.draw_string(font, Vector2(160, 156), heading, HORIZONTAL_ALIGNMENT_LEFT, 1120, 42, UI.TEXT)
	canvas.draw_rect(Rect2(160, 179, 1120, 8), Color("#284657"))
	canvas.draw_rect(Rect2(160, 179, 1120 * progress, 8), UI.ACCENT)
	var instruction := "Enter · 시작" if waiting else "W / A / S / D · 장애물 피하기"
	if flight.impact:
		instruction = "충돌 · 선체와 화물 손상" if escaping else "충돌 · 선체 손상"
	canvas.draw_string(font, Vector2(160, 932), instruction, HORIZONTAL_ALIGNMENT_CENTER, 1120, 33, ship_color)
	if not escaping and not destination.is_empty():
		canvas.draw_string(font, Vector2(160, 988), "도착 지점 · " + destination, HORIZONTAL_ALIGNMENT_CENTER, 1120, 24, UI.MUTED)


static func environment_region(stage_id: String) -> Rect2:
	var tile := Vector2.ZERO
	match stage_id:
		"horizontal_intro", "horizontal_wind", "screen_lift_intro", "screen_lift_practice":
			tile = Vector2.RIGHT
		"observatory", "slow_intro", "relay":
			tile = Vector2.DOWN
		"anti_intro", "anti_practice", "anti_combo", "anti_advanced":
			tile = Vector2.ONE
	var tile_size := (Environments.get_size() * 0.5).floor()
	return Rect2(tile_size * tile, tile_size).grow(-2.0)


static func _draw_environment(canvas: CanvasItem, stage_id: String, position: Vector2, progress: float, clock: float, direction: float) -> void:
	var tile := environment_region(stage_id)
	var crop_size := tile.size * 0.92
	var drift := (position / Flight.FIELD_SIZE - Vector2(0.5, 0.5)) * Vector2(22, 9)
	drift.y += lerpf(-10.0, 10.0, progress) * direction
	var source := Rect2(tile.get_center() - crop_size * 0.5 + drift, crop_size)
	canvas.draw_texture_rect_region(Environments, BOARD, source)
	canvas.draw_rect(BOARD, Color(0.025, 0.07, 0.12, 0.17))
	for index in range(16):
		var offset := Vector2(fposmod(index * 193.7, BOARD.size.x), fposmod(index * 89.9 - clock * 25.0 * direction, BOARD.size.y))
		var point := BOARD.position + offset
		var end := (point + Vector2(0, -direction * (6 + index % 4 * 4))).clamp(BOARD.position, BOARD.end)
		canvas.draw_line(point, end, Color(UI.ACCENT, 0.12), 1.5, true)


static func _draw_frame(canvas: CanvasItem, progress: float, clock: float) -> void:
	var cue := maxf(1.0 - smoothstep(0.0, 0.75, clock), smoothstep(0.93, 1.0, progress))
	canvas.draw_rect(BOARD, Color(UI.ACCENT, 0.40), false, 2)
	var color := Color(UI.ACCENT, 0.55 + cue * 0.35)
	var length := lerpf(16.0, 34.0, cue)
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var point: Vector2 = BOARD.position + BOARD.size * corner
		var inward: Vector2 = Vector2.ONE - corner * 2.0
		canvas.draw_line(point, point + Vector2(inward.x * length, 0), color, 3.0, true)
		canvas.draw_line(point, point + Vector2(0, inward.y * length), color, 3.0, true)


static func _draw_warning(canvas: CanvasItem, span: Vector2, escaping: bool, clock: float) -> void:
	var direction := 1.0 if escaping else -1.0
	var y := BOARD.position.y + 6.0 if escaping else BOARD.end.y - 6.0
	var left := BOARD.position.x + span.x
	var right := BOARD.position.x + span.y
	var pulse := 0.5 + 0.5 * sin(clock * 7.0)
	var color := Color(HAZARD, lerpf(0.66, 1.0, pulse))
	canvas.draw_rect(Rect2(left, y if escaping else y - 20, right - left, 20), Color(HAZARD, 0.08 + 0.10 * pulse))
	canvas.draw_dashed_line(Vector2(left, y), Vector2(right, y), color, 3, 12)
	for x in [left + 10, (left + right) * 0.5, right - 10]:
		var tip := Vector2(x, y + direction * (10 + 3 * pulse))
		canvas.draw_polyline(PackedVector2Array([tip + Vector2(-5, -direction * 5), tip, tip + Vector2(5, -direction * 5)]), color, 2, true)


static func _draw_obstacle(canvas: CanvasItem, bounds: Rect2, motif: String, clock: float) -> void:
	canvas.draw_rect(bounds, Color("#381f24"))
	canvas.draw_rect(bounds, HAZARD, false, 2)
	if bounds.size.y < 12.0:
		return
	var center := bounds.get_center()
	var region: Rect2 = OBSTACLE_REGIONS.get(motif, Rect2(Vector2.ZERO, Debris.get_size()))
	var texture := ObstacleArt if OBSTACLE_REGIONS.has(motif) else Debris
	var fit := maxf(0.0, minf((bounds.size.x - 36.0) / region.size.x, (bounds.size.y - 6.0) / region.size.y))
	var size := region.size * fit
	canvas.draw_texture_rect_region(texture, Rect2(center - size * 0.5, size), region)
	var light := Color(HAZARD, 0.65 + sin(clock * 6.0 + bounds.position.x * 0.03) * 0.23)
	for side in [-1, 1]:
		var mark := center + Vector2(side * (bounds.size.x * 0.5 - 12.0), 0)
		canvas.draw_line(mark + Vector2(-4, 4), mark + Vector2(4, -4), light, 2, true)


static func _draw_ship(canvas: CanvasItem, center: Vector2, movement: Vector2, clock: float, direction: float, color: Color, paint: Color) -> void:
	var rear := (Vector2(0, -direction) - movement / 320.0).normalized()
	var thrust := 0.5 + 0.5 * sin(clock * 15.0)
	for index in range(2):
		var start := center + Vector2((index * 2 - 1) * 17, -direction * 8.0)
		var tip := (start + rear * (26 + 8 * thrust + movement.length() * 0.025)).clamp(BOARD.position, BOARD.end)
		canvas.draw_line(start, tip, Color(color, 0.27), 7, true)
		canvas.draw_line(start, start.lerp(tip, 0.75), Color(color, 0.72), 2, true)
	var clearance := minf(center.y - BOARD.position.y, BOARD.end.y - center.y) - Flight.SHIP_HALF_SIZE.y
	var bank := clampf(movement.x / 2100.0, -0.17, 0.17) * clampf(clearance / 7.0, 0.0, 1.0)
	canvas.draw_set_transform(center, bank)
	var size := Flight.SHIP_HALF_SIZE * 2.0
	var modulation := Color(1.0, 0.82, 0.64) if color == HAZARD else paint.lerp(Color.WHITE,0.2)
	canvas.draw_texture_rect(Ship, Rect2(-size * 0.5, size), false, modulation)
	if paint != Color.WHITE and color != HAZARD:
		# Carry the canopy and running lights into the small flight silhouette.
		canvas.draw_polyline(PackedVector2Array([Vector2(-11,-11.5), Vector2(-7,-14), Vector2(0,-15), Vector2(7,-14), Vector2(11,-11.5)]),color,2,true)
		for side in [-1,1]:
			canvas.draw_circle(Vector2(side * 6,-5.5),1.4,color)
			canvas.draw_circle(Vector2(side * 18,-4),1.4,color)
	canvas.draw_set_transform(Vector2.ZERO)
	for side in [-1, 1]:
		var tip := center + Vector2(side * Flight.SHIP_HALF_SIZE.x, 0)
		canvas.draw_line(tip - Vector2(side * 5, 0), tip, color, 2, true)


static func _draw_impact(canvas: CanvasItem, center: Vector2, age: float) -> void:
	var fade := 1.0 - clampf(age / 0.65, 0.0, 1.0)
	var distance := 26.0 + 72.0 * age
	for index in range(9):
		var direction := Vector2.RIGHT.rotated(index * TAU / 9.0 + 0.18)
		var start := (center + direction * distance).clamp(BOARD.position, BOARD.end)
		var end := (start + direction * (6.0 + (index % 3) * 3.0) * fade).clamp(BOARD.position, BOARD.end)
		canvas.draw_line(start, end, Color(HAZARD, 0.9 * fade), 2.8, true)
