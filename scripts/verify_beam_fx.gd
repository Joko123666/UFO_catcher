extends "res://scripts/verify_cargo_guidance.gd"

# Fixed cargo pose for comparing effect frames. Use the normal executor and collision query.
var sheet: Image
var compared: Array[int] = []
const TILE := Vector2i(344, 588)


func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after":
		output_dir = "res://build/beam_fx_" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		sheet = Image.create_empty(TILE.x * 3, TILE.y * 3, false, Image.FORMAT_RGB8)
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280, 720)
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	scene.event_scenes_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	for i in 13:
		scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[i].id)
	scene._start_recovery_practice(0)
	await settle()
	PhysicsServer2D.set_active(false)
	var body: RigidBody2D = scene.target
	var origin: Vector2 = scene.beam_controller.beam_emitter_pivot.global_position
	body.global_position = Vector2(origin.x + 85, 702)
	body.rotation = 0.45
	key(KEY_F)
	scene._update_beam_emitter()
	check(not aura_visible(), "Aim alone does not illuminate the cargo")
	print("Beam fixture ", origin, " -> ", body.global_position)
	for index in 6:
		await test_force(index)
	check(compared == range(6), "All six force comparisons completed")
	await test_misses()
	await test_fields(body.global_position)
	scene.observation_controller.update_scan(0.1, true, scene.beam_executor.get_aim_preview())
	check(scene.observation_controller.hit_index == 0, "Scan reaches the same cargo")
	await shot("scanning")
	scene.observation_controller.update_scan(0.15, true, scene.beam_executor.get_aim_preview())
	await capture(8)
	check(scene.view_state.observation_target.get("known", false), "Mass remains visible after scanning")
	check(aura_visible(scene.observation_controller.BEAM_COLOR), "Only the live scan lights the silhouette")
	scene.observation_controller.stop()
	scene._update_hud()
	check(not aura_visible(), "Remembered mass has no aura")
	await test_aura_targets()
	if sheet != null:
		check(sheet.save_png(output_dir + "/beams.png") == OK, "Saved beam sheet")
	PhysicsServer2D.set_active(true)
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("BEAM_FX: ", "PASS" if failures == 0 else "FAIL", " checks=", count)
	quit(0 if failures == 0 else 1)


func aura_visible(tint := Color.TRANSPARENT) -> bool:
	var aura: Node2D = scene.target.get_node("TargetAura")
	return aura.is_visible_in_tree() and (tint.a == 0 or aura.material.get_shader_parameter("rim").is_equal_approx(tint))


func test_force(index: int) -> void:
	var executor = scene.beam_executor
	var fx = scene.beam_controller.beam_fx
	scene._set_selected_beam(index)
	executor.fx_time = 0.0
	executor.update_fire(1.0 / 60, true, scene.fuel)
	var aim: Dictionary = executor.get_aim_preview()
	check(fx.kind == index and fx.hit and not fx.blocked and fx.is_visible_in_tree(), "Beam %d connects" % index)
	check(fx.force.is_equal_approx(aim.force_direction), "Direction matches aim")
	var points: PackedVector2Array = fx.arrow.duplicate()
	if points.size() < 4:
		check(false, "Missing impact arrow")
		executor.stop()
		return
	for line in scene.beam_fx_lines:
		check(line.points[0].is_equal_approx(aim.origin) and line.points[-1].is_equal_approx(aim.position), "Rails stay on ray endpoints")
	for i in 12:
		executor.update_fire(1.0 / 60, true, scene.fuel)
	check(fx.arrow != points, "Effect advances on simulation ticks")
	if index in [2, 3]:
		var from: Vector2 = points[0] - aim.center
		var to: Vector2 = fx.arrow[0] - aim.center
		check(signf(from.angle_to(to)) == (1 if index == 3 else -1), "Rotation follows torque")
	else:
		check((fx.arrow[1] - fx.arrow[0]).normalized().is_equal_approx(aim.force_direction), "Arrow follows force")
	await capture(index)
	check(aura_visible(Data.BEAMS[index].color), "Rim matches the actual beam")
	check(fx.arrow == scene.force_fx_arrow.points, "Arrow stays aligned between ticks")
	executor.stop()
	scene._update_hud()
	check(not aura_visible(), "No aura during transfer grace")
	check(not fx.is_visible_in_tree() and not scene.force_fx_arrow.visible, "Release hides effects")
	compared.append(index)


