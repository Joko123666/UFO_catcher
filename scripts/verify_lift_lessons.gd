extends "res://scripts/verify_cargo_guidance.gd"

# Use real keyboard events in a clean mission. Campaign timing and the
# constrained player policy are measured separately from these UI fixtures.
func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after": output_dir = "res://build/lift_" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280,720)
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true)
	scene.event_scenes_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	for i in 13: scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[i].id)
	await briefings()
	await test_slow_lessons()
	await test_wind_handoff()
	await compare_lifts()
	await test_ramp()
	var normal: Vector2 = await measure_lift(false)
	var reduced: Vector2 = await measure_lift(true)
	print("CAR_LIFT seconds and degrees at 100px, normal=",normal," field=",reduced)
	check(normal.x>0 and reduced.x>0 and reduced.x<normal.x,"Gravity reduction accelerates initial lift")
	check(reduced.y<normal.y,"Less engine-side tilt after lifting the same distance")
	await compare_directions()
	var plain := await cart_transfer(false)
	var supported := await cart_transfer(true)
	print("CART_HANDOFF degrees, plain=",plain," field=",supported)
	check(plain>25 and supported>0 and supported<plain-8,"Real lateral travel relieves tilt only with field coverage")
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("LIFT_LESSONS: ","PASS" if failures==0 else "FAIL"," checks=",count)
	quit(0 if failures==0 else 1)

func briefings() -> void:
	for legacy in [false,true]:
		scene.progress_tracker.upgrades.legacy_keys = legacy
		scene._start_stage(11)
		await shot("brief_old" if legacy else "brief")
		var briefing = scene.mission_briefing
		var details := ""
		for label in briefing.ui.find_children("*","Label",true,false):
			details += label.text
		var lift := "1" if legacy else "6"
		check(details.contains("8 → Space 한 번") and details.contains(lift+" 상승 · Space 유지") and not details.contains("{"), "Briefing follows the equipped keys")
		check_diagram(briefing,11)
		key(KEY_ESCAPE)
		await settle()
		var wind_cues := {9:"7 → Space 한 번", 10:"먼저 "+lift+" 상승", 13:("5" if legacy else "4")+" 좌로"}
		for stage in wind_cues:
			scene._start_stage(stage)
			briefing = scene.mission_briefing
			details = ""
			for label in briefing.ui.find_children("*","Label",true,false): details += label.text
			check(details.contains(wind_cues[stage]) and not details.contains("{"),"Wind briefing follows equipped slots")
			check_diagram(briefing,stage)
			var picture = briefing.ui.find_children("Picture","TextureRect",true,false)[1].get_child(0)
			check(picture.wind_lesson and picture.prepare_slow == (stage != 10),"Only strong wind shows a field before lift")
			if not legacy: await shot("brief_%d" % (stage+1))
			key(KEY_ESCAPE)
			await settle()
		for stage in [7,8,12]:
			scene._start_stage(stage)
			briefing = scene.mission_briefing
			details = ""
			for label in briefing.ui.find_children("*","Label",true,false): details += label.text
			var side := ("5 좌로" if legacy else "4 좌로") if stage==7 else ("6 우로" if legacy else "5 우로")
			check(details.contains(side) and details.contains(lift+" ") and not details.contains("{"),"Briefing maps both transport slots")
			check_diagram(briefing,stage)
			if not legacy: await shot("brief_%d" % (stage+1))
			key(KEY_ESCAPE)
			await settle()
	scene.progress_tracker.upgrades.legacy_keys = false
	scene._start_stage(6)
	await shot("brief_lift")
	check_diagram(scene.mission_briefing,6)
	key(KEY_ESCAPE)
	await settle()
	scene.mission_briefing_enabled = false

func check_diagram(briefing: Node, stage: int) -> void:
	var config: Dictionary = Data.STAGE_CONFIGS[stage]
	var picture: TextureRect = briefing.ui.find_children("Picture","TextureRect",true,false)[1]
	var subject := 1 if stage == 7 else 0
	check(picture.get_child_count()==1 and picture.get_child(0).cargo==scene.target_textures[config.target_types[subject]] and picture.get_child(0).tilt==config.target_angles[subject], "Picture uses authored cargo and tilt")

