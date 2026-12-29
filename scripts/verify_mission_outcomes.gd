extends SceneTree

const Rules := preload("res://scripts/recovery/recovery_rules.gd")
const RecordLock := preload("res://scripts/recovery/recovery_record_lock.gd")
const Tracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
var failures := 0
var scene: Node


func _initialize() -> void:
	call_deferred("run_checks")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func prepare_exit() -> void:
	scene._start_stage(2)
	for state in scene.target_states:
		state.mark_recovered()
	scene.recovered_count = scene.target_states.size()
	scene._set_stage_phase(scene.PHASE_ESCAPE)
	scene.stage_flow.flight.elapsed = scene.stage_flow.flight.obstacles[0].x - 0.8


func expect_failure(reason: String) -> void:
	scene._physics_process(scene.stage_flow.flight.duration - scene.stage_flow.flight.elapsed)
	check(scene.stage_finished and not scene.stage_success, "Fatal exit tick must fail: " + reason)
	check(scene.failure_reason == reason, "Failure priority must be stable: " + reason)
	check(scene.result_score == 0 and not scene.result_perfect, "Failure must not grant score or perfect")
	check(scene.stage_best_scores[2] == -1, "Failure must not create a successful record")
	scene._finish_stage(true, "late success")
	check(not scene.stage_success and scene.failure_reason == reason, "Late success must not replace failure")


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)


func check_departure_and_settlement() -> void:
	var path := "user://outcome_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var ids: Array[String] = scene.RecoveryData.get_stage_ids()
	scene.progress_tracker.setup(ids, path)
	scene.recovery_menu.upgrades = scene.progress_tracker.upgrades
	scene.training_mastered = true
	scene.mission_briefing_enabled = true
	var transitions: Array[String] = []
	scene.stage_lifecycle.stage_stopped.connect(func():
		transitions.append("stopped")
		check(scene.stage_finished and scene.progress_tracker.last_settlement.is_empty(), "Stop the world before recording a result")
	)
	scene.stage_lifecycle.result_ready.connect(func(retried: bool):
		var status: String = scene.progress_tracker.last_settlement.status
		transitions.append(("retry:" if retried else "result:") + status)
		check(scene.ui_mode == scene.MODE_RESULT and scene.view_state.settlement.status == status, "Result view reflects this settlement attempt")
	)
	scene._start_stage(0)
	check(scene.briefing_pending_attempt and scene.stage_attempt_counts[0] == 0, "Preparing the world does not commit departure")
	check(scene.beam_loadout.upgrades != scene.progress_tracker.upgrades and scene.beam_loadout.upgrades.snapshot() == scene.progress_tracker.upgrades.snapshot(), "The active loadout gets a separate copy of saved upgrades")
	var briefing: CanvasLayer = scene.mission_briefing
	briefing._process(2.1)
	var lock := RecordLock.new()
	check(lock.acquire(path) == OK, "Can hold the departure save lock")
	key(KEY_ENTER)
	check(scene.paused and scene.mission_briefing == briefing and briefing.ready_to_depart(), "Temporary save lock holds briefing and allows retry")
	check(scene.stage_attempt_counts[0] == 0 and not scene.progress_tracker.has_played_stage, "Blocked departure does not count an attempt")
	lock.release()
	key(KEY_ENTER)
	check(not scene.paused and not is_instance_valid(scene.mission_briefing) and scene.stage_attempt_counts[0] == 1, "One departure is counted after the lock clears")
	check(scene.stage_lifecycle.depart_after_briefing(0) != OK and scene.stage_attempt_counts[0] == 1, "A second confirmation cannot count the same departure")

	scene._set_stage_phase(scene.PHASE_RECOVERY)
	scene._complete_recovery(0)
	scene._physics_process(0.0)
	check(scene.stage_phase == scene.PHASE_ESCAPE, "Healthy intake enters escape")
	check(lock.acquire(path) == OK, "Can hold the settlement save lock")
	var flight = scene.stage_flow.flight
	flight.elapsed = flight.duration - 0.01
	scene._physics_process(1.0 / 60.0)
	check(scene.stage_success and scene.recovered_count == 1 and scene.recovery_menu.result_primary_button.text == "정산 재시도", "Successful flight presents a settlement retry")
	check(scene.stage_lifecycle.result_hook().is_empty(), "Failed payment does not enable the clear event")
	key(KEY_R)
	check(scene.ui_mode == scene.MODE_RESULT and scene.recovered_count == 1 and scene.progress_tracker.upgrades.balance() == 0, "Retry while locked preserves the completed result without awarding money")
	lock.release()
	key(KEY_ENTER)
	check(scene.ui_mode == scene.MODE_RESULT and scene.recovery_menu.result_primary_button.text == "다음 임무", "Enter retries this result and restores next-mission navigation")
	scene._retry_settlement()
	scene._finish_stage(true, "duplicate completion")
	check(transitions == ["stopped", "result:save_failed", "retry:save_failed", "retry:paid"], "Retries update the receipt without ending the mission twice")
	check(scene.stage_lifecycle.result_hook() == "after_clear", "Confirmed payment enables the clear event")
	var reread := Tracker.new()
	reread.setup(ids, path)
	check(reread.stage_attempt_counts[0] == 1 and reread.stage_best_scores[0] == 100 and reread.stage_perfect_marks[0] and reread.upgrades.balance() == 284 and reread.upgrades.can_start_stage(1), "Exactly one attempt, reward, perfect record and unlock survive reload")

	scene._start_stage(1)
	briefing = scene.mission_briefing
	briefing._process(2.1)
	check(reread.begin_stage(1) == OK, "Another session can update the file during briefing")
	var updated := FileAccess.get_file_as_bytes(path)
	key(KEY_ENTER)
	check(scene.paused and scene.mission_briefing == briefing and briefing.start_button.disabled and scene.progress_tracker.save_error == ERR_ALREADY_IN_USE, "Stale save blocks departure and disables retry")
	check(scene.stage_attempt_counts[1] == 0 and FileAccess.get_file_as_bytes(path) == updated, "Blocked session preserves the other session's save")
	key(KEY_ESCAPE)
	check(scene.ui_mode == scene.MODE_STAGE_SELECT and not scene.paused, "Esc leaves the blocked briefing")
	check(not scene.briefing_pending_attempt and scene.stage_lifecycle.depart_after_briefing(0) != OK and FileAccess.get_file_as_bytes(path) == updated, "Cancelled briefings cannot write a late departure")
	DirAccess.remove_absolute(path)


