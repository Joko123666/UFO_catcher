extends "res://scripts/verify_cargo_guidance.gd"

const Prop := preload("res://scripts/recovery/recovery_field_prop.gd")
const STEP := 1.0 / 60.0


func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after":
		output_dir = "res://build/props_" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280, 720)
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	scene.event_scenes_enabled = false
	scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	await test_layouts()
	await test_interaction()
	await test_cargo_contact()
	await test_impacts()
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("FIELD_PROPS: ", "PASS" if failures == 0 else "FAIL", " checks=", count)
	quit(0 if failures == 0 else 1)


func test_layouts() -> void:
	for i in Data.STAGE_CONFIGS.size():
		var stage: Dictionary = Data.STAGE_CONFIGS[i]
		scene._start_recovery_practice(i)
		var expected: Array = stage.get("props", [])
		check(scene.field_props.get_child_count() == expected.size(), "Layout M%d" % (i+1))
		check(scene.target_states.size() == stage.target_types.size(), "Only cargo counted M%d" % (i+1))
		for body: Prop in scene.field_props.get_children():
			var size: Vector2 = Prop.ITEMS[body.kind].size
			var rect := Rect2(body.position - size * 0.5, size)
			for j in scene.target_states.size():
				check(not rect.intersects(scene._get_target_world_bounds(j)), "Clear of cargo M%d" % (i+1))
			if body.position.x != expected[body.get_index()].x:
				print("Adjusted M",i+1," ",body.kind," x=",body.position.x)
		for tick in 90:
			await physics_frame
		for state in scene.target_states:
			check(is_equal_approx(state.health,state.max_health),"Cargo settles without damage M%d / %d (%s)" % [i+1,state.type_index,state.health])
		for body: Prop in scene.field_props.get_children():
			check(not body.broken and not body.freeze and body.position.y < 1000, "Stable spawn M%d %s" % [i+1,body.kind])


func aim_at(body: Prop) -> void:
	var pivot: Vector2 = scene.beam_controller.beam_emitter_pivot.global_position
	scene.beam_angle = rad_to_deg(Vector2.DOWN.angle_to(body.global_position - pivot))
	scene._update_beam_emitter()


func test_interaction() -> void:
	scene._start_test_stage([{"type":28}], {"objects":false,"props":true,"wind":true})
	await settle()
	scene._set_selected_beam(0)
	var bottle: Prop = scene.field_props.get_node("bottle")
	aim_at(bottle)
	var beam = scene.beam_executor
	var preview: Dictionary = beam.get_aim_preview()
	check(preview.get("prop") == bottle and preview.index == -1, "Manual aim selects a prop without a cargo index")
	scene._set_selected_beam(Data.SLOW_FIELD_INDEX)
	aim_at(bottle)
	input_event(KEY_V, true)
	scene._physics_process(STEP)
	check(scene.observation_controller.ray.get("mass") == bottle.mass and scene.observation_controller.hit_index == -1, "Scan identifies prop mass")
	await shot("scan")
	check(not scene.recovery_hud.target_preview_rect.get_parent().visible and not scene.recovery_hud.health_bar.get_parent().visible, "No phantom cargo or health in prop practice")
	input_event(KEY_V, false)
	scene._set_selected_beam(0)
	scene._physics_process(STEP)
	aim_at(bottle)
	var prior: Callable = scene.beam_controller.obstruction_query
	scene.beam_controller.obstruction_query = func(a: Vector2, b: Vector2): return {"position":a.lerp(b,0.4)} if a.distance_to(b)>300 else {}
	check(beam.get_aim_preview().blocked, "Shields take priority over a prop behind them")
	scene.beam_controller.obstruction_query = prior
	var start_fuel: float = scene.fuel
	input_event(KEY_SPACE, true)
	for tick in 16:
		aim_at(bottle)
		scene._physics_process(STEP)
		await physics_frame
	input_event(KEY_SPACE, false)
	check(beam.last_prop_id == bottle.get_instance_id() and beam.last_hit_index == -1 and beam.get_transfer_snapshot().is_empty(), "Beam contact stays independent of cargo support")
	check(scene.fuel < start_fuel and bottle.linear_velocity.y < -20.0, "Lift uses fuel and raises bottle")
	await shot("lift")
	check(bottle.get_node("TargetAura").visible, "Contact aura")
	beam.stop()
	check(scene.target_states.is_empty() and not scene.stage_finished, "An empty practice stays open")
	var wheel: Prop = scene.field_props.get_node("wheel")
	# A post-draw screenshot can resume between a physics step and body sync.
	# Move the frozen fixture first, then let the wind area register the body.
	await physics_frame
	wheel.freeze = true
	wheel.position = Vector2(790,650)
	await physics_frame
	wheel.freeze = false
	wheel.sleeping = false
	for tick in 4:
		await physics_frame
	check(scene.wind_areas[0].overlaps_body(wheel), "Wheel in wind at %s" % wheel.position)
	var fields = scene.field_controller
	check(fields.deploy(Data.ANTIGRAVITY_FIELD_INDEX, wheel.position, scene.fuel), "Place antigravity")
	check(fields.deploy(Data.SLOW_FIELD_INDEX, wheel.position, scene.fuel), "Place brake")
	wheel.linear_velocity = Vector2(0,260)
	scene.field_props.advance(STEP, scene.wind_areas, fields, scene.beam_controller)
	check(wheel.gravity_scale < 0.5 and wheel.linear_velocity.y < 260, "Both fields affect wheel")
	for tick in 8:
		await physics_frame
		scene.field_props.advance(STEP, scene.wind_areas, fields, scene.beam_controller)
	check(wheel.linear_velocity.x > 0, "Wind pushes wheel at %s with speed %s" % [wheel.position,wheel.linear_velocity])
	scene._restart_current_stage()
	await settle()
	check(scene.field_props.get_child_count() == 4 and not is_instance_valid(wheel), "Restart replaces all prop bodies")