func begin_recovery(stage: int) -> void:
	scene._start_stage(stage)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	for frame in 45: await physics_frame
	scene._update_hud()

func test_slow_lessons() -> void:
	await begin_recovery(9)
	var view = scene.view_state
	var overlay = scene.world_overlay
	var start: float = scene.fuel
	await shot("table")
	check(view.cargo_guide.get("key")=="7" and scene.recovery_hud.status_label.text.contains("횡풍"),"The table shows wind preparation on arrival")
	scene.fuel = 0.0
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"No false skip or installation at zero fuel")
	scene.fuel = start
	await tap_tool(KEY_7)
	await shot("wind_aim")
	var preview: Dictionary = view.field_preview
	check(preview.wind_setup and preview.target_in_range and view.cargo_guide.get("key")=="Space","7 aims at wind entry within reach of the resting table")
	var panel: Rect2 = overlay.cargo_key_rect(scene.target.position)
	var label: Rect2 = overlay.field_label_layout().preview
	check(label.has_area() and not label.intersects(panel) and not label.intersects(Rect2(655,625,330,190)), "Preview preserves wind and Space key")
	scene.field_target_index = -1
	scene._update_hud()
	check(view.cargo_guide.is_empty() and not view.field_preview.wind_setup,"No scripted cues during manual placement")
	scene._arm_field_target()
	await tap_tool(KEY_SPACE)
	await shot("wind_ready")
	check(view.active_fields.size()==1 and is_equal_approx(scene.fuel,start-preview.cost),"One deployment, one fuel charge")
	check(view.cargo_guide.get("key")=="6" and not overlay.field_label_layout().preview.has_area(),"Next key replaces the redundant field preview")
	check(not scene.recovery_hud.beam_label.text.contains("초") and not view.affected_fields[0].get("wind",false),"No replacement timer or premature braking at rest")
	await tap_tool(KEY_6)
	check(view.cargo_guide.get("key") in ["Space","F"],"Lift after deployment proceeds to aim or fire")
	await tap_tool(KEY_TAB)
	check(view.cargo_guide.get("text","").contains("설치 생략"), "Chair has a clear route")
	await tap_tool(KEY_TAB)
	key(KEY_F)
	scene.set_physics_process(true)
	input_event(KEY_SPACE,true)
	var overlap := false
	for frame in 160:
		await physics_frame
		if view.affected_fields.any(func(effect): return effect.index==0 and effect.get("wind",false)) and scene.target.position.y < 780:
			overlap = true
			break
	input_event(KEY_SPACE,false)
	scene.set_physics_process(false)
	await shot("wind_brake")
	check(overlap,"Lift crosses the fan while the table is actually braking")
	await begin_recovery(10)
	await shot("relay_skip")
	check(view.cargo_guide.get("text","").contains("설치 생략"),"Lift the stable barbell directly")
	check(view.cargo_guide.get("key")=="F","Align the barbell before giving lift instructions")
	key(KEY_F)
	scene._update_hud()
	check(view.cargo_guide.get("key")=="6","Aimed barbell can rise directly")
	await tap_tool(KEY_TAB)
	await tap_tool(KEY_7)
	check(view.cargo_guide.get("key")=="6" and view.field_preview.valid,"The lamp can skip an armed field without locking placement")
	await tap_tool(KEY_6)
	check(scene.capture_controller.slow_recovery_target==-1 and view.active_fields.is_empty(),"Skipping from rest does not trigger fall recovery")
	await begin_recovery(13)
	check(view.cargo_guide.get("key")=="7","Cow still benefits from preparation")
	await tap_tool(KEY_TAB)
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("tractor_skip")
	check(view.cargo_guide.get("key")=="4" and view.cargo_guide.text.contains("설치 생략"),"Move the tractor left over the wind")
	var executor = scene.beam_executor
	var body: RigidBody2D = scene.target
	body.position = Vector2(888,548)
	body.linear_velocity = Vector2(-180,0)
	executor.last_hit_index = 1
	executor.last_hit_beam = 4
	executor.update_transfer_support(0.4,true)
	executor.last_hit_index = -1
	executor.update_transfer_support(0.05,true)
	scene._update_hud()
	check(not view.capture_hint.contains("흔들림"),"Reaiming during inward travel avoids a false slowdown suggestion")
	body.angular_velocity = 1.6
	scene._update_hud()
	check(view.capture_hint.contains("회전 흔들림"),"Genuine rotation remains actionable")
	body.angular_velocity = 0.0
	body.linear_velocity.x = 180
	scene._update_hud()
	check(view.capture_hint.contains("좌우 흔들림"),"Outward drift still offers braking")
	body.linear_velocity.x = -180
	executor.clear_transfer_support()
	scene._update_hud()
	check(view.capture_hint.contains("좌우 흔들림"),"Inward travel without support can still use the field")

