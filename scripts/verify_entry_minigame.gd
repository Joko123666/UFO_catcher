extends "res://scripts/verify_ui_ux.gd"

const Dodge := preload("res://scripts/recovery/recovery_flight_dodge.gd")
const Routes := preload("res://scripts/recovery/recovery_flight_routes.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Display := preload("res://scripts/recovery/recovery_flight_display.gd")
var checks: Array = []


func check(value: bool, message: String) -> void:
	checks.append({"passed": value, "check": message})
	super.check(value, message)


func held(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after":
		output_dir = "res://build/free_flight_20261106/ui"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	check(Routes.ROUTES.size() == Data.STAGE_CONFIGS.size(), "Every campaign stage has a route")
	var game := Dodge.new()
	for stage in Data.STAGE_CONFIGS:
		check(Routes.ROUTES.has(stage.id), "Stable campaign ID maps to a themed route: " + stage.id)
		var route := Routes.for_stage(stage.id)
		for escaping in [false, true]:
			game.reset(route, escaping)
			check(game.obstacles.size() >= 1 and game.obstacles.size() <= 5, "Bounded obstacle count: " + stage.id)
			check(game.snapshot().obstacles.size() > 0, "First obstacle starts visible: " + stage.id)
			check(not escaping or game.duration * Data.ESCAPE_FUEL_PER_SEC < Data.ESCAPE_FUEL_RESERVE, "Exit fits the reserve: " + stage.id)
			var clearance := true
			for tick in range(ceili(game.duration * 20.0)):
				clearance = clearance and has_passage(game, tick / 20.0)
			check(clearance, "Every encounter offers a wide horizontal passage: " + stage.id)

	# After the rotation lesson, allow time to switch attention back to flight.
	game.reset(Routes.for_stage("ranch"),true)
	game.update(5.5,Vector2.ZERO,1)
	game.update(0.35,Vector2.LEFT,1)
	game.update(game.duration,Vector2.ZERO,1)
	check(game.hits==0 and game.complete,"A late first move still clears the milk-can exit")
	game.reset(Routes.for_stage("ranch"),true)
	game.update(game.duration,Vector2.ZERO,1)
	check(game.hits==1,"The same exit still requires steering")
	# M6: a late right turn after pickup, then back left for the second rotor.
	var farm := Routes.for_stage("transport_combo")
	for delay in [5.40, 5.45]:
		game.reset(farm, true)
		game.update(delay, Vector2.ZERO, 1)
		game.update(0.30, Vector2.RIGHT, 1)
		game.update(9.12 - game.elapsed, Vector2.ZERO, 1)
		game.update(0.60, Vector2.LEFT, 1)
		game.update(game.duration, Vector2.ZERO, 1)
		check(game.hits == 0 and game.complete, "Farm late steering clears both rotors at %.2fs" % delay)
	game.reset(farm, true)
	game.update(game.duration, Vector2.ZERO, 1)
	check(game.hits == 2, "Both farm rotors still penalize a stationary ship")
	game.reset(Routes.TRAINING, false)
	var start := game.position
	game.update(0.0, Vector2.LEFT, 1)
	check(game.elapsed == 0.0 and game.position == start, "Zero delta changes nothing")
	game.update(0.23, Vector2.LEFT, 1)
	check(is_equal_approx(game.position.x, start.x - 82.8), "Movement is proportional to the hold, with no snap")
	var stopped := game.position
	game.update(0.15, Vector2.ZERO, 1)
	check(game.position == stopped, "Releasing the key stops movement")
	game.update(0.15, Vector2(1, -1), 1, true)
	check(is_equal_approx(game.position.x - stopped.x, 54.0 / sqrt(2.0)) and is_equal_approx(stopped.y - game.position.y, 36.75 / sqrt(2.0)) and is_equal_approx(game.elapsed, 0.38), "Diagonal practice moves both axes without increasing speed or running the timer")
	check(is_equal_approx(game.animation_time, 0.53) and game.movement.x > 0.0 and game.movement.y < 0.0, "Steering practice animates independently of the obstacle clock")
	game.update(9.0, Vector2(-1, -1), 1, true)
	check(game.position.is_equal_approx(Dodge.SHIP_HALF_SIZE), "Ship silhouette remains in bounds")
	game.update(game.duration, Vector2.ZERO, 1)
	check(game.complete and game.hits == 0, "Free positioning clears the obstacle")
	check(game.update(1.0, Vector2.RIGHT, 1) == 0 and game.position.is_equal_approx(Dodge.SHIP_HALF_SIZE), "Completion applies effects only once")

	game.reset(Routes.TRAINING, true)
	check(game.update(game.duration, Vector2.ZERO, 1) == 1 and game.hits == 1, "Large tick cannot tunnel through a moving obstacle")
	game.reset(Routes.TRAINING, true)
	game.update(2.0, Vector2.UP, 1, true)
	check(game.update(2.8, Vector2.ZERO, 1) == 1, "Vertical position affects actual collision time")
	game.reset(Routes.TRAINING, true)
	var obstacle: Vector4 = game.obstacles[0]
	var near_contact := obstacle.x - (obstacle.w * 0.5 + Dodge.SHIP_HALF_SIZE.y) / Dodge.SCROLL_SPEED
	game.update(near_contact - 0.02, Vector2.ZERO, 1)
	check(game.update(0.5, Vector2.LEFT, 1) == 1, "A last-second sweep hits before moving clear")
	check(game.snapshot().impact and game.impact_position.x > game.position.x, "Impact animation stays at the swept contact point")
	game.update(0.3, Vector2.ZERO, 1)
	check(not game.snapshot().impact, "Impact animation expires without registering another hit")
	game.reset(Routes.TRAINING, false)
	check(game.animation_time == 0.0 and game.movement == Vector2.ZERO and not game.snapshot().impact, "New flight starts without residual animation")

	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	scene.mission_briefing_enabled = false
	root.add_child(scene)
	preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	for resolution in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = resolution
		scene._start_stage(2)
		scene._update_hud()
		var prefix := str(resolution.x)
		await shot(prefix + "_entry")
		var flight = scene.stage_flow.flight
		check(flight.snapshot().warnings.size() == 1, "The incoming edge warns before a new obstacle appears")
		held(KEY_A, true)
		held(KEY_W, true)
		held(KEY_SPACE, true)
		scene._physics_process(0.85)
		held(KEY_A, false)
		held(KEY_W, false)
		var position: Vector2 = flight.position
		check(position.x < flight.launch_position.x and position.y < flight.launch_position.y, "Real keyboard moves diagonally at " + prefix)
		scene._physics_process(3.1)
		check(flight.position == position and flight.snapshot().obstacles.size() > 1, "Ship holds position as the next obstacle enters")
		check(flight.snapshot().warnings.is_empty(), "The warning gives way to the visible obstacle")
		await shot(prefix + "_entry_obstacles")
		scene._physics_process(flight.duration - flight.elapsed)
		check(scene.stage_phase == 1 and flight.hits == 0, "Keyboard entry arrives undamaged at " + prefix)
		check(scene.input_router.primary_needs_release and scene.beam_executor.last_hit_index == -1, "Held Space cannot leak into recovery")
		held(KEY_SPACE, false)
		scene._set_stage_phase(scene.PHASE_ESCAPE)
		held(KEY_S, true)
		scene._physics_process(0.25)
		held(KEY_S, false)
		check(flight.position.y > flight.launch_position.y, "S moves the ship down during exit")
		await shot(prefix + "_exit")
		scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	var environment_stages := [1, 4, 8, 14]
	var seen_regions: Array[Rect2] = []
	for stage in environment_stages:
		scene._start_stage(stage)
		var region := Display.environment_region(Data.STAGE_CONFIGS[stage].id)
		check(not seen_regions.has(region), "Stage selects a distinct environment tile: " + Data.STAGE_CONFIGS[stage].id)
		seen_regions.append(region)
		scene._physics_process(3.7)
		await shot("theme_%02d" % (stage + 1))
	scene._start_stage(1)
	var first: Vector4 = scene.stage_flow.flight.obstacles[0]
	scene._physics_process(first.x - (first.w * 0.5 + Dodge.SHIP_HALF_SIZE.y) / Dodge.SCROLL_SPEED + 0.1)
	check(scene.stage_flow.flight.snapshot().impact, "Collision frame displays impact feedback")
	await shot("impact")
	scene._start_stage(1)
	var before: Dictionary = scene.stage_flow.flight.snapshot()
	scene._set_paused(true)
	scene._physics_process(1)
	check(scene.stage_flow.flight.snapshot() == before, "Pause stops flight time and progress")
	scene._set_paused(false)
	scene._start_recovery_practice(2)
	check(scene.stage_phase == 1, "Recovery practice starts at the target")
	scene._start_stage(2)
	check(scene.stage_flow.flight.elapsed == 0 and scene.stage_flow.flight.position == scene.stage_flow.flight.launch_position, "Restart resets the route")
	scene.queue_free()
	await process_frame
	FileAccess.open(output_dir + "/checks.json", FileAccess.WRITE).store_string(JSON.stringify({"checks": checks, "failures": failures}, "\t"))
	print("FREE_FLIGHT: ", "PASS" if failures == 0 else "FAIL", " checks=", checks.size())
	quit(0 if failures == 0 else 1)


func has_passage(game: RefCounted, time: float) -> bool:
	var blocked: Array[Rect2] = []
	for obstacle: Vector4 in game.obstacles:
		var rect: Rect2 = game.obstacle_rect(obstacle, time)
		if rect.position.y - Dodge.SHIP_HALF_SIZE.y <= game.launch_position.y and rect.end.y + Dodge.SHIP_HALF_SIZE.y >= game.launch_position.y:
			blocked.append(rect.grow(Dodge.SHIP_HALF_SIZE.x + 45.0))
	for x in range(68, int(Dodge.FIELD_SIZE.x) - 67, 10):
		if not blocked.any(func(rect): return x >= rect.position.x and x <= rect.end.x):
			return true
	return false
