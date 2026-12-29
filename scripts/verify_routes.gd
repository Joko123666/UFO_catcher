extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("run_checks")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func run_checks() -> void:
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	scene.mission_briefing_enabled = false
	root.add_child(scene)
	preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true)
	scene.set_physics_process(false)
	for stage in range(scene.STAGE_CONFIGS.size()):
		scene._start_stage(stage)
		var initial_hull: float = scene.ufo_hull
		scene.tutorial_flow.continue_from_wait()
		var flight = scene.stage_flow.flight
		scene._physics_process(flight.duration)
		check(scene.stage_phase == scene.PHASE_RECOVERY and not scene.stage_finished, "Idle flight still reaches recovery: " + str(stage + 1))
		check(is_equal_approx(initial_hull - scene.ufo_hull, 4.0 * flight.hits), "Each entry hit reduces hull once: " + str(stage + 1))
		check(is_equal_approx(scene.ufo.position.x, scene.stage_flow.get_stage_corridor_center()), "Flight lane cannot change the recovery anchor")
		scene._set_stage_phase(scene.PHASE_ESCAPE)
		scene.tutorial_flow.continue_from_wait()
		var before: float = scene.ufo_hull
		scene._physics_process(flight.duration)
		check(scene.stage_success and scene.ui_mode == scene.MODE_RESULT, "Bounded exit reaches the result: " + str(stage + 1))
		check(is_equal_approx(before - scene.ufo_hull, 3.0 * flight.hits), "Each exit hit reduces hull once")
		check(is_equal_approx(100.0 - scene.escape_cargo_integrity, 3.0 * flight.hits), "Each exit hit reduces cargo preservation once")
	scene.queue_free()
	await process_frame
	print("ROUTE_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
