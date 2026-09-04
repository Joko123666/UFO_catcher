extends SceneTree

const SCENE_PATH := "res://scenes/recovery_prototype.tscn"
const RecoveryRules := preload("res://scripts/recovery/recovery_rules.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")


func _initialize() -> void:
	call_deferred("_verify")


func _verify() -> void:
	_verify_rules_module()
	_verify_target_state_module()

	var scene: Node = await _start_test_scene(0, false)
	_verify_full_stage_phase_flow(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_recovery_sequence(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_hud_component(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_menu_component(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	await _verify_world_builder(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_beam_controller(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_collision_controller(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_hull_collision_outside_intake(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_finish_freezes_targets(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	await _verify_pause_stops_target_physics(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(0)
	_verify_destroyed_target_cannot_be_recovered(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(0, false)
	_verify_stage_result_is_committed_once(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(0)
	_verify_slow_beam_debuff(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(0)
	_verify_force_speed_response(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(0)
	_verify_damage_effects(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	await _verify_beam_movement_and_upright(scene)
	scene.queue_free()
	await process_frame

	quit()


func _verify_rules_module() -> void:
	var center := RecoveryRules.stage_corridor_center(1, 1440.0)
	var safe_half_width := RecoveryRules.phase_safe_half_width(1, false)
	_assert(is_zero_approx(RecoveryRules.corridor_danger(center, center, safe_half_width, 1440.0)), "expected corridor center to have no danger")
	_assert(RecoveryRules.corridor_danger(0.0, center, safe_half_width, 1440.0) > 0.0, "expected position outside corridor to have danger")
	_assert(RecoveryRules.phase_safe_half_width(1, true) < safe_half_width, "expected escape corridor to be narrower")
	_assert(is_equal_approx(RecoveryRules.update_entry_observation(50.0, 0.0, 24.0, 8.0, 1.0), 42.0), "expected safe entry to reduce observation")
	_assert(is_equal_approx(RecoveryRules.update_entry_observation(50.0, 1.0, 24.0, 8.0, 1.0), 74.0), "expected dangerous entry to increase observation")

	var healths: Array[float] = [100.0, 50.0]
	var max_healths: Array[float] = [100.0, 100.0]
	var recovered: Array[bool] = [false, false]
	var positions: Array[Vector2] = [Vector2.ZERO, Vector2(0.0, 1400.0)]
	var valid_positions: Array[bool] = [true, true]
	var failure := RecoveryRules.find_failure_reason(0.0, 0.0, healths, recovered, positions, valid_positions, 1240.0)
	_assert(failure == RecoveryRules.FAILURE_FUEL, "expected fuel failure to have highest priority")
	failure = RecoveryRules.find_failure_reason(100.0, 0.0, healths, recovered, positions, valid_positions, 1240.0)
	_assert(failure == RecoveryRules.FAILURE_HULL, "expected hull failure before target failures")
	healths[0] = 0.0
	failure = RecoveryRules.find_failure_reason(100.0, 100.0, healths, recovered, positions, valid_positions, 1240.0)
	_assert(failure == RecoveryRules.FAILURE_TARGET_DESTROYED, "expected destroyed target failure before lost target failure")
	healths[0] = 100.0
	failure = RecoveryRules.find_failure_reason(100.0, 100.0, healths, recovered, positions, valid_positions, 1240.0)
	_assert(failure == RecoveryRules.FAILURE_TARGET_LOST, "expected target below the loss boundary to fail")

	var cargo_condition := RecoveryRules.average_cargo_condition(2, healths, max_healths, 80.0)
	_assert(is_equal_approx(cargo_condition, 0.6), "expected health and escape integrity to combine into cargo condition")
	var result := RecoveryRules.calculate_result(true, 100.0, 100.0, 2, recovered, healths, max_healths, 80.0)
	_assert(int(result["score"]) == 74 and int(result["rank"]) == 2, "expected score thresholds to be evaluated by rules module")
	_assert(not bool(result["perfect"]), "expected damaged cargo not to receive perfect result")

	var perfect_healths: Array[float] = [100.0, 100.0]
	var all_recovered: Array[bool] = [true, true]
	result = RecoveryRules.calculate_result(true, 100.0, 100.0, 2, all_recovered, perfect_healths, max_healths, 99.0)
	_assert(int(result["score"]) == 99 and int(result["rank"]) == 3, "expected pristine recovery to receive top rank")
	_assert(bool(result["perfect"]), "expected pristine recovered cargo to receive perfect result")


func _verify_target_state_module() -> void:
	var body := RigidBody2D.new()
	var state := RecoveryTargetState.new(body, 2, 150.0)
	_assert(state.body == body and state.type_index == 2, "expected target state to own body and type identity")
	_assert(is_equal_approx(state.health, 150.0) and is_equal_approx(state.max_health, 150.0), "expected target state to initialize health")

	var destroyed: bool = state.apply_damage(20.0, 1.0)
	_assert(not destroyed and is_equal_approx(state.health, 130.0), "expected nonlethal damage to remain in target state")
	_assert(is_equal_approx(state.damage_timer, 1.0) and is_equal_approx(state.last_damage, 20.0), "expected target state to own damage feedback")
	state.start_hull_cooldown(0.5)
	state.tick_feedback(0.2)
	_assert(is_equal_approx(state.damage_timer, 0.8) and is_equal_approx(state.hull_hit_cooldown, 0.3), "expected target timers to advance together")

	body.linear_velocity = Vector2(100.0, 0.0)
	state.apply_slow(1.0)
	state.update_slow(0.5, 0.5, 0.5)
	_assert(state.slow_timer < 1.0 and body.linear_velocity.length() < 100.0, "expected slow state to update its target body")
	state.mark_recovered()
	_assert(state.recovered and not state.is_available(), "expected recovered target state to become unavailable")
	body.free()


func _start_test_scene(stage_index: int, force_recovery_phase := true) -> Node:
	var scene: Node = load(SCENE_PATH).instantiate()
	root.size = Vector2i(1920, 1080)
	root.add_child(scene)

	await process_frame
	scene._start_stage(stage_index)
	if force_recovery_phase:
		scene._set_stage_phase(scene.PHASE_RECOVERY)
	await process_frame
	return scene


func _verify_full_stage_phase_flow(scene: Node) -> void:
	_assert(scene.stage_phase == scene.PHASE_ENTRY, "expected stage to start in entry phase")
	_assert(not scene.stage_finished, "stage should not be finished during entry")

	scene.ufo.global_position.y = scene.UFO_Y
	scene._update_entry_phase(0.016)
	_assert(scene.stage_phase == scene.PHASE_RECOVERY, "expected entry completion to enter recovery phase")

	while scene.recovered_count < scene._get_stage_target_count():
		_force_recover_current_target(scene)
	_assert(scene.stage_phase == scene.PHASE_ESCAPE, "expected all recovered targets to enter escape phase")
	_assert(not scene.stage_finished, "stage should wait for escape before showing result")

	scene.ufo.global_position.y = scene.ESCAPE_TARGET_Y
	scene._update_escape_phase(0.016)
	_assert(scene.stage_finished, "expected escape completion to finish the stage")
	_assert(scene.stage_success, "expected full phase flow to succeed")


func _verify_recovery_sequence(scene: Node) -> void:
	_assert(scene.target_states.size() == 3, "expected three recovery targets")
	_assert(scene.recovered_count == 0, "expected no recovered targets at start")

	_force_recover_current_target(scene)
	_assert(scene.recovered_count == 1, "expected first target to be stored")
	_assert(not scene.stage_finished, "stage must continue after the first stored target")
	_assert(scene.target != null, "expected next target to become active")

	_force_recover_current_target(scene)
	_assert(scene.recovered_count == 2, "expected second target to be stored")
	_assert(not scene.stage_finished, "stage must continue after the second stored target")
	_assert(scene.target != null, "expected final target to become active")

	_force_recover_current_target(scene)
	_assert(scene.recovered_count == 3, "expected all targets to be stored")
	_assert(not scene.stage_finished, "stage should not finish before escape")
	_assert(scene.stage_phase == scene.PHASE_ESCAPE, "stage should enter escape after all targets are stored")


func _verify_hud_component(scene: Node) -> void:
	_assert(scene.recovery_hud != null, "expected a dedicated recovery HUD component")
	_assert(scene.recovery_hud.name == "HUD", "expected HUD component to own the HUD canvas")
	_assert(scene.recovery_hud.mission_label.text.contains(scene.STAGE_CONFIGS[scene.selected_stage]["title"]), "expected HUD mission label to show current stage")
	_assert(is_equal_approx(scene.recovery_hud.fuel_bar.value, scene.fuel), "expected HUD fuel meter to receive scene state")

	scene.fuel = 42.0
	scene._update_hud()
	_assert(is_equal_approx(scene.recovery_hud.fuel_bar.value, 42.0), "expected dynamic HUD values to update from state snapshot")
	_assert(scene.recovery_hud.fuel_value_label.text == "42%", "expected HUD component to format meter text")

	var next_beam := int(scene._get_available_beams()[1])
	scene._set_selected_beam(next_beam)
	scene._update_hud()
	_assert(scene.recovery_hud.beam_label.text.contains(scene.BEAMS[next_beam]["name"]), "expected dirty HUD state to refresh selected beam presentation")


func _verify_menu_component(scene: Node) -> void:
	_assert(scene.recovery_menu != null, "expected a dedicated recovery menu component")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	_assert(scene.recovery_menu.menu_root.visible, "expected menu root to be visible outside gameplay")
	_assert(scene.recovery_menu.stage_panel.visible, "expected stage panel to own stage-select presentation")
	_assert(scene.recovery_menu.stage_detail_label.text.contains(scene.STAGE_CONFIGS[0]["title"]), "expected menu component to format stage details")

	_send_key(scene, KEY_DOWN)
	_assert(scene.recovery_menu.selected_menu_stage == 1, "expected menu component to own stage selection state")
	_send_key(scene, KEY_ENTER)
	_assert(scene.selected_stage == 1 and scene.ui_mode == scene.MODE_PLAYING, "expected menu start request to be handled by scene controller")
	_assert(not scene.recovery_menu.menu_root.visible, "expected menu component to hide during gameplay")

	scene._set_paused(true)
	_assert(scene.recovery_menu.pause_panel.visible, "expected menu component to show pause panel")
	_send_key(scene, KEY_ESCAPE)
	_assert(not scene.paused and not scene.get_tree().paused, "expected pause request signal to resume gameplay")


func _verify_world_builder(scene: Node) -> void:
	_assert(scene.get_node_or_null("RecoveryBackground") != null, "expected world builder to create background")
	_assert(scene.get_node_or_null("Ground") != null, "expected world builder to create ground boundary")
	_assert(scene.get_node_or_null("LeftWall") != null and scene.get_node_or_null("RightWall") != null, "expected world builder to create side boundaries")
	_assert(scene.ufo != null and scene.beam_emitter_pivot != null, "expected world builder to return UFO references")
	_assert(scene.target_states.size() == scene.STAGE_CONFIGS[2]["target_types"].size(), "expected world builder target count to match stage data")
	_assert(scene.wind_areas.size() == scene.STAGE_CONFIGS[2]["winds"].size(), "expected world builder wind count to match stage data")

	for i in range(scene.target_states.size()):
		var state = scene.target_states[i]
		var target_body: RigidBody2D = state.body
		_assert(target_body.process_mode == Node.PROCESS_MODE_PAUSABLE, "expected built targets to stop during pause")
		_assert(int(target_body.get_meta("target_index", -1)) == i, "expected world builder to assign stable target index")
		_assert(not target_body.body_entered.get_connections().is_empty(), "expected world builder to connect collision callback")
		_assert(is_equal_approx(state.max_health, scene.RECOVERY_OBJECTS[state.type_index]["health"]), "expected target state to match object data")

	var old_targets: Array[RigidBody2D] = []
	old_targets.assign(scene._get_target_bodies())
	scene._start_stage(0)
	await process_frame
	_assert(scene.target_states.size() == scene.STAGE_CONFIGS[0]["target_types"].size(), "expected stage rebuild to replace targets")
	for old_target in old_targets:
		_assert(not is_instance_valid(old_target), "expected previous stage targets to be freed after rebuild")
	var dynamic_count := 0
	for child in scene.get_children():
		if child.is_in_group("stage_dynamic"):
			dynamic_count += 1
	var tutorial: Dictionary = scene.STAGE_CONFIGS[0]
	var expected_dynamic_count: int = tutorial["target_types"].size() + tutorial["rocks"].size() + tutorial["spikes"].size() + tutorial["winds"].size()
	_assert(dynamic_count == expected_dynamic_count, "expected rebuilt stage to contain only current dynamic nodes")


func _verify_beam_controller(scene: Node) -> void:
	_assert(scene.beam_controller != null, "expected a dedicated beam controller component")
	_assert(scene.get_node_or_null("BeamController") == scene.beam_controller, "expected beam controller to be part of the scene tree")
	_assert(scene.beam_line == scene.beam_controller.beam_line, "expected compatibility beam reference to use the controller-owned line")
	_assert(scene.beam_fx_lines.size() == scene.beam_controller.beam_fx_lines.size(), "expected controller to own all beam effect lines")
	_assert(scene.force_fx_ring == scene.beam_controller.force_fx_ring, "expected controller to own force impact visuals")

	_assert(scene._select_target_index(0), "expected target 0 to be selectable for beam controller test")
	var direction := Vector2.DOWN
	var origin: Vector2 = scene._get_beam_origin(direction)
	scene.target.global_position = origin + direction * 280.0
	for i in range(1, scene.target_states.size()):
		scene.target_states[i].body.global_position = Vector2(scene.PLAY_SIZE.x - 80.0, 760.0 + float(i) * 40.0)
	var beam_hit: Dictionary = scene._find_beam_target(origin, direction)
	_assert(int(beam_hit["index"]) == 0, "expected controller target search to find the nearest body on the beam")

	var hit_position: Vector2 = beam_hit["position"]
	scene._set_beam_visual(0, origin, hit_position, true)
	_assert(scene.beam_line.visible and scene.beam_line.get_point_count() == 2, "expected controller to render the active beam")
	scene._update_force_effect(0, hit_position, direction)
	_assert(scene.force_fx_ring.visible and scene.force_fx_arrow.visible, "expected controller to render force impact feedback")
	scene._hide_beam_lines()
	_assert(not scene.beam_line.visible and not scene.force_fx_ring.visible, "expected controller to hide all beam feedback together")


func _verify_collision_controller(scene: Node) -> void:
	_assert(scene.collision_controller != null, "expected a dedicated collision controller component")
	_assert(scene.get_node_or_null("CollisionController") == scene.collision_controller, "expected collision controller to be part of the scene tree")
	_assert(scene.collision_controller.target_states == scene.target_states, "expected collision controller to use shared target state objects")

	var state = scene.target_states[0]
	var health_before: float = state.health
	var origin: Vector2 = state.body.global_position + Vector2(30.0, 0.0)
	scene.collision_controller.damage_target(0, 12.0, "component test", "impact", Vector2.LEFT, origin)
	_assert(state.health < health_before, "expected collision controller to mutate target state")
	_assert(scene.last_damage_message.contains("component test"), "expected collision signal to update scene presentation state")
	_assert(scene.collision_controller.damage_ripples.size() >= 3, "expected collision controller to own damage effects")
	_assert(scene.damage_ripples == scene.collision_controller.damage_ripples, "expected compatibility damage reference to expose controller effects")


func _send_key(scene: Node, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	scene._unhandled_input(event)


func _verify_hull_collision_outside_intake(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 to be selectable")
	var target_body: RigidBody2D = scene.target
	target_body.freeze = false
	target_body.global_position = scene.ufo.global_position + Vector2(-300.0, 40.0)
	target_body.linear_velocity = Vector2(500.0, 0.0)
	target_body.angular_velocity = 10.0

	var bounds: Rect2 = scene._get_target_world_bounds(0)
	_assert(not scene._is_in_recovery_intake(bounds, scene._get_recovery_zone_rect()), "test target must be outside recovery intake")
	var health_before: float = scene.target_states[0].health
	var hull_before: float = scene.ufo_hull

	scene._apply_ufo_hull_collision(0.016)

	_assert(scene.target_states[0].health < health_before, "expected hull collision to damage target")
	_assert(scene.ufo_hull < hull_before, "expected hull collision to damage UFO hull")
	_assert(target_body.linear_velocity.length() >= scene.UFO_HULL_BOUNCE_FORCE * 0.95, "expected target to bounce away from UFO hull")
	_assert(target_body.linear_velocity.length() <= scene.UFO_HULL_BOUNCE_MAX_SPEED + 0.001, "expected hull bounce to respect its linear speed limit")
	_assert(absf(target_body.angular_velocity) <= scene.UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED + 0.001, "expected hull bounce to respect its angular speed limit")


func _verify_finish_freezes_targets(scene: Node) -> void:
	for target_body in scene._get_target_bodies():
		target_body.freeze = false
		target_body.linear_velocity = Vector2(100.0, -80.0)
		target_body.angular_velocity = 3.0

	scene._finish_stage(false, "test failure")

	for target_body in scene._get_target_bodies():
		_assert(target_body.freeze, "expected stage finish to freeze remaining targets")
		_assert(target_body.linear_velocity == Vector2.ZERO, "expected stage finish to stop target linear velocity")
		_assert(is_zero_approx(target_body.angular_velocity), "expected stage finish to stop target angular velocity")


func _verify_pause_stops_target_physics(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 to be selectable for pause test")
	var target_body: RigidBody2D = scene.target
	target_body.global_position = Vector2(720.0, 440.0)
	target_body.linear_velocity = Vector2(180.0, 120.0)
	target_body.angular_velocity = 2.0
	await physics_frame

	scene._set_paused(true)
	var paused_position := target_body.global_position
	var paused_rotation := target_body.rotation
	var health_before := float(scene.target_states[0].health)
	for i in range(5):
		await physics_frame
	_assert(target_body.global_position.distance_to(paused_position) < 0.01, "expected paused target position to remain fixed")
	_assert(absf(target_body.rotation - paused_rotation) < 0.001, "expected paused target rotation to remain fixed")

	# Collision callbacks can already be queued when pause is requested.
	scene._on_target_body_entered(scene.target_states[1].body, target_body)
	_assert(is_equal_approx(scene.target_states[0].health, health_before), "expected queued collisions to cause no damage while paused")

	scene._set_paused(false)
	for i in range(3):
		await physics_frame
	_assert(target_body.global_position.distance_to(paused_position) > 0.1, "expected target physics to resume after unpausing")


func _verify_destroyed_target_cannot_be_recovered(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 to be selectable for destroyed recovery test")
	var zone_rect: Rect2 = scene._get_recovery_zone_rect()
	scene.target.global_position = zone_rect.get_center()
	scene.target.linear_velocity = Vector2.ZERO
	scene.target.angular_velocity = 0.0
	scene.target_states[0].health = 0.0
	scene.recovery_stable_hold = scene.RECOVERY_STABLE_DURATION

	scene._check_recovery(0.016)
	_assert(not scene.target_states[0].recovered, "expected destroyed target to remain unrecovered")
	_assert(scene.recovered_count == 0, "expected destroyed target not to increase recovered count")
	scene._check_failure()
	_assert(scene.stage_finished and not scene.stage_success, "expected destroyed target to fail the stage")


func _verify_stage_result_is_committed_once(scene: Node) -> void:
	scene._finish_stage(true, "first result")
	scene._finish_stage(false, "overwritten result")
	_assert(scene.stage_success, "expected the first stage result to remain committed")
	_assert(scene.stage_message == "first result", "expected later finish calls not to overwrite the result message")
	_assert(scene.recovery_menu.result_title_label.text == "임무 완료", "expected menu component to present committed result")


func _verify_slow_beam_debuff(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 to be selectable for slow beam test")
	scene.selected_beam = scene.SLOW_BEAM_INDEX
	scene.beam_power_index = 1
	scene.target.linear_velocity = Vector2(400.0, 0.0)
	scene.target.angular_velocity = 8.0

	var velocity_before: float = scene.target.linear_velocity.length()
	var angular_before: float = absf(scene.target.angular_velocity)
	scene._apply_beam_effect(scene.SLOW_BEAM_INDEX, scene.target.global_position, Vector2.DOWN, 0.016)
	_assert(scene.target_states[0].slow_timer > 0.0, "expected slow beam to apply a timed debuff")

	scene._update_slow_effects(0.5)
	_assert(scene.target.linear_velocity.length() < velocity_before, "expected slow debuff to reduce linear velocity")
	_assert(absf(scene.target.angular_velocity) < angular_before, "expected slow debuff to reduce angular velocity")
	_assert(scene.target_states[0].slow_timer < scene.SLOW_BEAM_DURATION, "expected slow debuff timer to count down")


func _verify_force_speed_response(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 to be selectable for force speed test")
	var target_body: RigidBody2D = scene.target
	var max_speed: float = scene.BEAM_FORCE_HORIZONTAL_MAX_SPEED
	var test_force: Vector2 = Vector2.RIGHT * float(scene.BEAM_FORCE_HORIZONTAL)

	_assert(is_equal_approx(scene._get_force_speed_multiplier(0.0, max_speed), 1.0), "expected full force output at low speed")
	var tapered_output: float = scene._get_force_speed_multiplier(max_speed * 0.8, max_speed)
	_assert(tapered_output > 0.0 and tapered_output < 1.0, "expected force output to taper near its speed limit")
	_assert(is_zero_approx(scene._get_force_speed_multiplier(max_speed, max_speed)), "expected no forward force output at the speed limit")
	_assert(scene._get_force_speed_multiplier(-max_speed, max_speed) > 1.0, "expected reverse motion to boost braking force")

	target_body.linear_velocity = Vector2.RIGHT * max_speed * 1.5
	var capped_force: Vector2 = scene._apply_speed_limited_force(target_body, test_force, max_speed, 0.016)
	_assert(target_body.linear_velocity.x <= max_speed, "expected directional velocity to be clamped to the force limit")
	_assert(capped_force.is_zero_approx(), "expected force application to stop at the directional limit")

	target_body.linear_velocity = Vector2.LEFT * max_speed
	var braking_force: Vector2 = scene._apply_speed_limited_force(target_body, test_force, max_speed, 0.016)
	_assert(braking_force.length() > test_force.length(), "expected boosted force while braking opposite motion")

	target_body.linear_velocity = Vector2(0.0, scene.TARGET_MAX_FALL_SPEED + 100.0)
	scene._update_target_gravity_response()
	_assert(target_body.linear_velocity.y <= scene.TARGET_MAX_FALL_SPEED, "expected falling velocity to respect its maximum")
	_assert(is_zero_approx(target_body.gravity_scale), "expected gravity output to stop at maximum falling speed")


func _verify_damage_effects(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 to be selectable for damage effect test")
	var origin: Vector2 = scene.target.global_position + Vector2(45.0, 0.0)
	scene._spawn_damage_effect(origin, 12.0, "hazard", Vector2.LEFT)
	_assert(scene.damage_ripples.size() >= 3, "expected strong collision to create flash and layered shockwaves")
	_assert(scene.damage_debris.size() >= 10, "expected strong collision to create debris and sparks")
	_assert(scene.damage_screen_flash > 0.0, "expected strong collision to create a screen-edge flash")

	var particle_kinds: Array[String] = []
	for particle in scene.damage_debris:
		var particle_kind := str(particle.get("kind", ""))
		if not particle_kinds.has(particle_kind):
			particle_kinds.append(particle_kind)
	_assert(particle_kinds.has("shard") and particle_kinds.has("spark"), "expected separate shard and spark particles")

	scene._update_damage_feedback(2.0)
	_assert(scene.damage_ripples.is_empty(), "expected expired shockwaves to be removed")
	_assert(scene.damage_debris.is_empty(), "expected expired damage particles to be removed")

	scene.target_states[0].health = 1.0
	scene._damage_target(0, 2.0, "destruction test", "impact", Vector2.UP, origin)
	var has_smoke := false
	for particle in scene.damage_debris:
		if str(particle.get("kind", "")) == "smoke":
			has_smoke = true
			break
	_assert(has_smoke, "expected destroyed target to create smoke particles")
	_assert(scene.damage_debris.size() <= scene.DAMAGE_EFFECT_PARTICLE_LIMIT, "expected damage particle count to respect its safety limit")


func _verify_beam_movement_and_upright(scene: Node) -> void:
	_assert(scene._select_target_index(2), "expected heavy target to be selectable for movement test")
	var target_body: RigidBody2D = scene.target
	target_body.global_position = Vector2(720.0, 560.0)
	target_body.rotation = 0.0
	target_body.linear_velocity = Vector2.ZERO
	target_body.angular_velocity = 0.0
	scene.beam_power_index = 1

	var start_y := target_body.global_position.y
	for i in range(60):
		scene._apply_beam_effect(1, target_body.global_position, Vector2.DOWN, 1.0 / 60.0)
		await physics_frame
	_assert(target_body.global_position.y < start_y - 12.0, "expected standard local-up beam to lift the heavy target")

	target_body.global_position = Vector2(720.0, 560.0)
	target_body.rotation = 0.0
	target_body.linear_velocity = Vector2.ZERO
	target_body.angular_velocity = 0.0
	var start_x := target_body.global_position.x
	for i in range(36):
		scene._apply_beam_effect(5, target_body.global_position, Vector2.DOWN, 1.0 / 60.0)
		await physics_frame
	_assert(target_body.global_position.x > start_x + 24.0, "expected standard horizontal beam to move the heavy target")

	target_body.global_position = Vector2(720.0, 360.0)
	target_body.rotation = 0.7
	target_body.linear_velocity = Vector2.ZERO
	target_body.angular_velocity = 0.0
	var initial_tilt := absf(target_body.rotation)
	for i in range(75):
		await physics_frame
	_assert(absf(target_body.rotation) < initial_tilt * 0.72, "expected upright assist to reduce object tilt without player input")


func _force_recover_current_target(scene: Node) -> void:
	var zone_rect: Rect2 = scene._get_recovery_zone_rect()
	scene.target.global_position = zone_rect.get_center()
	scene.target.linear_velocity = Vector2.ZERO
	scene.target.angular_velocity = 0.0
	scene._check_recovery(0.0)
	for i in range(6):
		scene._check_recovery(0.2)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
