extends "res://scripts/verify_ui_ux.gd"

# Snapshot fixtures for geometry and real keyboard input. The campaign driver
# measures completion times separately with normal physics.
const Data := preload("res://scripts/recovery/recovery_data.gd")
var count := 0

func check(value: bool, message: String) -> void:
	count += 1
	super.check(value,message)

func run_checks() -> void:
	if output_dir == "res://build/ui_ux_after": output_dir = "res://build/cargo_" + str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280,720)
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true)
	scene.mission_briefing_enabled = false
	scene.event_scenes_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	for i in 3: scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[i].id)
	await test_turn_lessons()
	await test_dock_handoff()
	scene._start_stage(3)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	await settle()
	await test_horizontal()
	await test_mass()
	test_intake_edge()
	await test_sandbox_labels()
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("CARGO_GUIDANCE: ","PASS" if failures==0 else "FAIL"," checks=",count)
	quit(0 if failures==0 else 1)

func test_sandbox_labels() -> void:
	preload("res://scripts/verify_scene_fixtures.gd").three_targets(scene)
	# Compare the same geometry across frames while the damage timer changes.
	for state in scene.target_states:
		state.body.freeze = true
	scene._select_target_index(2)
	await shot("sandbox_labels")
	var overlay = scene.world_overlay
	var intake = overlay.intake
	var selected = scene.target_states[2]
	check(intake.visible and intake.panel.position.x >= 20 and intake.panel.end.x < intake.module.position.x,
		"Free practice keeps the intake label on screen and left of the emitter")
	check(intake.zone == scene._get_recovery_zone_rect(), "Moving the label leaves the physical intake unchanged")
	check(overlay._show_target_info(selected), "Selected practice cargo starts with a label")
	var aim_center: Vector2 = scene.target_states[1].body.global_position
	var hint: Rect2 = overlay.aim_label_rect(aim_center)
	check(not hint.intersects(Rect2(selected.body.global_position - Vector2(60, 119), Vector2(180, 32))),
		"Aiming at the second target leaves the third target label visible")
	scene._damage_target(2, 12.0, "impact")
	await shot("sandbox_damage")
	check(selected.damage_timer > 0 and not overlay._show_target_info(selected),
		"Damage feedback takes priority over the practice cargo label")
	check(hint == overlay.aim_label_rect(aim_center) and not hint.intersects(overlay._damage_bar_rect(selected)),
		"Aim hint stays clear of the damage bar without jumping on impact")
	scene._update_damage_feedback(Data.DAMAGE_FEEDBACK_DURATION)
	await shot("sandbox_recovered_label")
	check(overlay._show_target_info(selected), "Practice cargo label returns after damage feedback")