func test_wind_handoff() -> void:
	await begin_recovery(13)
	var view = scene.view_state
	var placement = scene.field_placement
	var fields = scene.field_controller
	key(KEY_F)
	var direct: float = scene.beam_angle
	await tap_tool(KEY_7)
	var entry: Vector2 = view.field_preview.center
	var prepared: float = scene.beam_angle
	var cost: float = view.field_preview.cost
	var start: float = scene.fuel
	check(view.field_preview.wind_setup and not is_equal_approx(direct,prepared),"Cow and wind entry have distinct aim lines")
	scene.set_physics_process(true)
	input_event(KEY_SPACE,true)
	for frame in 8: await physics_frame
	check(scene.selected_beam==6 and placement.at_prepared_entry(0),"Setup keeps the entry ray without changing equipment")
	check(is_equal_approx(scene.fuel,start-cost) and scene._get_field_center().is_equal_approx(entry),"One charge and no aim jump")
	input_event(KEY_6,true)
	for frame in 5: await physics_frame
	input_event(KEY_6,false)
	check(scene.selected_beam==0 and is_equal_approx(scene.beam_angle,prepared) and view.aim_preview.get("index")==0,"Manual lift inherits the valid entry aim")
	check(not scene.beam_line.visible and is_equal_approx(scene.fuel,start-cost),"Holding Space across the switch cannot fire")
	input_event(KEY_SPACE,false)
	await physics_frame
	scene.set_physics_process(false)
	await shot("cow_lift")
	input_event(KEY_SPACE,true)
	scene.set_physics_process(true)
	for frame in 8: await physics_frame
	check(scene.beam_executor.last_hit_index==0 and scene.fuel<start-cost,"Fresh Space fires the normal lift")
	input_event(KEY_SPACE,false)
	scene.set_physics_process(false)
	await begin_recovery(13)
	await tap_tool(KEY_7)
	await tap_tool(KEY_SPACE)
	key(KEY_F)
	scene._sync_field_aim()
	check(not placement.at_prepared_entry(0) and is_equal_approx(scene.beam_angle,direct),"F restores normal cargo aim")
	scene._aim_field_at(entry)
	scene.field_target_index = -1
	scene._sync_field_aim()
	check(not placement.at_prepared_entry(0) and scene._get_field_center().is_equal_approx(entry),"Free placement stays under manual control")
	scene._arm_field_target()
	scene._aim_field_at(entry)
	scene.target.linear_velocity = Vector2(0,-120)
	scene._sync_field_aim()
	check(is_equal_approx(scene.beam_angle,direct),"Moving cargo resumes ordinary tracking")
	scene.target.linear_velocity = Vector2.ZERO
	fields.advance(1.5)
	check(fields.deploy(6,entry,scene.fuel),"Player can replace the field manually")
	scene._aim_field_at(entry)
	scene._sync_field_aim()
	check(not placement.at_prepared_entry(0) and scene._get_field_preview().lift_slot==0,"A replacement cannot inherit the prior setup")
	await begin_recovery(13)
	check(not placement.at_prepared_entry(0) and fields.fields.is_empty(),"Restart cannot keep a spent setup")
	await tap_tool(KEY_TAB)
	await tap_tool(KEY_4)
	var body: RigidBody2D = scene.target
	body.position.x = 710
	key(KEY_F)
	scene._update_hud()
	check(view.cargo_guide.get("text","").contains("좌로"),"Finish side travel while still outside the upper lane")
	body.position.x = 660
	scene.beam_loadout.feedback = ""
	await shot("tractor_change")
	check(view.cargo_guide.get("key")=="6","A quarter-width overlap is enough to suggest a lift")
	scene.beam_loadout.upgrades.legacy_keys = true
	scene._update_hud()
	check(view.cargo_guide.get("key")=="1","Previous slots show the original lift key")
	scene.beam_loadout.upgrades.legacy_keys = false
	scene._set_selected_beam(0)
	scene.beam_angle = 0
	scene._update_hud()
	check(view.cargo_guide.get("key")=="F","The guide requests reaim instead of firing off target")
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("tractor_height")
	check(view.cargo_guide.get("key")=="Space" and view.capture_hint.contains("높이 확보"),"Continue the chosen lift after reaiming")
	body.angular_velocity = 1.5
	scene._update_hud()
	check(view.cargo_guide.is_empty() and view.capture_hint.contains("회전 흔들림"),"Urgent braking overrides the lift cue")

