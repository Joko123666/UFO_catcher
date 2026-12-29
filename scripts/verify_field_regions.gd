extends "res://scripts/verify_cargo_guidance.gd"

const Objects := preload("res://scripts/recovery/recovery_test_objects.gd")
const Airflow := preload("res://scripts/recovery/recovery_airflow.gd")
const Device := preload("res://scripts/recovery/recovery_terrain_device.gd")
const STEP := 1.0/60
var sheet: Image


func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after":
		output_dir = "res://build/regions_" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		sheet = Image.create_empty(1536,1152,false,Image.FORMAT_RGB8)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280,720)
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true)
	scene.event_scenes_enabled = false
	scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	var seen := {}
	for i in 15:
		scene._start_recovery_practice(i)
		await settle()
		step_devices(0)
		scene._update_hud()
		check(not scene.mechanisms.is_empty(),"Active terrain M%d" % (i+1))
		await capture(i,seen)
		for item in scene.mechanisms:
			if item is Airflow:
				await test_wind(item)
			elif item is Device:
				await test_surface(item)
		var preset := Objects.preset(i)
		var copy := Objects.make_stage(preset.selection,preset.features)
		check(copy.region == i and copy.obstacles == Data.STAGE_CONFIGS[i].obstacles,"Aligned preset M%d" % (i+1))
		preset.features.terrain = false
		preset.features.wind = false
		scene._start_test_stage(preset.selection,preset.features)
		check(scene.mechanisms.is_empty() and scene.wind_areas.is_empty() and scene.region_art.hint.is_empty(),"Disabled devices M%d" % (i+1))
	scene._start_training_course()
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	await capture(15,seen)
	check(seen.size() == 16,"Distinct atlas regions")
	scene._start_recovery_practice(3)
	var inlet := Vector2(520,812.5)
	check(not scene._field_position_error(inlet).is_empty(),"Live dock prevents deployment")
	await physics_frame
	await physics_frame
	check(not scene._field_position_error(inlet).is_empty(),"Synced dock prevents deployment")
	scene._start_recovery_practice(13)
	check(scene._field_position_error(inlet).is_empty(),"Previous dock stops blocking immediately")
	if sheet != null:
		sheet.save_png(output_dir + "/regions.png")
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("FIELD_REGIONS: ", "PASS" if failures==0 else "FAIL"," checks=",count)
	quit(0 if failures==0 else 1)


func step_devices(total: int) -> void:
	for device in scene.mechanisms:
		device.advance(STEP,total,scene.field_controller,scene.target_states,scene.field_props)


