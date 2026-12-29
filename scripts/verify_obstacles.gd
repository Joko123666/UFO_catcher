extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const TestObjects := preload("res://scripts/recovery/recovery_test_objects.gd")
const Obstacles := preload("res://scripts/recovery/recovery_obstacles.gd")
var output := preload("res://scripts/verify_output.gd").directory("res://build/obstacles_verification")
var scene: Node
var failures := 0
var checks: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func check(passed: bool, message: String) -> void:
	checks.append({"passed": passed, "check": message})
	if not passed:
		failures += 1
		push_error(message)

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code)
	key(code, false)

func settle() -> void:
	await physics_frame
	await process_frame
	await process_frame

func place(point: Vector2) -> void:
	scene.target_states[0].body.global_position = point
	scene.target_states[0].body.linear_velocity = Vector2.ZERO
	scene.target_states[0].body.rotation = 0
	scene.target_states[0].body.angular_velocity = 0

func fixture(items: Array, point: Vector2) -> void:
	scene._start_test_stage([{"type": 12}], TestObjects.DEFAULT_FEATURES)
	scene.custom_stage["obstacles"] = items
	scene._rebuild_stage_world()
	scene._set_targets_frozen(true)
	scene.ufo.global_position = Vector2(720, Data.UFO_Y)
	place(point)
	scene.beam_angle = 0
	scene._set_selected_beam(0)
	scene._update_beam_emitter()
	await settle()