func compare_lifts() -> void:
	await begin_recovery(6)
	var view = scene.view_state
	check(view.cargo_guide.get("key")=="F","Select and aim before comparing")
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("local")
	check(view.cargo_guide.get("key")=="6" and view.cargo_guide.has("local_up"),"A tilted load suggests screen lift")
	check(view.cargo_guide.get("local_up",Vector2.ZERO).is_equal_approx(view.aim_preview.get("force_direction",Vector2.UP)),"Local arrow follows actual force")
	var panel: Rect2 = scene.world_overlay.cargo_key_rect(scene.target.position)
	check(not panel.intersects(scene._get_target_world_bounds(0)) and not panel.intersects(scene.world_overlay.aim_label_rect(scene.target.position)), "Comparison does not hide cargo or aim text")
	await scan()
	await tap_tool(KEY_6)
	await shot("screen")
	check(view.cargo_guide.get("key")=="Space" and view.aim_preview.get("force_direction")==Vector2.UP,"6 selects vertical lift")
	check(view.cargo_guide.has("local_up") and not view.cargo_guide.local_up.is_equal_approx(Vector2.UP), "Both directions remain visible before firing")
	scene.beam_loadout.upgrades.legacy_keys = true
	scene._set_selected_beam(1)
	scene._update_hud()
	check(view.cargo_guide.get("key")=="1","Old layout uses 1 for screen lift")
	scene.beam_loadout.upgrades.legacy_keys = false
	await tap_tool(KEY_6)
	await tap_tool(KEY_TAB)
	key(KEY_F)
	scene._update_hud()
	check(view.cargo_guide.get("key")=="1" and not view.cargo_guide.has("local_up"),"Upright cylinder can use local lift")
	scene.beam_loadout.feedback = ""
	await shot("cylinder")
	check(view.cargo_guide.text.contains("위로 2.50 / 상승 3.50"),"Upright cylinder shows both real per-second costs")
	scene.beam_loadout.power_index = 0
	scene._update_hud()
	check(view.cargo_guide.text.contains("%.2f" % (3.5*0.55)) and is_equal_approx(view.screen_lift_cost,view.beam_fuel_cost),"Comparison tracks current output without changing the selected beam")
	scene.beam_loadout.power_index = 1
	scene.target.linear_velocity = Vector2(0,-150)
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"No switching prompts while moving")

