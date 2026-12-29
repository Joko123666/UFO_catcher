extends SceneTree

const SCENE_PATH := "res://scenes/recovery_prototype.tscn"
const RecoveryRules := preload("res://scripts/recovery/recovery_rules.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const RecoveryViewState := preload("res://scripts/recovery/recovery_view_state.gd")
const RecoveryProgressTracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const RecoveryInputRouter := preload("res://scripts/recovery/recovery_input_router.gd")
const RecoveryBeamLoadout := preload("res://scripts/recovery/recovery_beam_loadout.gd")
const RecoveryTutorialFlow := preload("res://scripts/recovery/recovery_tutorial_flow.gd")
const RecoveryResourceState := preload("res://scripts/recovery/recovery_resource_state.gd")
const RecoveryMissionState := preload("res://scripts/recovery/recovery_mission_state.gd")


func _initialize() -> void:
	call_deferred("_verify")


func _verify() -> void:
	_verify_rules_module()
	_verify_target_state_module()
	_verify_view_state_module()
	_verify_progress_tracker_module()
	_verify_input_router_module()
	_verify_beam_loadout_module()
	_verify_tutorial_flow_module()
	_verify_session_progress()
	_verify_resource_state_module()
	_verify_mission_state_module()

	var scene: Node = await _start_test_scene(0, false)
	_verify_full_stage_phase_flow(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(0, false)
	_verify_tutorial_flow(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(3)
	_verify_resource_state(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_mission_state(scene)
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
	_verify_world_overlay(scene)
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
	_verify_beam_loadout(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_beam_executor(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_target_controller(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_input_router(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_collision_controller(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(2)
	_verify_capture_controller(scene)
	scene.queue_free()
	await process_frame

	scene = await _start_test_scene(1, false)
	_verify_stage_flow_component(scene)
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
	_verify_slow_field(scene)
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
	state.set_frozen(true)
	_assert(body.freeze and body.linear_velocity.is_zero_approx(), "expected freezing to reset target motion")
	state.mark_recovered()
	_assert(state.recovered and not state.is_available(), "expected recovered target state to become unavailable")
	body.free()


func _verify_view_state_module() -> void:
	var state := RecoveryViewState.new()
	_assert(is_zero_approx(state.fuel), "expected view state to provide explicit HUD defaults")
	_assert(state.target_max_health == 100.0 and state.escape_cargo_integrity == 100.0, "expected view state to define cargo defaults")
	_assert(state.stage_attempt_counts.is_empty() and state.target_type_indices.is_empty(), "expected view state collections to start empty")
	state.fuel = 42.0
	state.result_score = 1234
	_assert(state.fuel == 42.0 and state.result_score == 1234, "expected typed view state fields to store presentation data")


func _verify_progress_tracker_module() -> void:
	var tracker := RecoveryProgressTracker.new()
	tracker.setup(["tutorial", "island", "ranch"])
	_assert(tracker.stage_attempt_counts == [0, 0, 0], "expected progress tracker to initialize attempt counts")
	_assert(tracker.stage_best_scores == [-1, -1, -1], "expected progress tracker to initialize empty score records")

	tracker.begin_stage(1)
	_assert(tracker.has_played_stage and tracker.last_played_stage == 1, "expected progress tracker to remember the latest stage")
	_assert(tracker.stage_attempt_counts[1] == 1, "expected progress tracker to count stage attempts")
	var recovered: Array[bool] = [true, true]
	var healths: Array[float] = [100.0, 100.0]
	var max_healths: Array[float] = [100.0, 100.0]
	tracker.calculate_and_record_result(1, true, 100.0, 100.0, 2, recovered, healths, max_healths, 100.0)
	_assert(tracker.result_score == 100 and tracker.result_rank == 3 and tracker.result_perfect, "expected progress tracker to calculate a perfect result")
	_assert(tracker.stage_best_scores[1] == 100 and tracker.stage_perfect_marks[1], "expected progress tracker to persist the best stage result")

	healths[0] = 50.0
	tracker.begin_stage(1)
	tracker.calculate_and_record_result(1, true, 80.0, 100.0, 2, recovered, healths, max_healths, 80.0)
	_assert(tracker.result_score < 100 and tracker.stage_best_scores[1] == 100, "expected a lower replay score not to replace the best record")


func _verify_input_router_module() -> void:
	var router := RecoveryInputRouter.new()
	var received := {
		"reset": 0,
		"target": 0,
		"cycle": 0,
		"power": 0,
		"beam": -1,
	}
	router.reset_requested.connect(func(): received["reset"] += 1)
	router.target_next_requested.connect(func(): received["target"] += 1)
	router.beam_cycle_requested.connect(func(direction: int): received["cycle"] = direction)
	router.beam_power_step_requested.connect(func(direction: int): received["power"] = direction)
	router.beam_selected.connect(func(index: int): received["beam"] = index)

	_assert(router.route_action(&"reset_stage"), "expected input router to recognize reset")
	_assert(router.route_action(&"target_next"), "expected input router to recognize target selection")
	_assert(router.route_action(&"beam_select_previous"), "expected input router to recognize beam cycling")
	_assert(router.route_action(&"beam_power_up"), "expected input router to recognize power changes")
	_assert(router.route_action(&"beam_3"), "expected input router to recognize direct beam selection")
	_assert(received == {"reset": 1, "target": 1, "cycle": -1, "power": 1, "beam": 3}, "expected input actions to map to explicit requests")
	_assert(not router.route_action(&"unknown_action"), "expected input router to reject unknown actions")
	router.free()


func _verify_beam_loadout_module() -> void:
	var loadout := RecoveryBeamLoadout.new()
	var received := {
		"changes": 0,
		"locked_name": "",
	}
	loadout.static_state_changed.connect(func(): received["changes"] += 1)
	loadout.locked_beam_requested.connect(func(beam_name: String): received["locked_name"] = beam_name)

	loadout.reset_for_stage(0)
	_assert(loadout.get_available_beams() == [1,2,3], "expected tutorial loadout to expose only unlocked beams")
	_assert(loadout.selected_beam == 1 and loadout.power_index == 1 and is_zero_approx(loadout.angle), "expected stage reset to restore loadout defaults")
	loadout.select_next_available(1)
	_assert(loadout.selected_beam == 2, "expected loadout cycling to follow the unlocked beam order")
	_assert(not loadout.select_available_beam(7), "expected direct selection to reject a locked beam")
	_assert(received["locked_name"] == "반중력" and loadout.selected_beam == 2, "expected locked selection to report the beam without changing state")

	loadout.step_power(1)
	loadout.step_power(1)
	_assert(loadout.power_index == 2, "expected loadout power changes to clamp at the highest level")
	loadout.apply_angle_input(1.0, 1.0)
	_assert(is_equal_approx(loadout.angle, -loadout.MAX_BEAM_ANGLE), "expected loadout angle changes to clamp at the firing limit")
	_assert(loadout.get_power_force() > 1.0 and loadout.get_power_fuel() > 1.0 and loadout.get_power_max_speed() > 1.0, "expected loadout power getters to use the active output level")
	_assert(received["changes"] == 3, "expected only static loadout changes to request a HUD refresh")
	loadout.free()


func _verify_session_progress() -> void:
	var progress := preload("res://scripts/recovery/recovery_practice_progress.gd").new()
	var flow := RecoveryTutorialFlow.new()
	flow.reset_for_stage(0)
	flow.completed.assign([true, false, false, true, true])
	progress.remember(flow, false, true)
	flow.reset_for_stage(1)
	progress.confirm_departure(1)
	progress.remember(flow, true, false)
	_assert(progress.can_resume() and progress.completed == [true, false, false, true, true], "Session credits survive changes to the live mission")
	flow.reset_for_stage(0)
	_assert(progress.resume(flow) == 3 and flow.step == 1, "Resume arms the first unfinished turn")
	flow.completed[1] = true
	_assert(not progress.completed[1], "A live lesson cannot mutate its checkpoint by reference")
	progress.record_training(4)
	progress.confirm_departure(0)
	_assert(not progress.can_resume() and progress.begin_training() == 4, "New first mission leaves flight training independent")
	progress.record_training(progress.Lessons.LESSONS.size())
	_assert(progress.begin_training() == 0 and progress.training_mastered, "Replay preserves training mastery")
	flow.free()


func _verify_tutorial_flow_module() -> void:
	var flow := RecoveryTutorialFlow.new()
	flow.reset_for_stage(0)
	flow.enter_phase(0, flow.PHASE_ENTRY)
	_assert(flow.waiting, "expected tutorial entry to wait for player confirmation")
	_assert(flow.get_hint().contains("Enter로 출발") and flow.get_hint().contains("W/A/S/D"), "expected tutorial entry hint to explain launch controls")
	_assert(flow.continue_from_wait() and not flow.waiting, "expected tutorial confirmation to release the phase")
	_assert(flow.get_hint().contains("W/A/S/D"), "expected active entry to show free-flight controls")

	flow.enter_phase(0, flow.PHASE_RECOVERY)
	_assert(not flow.waiting and flow.step == 0, "expected recovery phase to begin at the first tutorial step")
	var body := RigidBody2D.new()
	var state := RecoveryTargetState.new(body, 1, 100.0)
	flow.update_progress(1.0, 12.0, 0, state)
	_assert(flow.step == 0, "force hits cannot replace actual observation")
	state.observed = true
	flow.update_progress(0.1, 0.0, -1, state)
	_assert(flow.step == 1, "actual mass observation advances lesson")
	flow.update_progress(0.3,0.0,1,state)
	_assert(flow.step==1,"lift does not replace initial clockwise practice")
	flow.update_progress(0.05,0.0,3,state)
	body.rotation=deg_to_rad(6)
	flow.update_progress(0.2,0.0,3,state)
	_assert(flow.step==2,"actual clockwise movement advances practice")
	flow.update_progress(0.05,0.0,2,state)
	body.rotation=0
	flow.update_progress(0.2,0.0,2,state)
	_assert(flow.step==3,"actual counterclockwise movement advances practice")
	flow.update_progress(0.05,0.0,1,state)
	body.position.y-=24
	flow.update_progress(0.3,0.0,1,state)
	_assert(flow.step==4 and flow.get_hint().begins_with("5/5"),"local-up movement reaches stable recovery")
	body.free()

	flow.reset_for_stage(1)
	flow.enter_phase(1, flow.PHASE_ENTRY)
	_assert(not flow.waiting and flow.get_hint().is_empty(), "expected regular stages to bypass tutorial state and hints")
	flow.free()


func _verify_resource_state_module() -> void:
	var state := RecoveryResourceState.new()
	state.reset_for_stage(75.0)
	_assert(is_equal_approx(state.fuel, 75.0) and is_equal_approx(state.ufo_hull, state.MAX_HULL), "expected resource state to initialize stage fuel and hull")
	_assert(state.spend_fuel(25.0) and is_equal_approx(state.fuel, 50.0), "expected available fuel spending to preserve a positive remainder")
	_assert(not state.spend_fuel(60.0) and is_zero_approx(state.fuel), "expected resource state to clamp exhausted fuel")
	_assert(not state.spend_fuel(1.0) and is_zero_approx(state.fuel), "expected empty fuel to reject further spending")

	_assert(state.damage_hull(12.5), "expected positive hull damage to be accepted")
	_assert(is_equal_approx(state.ufo_hull, state.MAX_HULL - 12.5), "expected hull damage to update resource state")
	_assert(state.last_damage_message.contains("12.5") and state.last_damage_message.contains("88%"), "expected hull damage to create the presentation message")
	var hull_before: float = state.ufo_hull
	_assert(not state.damage_hull(-5.0) and is_equal_approx(state.ufo_hull, hull_before), "expected nonpositive hull damage to be ignored")
	state.set_damage_message("external damage")
	_assert(state.last_damage_message == "external damage", "expected other damage systems to update the shared message")
	state.free()


func _verify_mission_state_module() -> void:
	var state := RecoveryMissionState.new()
	state.reset()
	_assert(not state.finished and not state.success and state.recovered_count == 0, "expected mission state reset to clear progress and outcome")
	state.set_message("phase message")
	_assert(state.message == "phase message", "expected mission state to own the current stage message")
	_assert(not state.record_recovery(3) and state.recovered_count == 1, "expected an intermediate recovery to keep the mission active")
	_assert(not state.record_recovery(3) and state.recovered_count == 2, "expected recovery count to accumulate in mission state")
	_assert(state.record_recovery(3) and state.recovered_count == 3, "expected the final recovery to request the next mission phase")

	_assert(state.finish(true, "first result"), "expected the first mission result to be committed")
	_assert(state.finished and state.success and state.message == "first result", "expected committed mission outcome to be stored together")
	_assert(not state.finish(false, "overwritten result"), "expected later mission results to be rejected")
	_assert(state.success and state.failure_reason == "first result", "expected rejected results not to overwrite the committed outcome")
	state.reset()
	_assert(not state.finished and state.message.is_empty() and state.failure_reason.is_empty(), "expected a new mission to clear the previous outcome")
	state.free()


func _start_test_scene(stage_index: int, force_recovery_phase := true) -> Node:
	var needs_three:=stage_index==2
	if needs_three: stage_index=12 # A controlled fixture exercises test-room multi-capture.
	var scene: Node = load(SCENE_PATH).instantiate()
	root.size = Vector2i(1920, 1080)
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene,true)

	await process_frame
	scene._start_stage(stage_index)
	if needs_three:
		scene.custom_stage=preload("res://scripts/recovery/recovery_data.gd").STAGE_CONFIGS[stage_index].duplicate(true)
		scene.custom_stage.target_types=[0,0,2]
		scene.custom_stage.target_masses=[1.15,1.15,5.4]
		scene.custom_stage.target_spawns=[Vector2(470,948),Vector2(720,948),Vector2(980,956)]
		scene.custom_stage.target_angles=[0.0,0.0,0.0]
		scene._rebuild_stage_world()
	_assert(scene.progress_tracker.has_played_stage, "expected scene stage start to update the progress tracker")
	_assert(scene.progress_tracker.stage_attempt_counts[stage_index] == 1, "expected scene attempt count to come from the progress tracker")
	if force_recovery_phase:
		scene._set_stage_phase(scene.PHASE_RECOVERY)
	await process_frame
	return scene


func _verify_full_stage_phase_flow(scene: Node) -> void:
	_assert(scene.stage_phase == scene.PHASE_ENTRY, "expected stage to start in entry phase")
	_assert(not scene.stage_finished, "stage should not be finished during entry")

	for tick in range(700):
		if scene.stage_phase != scene.PHASE_ENTRY: break
		scene._update_entry_phase(0.016)
		scene._check_failure()
	_assert(scene.stage_phase == scene.PHASE_RECOVERY, "expected entry completion to enter recovery phase")

	# The mission flow must work even when optional lessons remain unfinished.
	for attempt in range(scene._get_stage_target_count()):
		_force_recover_current_target(scene)
	_assert(scene.stage_phase == scene.PHASE_ESCAPE, "expected all recovered targets to enter escape phase")
	_assert(not scene.stage_finished, "stage should wait for escape before showing result")

	scene.stage_flow.update_escape(scene.stage_flow.flight.duration, Vector2.ZERO)
	scene._check_failure()
	_assert(scene.stage_finished, "expected escape completion to finish the stage")
	_assert(scene.stage_success, "expected full phase flow to succeed")


func _verify_tutorial_flow(scene: Node) -> void:
	_assert(scene.tutorial_flow != null, "expected a dedicated tutorial flow component")
	_assert(scene.get_node_or_null("TutorialFlow") == scene.tutorial_flow, "expected tutorial flow to be part of the scene tree")
	_assert(scene.tutorial_waiting and scene.tutorial_flow.waiting, "expected compatibility waiting state to use tutorial flow state")
	_assert(scene._tutorial_hint() == scene.tutorial_flow.get_hint(), "expected tutorial hint lookup to be delegated")

	_send_key(scene, KEY_ENTER)
	_assert(not scene.tutorial_waiting, "expected tutorial confirmation input to continue through the flow component")
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	_assert(scene.tutorial_flow.phase == scene.PHASE_RECOVERY and scene.tutorial_flow.waiting and scene.target.freeze, "expected recovery briefing to freeze physics until confirmation")
	_send_key(scene, KEY_ENTER)
	_assert(not scene.tutorial_waiting and not scene.target.freeze, "expected recovery confirmation to release physics")
	scene.tutorial_step = 3
	_assert(scene.tutorial_flow.step == 3 and scene._tutorial_hint().begins_with("4/5"), "expected compatibility tutorial step access to use flow state")
	scene._set_stage_phase(scene.PHASE_ESCAPE)
	_assert(scene.tutorial_waiting and scene.tutorial_flow.waiting, "expected tutorial escape to wait for confirmation")


func _verify_resource_state(scene: Node) -> void:
	_assert(scene.resource_state != null, "expected a dedicated resource state component")
	_assert(scene.get_node_or_null("ResourceState") == scene.resource_state, "expected resource state to be part of the scene tree")
	_assert(is_equal_approx(scene.fuel, scene.STAGE_CONFIGS[3]["fuel"]), "expected stage start to initialize fuel through resource state")
	_assert(is_equal_approx(scene.ufo_hull, scene.UFO_MAX_HULL), "expected stage start to initialize hull through resource state")

	scene.fuel = 42.0
	_assert(is_equal_approx(scene.resource_state.fuel, 42.0), "expected compatibility fuel access to use resource state")
	scene.stage_flow.fuel_spend_requested.emit(2.0)
	_assert(is_equal_approx(scene.fuel, 40.0), "expected stage flow fuel requests to update resource state directly")
	var hull_before: float = scene.ufo_hull
	scene.stage_flow.ufo_damage_requested.emit(7.5)
	_assert(is_equal_approx(scene.resource_state.ufo_hull, hull_before - 7.5), "expected stage flow hull requests to update resource state directly")
	_assert(scene.last_damage_message == scene.resource_state.last_damage_message and scene.last_damage_message.contains("7.5"), "expected compatibility damage message access to use resource state")
	scene._update_hud()
	_assert(scene.view_state.last_damage_message.contains("7.5"), "HUD receives current hull damage")
	scene._restart_current_stage()
	_assert(scene.view_state.last_damage_message == scene.resource_state.DEFAULT_DAMAGE_MESSAGE and scene.view_state.ufo_hull == scene.resource_state.max_hull, "Restart resets the damage message together with the hull")


func _verify_mission_state(scene: Node) -> void:
	_assert(scene.mission_state != null, "expected a dedicated mission state component")
	_assert(scene.get_node_or_null("MissionState") == scene.mission_state, "expected mission state to be part of the scene tree")
	_assert(not scene.stage_finished and scene.recovered_count == scene.mission_state.recovered_count, "expected compatibility mission progress to use mission state")
	scene.stage_message = "compatibility message"
	_assert(scene.mission_state.message == "compatibility message", "expected compatibility stage message access to use mission state")

	scene._finish_stage(false, "mission state failure")
	_assert(scene.mission_state.finished and not scene.mission_state.success, "expected scene finish handling to commit mission state")
	_assert(scene.failure_reason == "mission state failure", "expected compatibility failure reason to expose the committed mission result")
	scene._finish_stage(true, "ignored result")
	_assert(not scene.stage_success and scene.stage_message == "mission state failure", "expected scene finish handling to preserve the first mission result")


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
	_assert(scene.recovered_count == scene.mission_state.recovered_count, "expected capture completion to update mission state")
	_assert(not scene.stage_finished, "stage should not finish before escape")
	_assert(scene.stage_phase == scene.PHASE_ESCAPE, "stage should enter escape after all targets are stored")


func _verify_hud_component(scene: Node) -> void:
	_assert(scene.recovery_hud != null, "expected a dedicated recovery HUD component")
	_assert(scene.recovery_hud.name == "HUD", "expected HUD component to own the HUD canvas")
	_assert(scene.recovery_hud.mission_label.text.contains(scene.STAGE_CONFIGS[scene.selected_stage]["title"]), "expected HUD mission label to show current stage")
	_assert(is_equal_approx(scene.recovery_hud.fuel_bar.value, scene.fuel), "expected HUD fuel meter to receive scene state")

	scene.fuel = 42.0
	scene._update_hud()
	_assert(scene.view_state.fuel == 42.0, "expected scene to update the shared typed view snapshot")
	_assert(is_equal_approx(scene.recovery_hud.fuel_bar.value, 42.0), "expected dynamic HUD values to update from state snapshot")
	_assert(scene.recovery_hud.fuel_value_label.text == "42.0 / %.0f" % scene.resource_state.fuel_capacity, "expected HUD component to format meter text")

	var next_beam := int(scene._get_available_beams()[1])
	scene._set_selected_beam(next_beam)
	scene._update_hud()
	_assert(scene.recovery_hud.beam_label.text.contains(scene.BEAMS[next_beam]["name"]), "expected dirty HUD state to refresh selected beam presentation")
	var view: RecoveryViewState = scene.view_state
	var velocity: Vector2 = scene.target.linear_velocity
	var health: float = scene.target_health
	scene._update_hud()
	_assert(not view.aim_preview.is_empty() and not view.aim_preview.has("prop") and view.flight.is_empty(), "Recovery preview omits live prop nodes and flight data")
	scene._set_paused(true)
	_assert(view.aim_preview.is_empty() and view.field_preview.is_empty() and view.observation_ray.is_empty(), "Pause clears all previews")
	scene._set_paused(false)
	_assert(scene.fuel == 42.0 and scene.target.linear_velocity == velocity and scene.target_health == health, "HUD refresh does not change flight resources or physics")
	scene._set_stage_phase(scene.PHASE_ESCAPE)
	scene.escape_cargo_integrity = 94.0
	scene._update_hud()
	_assert(view == scene.view_state and view.target_health == 94.0 and view.target_max_health == 100.0, "Escape uses cargo integrity in the shared view")
	_assert(view.flight.get("livery") == scene.ship_appearance.appearance.livery and view.aim_preview.is_empty(), "Escape shows ship paint without stale recovery aim")


func _verify_world_overlay(scene: Node) -> void:
	_assert(scene.world_overlay != null, "expected a dedicated world overlay component")
	_assert(scene.get_node_or_null("WorldOverlay") == scene.world_overlay, "expected world overlay to be part of the scene tree")
	_assert(scene.world_overlay.ufo == scene.ufo, "expected world overlay to share the UFO reference")
	_assert(scene.world_overlay.target_states == scene.target_states, "expected world overlay to use shared target state objects")
	_assert(scene.world_overlay.capture_controller == scene.capture_controller, "expected world overlay to use capture geometry")
	_assert(scene.world_overlay.view_state == scene.view_state, "expected world overlay to consume the shared typed view snapshot")
	_assert(scene.world_overlay.ui_mode == scene.MODE_PLAYING, "expected world overlay mode to follow the scene mode")
	_assert(is_equal_approx(scene.world_overlay.view_state.corridor_center, scene._get_stage_corridor_center()), "expected corridor presentation data to be synchronized")


func _verify_menu_component(scene: Node) -> void:
	_assert(scene.recovery_menu != null, "expected a dedicated recovery menu component")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	_assert(scene._get_menu_state() == scene.view_state, "expected menu state to reuse the typed view snapshot")
	_assert(scene.recovery_menu.menu_root.visible, "expected menu root to be visible outside gameplay")
	_assert(scene.recovery_menu.stage_panel.visible, "expected stage panel to own stage-select presentation")
	_assert(scene.recovery_menu.stage_extra_details.contains(scene.STAGE_CONFIGS[0]["title"]), "expected menu component to format stage details")

	_send_key(scene, KEY_DOWN)
	_assert(scene.recovery_menu.selected_menu_stage == 1, "expected menu component to own stage selection state")
	_send_key(scene, KEY_ENTER)
	_assert(scene.ui_mode == scene.MODE_STAGE_SELECT, "expected card activation to keep mission selection visible")
	_send_key(scene, KEY_TAB)
	_assert(scene.recovery_menu.stage_start_button.has_focus(), "expected Tab to select explicit mission start")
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
	_assert(scene.target_states.size() == scene._get_active_stage()["target_types"].size(), "expected world builder target count to match stage data")
	_assert(scene.wind_areas.size() == scene._get_active_stage()["winds"].size(), "expected world builder wind count to match stage data")

	for i in range(scene.target_states.size()):
		var state = scene.target_states[i]
		var target_body: RigidBody2D = state.body
		_assert(target_body.process_mode == Node.PROCESS_MODE_PAUSABLE, "expected built targets to stop during pause")
		_assert(int(target_body.get_meta("target_index", -1)) == i, "expected world builder to assign stable target index")
		_assert(not target_body.get_signal_connection_list(&"impact").is_empty(), "expected world builder to connect collision callback")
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
	var expected_dynamic_count: int = tutorial["target_types"].size() + tutorial["rocks"].size() + tutorial["spikes"].size() + tutorial["winds"].size() + tutorial.obstacles.size()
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


func _verify_beam_loadout(scene: Node) -> void:
	_assert(scene.beam_loadout != null, "expected a dedicated beam loadout component")
	_assert(scene.get_node_or_null("BeamLoadout") == scene.beam_loadout, "expected beam loadout to be part of the scene tree")
	_assert(scene.selected_beam == scene.beam_loadout.selected_beam, "expected compatibility beam selection to use loadout state")
	_assert(scene.beam_power_index == scene.beam_loadout.power_index, "expected compatibility power selection to use loadout state")
	_assert(scene._get_available_beams() == scene.beam_loadout.get_available_beams(), "expected available beam lookup to be delegated")

	scene._set_selected_beam(4)
	_assert(scene.selected_beam == 4 and scene.beam_loadout.selected_beam == 4, "expected scene beam changes to update the loadout")
	var initial_power: int = scene.beam_power_index
	scene._on_beam_power_step_requested(1)
	_assert(scene.beam_power_index == initial_power + 1 and scene.beam_loadout.power_index == scene.beam_power_index, "expected scene power changes to update the loadout")
	scene.beam_angle = 18.0
	_assert(is_equal_approx(scene.beam_loadout.angle, 18.0), "expected compatibility angle access to use loadout state")


func _verify_beam_executor(scene: Node) -> void:
	_assert(scene.beam_executor != null, "expected a dedicated beam executor component")
	_assert(scene.get_node_or_null("BeamExecutor") == scene.beam_executor, "expected beam executor to be part of the scene tree")
	_assert(scene.beam_executor.beam_controller == scene.beam_controller, "expected beam executor to use the shared beam controller")
	_assert(scene.beam_executor.beam_loadout == scene.beam_loadout, "expected beam executor to use the shared loadout")
	_assert(scene.beam_executor.target_controller == scene.target_controller, "expected beam executor to share target data")
	_assert(scene.beam_executor.target_states == scene.target_states, "expected beam executor to inspect shared target state")

	_assert(scene._select_target_index(0), "expected target 0 to be selectable for beam executor test")
	scene.selected_beam = 0
	scene.beam_power_index = 1
	scene.beam_angle = 0.0
	var direction := Vector2.DOWN
	var origin: Vector2 = scene._get_beam_origin(direction)
	scene.target.global_position = origin + direction * 280.0
	scene.target.linear_velocity = Vector2.ZERO
	for i in range(1, scene.target_states.size()):
		scene.target_states[i].body.global_position = Vector2(scene.PLAY_SIZE.x - 80.0, 760.0 + float(i) * 40.0)

	var fuel_before: float = scene.fuel
	_assert(scene.beam_executor.update_fire(0.016, true, scene.fuel), "expected beam executor to run an available firing request")
	_assert(scene.fuel < fuel_before, "expected beam executor fuel request to update scene fuel")
	_assert(scene.beam_line.visible and scene.force_fx_ring.visible, "expected beam executor to coordinate beam and impact feedback")
	_assert(scene.selected_target == 0, "expected beam hit not to change inspection selection")

	_assert(not scene.beam_executor.update_fire(0.016, false, scene.fuel), "expected an inactive firing request to stop the beam")
	_assert(not scene.beam_line.visible and not scene.force_fx_ring.visible, "expected stopping the executor to hide all firing feedback")
	scene.fuel = 0.01
	_assert(not scene.beam_executor.update_fire(0.016, true, scene.fuel), "expected fuel exhaustion to cancel the firing effect")
	_assert(is_zero_approx(scene.fuel) and not scene.beam_line.visible, "expected exhausted fuel to be committed before the beam stops")


func _verify_target_controller(scene: Node) -> void:
	_assert(scene.target_controller != null, "expected a dedicated target controller component")
	_assert(scene.get_node_or_null("TargetController") == scene.target_controller, "expected target controller to be part of the scene tree")
	_assert(scene.target_controller.target_states == scene.target_states, "expected target controller to use shared target state objects")
	_assert(scene.target_controller.wind_areas == scene.wind_areas, "expected target controller to use shared wind areas")
	_assert(scene.target_controller.force_controller == scene.beam_controller, "expected target physics to use the shared force controller")
	_assert(scene.target_controller.collision_controller == scene.collision_controller, "expected target environment damage to use the collision controller")

	_assert(scene._select_target_index(0), "expected target controller to select an available target")
	_assert(scene.target_controller.selected_index == 0 and scene.target == scene.target_states[0].body, "expected scene target access to read controller selection state")
	_assert(scene.selected_target == scene.target_controller.selected_index, "expected compatibility target index to use controller state")
	_assert(scene.target_health == scene.target_states[0].health, "expected compatibility target health to read shared target state")
	_assert(scene.target_max_health == scene.target_states[0].max_health, "expected compatibility maximum health to read shared target state")
	_assert(scene._get_target_bodies() == scene.target_controller.get_target_bodies(), "expected target body snapshot to be delegated")
	_assert(scene._get_target_type_indices() == scene.target_controller.get_type_indices(), "expected target type snapshot to be delegated")

	scene.target_states[0].health = 73.0
	_assert(scene.target_health == 73.0, "expected selected health changes to be visible without scene state synchronization")
	scene.target_states[0].health = scene.target_states[0].max_health

	scene.target_states[1].recovered = true
	scene.target_controller.selected_index = 0
	_assert(scene.target_controller.select_next(), "expected target controller to find the next available target")
	_assert(scene.selected_target == 2, "expected next-target selection to skip recovered targets")


func _verify_input_router(scene: Node) -> void:
	_assert(scene.input_router != null, "expected a dedicated input router component")
	_assert(scene.get_node_or_null("InputRouter") == scene.input_router, "expected input router to be part of the scene tree")

	var initial_target: int = scene.selected_target
	scene.input_router.route_action(&"target_next")
	_assert(scene.selected_target != initial_target, "expected routed target request to update scene selection")

	var initial_power: int = scene.beam_power_index
	scene.input_router.route_action(&"beam_power_up")
	_assert(scene.beam_power_index == initial_power + 1, "expected routed power request to update beam power")
	scene.input_router.route_action(&"beam_5")
	_assert(scene.selected_beam == 4, "expected routed direct selection to update the active beam")


func _verify_collision_controller(scene: Node) -> void:
	_assert(scene.collision_controller != null, "expected a dedicated collision controller component")
	_assert(scene.get_node_or_null("CollisionController") == scene.collision_controller, "expected collision controller to be part of the scene tree")
	_assert(scene.collision_controller.target_states == scene.target_states, "expected collision controller to use shared target state objects")
	_assert(scene.damage_debris == scene.collision_controller.damage_debris, "expected compatibility debris access to use collision feedback state")
	_assert(scene.damage_ripples == scene.collision_controller.damage_ripples, "expected compatibility ripple access to use collision feedback state")
	scene.damage_screen_flash = 0.4
	_assert(is_equal_approx(scene.collision_controller.damage_screen_flash, 0.4), "expected compatibility flash writes to update collision feedback state")
	scene._update_damage_feedback(0.1)
	_assert(is_equal_approx(scene.damage_screen_flash, 0.3), "expected collision flash decay to be visible without scene state synchronization")
	scene.collision_controller.clear_feedback()

	var state = scene.target_states[0]
	var health_before: float = state.health
	var origin: Vector2 = state.body.global_position + Vector2(30.0, 0.0)
	scene.collision_controller.damage_target(0, 12.0, "component test", "impact", Vector2.LEFT, origin)
	_assert(state.health < health_before, "expected collision controller to mutate target state")
	_assert(scene.last_damage_message.contains("component test"), "expected collision signal to update scene presentation state")
	_assert(scene.collision_controller.damage_ripples.size() >= 3, "expected collision controller to own damage effects")
	_assert(scene.damage_ripples == scene.collision_controller.damage_ripples, "expected compatibility damage reference to expose controller effects")


func _verify_capture_controller(scene: Node) -> void:
	_assert(scene.capture_controller != null, "expected a dedicated capture controller component")
	_assert(scene.get_node_or_null("CaptureController") == scene.capture_controller, "expected capture controller to be part of the scene tree")
	_assert(scene.capture_controller.target_states == scene.target_states, "expected capture controller to use shared target state objects")
	_assert(scene.capture_controller.collision_controller == scene.collision_controller, "expected capture controller to use collision bounds")

	var zone_rect: Rect2 = scene._get_recovery_zone_rect()
	_assert(zone_rect == scene.capture_controller.get_recovery_zone_rect(), "expected recovery zone calculation to be delegated")
	scene.recover_hold = 0.5
	_assert(is_equal_approx(scene.capture_controller.recover_hold, 0.5), "expected compatibility recovery progress to write directly to capture state")
	scene.capture_controller.stable_hold = 0.25
	_assert(is_equal_approx(scene.recovery_stable_hold, 0.25), "expected capture stability changes to be visible without manual synchronization")
	scene._reset_capture_progress()
	_assert(is_zero_approx(scene.recover_hold) and is_zero_approx(scene.recovery_stable_hold), "expected capture progress reset to clear the single controller state")

	var state = scene.target_states[0]
	state.body.global_position = zone_rect.get_center()
	state.body.rotation = 0.0
	state.body.linear_velocity = Vector2.ZERO
	state.body.angular_velocity = 0.0
	scene.capture_controller.check_recovery(0, 0.0)
	scene.capture_controller.stable_hold = scene.RECOVERY_STABLE_DURATION
	scene.capture_controller.check_recovery(0, 0.016)
	_assert(state.recovered and scene.recovered_count == 1, "expected capture completion signal to advance scene state")


func _verify_stage_flow_component(scene: Node) -> void:
	_assert(scene.stage_flow != null, "expected a dedicated stage flow component")
	_assert(scene.get_node_or_null("StageFlow") == scene.stage_flow, "expected stage flow to be part of the scene tree")
	_assert(scene.stage_flow.target_states == scene.target_states, "expected stage flow to inspect shared target state")
	_assert(scene.stage_flow.phase == scene.PHASE_ENTRY and scene.stage_phase == scene.PHASE_ENTRY, "expected stage phase state to stay synchronized")
	scene.phase_time = 2.5
	scene.escape_cargo_integrity = 88.0
	_assert(
		is_equal_approx(scene.stage_flow.phase_time, 2.5)
		and is_equal_approx(scene.stage_flow.escape_cargo_integrity, 88.0),
		"expected compatibility stage properties to write directly to stage flow state"
	)
	scene.stage_flow.phase_time = 3.5
	scene.stage_flow.escape_cargo_integrity = 92.0
	_assert(is_equal_approx(scene.phase_time, 3.5) and is_equal_approx(scene.escape_cargo_integrity, 92.0), "expected stage flow changes to be visible without manual synchronization")


	scene._set_stage_phase(scene.PHASE_ESCAPE)
	_assert(scene.stage_flow.phase == scene.PHASE_ESCAPE, "expected phase entry to be delegated to stage flow")
	_assert(scene.stage_message.contains("W/A/S/D"), "expected stage flow to provide the phase message")
	scene.stage_flow.update_escape(scene.stage_flow.flight.duration, Vector2.ZERO)
	scene._check_failure()
	_assert(scene.stage_finished and scene.stage_success, "expected stage flow finish signal to complete escape")


func _send_key(scene: Node, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	scene._input(event)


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
	scene._on_target_impact(scene.target_states[1].body, 400.0, Vector2.UP, target_body.position, target_body)
	_assert(is_equal_approx(scene.target_states[0].health, health_before), "expected queued collisions to cause no damage while paused")

	scene._set_paused(false)
	for i in range(3):
		await physics_frame
	_assert(target_body.global_position.distance_to(paused_position) > 0.1, "expected target physics to resume after unpausing")


func _verify_destroyed_target_cannot_be_recovered(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 to be selectable for destroyed recovery test")
	var zone_rect: Rect2 = scene._get_recovery_zone_rect()
	scene.target.global_position = zone_rect.get_center()
	scene.target.rotation = 0.0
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
	_assert(scene.result_score == scene.progress_tracker.result_score, "expected compatibility result access to use the progress tracker")
	_assert(scene.recovery_menu.result_title_label.text == "임무 완료", "expected menu component to present committed result")


func _verify_slow_field(scene: Node) -> void:
	_assert(scene._select_target_index(0), "expected target 0 for field fixture")
	scene.target.position = Vector2(720, 650)
	scene.target.freeze = false
	scene.target.linear_velocity = Vector2(400, 0)
	scene.target.angular_velocity = 8.0
	_assert(scene.field_controller.deploy(6, scene.target.global_position, scene.fuel), "expected spatial field installation")
	scene.field_controller.apply_slow(0.5)
	scene.field_controller.advance(0.5)
	_assert(scene.target.linear_velocity.length() < 400, "expected field to slow linear motion")
	_assert(absf(scene.target.angular_velocity) < 8, "expected field to slow rotation")
	_assert(is_equal_approx(scene.field_controller.fields[6].remaining, 3.5), "expected field lifetime independent of target state")
	scene._clear_fields()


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
	# Isolate force response from campaign compound geometry and obstacles.
	preload("res://scripts/verify_scene_fixtures.gd").three_targets(scene)
	await physics_frame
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
	_assert(absf(target_body.rotation - initial_tilt) < 0.02, "expected release assist to preserve an intentional stationary pose")


func _force_recover_current_target(scene: Node) -> void:
	var zone_rect: Rect2 = scene._get_recovery_zone_rect()
	scene.target.global_position = zone_rect.get_center()
	scene.target.rotation = 0.0
	scene.target.linear_velocity = Vector2.ZERO
	scene.target.angular_velocity = 0.0
	scene._check_recovery(0.0)
	for i in range(6):
		scene._check_recovery(0.2)
	scene._check_failure()


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