func shot(name: String) -> void:
	scene._update_hud()
	await settle()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output + "/" + name + ".png") == OK, "Screenshot saves: " + name)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	var records: Array = scene.stage_attempt_counts.duplicate()
	# Every independent environment switch, at every new obstacle level.
	for level in range(1, 4):
		for mask in range(8):
			var features := {"objects": bool(mask & 1), "terrain": bool(mask & 2), "wind": bool(mask & 4), "props": false, "obstacle_level": level}
			scene._start_test_stage([{"type": 12}], features)
			await settle()
			var count := 0
			for node in scene.get_children():
				if node is StaticBody2D and node.is_in_group("stage_dynamic"):
					count += 1
			check(count == ([2, 4, 5][level - 1] if features.terrain else 0), "Obstacle density %d / switches %d" % [level, mask])
			check(scene.obstacles.blockers.size() == (1 if level == 3 and features.terrain else 0), "Shield follows terrain switch")
			check(scene.wind_areas.size() == (1 if features.wind else 0), "Wind remains independent of terrain")
			if features.wind:
				check(float(scene.wind_areas[0].get_meta("damage_per_second")) == 0.0, "Practice wind applies force without direct damage")
			scene._restart_current_stage()
			check(scene.custom_stage.sandbox_features == features, "R preserves level and switches")
	# All shapes and angles have an unobstructed initial sightline and no overlap.
	for level in range(1, 4):
		var geometry := Obstacles.new()
		geometry.configure(Obstacles.examples(level))
		for type in range(Data.RECOVERY_OBJECTS.size()):
			for angle in range(TestObjects.ANGLE_OPTIONS.size()):
				var stage := TestObjects.make_stage([{"type": type, "angle_option": angle}, {"type": type, "angle_option": angle}, {"type": type, "angle_option": angle}], {"terrain": true, "obstacle_level": level})
				var size: Vector2 = Data.RECOVERY_OBJECTS[type]["size"]
				var radians := deg_to_rad(TestObjects.ANGLE_OPTIONS[angle])
				var bounds := Vector2(absf(cos(radians)) * size.x + absf(sin(radians)) * size.y, absf(sin(radians)) * size.x + absf(cos(radians)) * size.y)
				for point in stage.target_spawns:
					check(geometry.is_clear(Vector2(746, 100), point), "Initial sightline: level %d type %d angle %d" % [level, type, angle])
					for obstacle in stage.obstacles:
						check(not Rect2(point - bounds * 0.5, bounds).intersects(Rect2(obstacle.pos - obstacle.size * 0.5, obstacle.size)), "Spawn does not intersect an obstacle")
	var shield := {"pos": Vector2(720, 550), "size": Vector2(240, 40), "blocks_beam": true, "label": "시험 차단판"}
	# One and two objects use different spawn columns from the three-object grid.
	for level in range(1, 4):
		var visibility := Obstacles.new()
		visibility.configure(Obstacles.examples(level))
		for count in [1, 2]:
			for type in range(Data.RECOVERY_OBJECTS.size()):
				for angle in range(TestObjects.ANGLE_OPTIONS.size()):
					var entries: Array = [{"type": type, "angle_option": angle}, {"type": type, "angle_option": angle}]
					var stage := TestObjects.make_stage(entries.slice(0, count), {"terrain": true, "obstacle_level": level})
					var size: Vector2 = Data.RECOVERY_OBJECTS[type]["size"]
					var radians := deg_to_rad(TestObjects.ANGLE_OPTIONS[angle])
					var bounds := Vector2(absf(cos(radians)) * size.x + absf(sin(radians)) * size.y, absf(sin(radians)) * size.x + absf(cos(radians)) * size.y)
					var safe := true
					for point in stage.target_spawns:
						safe = safe and visibility.is_clear(Vector2(746, 100), point)
						for obstacle in stage.obstacles:
							safe = safe and not Rect2(point - bounds * 0.5, bounds).intersects(Rect2(obstacle.pos - obstacle.size * 0.5, obstacle.size))
					check(safe, "Safe %d-object spawn level %d type %d angle %d" % [count, level, type, angle])
	await fixture([shield], Vector2(720, 760))
	for beam in range(6):
		scene._set_selected_beam(beam)
		var aim: Dictionary = scene.beam_executor.get_aim_preview()
		check(int(aim.index) == -1 and aim.blocked and aim.position.is_equal_approx(Vector2(720, 530)), "Translation/rotation preview stops at first shield: %d" % beam)
		scene.beam_executor.update_fire(1.0 / 60, true, scene.fuel)
		check(scene.beam_executor.last_hit_index == -1, "Blocked firing cannot apply a force or torque")
		scene.observation_controller.update_scan(0.3, true, aim)
		check(not scene.target_states[0].observed and scene.observation_controller.hit_hold == 0.0, "Blocked V cannot reveal mass")
	scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("차단"), "Blocked observation has readable HUD feedback")
	await shot("blocked_observation")
	scene.observation_controller.stop()
	for kind in [6, 7]:
		var fuel_before: float = scene.fuel
		check(not scene.field_controller.deploy(kind, Vector2(720, 760), scene.fuel), "Fields cannot be placed behind a shield")
		check(is_equal_approx(scene.fuel, fuel_before) and scene.field_controller.fields.is_empty() and scene.field_controller.cooldowns.is_empty(), "Rejected placement costs no fuel or cooldown")
	place(Vector2(720, 400))
	check(int(scene.beam_executor.get_aim_preview().index) == 0, "Target before the shield remains hittable")
	# A wall beside the raw ray still prevents assisted targeting through it.
	await fixture([{"pos": Vector2(750, 620), "size": Vector2(16, 80), "blocks_beam": true}], Vector2(760, 740))
	check(int(scene.beam_executor.get_aim_preview().index) == -1, "Target margin does not acquire across an adjacent shield")
	# Field installation and field exposure are separately occluded.
	await fixture([{"pos": Vector2(760, 650), "size": Vector2(20, 120), "blocks_beam": true}], Vector2(810, 650))
	scene._set_targets_frozen(false)
	for kind in [6, 7]:
		scene.field_controller.clear()
		check(scene.field_controller.deploy(kind, Vector2(720, 650), scene.fuel), "Visible field center can be installed")
		check(scene.field_controller.get_strength(kind, Vector2(810, 650)) == 0.0, "Field radius cannot penetrate a shield")
		check(scene.field_controller.get_strength(kind, Vector2(715, 650)) > 0.0, "Same-side field exposure remains active")
		if kind == 6:
			scene.target_states[0].body.linear_velocity = Vector2(150, 0)
			scene.target_states[0].body.angular_velocity = 2.0
			scene.field_controller.apply_slow(0.2)
			check(scene.target_states[0].body.linear_velocity == Vector2(150, 0) and scene.target_states[0].body.angular_velocity == 2.0, "Shield blocks both linear and angular braking")
		else:
			check(scene.field_controller.get_gravity_multiplier(Vector2(810, 650)) == 1.0, "Shield blocks antigravity")
	# One-shot keyboard aim preserves held force firing without target tracking.
	await fixture([], Vector2(500, 760))
	key(KEY_SPACE)
	tap(KEY_F)
	check(absf(scene.beam_angle) > 8 and int(scene.beam_executor.get_aim_preview().index) == 0, "F snaps to the selected target with real keyboard input")
	check(scene.input_router.is_primary_action_pressed(), "Force F reaim preserves held Space firing")
	var snapped: float = scene.beam_angle
	place(Vector2(750, 760))
	check(is_equal_approx(scene.beam_angle, snapped), "F is a one-shot aim adjustment, not continuous tracking")
	key(KEY_SPACE, false)
	key(KEY_SPACE)
	check(scene.input_router.is_primary_action_pressed(), "A fresh Space works after snap")
	key(KEY_SPACE, false)
	scene._start_stage(1, true)
	check(scene.beam_loadout.is_beam_available(0), "Small island retains basic screen-up beam")
	# Rebuild must clear visibility immediately, even before queued bodies free.
	scene.obstacles.configure([shield])
	scene._start_stage(0, true)
	check(scene.obstacles.blockers.is_empty(), "Restarting a transparent stage removes all stale blockers")
	var geometry := Obstacles.new()
	geometry.configure([shield])
	check(not geometry.is_clear(Vector2(720, 550), Vector2(720, 551)), "Ray beginning inside a shield is blocked")
	check(geometry.is_clear(Vector2(400, 500), Vector2(400, 700)), "Parallel ray outside a shield is clear")
	check(not geometry.is_clear(Vector2(600, 500), Vector2(600, 700)), "A ray touching the shield edge is blocked")
	geometry.configure([{"pos": Vector2(720, 700), "size": Vector2(240, 40), "blocks_beam": true}, shield])
	check(geometry.first_block(Vector2(720, 100), Vector2(720, 900)).position.is_equal_approx(Vector2(720, 530)), "Nearest shield wins regardless of definition order")
	await fixture(Obstacles.examples(1), Vector2(720, 800))
	var pad: StaticBody2D
	var wall: StaticBody2D
	for node in scene.get_children():
		if node is StaticBody2D and node.is_in_group("stage_dynamic") and not node.is_queued_for_deletion():
			if float(node.get_meta("contact_damage_scale", 1)) == 0.0:
				pad = node
			else:
				wall = node
	scene.target_states[0].body.linear_velocity = Vector2(500, 0)
	var health: float = scene.target_states[0].health
	scene.collision_controller.handle_impact(pad, scene.target_states[0].body, 500.0, Vector2.LEFT, pad.position)
	check(scene.target_states[0].health == health, "A fast contact with the pad causes no direct damage")
	scene.collision_controller.handle_impact(wall, scene.target_states[0].body, 500.0, Vector2.LEFT, wall.position)
	check(scene.target_states[0].health < health, "The low wall still applies scaled collision damage")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	await settle()
	scene.recovery_menu.stage_start_button.grab_focus()
	var mode_before: int = scene.ui_mode
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	check(scene.ui_mode == mode_before, "Gamepad confirmation cannot activate a keyboard-only menu")
	# New picker is usable by keyboard; popup Escape must not close the editor.
	scene._start_test_stage([{"type": 12}], {"terrain": true, "wind": false, "obstacle_level": 2})
	scene._open_test_setup()
	await settle()
	var editor: Node = scene.sandbox_setup
	editor.obstacle_picker.grab_focus()
	tap(KEY_ENTER)
	await settle()
	check(editor.obstacle_picker.get_popup().visible, "Enter opens the level selector")
	tap(KEY_ESCAPE)
	await settle()
	check(scene.ui_mode == Data.MODE_SANDBOX_SETUP and not editor.obstacle_picker.get_popup().visible, "Escape closes only the level popup")
	tap(KEY_ENTER)
	await settle()
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	await settle()
	check(int(scene.sandbox_features.get("obstacle_level", 0)) == 3, "Arrow and Enter choose the next obstacle level")
	for resolution in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = resolution
		await shot("%d_level_picker" % resolution.x)
	check(scene.stage_attempt_counts == records, "Practice and fixtures preserve recorded mission attempts")
	var file := FileAccess.open(output + "/" + ("headless" if DisplayServer.get_name() == "headless" else "rendered") + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures}, "\t"))
	file.close()
	print("OBSTACLES: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " checks)")
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