func test_ramp() -> void:
	await begin_recovery(11)
	var view = scene.view_state
	var body: RigidBody2D = scene.target
	var overlay = scene.world_overlay
	var start: float = scene.fuel
	var cost: float = scene.field_controller.effective_cost(7)
	check(view.cargo_guide.get("key")=="8" and view.intake_index==-1, "Car waits in sight outside suction")
	scene.fuel = cost * 0.5
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"No invitation to overspend")
	scene.fuel = start
	await shot("prepare")
	key(KEY_F)
	await scan()
	await tap_tool(KEY_8)
	await shot("install")
	check(scene.selected_beam==7 and view.field_preview.valid and view.cargo_guide.get("key")=="Space","8 matches car before one Space tap")
	scene.field_target_index = -1
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"Manual placement has no scripted next key")
	scene._arm_field_target()
	await tap_tool(KEY_SPACE)
	await shot("placed")
	check(view.active_fields.size()==1 and is_equal_approx(scene.fuel,start-cost),"One installation paid once")
	check(view.affected_fields.size()==1 and is_equal_approx(view.affected_fields[0].gravity,Data.FIELD_GRAVITY_SCALE),"Live percentage uses gravity applied to this load")
	check(view.cargo_guide.get("key")=="6" and scene.recovery_hud.status_label.text.contains("6 상승"),"Lift cue takes priority over cooldown")
	var layout: Dictionary = overlay.field_label_layout()
	check(not layout.preview.has_area(),"Switching to lift does not invite a second placement")
	var marker: Rect2 = overlay.cargo_key_rect(body.position)
	var tag: Rect2 = layout.exposure[0]
	check(not tag.intersects(marker) and not tag.intersects(layout.active[0]) and not tag.intersects(scene._get_target_world_bounds(0)), "Applied gravity does not hide cargo, next key or time")
	scene.field_controller.advance(1.5)
	scene._update_hud()
	check(view.field_preview.valid and not overlay.field_label_layout().preview.has_area(),"No second installation prompt after cooldown")
	scene.field_target_index = -1
	scene._update_hud()
	check(overlay.field_label_layout().preview.has_area(),"Free placement can still move an active field")
	scene._arm_field_target()
	scene.beam_loadout.upgrades.legacy_keys = true
	scene._update_hud()
	check(view.cargo_guide.get("key")=="1","Field handoff uses old key mapping")
	scene.beam_loadout.upgrades.legacy_keys = false
	await tap_tool(KEY_6)
	await shot("lift")
	check(view.cargo_guide.get("key")=="Space" and view.cargo_guide.get("action")=="유지", "Lift is ready after deployment")
	var field = scene.field_controller.fields[7]
	var fixed: Vector2 = field.global_position
	body.position = fixed + Vector2(field.radius*0.925,0)
	scene._update_hud()
	check(view.affected_fields.size()==1 and view.affected_fields[0].gravity>0.25 and view.affected_fields[0].gravity<1.0, "Rim displays reduced effect")
	body.position = fixed + Vector2(field.radius+10,0)
	scene._update_hud()
	check(view.affected_fields.is_empty() and field.global_position == fixed, "Leaving fixed field removes exposure")
	body.position = fixed
	scene.target_controller.select_index(1)
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"Milk can never inherits the car lesson")
	scene.target_controller.select_index(0)
	scene.field_controller.advance(10.0)
	scene._update_hud()
	check(view.affected_fields.is_empty() and view.active_fields.is_empty(),"Expiry clears live percentage")
	scene._set_stage_phase(Data.PHASE_ESCAPE)
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"Escape hides lesson cues")


# Controlled physical comparison. These fixed inputs are not a player trial.
func measure_lift(install: bool) -> Vector2:
	await begin_recovery(11)
	await tap_tool(KEY_8)
	if install:
		await tap_tool(KEY_SPACE)
	else:
		scene.set_physics_process(true)
		await physics_frame
		await physics_frame
		scene.set_physics_process(false)
		await process_frame
	await tap_tool(KEY_6)
	key(KEY_F)
	var car: RigidBody2D = scene.target
	var initial_height := car.position.y
	scene.set_physics_process(true)
	input_event(KEY_SPACE,true)
	# Compare the same 100 px of travel, before the field fades at its rim.
	var elapsed := 0.0
	for tick in 360:
		await physics_frame
		if initial_height-car.position.y >= 100:
			elapsed = (tick+1) / 60.0
			break
	input_event(KEY_SPACE,false)
	scene.set_physics_process(false)
	return Vector2(elapsed,rad_to_deg(car.rotation))