func test_turn_lessons() -> void:
	var view = scene.view_state
	scene.mission_briefing_enabled = true
	for legacy in [false,true]:
		scene.progress_tracker.upgrades.legacy_keys = legacy
		for stage in [1,2,3]:
			scene._start_stage(stage)
			var briefing = scene.mission_briefing
			var card: TextureRect = briefing.ui.find_children("Picture","TextureRect",true,false)[1]
			var text := ""
			for label in briefing.ui.find_children("*","Label",true,false): text += label.text
			var up := "2" if legacy else "1"
			check(card.get_child_count()==1 and card.get_child(0).cargo==scene.target_textures[Data.STAGE_CONFIGS[stage].target_types[0]],"Lesson uses the incoming cargo")
			check(not text.contains("{") and text.contains(up+" ") and (stage!=1 or text.contains("3 반시계" if legacy else "2 반시계")),"Briefing uses equipped slots")
			if stage==3:
				check(not text.contains("표지판") and text.contains("6 우로" if legacy else "5 우로"),"Dock brief shows only the first job")
			if not legacy: await shot("brief_%d" % (stage+1))
			key(KEY_ESCAPE)
			await settle()
	scene.progress_tracker.upgrades.legacy_keys = false
	scene.mission_briefing_enabled = false
	for stage in [1,2]:
		scene._start_recovery_practice(stage)
		var body: RigidBody2D = scene.target
		var state = scene.target_states[0]
		var start: float = Data.STAGE_CONFIGS[stage].target_angles[0]
		scene.set_physics_process(true)
		for tick in 120: await physics_frame
		scene.set_physics_process(false)
		check(state.on_turntable and is_equal_approx(body.rotation,start) and body.linear_velocity.is_zero_approx(),"Waiting preserves the initial tilt")
		key(KEY_F)
		scene.beam_loadout.feedback = ""
		await shot("turn_%d" % (stage+1))
		check(view.cargo_guide.get("key")==str(stage+1),"Correct the visible tilt in the opposite direction")
		scene.beam_loadout.upgrades.legacy_keys = true
		scene._update_hud()
		check(view.cargo_guide.get("key")==str(stage+2),"Turn hint follows legacy slots")
		scene.beam_loadout.upgrades.legacy_keys = false
		var correct := KEY_2 if stage==1 else KEY_3
		await tap_tool(KEY_3 if stage==1 else KEY_2)
		await pulse(9)
		check(state.on_turntable and absf(body.rotation)>absf(start) and view.cargo_guide.get("key")==str(stage+1),"A wrong pulse leaves a recoverable pose")
		await tap_tool(correct)
		await pulse(9)
		check(absf(body.rotation-start)<deg_to_rad(2),"Reverse pulse undoes the error")
		await pulse(16)
		check(absf(body.rotation)<deg_to_rad(5) and view.cargo_guide.get("key")=="1","Stop turning and return to local lift")
		await shot("aligned_%d" % (stage+1))
		await tap_tool(KEY_1)
		check(state.on_turntable and view.cargo_guide.get("action")=="유지","Selection alone does not release the stand")
		await pulse(6)
		check(not state.on_turntable and body.gravity_scale>0 and view.cargo_guide.is_empty(),"Real transport breaks contact and restores normal gravity")
		scene._start_recovery_practice(stage)
		await settle()
		key(KEY_F)
		await pulse(6)
		check(not scene.target_states[0].on_turntable,"No mandatory rotation or previous lesson flag")

func pulse(ticks: int) -> void:
	scene.set_physics_process(true)
	input_event(KEY_SPACE,true)
	for tick in ticks: await physics_frame
	input_event(KEY_SPACE,false)
	for tick in 18: await physics_frame
	scene.set_physics_process(false)
	scene._update_hud()

func test_dock_handoff() -> void:
	scene._start_recovery_practice(3)
	await settle()
	check(not scene.target_states[0].on_turntable and scene.target.gravity_scale>0,"Stand does not carry over to the dock")
	check(not scene.view_state.cargo_guide.has("turn_point"),"The crate has no competing sign route")
	scene._complete_recovery(0)
	await shot("sign_next")
	check(scene.selected_target==1 and scene.view_state.capture_hint.begins_with("표지판 · F 조준 → 1 위로"),"Only the remaining sign is introduced after loading")
	var view = scene.view_state
	var rail: Dictionary = view.stage.obstacles[1]
	var corner: Vector2 = view.cargo_guide.get("turn_point",Vector2.ZERO)
	var bottom: float = scene._get_target_world_bounds(1).end.y - scene.target.position.y
	check(is_equal_approx(corner.y + bottom, rail.pos.y - rail.size.y*0.5),"The guide clears the entire sign above the rail")
	key(KEY_F)
	scene._update_hud()
	check(scene.view_state.cargo_guide.get("action")=="유지","Lift the sign before the lateral transfer")
	scene.target.position = corner + Vector2.UP*4
	key(KEY_F)
	scene._update_hud()
	check(not view.cargo_guide.has("turn_point") and view.cargo_guide.get("key")=="4","The left key takes over once the sign clears the rail")