func test_cargo_contact() -> void:
	scene._start_test_stage([{"type":28}], {"objects":true,"props":true})
	await settle()
	var cargo: RigidBody2D = scene.target
	var wheel: Prop = scene.field_props.get_node("wheel")
	var original: Vector2 = cargo.position
	wheel.position = original + Vector2(104, 0)
	wheel.linear_velocity = Vector2(-430, 0)
	for tick in 14:
		await physics_frame
	check(cargo.position.x < original.x - 1, "A rolling wheel physically pushes a crate")
	check(scene.target == cargo and scene.recovered_count == 0 and scene.target_states.size() == 1, "Physical contact never selects or credits props")
	wheel.position = scene._get_recovery_zone_rect().get_center()
	wheel.linear_velocity = Vector2.ZERO
	wheel.gravity_scale = 0.0
	for tick in 85:
		await physics_frame
		scene._check_recovery(STEP)
	check(scene._get_recovery_zone_rect().has_point(wheel.position) and scene.recovered_count == 0 and not scene.stage_finished, "Prop in intake cannot complete a mission")
	scene._set_stage_phase(Data.PHASE_ESCAPE)
	check(wheel.freeze and scene.recovery_hud.health_bar.get_parent().visible, "Props freeze on exit and cargo UI returns")


func test_impacts() -> void:
	for drop in [12, 105, 390]:
		scene._start_test_stage([{"type":28}], {"objects":false,"props":true})
		for body: Prop in scene.field_props.get_children():
			body.position.y -= drop
		for tick in 90:
			await physics_frame
		for body: Prop in scene.field_props.get_children():
			var should_break: bool = (body.kind == "bottle" and drop > 12) or (body.kind == "barricade" and drop > 105)
			check(body.broken == should_break, "%s drop %d, broken %s" % [body.kind,drop,body.broken])
			if body.broken:
				check(body.collision_layer == 0 and not body.sprite.visible, "No phantom collisions after fracture")
		for tick in 42:
			scene.field_props.advance(STEP, scene.wind_areas, scene.field_controller, scene.beam_controller)
			if tick == 8 and drop == 390:
				await shot("shards")
			await physics_frame
		check(scene.field_props.get_child_count() == (4 if drop == 12 else (3 if drop == 105 else 2)), "Only fragments expire %d" % drop)
	scene._start_recovery_practice(0)
	await settle()
	check(scene.field_props.get_child_count() == 0, "Empty after returning to mission one")
