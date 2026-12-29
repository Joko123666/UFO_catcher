extends "res://scripts/verify_cargo_guidance.gd"

const Objects := preload("res://scripts/recovery/recovery_test_objects.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")


func run_checks() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	scene.event_scenes_enabled = false
	scene.mission_briefing_enabled = false
	root.add_child(scene)
	await settle()
	await test_impacts()
	await test_presets()
	await test_abandon()
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("CARGO_IMPACTS: ", "PASS" if failures == 0 else "FAIL", " checks=", count)
	quit(0 if failures == 0 else 1)


func drop_box(velocity: Vector2, height: float) -> float:
	scene._start_test_stage([{"type":28}], Objects.DEFAULT_FEATURES)
	var cargo = scene.target_states[0]
	var body: RigidBody2D = cargo.body
	body.global_position = Vector2(870, height)
	body.linear_velocity = velocity
	var impacts: Array[float] = []
	body.connect("impact",func(other, speed, _normal, _point):
		if other == scene.get_node("Ground"): impacts.append(speed))
	for tick in 48: await physics_frame
	check(impacts.size() == 1, "One floor impact per landing %s, got %s" % [velocity, impacts])
	if impacts.size() == 1:
		check(is_equal_approx(cargo.health, 100.0 - (impacts[0] - 95.0) * 0.04), "Single box damage %s" % velocity)
	print("LANDING ", velocity, " normal=", impacts, " hp=", cargo.health)
	return cargo.health


func test_impacts() -> void:
	var vertical := await drop_box(Vector2(0,370),875)
	var sliding := await drop_box(Vector2(370,10),955)
	var diagonal := await drop_box(Vector2(280,300),875)
	var gentle := await drop_box(Vector2(0,125),950)
	check(vertical < 90 and diagonal < 90, "Fast landings lose health even when the solver stops the body")
	check(sliding > 98 and sliding > gentle and gentle > vertical, "Tangential speed is not charged as impact")
	var recovered: Array[bool] = [true]
	var maximums: Array[float] = [100.0]
	var damaged: Array[float] = [vertical]
	var value := Economy.settlement("tutorial",true,1,recovered,damaged,maximums,100,true)
	check(value.salvage_amount == roundi(value.quotation * vertical / 100.0), "Payout follows measured condition")
	scene._start_recovery_practice(0)
	var cargo = scene.target_states[0]
	cargo.body.global_position = Vector2(550,750)
	cargo.body.linear_velocity = Vector2(0,360)
	for tick in 60: await physics_frame
	check(cargo.health == cargo.max_health, "Padded dock remains safe")
	scene._start_test_stage([{"type":28},{"type":28}], Objects.DEFAULT_FEATURES)
	for i in 2:
		var body: RigidBody2D = scene.target_states[i].body
		body.global_position = Vector2(640 + 160*i,700)
		body.linear_velocity = Vector2(160 - i*320,0)
	# Contact starts on step 21. Include several post-contact steps to catch repeats.
	for tick in 32: await physics_frame
	for state in scene.target_states:
		check(state.health < 95 and state.health > 88, "Two moving cargos share relative speed without duplicate damage")


func test_presets() -> void:
	for i in Data.STAGE_CONFIGS.size():
		var preset := Objects.preset(i)
		if i in [1,2]:
			scene._start_test_stage(preset.selection,preset.features)
			for tick in 30: await physics_frame
			var cargo = scene.target_states[0]
			check(cargo.on_turntable and is_equal_approx(cargo.body.rotation,Data.STAGE_CONFIGS[i].target_angles[0]),"Bearing holds the lesson angle M%d" % (i+1))
			scene._apply_beam_effect(1,cargo.body.global_position,Vector2.DOWN,1.0/60.0)
			check(not cargo.on_turntable and cargo.body.settling_left == 0.0,"First lift releases bearing and landing protection")
		preset.features.terrain = false
		preset.features.wind = false
		preset.features.props = false
		scene._start_test_stage(preset.selection,preset.features)
		for tick in 100: await physics_frame
		for state in scene.target_states:
			check(state.health == state.max_health and not state.on_turntable, "No initial damage on flat preset M%d / %d" % [i+1,state.type_index])


func test_abandon() -> void:
	scene.training_mastered = true
	scene._start_stage(0)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	await settle()
	var cargo = scene.target_states[0]
	var body: RigidBody2D = cargo.body
	body.global_position = Vector2(870,875)
	body.linear_velocity = Vector2(0,370)
	key(KEY_ESCAPE)
	await settle()
	check(scene.paused, "Esc pauses a live fall")
	scene.recovery_menu.pause_return_button.grab_focus()
	key(KEY_ENTER)
	await settle()
	check(scene.ui_mode == Data.MODE_STAGE_SELECT and not paused, "Keyboard return releases menu pause")
	var position := body.global_position
	body.emit_signal("impact",scene.get_node("Ground"),400.0,Vector2.UP,position)
	for tick in 90: await physics_frame
	check(body.freeze and body.global_position == position and cargo.health == cargo.max_health, "Retired world ignores late contacts and stops moving")
	check(scene.collision_controller.damage_debris.is_empty(), "No debris accumulates in selection")
	scene._start_recovery_practice(3)
	scene._open_test_menu()
	for prop in scene.field_props.get_children():
		check(prop.freeze,"Test room freezes props")
	scene._start_recovery_practice(3)
	check(not scene.target_states[0].body.freeze, "Next recovery starts normally")