func test_horizontal() -> void:
	var capture: Node = scene.capture_controller
	var zone: Rect2 = capture.get_recovery_zone_rect()
	scene.target_controller.select_index(0)
	await shot("dock")
	var view = scene.view_state
	var overlay = scene.world_overlay
	check(overlay.intake.visible and overlay.intake.z_index + overlay.z_index < scene.target.z_index,"Intake backdrop stays behind cargo")
	check(is_equal_approx(overlay.intake.panel.end.x, overlay.intake.module.position.x - 94.0),
		"Campaign intake keeps its original connector length")
	check(view.cargo_guide.get("key")=="F" and not scene.recovery_hud.help_label.text.contains("Space 유지"),"Aim before firing")
	var marker: Rect2 = overlay.cargo_key_rect(scene.target.position)
	check(not marker.intersects(scene._get_target_world_bounds(0)),"Aim key keeps crate unobscured")
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("aim")
	check(view.cargo_guide.get("key")=="5","Right key is shown after actual F snap")
	var rail: Dictionary = view.stage.obstacles[1]
	var rail_bounds := Rect2(rail.pos - rail.size * 0.5,rail.size)
	check(view.aim_preview.has("center") and not overlay.aim_label_rect(view.aim_preview.center).intersects(rail_bounds),"Aim label leaves the rail visible")
	scene._set_selected_beam(5)
	scene._update_hud()
	check(view.cargo_guide.get("action")=="짧게" and not scene.recovery_hud.help_label.text.contains("Space 유지"),"Pulse and hold cannot be recommended together")
	scene._set_selected_beam(1)
	scene.target_controller.select_index(1)
	var sign_body: RigidBody2D = scene.target
	# Hold authored snapshots across the render frames without toggling the
	# cargo's own freeze flag (that flag disables live transport hints).
	PhysicsServer2D.set_active(false)
	sign_body.linear_velocity = Vector2.ZERO
	sign_body.position.y = 395
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	capture.update_recovery(1.0/60.0)
	await shot("turn")
	check(capture.candidate_index==-1,"Lifting alone keeps sign outside automatic suction")
	check(view.cargo_guide.get("key")=="4" and view.cargo_guide.get("action")=="좌로","Switch left after clearing the rail")
	var draw_bounds: Rect2 = overlay.cargo_key_rect(sign_body.position)
	check(not draw_bounds.intersects(scene._get_target_world_bounds(1)) and not draw_bounds.intersects(overlay.aim_label_rect(sign_body.position)),"Switch key avoids both the cargo and the live aim label")
	scene.beam_line.visible = true
	scene._update_hud()
	check(view.cargo_guide.get("action")=="놓기","Release held lift before changing direction")
	scene.beam_line.visible = false
	scene.beam_loadout.upgrades.legacy_keys = true
	scene._update_hud()
	check(view.cargo_guide.get("key")=="5","Previous key layout is used for the leftward push")
	scene.beam_loadout.upgrades.legacy_keys = false
	sign_body.position = zone.get_center()+Vector2(0,150)
	scene._reset_capture_progress()
	capture.update_recovery(1.0/60.0)
	scene.beam_loadout.notify("정보 대상 2 위치에 맞춤")
	await shot("approach")
	check(view.cargo_guide.is_empty() and view.intake_index==1 and view.intake_status=="흡인 중","Active suction replaces the lesson immediately")
	check(scene.recovery_hud.status_label.text.contains("Space 놓고") and not scene.recovery_hud.help_label.text.contains("Space 유지"),"Release is not obscured by stale F feedback")
	check(not overlay.stability_label_rect().intersects(scene._get_target_world_bounds(1)),"Approaching cargo stays visible below the hatch")
	sign_body.position = zone.get_center()
	sign_body.linear_velocity = Vector2.ZERO
	capture.update_recovery(0.62)
	await shot("capture")
	check(view.intake_status=="안정" and is_equal_approx(view.stable_progress,0.62/Data.RECOVERY_STABLE_DURATION),"Progress shows real hold time only")
	check(not overlay.stability_label_rect().intersects(zone) and overlay.intake.zone==zone,"Hatch and stability panel match the physical intake")
	sign_body.linear_velocity = Vector2(200,0)
	capture.update_recovery(0.1)
	scene._update_hud()
	check(view.intake_status=="감속 중" and view.stable_progress<0.54,"Lost stability is visible during decay")
	scene._set_stage_phase(Data.PHASE_ESCAPE)
	scene._update_hud()
	check(not overlay.intake.visible and view.cargo_guide.is_empty() and view.intake_status.is_empty(),"No recovery controls or backdrop on exit")
	PhysicsServer2D.set_active(true)