func test_misses() -> void:
	var executor = scene.beam_executor
	var fx = scene.beam_controller.beam_fx
	var angle: float = scene.beam_angle
	scene.beam_angle = 42
	executor.update_fire(0.016, true, scene.fuel)
	check(not fx.hit and not fx.blocked and not scene.force_fx_ring.visible, "Miss shows no force")
	scene._update_hud()
	check(not aura_visible(), "Missing the target leaves it unlit")
	check(fx.contact.y <= scene.GROUND_Y + 0.01, "Miss respects ground")
	scene.beam_angle = angle
	var previous: Callable = scene.beam_controller.obstruction_query
	var stop: Vector2 = executor.get_aim_preview().origin.lerp(executor.get_aim_preview().position, 0.5)
	scene.beam_controller.obstruction_query = func(start: Vector2, end: Vector2) -> Dictionary:
		return {"position": stop} if start.y < stop.y and end.y > stop.y else {}
	executor.update_fire(0.016, true, scene.fuel)
	check(fx.blocked and not fx.hit and fx.contact == stop and not scene.force_fx_arrow.visible, "Shield stops beam")
	await shot("blocked")
	check(not aura_visible(), "Shield blocks the aura")
	scene.beam_controller.obstruction_query = previous
	executor.stop()


func test_fields(center: Vector2) -> void:
	var controller = scene.field_controller
	for index in [6, 7]:
		scene._set_selected_beam(index)
		if not controller.deploy(index, center, scene.fuel):
			check(false, "Field placement")
			continue
		var field = controller.fields[index]
		controller.advance(1.1)
		await capture(index)
		check(aura_visible(Data.BEAMS[index].color), "Active field lights cargo")
		scene._set_selected_beam(1)
		scene.beam_executor.update_fire(0.016, true, scene.fuel)
		scene._update_hud()
		var glow: ShaderMaterial = scene.target.get_node("TargetAura").material
		check(aura_visible(Data.BEAMS[1].color) and glow.get_shader_parameter("halo").is_equal_approx(Data.BEAMS[index].color), "Ray rim and field glow coexist")
		scene.beam_executor.stop()
		scene._update_hud()
		check(aura_visible(Data.BEAMS[index].color), "Field persists after beam stops")
		var previous: Callable = controller.visibility_query
		controller.visibility_query = func(_a: Vector2, _b: Vector2) -> bool: return false
		scene._update_hud()
		check(not aura_visible(), "Field outside line of sight has no aura")
		controller.visibility_query = previous
		check(field.strength_at(center) == 1.0 and field.strength_at(center + Vector2.RIGHT * field.radius) == 0.0, "Coverage held")
		controller.advance(field.duration)
		scene._update_hud()
		check(not aura_visible(), "Expired field leaves no aura")
		check(not controller.fields.has(index), "Expired field removed")
		await process_frame


func test_aura_targets() -> void:
	var stage: Dictionary = Data.STAGE_CONFIGS[0].duplicate(true)
	var x: float = scene.beam_controller.beam_emitter_pivot.global_position.x
	stage.target_types = [17, 29]
	stage.target_spawns = [Vector2(x - 330, 670), Vector2(x, 670)]
	scene._start_stage(0, true, stage)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	await settle()
	scene._set_selected_beam(1)
	scene.beam_angle = 0
	scene._update_beam_emitter()
	scene.beam_executor.update_fire(0.016, true, scene.fuel)
	await shot("aura_hit")
	var other: Node2D = scene.target_states[1].body.get_node("TargetAura")
	check(scene.selected_target == 0 and not aura_visible() and other.is_visible_in_tree(), "Only the hit cargo lights up, independent of selection")
	scene._set_paused(true)
	check(not other.visible, "Pause clears the ray aura")
	scene._set_paused(false)


func capture(index: int) -> void:
	scene._update_hud()
	await settle()
	if sheet == null:
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	var center_x := int(scene.target.global_position.x * 2.0 / 3 - 28)
	var tile := Rect2i(Vector2i(center_x - TILE.x / 2, 64), TILE)
	sheet.blit_rect(frame, tile, Vector2i(index % 3 * TILE.x, index / 3 * TILE.y))