func practice_outcomes() -> void:
	# Reproduce final capture and fatal resource state in the same physics tick.
	for resource in ["healthy", "fuel", "hull"]:
		scene._start_test_stage([{"type": 12}])
		await process_frame
		scene.target.position = scene._get_recovery_zone_rect().get_center()
		scene.target.rotation = 0.0
		scene.target.linear_velocity = Vector2.ZERO
		scene.target.angular_velocity = 0.0
		scene.capture_controller.candidate_index = 0
		scene.capture_controller.stable_hold = scene.RECOVERY_STABLE_DURATION - 0.01
		if resource == "fuel":
			scene.fuel = 0.0
		elif resource == "hull":
			scene.ufo_hull = 0.0
		scene._physics_process(0.02)
		check(scene.recovered_count == 1 and scene.stage_finished, "Practice final capture occurred: " + resource)
		if resource == "healthy":
			check(scene.stage_success and scene.failure_reason == "연습 회수 완료", "Healthy practice capture succeeds")
		else:
			var reason: String = Rules.FAILURE_FUEL if resource == "fuel" else Rules.FAILURE_HULL
			check(not scene.stage_success and scene.failure_reason == reason, "Fatal practice capture must fail: " + resource)
		check(scene.result_score == 0 and not scene.result_perfect, "Practice never awards score")

	for resource in ["healthy", "fuel", "hull", "target"]:
		scene._start_stage(0, true)
		scene._set_stage_phase(scene.PHASE_RECOVERY)
		scene.tutorial_flow.completed.fill(true)
		if resource == "fuel":
			scene.fuel = 0.0
		elif resource == "hull":
			scene.ufo_hull = 0.0
		elif resource == "target":
			scene.target_states[0].health = 0.0
		scene._physics_process(0.0)
		check(scene.stage_finished and scene.stage_success == (resource == "healthy"), "Lesson completion resolves after failures: " + resource)
		var expected := "실습 완료"
		if resource == "fuel": expected = Rules.FAILURE_FUEL
		elif resource == "hull": expected = Rules.FAILURE_HULL
		elif resource == "target": expected = Rules.FAILURE_TARGET_DESTROYED
		check(scene.failure_reason == expected, "Lesson outcome reason: " + resource)

	scene._start_test_stage([{"type": 12}])
	scene._complete_recovery(0)
	check(not scene.stage_finished and not scene.mission_state.pending_success_message.is_empty(), "Capture only requests completion")
	scene._restart_current_stage()
	check(scene.mission_state.pending_success_message.is_empty(), "Restart clears pending practice completion")
	scene._physics_process(0.0)
	check(not scene.stage_finished, "Pending completion cannot leak into the next practice")