func input_event(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap_tool(code: Key) -> void:
	scene.set_physics_process(true)
	input_event(code,true)
	await physics_frame
	await physics_frame
	input_event(code,false)
	scene.set_physics_process(false)
	scene._update_hud()
	await process_frame

func scan() -> void:
	input_event(KEY_V,true)
	scene._handle_observation(0.19)
	scene._update_hud()
	check(scene.view_state.cargo_guide.is_empty() and not scene.view_state.observation_target.get("known",false),"No power recommendation before the scan completes")
	scene._handle_observation(0.02)
	input_event(KEY_V,false)
	scene._handle_observation(0.02)
	scene._update_hud()
	await process_frame

func test_mass() -> void:
	scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[3].id)
	scene._start_stage(4)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	for frame in 35: await physics_frame
	var view = scene.view_state
	var fuel: float = scene.fuel
	await tap_tool(KEY_TAB)
	check(scene.selected_target==1,"Tab selects the lighter second cargo")
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await shot("scan")
	check(view.cargo_guide.get("key")=="V","Unknown cargo invites inspection without giving away its mass")
	await scan()
	await shot("light")
	check(view.cargo_guide.get("key")=="S" and view.cargo_guide.get("action")=="낮음","Scanned light cargo advises reducing power")
	await tap_tool(KEY_S)
	check(view.beam_power_index==0 and view.cargo_guide.get("key")=="Space","Low power is immediately confirmed")
	await tap_tool(KEY_TAB)
	check(scene.selected_target==0 and view.cargo_guide.get("key")=="F","Old scan cannot leak to a new target")
	key(KEY_F)
	scene.beam_loadout.feedback = ""
	await scan()
	await shot("normal")
	check(view.observation_target.has("center") and not scene.world_overlay.observation_label_rect(view.observation_target.center).intersects(scene._get_target_world_bounds(1)),"Cow readout leaves the vase visible")
	check(view.cargo_guide.get("key")=="W" and view.cargo_guide.get("action")=="표준","Standard cargo restores power after carrying a light load")
	await tap_tool(KEY_W)
	check(view.beam_power_index==1 and view.cargo_guide.get("key")=="Space","Standard selection confirmed")
	check(scene.fuel==fuel and scene.recovered_count==0,"Advice never fires a beam or spends fuel")
	scene.target.linear_velocity = Vector2(0,-150)
	scene._update_hud()
	check(view.cargo_guide.is_empty(),"Moving cargo does not interrupt transport with a power reminder")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	check(not scene.world_overlay.intake.visible,"Menus hide recovery scenery")

func test_intake_edge() -> void:
	scene._start_recovery_practice(10)
	scene.target_controller.select_index(1)
	var capture = scene.capture_controller
	scene.target.position = Vector2(810,410)
	scene.target.rotation = 0
	scene.target.linear_velocity = Vector2(-150,0)
	scene.target.angular_velocity = 0
	scene._set_selected_beam(4)
	capture.update_recovery(1.0/60)
	scene._update_hud()
	check(capture.candidate_index==1 and not capture.get_approach_rect().has_point(scene.target.position),"Stand edge reaches suction before its center")
	check(scene.recovery_hud.status_label.text.contains("자동 흡인"),"Inward motion at the rim keeps the release cue")
	scene.target.linear_velocity.x = 150
	check(capture.get_selective_slowdown_hint(1).contains("흔들림"),"Outward drift still qualifies for slowdown")
	scene.target.linear_velocity.x = -150
	scene.target.angular_velocity = 1.5
	check(capture.get_selective_slowdown_hint(1).contains("회전"),"Inward motion never masks excessive rotation")