func capture(index: int, seen: Dictionary) -> void:
	var art := scene.recovery_background.texture as AtlasTexture
	check(art != null and art.region.size.x > 600 and scene.region_art.region == index,"Backdrop %d" % index)
	if art:
		seen[art.atlas.resource_path + str(art.region)] = true
	if sheet == null: return
	await shot("region_%02d" % (index+1))
	var frame := root.get_texture().get_image().get_region(Rect2i(0,0,960,720))
	frame.convert(Image.FORMAT_RGB8)
	frame.resize(384,288,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(frame,Rect2i(0,0,384,288),Vector2i(index%4,index>>2)*Vector2i(384,288))


func test_wind(flow: Airflow) -> void:
	var original := flow.force
	if flow.kind == "valve":
		var inlet := flow.global_position+Vector2.DOWN*flow.size.y*0.42
		check(scene.field_controller.deploy(Data.SLOW_FIELD_INDEX,inlet,scene.fuel),"Deploy in vent")
		step_devices(0)
		check(flow.throttled and flow.force.length() < 0.7*original.length(),"Slow valve reduces actual wind")
		scene.field_controller.clear()
		step_devices(0)
		check(flow.force.is_equal_approx(original),"Vent returns to base speed")
	else:
		for tick in 60: step_devices(1)
		check(not flow.force.is_equal_approx(original),"Flow changes " + flow.kind)
		if flow.kind == "reverse":
			check(flow.force.x < 0,"Return route reverses")
	scene._update_hud()
	check(scene.view_state.wind_force.is_equal_approx(flow.area.get_meta("force")),"HUD matches active wind")


func test_surface(item: Device) -> void:
	var platform := item.platform
	check(platform.get_child(0).shape.size == item.size,"Solid edges match art")
	match item.kind:
		"belt":
			if item.after_first:
				check(platform.constant_linear_velocity.is_zero_approx(),"Waiting belt stays still")
				for tick in 75: await physics_frame
				var body: RigidBody2D = scene.target_states[1].body
				var start: float = body.position.x
				for tick in 90:
					step_devices(1)
					await physics_frame
				print("Feed displacement ",body.position.x-start)
				check(body.position.x < start - 5 and body.position.x > start - 60,"Short feed moves waiting cargo without dropping it")
				check(platform.constant_linear_velocity.is_zero_approx(),"Automatic feed ends")
				if scene._get_active_stage().id == "screen_lift_practice":
					await test_safe_transfer(item)
			else:
				check(platform.constant_linear_velocity.x == item.speed,"Belt physics follows chevrons")
		"spring":
			check(platform.physics_material_override.bounce > 0.3,"Rebound surface")
		"grip":
			check(platform.physics_material_override.rough,"High friction surface")
		"lift","drive":
			check(item.power == 0,"Idle ramp")
			var body: RigidBody2D = scene.target_states[1 if scene.selected_stage == 13 else 0].body
			check(scene.field_controller.deploy(Data.ANTIGRAVITY_FIELD_INDEX,body.position,scene.fuel),"Deploy on ramp")
			body.linear_velocity = Vector2.ZERO
			step_devices(0)
			check(item.power > 0 and body.linear_velocity.is_zero_approx() and platform.constant_linear_velocity.is_zero_approx(),"Does not move stationary cargo")
			body.linear_velocity = Vector2(51,-60)
			step_devices(0)
			check(body.linear_velocity.x > 51 if item.kind=="drive" else body.linear_velocity.y < -60,"Powered ramp follows movement")
			scene.field_controller.clear()
			step_devices(0)
			check(item.power == 0,"Power cuts out after field")
		"shield":
			check(not scene.obstacles.is_clear(platform.position-Vector2.DOWN*42,platform.position+Vector2.DOWN*42),"Shield blocks rays")


func test_safe_transfer(belt: Device) -> void:
	# The first load has left the lift corridor. Push across the actual belt
	# seam and allow a long hands-off interval before the next beam.
	scene._complete_recovery(0)
	await physics_frame
	var cargo = scene.target_states[1]
	var safe: RigidBody2D = cargo.body
	var top := belt.platform.position.y - belt.size.y * 0.5
	var seam := belt.platform.position.x - belt.size.x * 0.5
	var inlet: Rect2 = scene._get_recovery_zone_rect()
	var path := Rect2(inlet.position.x, top - 90, seam - inlet.position.x, 90)
	var props = scene.field_props
	check(props.has_node("bottle") and props.has_node("barricade"), "Both workshop props remain interactive")
	for prop in props.get_children():
		var size: Vector2 = prop.ITEMS[prop.kind].size
		check(not path.intersects(Rect2(prop.position - size * 0.5, size)), "Workshop prop clears the transfer path: " + prop.kind)
	for tick in 150:
		if safe.position.x <= inlet.end.x + 55.0: break
		scene.beam_executor.apply_effect(4, 1, safe.position, Vector2.DOWN, STEP)
		await physics_frame
	for tick in 120: await physics_frame
	check(safe.position.x < inlet.end.x + 55.0, "Safe crosses from the belt to the lift approach")
	check(absf(scene._get_target_world_bounds(1).end.y - top) < 2.0, "Landing shelf stays flush with belt")
	print("Safe after transfer ",safe.position," angle=",safe.rotation," hp=",cargo.health)
	check(cargo.health == cargo.max_health and absf(safe.rotation) < deg_to_rad(5), "Safe settles level and intact before lift")