func run_checks() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	prepare_exit()
	scene.fuel = 0.01
	expect_failure(Rules.FAILURE_FUEL)
	prepare_exit()
	scene.ufo_hull = 0.01
	expect_failure(Rules.FAILURE_HULL)
	prepare_exit()
	scene.escape_cargo_integrity = 0.01
	expect_failure("실패: 이탈 중 회수 화물이 파손되었습니다.")
	prepare_exit()
	scene.fuel = 0.01
	scene.ufo_hull = 0.01
	scene.escape_cargo_integrity = 0.01
	expect_failure(Rules.FAILURE_FUEL)

	scene._start_stage(1)
	scene.fuel = 0.0
	scene._physics_process(0.0)
	check(scene.failure_reason == Rules.FAILURE_FUEL, "Fuel failure still applies in entry")
	scene._start_stage(1)
	scene.ufo.global_position.y = scene.UFO_Y
	scene._physics_process(0.0)
	check(not scene.stage_finished and scene.stage_phase == scene.PHASE_ENTRY, "World position cannot skip the flight game")
	scene.stage_flow.flight.elapsed = scene.stage_flow.flight.duration - 0.01
	scene.fuel = 0.0001
	scene._physics_process(1.0 / 60.0)
	check(scene.stage_finished and scene.failure_reason == Rules.FAILURE_FUEL and scene.stage_phase == scene.PHASE_ENTRY, "Fatal cost on arrival leaves the failure in entry")

	scene._start_stage(0)
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	var start := InputEventKey.new()
	start.keycode = KEY_ENTER
	start.pressed = true
	scene._input(start)
	scene.target.global_position = scene._get_recovery_zone_rect().get_center()
	scene.target_states[0].health = 0.0
	scene.capture_controller.stable_hold = scene.RECOVERY_STABLE_DURATION
	scene._physics_process(1.0 / 60.0)
	check(scene.recovered_count == 0 and not scene.stage_success, "Destroyed final target cannot enter escape")
	check(scene.failure_reason == Rules.FAILURE_TARGET_DESTROYED, "Final target destruction must fail")

	scene._start_stage(0)
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	scene._input(start)
	scene._complete_recovery(0)
	scene.fuel = 0.0
	scene._physics_process(1.0 / 60.0)
	check(scene.stage_finished and scene.recovered_count == 1 and scene.stage_phase == scene.PHASE_RECOVERY, "Fatal cost on final intake leaves the failure in recovery")
	await practice_outcomes()

	prepare_exit()
	scene._set_paused(true)
	var fuel_before: float = scene.fuel
	scene._physics_process(1.0)
	check(not scene.stage_finished and scene.fuel == fuel_before, "Pause must not advance or resolve exit")
	scene._set_paused(false)
	scene._physics_process(scene.stage_flow.flight.duration - scene.stage_flow.flight.elapsed)
	check(scene.stage_success and scene.fuel > 0.0, "Healthy exit after resume must succeed")
	var score: int = scene.result_score
	scene._finish_stage(false, "late failure")
	check(scene.stage_success and scene.result_score == score, "Committed success remains stable")
	var attempts: int = scene.stage_attempt_counts[2]
	scene._start_stage(2)
	check(not scene.stage_finished and scene.stage_attempt_counts[2] == attempts + 1, "Retry starts exactly one fresh attempt")
	check(scene.stage_best_scores[2] == score, "Retry must preserve best score")
	check_departure_and_settlement()
	scene.queue_free()
	await process_frame
	print("MISSION_OUTCOME_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