func compare_directions() -> void:
	await begin_recovery(7)
	await tap_tool(KEY_TAB)
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("safe_left")
	var view = scene.view_state
	check(view.cargo_guide.get("key")=="4","The safe moves left below the shield")
	await begin_recovery(8)
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("statue_right")
	check(view.cargo_guide.get("key")=="5" and scene.target.rotation>0.3,"Tilted statue reverses the transfer")
	await tap_tool(KEY_TAB)
	key(KEY_F)
	scene._update_hud()
	check(view.cargo_guide.get("key")=="4","The upright planter uses the opposite side without a midair switch")
	scene._set_selected_beam(2)
	scene._update_hud()
	check(view.cargo_guide.get("key")=="4","The previous cargo's rotation slot does not hide the planter cue")
	scene.beam_line.visible = true
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"Manual rotation takes priority")
	scene.beam_line.visible = false
	scene._set_selected_beam(1)
	await tap_tool(KEY_TAB)
	key(KEY_F)
	scene.beam_loadout.upgrades.legacy_keys = true
	scene._update_hud()
	check(view.cargo_guide.get("key")=="6","Old right slot follows actual loadout")
	scene.beam_loadout.upgrades.legacy_keys = false
	scene.target.position.x = 510
	key(KEY_F)
	scene._set_selected_beam(5)
	scene.beam_line.visible = true
	scene._update_hud()
	check(view.cargo_guide.get("action")=="놓기","Release before switching")
	scene.beam_line.visible = false
	scene.beam_loadout.feedback = ""
	await shot("statue_lift")
	check(view.cargo_guide.get("key")=="6" and view.cargo_guide.has("local_up"),"Recall the two axes from the washer")


func cart_transfer(install: bool) -> float:
	await begin_recovery(12)
	var view = scene.view_state
	check(view.cargo_guide.get("key")=="8" and view.intake_index<0,"Only the stationary cart suggests the field")
	var cart: RigidBody2D = scene.target
	if install:
		await tap_tool(KEY_8)
		check(view.cargo_guide.get("action")=="설치","One tap installs on cart")
		scene.field_target_index = -1
		scene._update_hud()
		check(view.cargo_guide.is_empty(),"Manual field placement stays free")
		scene._arm_field_target()
		await tap_tool(KEY_SPACE)
		await shot("cart_field")
		check(view.cargo_guide.get("key")=="5" and view.affected_fields.size()==1 and view.active_fields.size()==1,"Field hands off to lateral beam")
		var layout: Dictionary = scene.world_overlay.field_label_layout()
		check(not layout.preview.has_area() and not layout.exposure[0].intersects(scene.world_overlay.cargo_key_rect(cart.position)), "No overlapping prompt or second charge")
		scene.beam_loadout.upgrades.legacy_keys = true
		scene._update_hud()
		check(view.cargo_guide.get("key")=="6","Old keys use right before screen lift")
		scene.beam_loadout.upgrades.legacy_keys = false
	await tap_tool(KEY_5)
	key(KEY_F)
	scene._update_hud()
	check(view.cargo_guide.get("key")=="Space","Optional field is not a gate")
	await pulse(53)
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("cart_held" if install else "cart_plain")
	check(view.cargo_guide.get("key")=="6" and cart.position.x>450,"Use screen lift after the side transfer")
	var degrees := rad_to_deg(cart.rotation)
	await tap_tool(KEY_TAB)
	check(scene.selected_target==1 and view.cargo_guide.is_empty(),"Box has no field prompt")
	return degrees
