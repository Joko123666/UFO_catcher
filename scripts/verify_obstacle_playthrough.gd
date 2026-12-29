extends "res://scripts/verify_sandbox.gd"

# Input-only engineering pilot. It plans a left bypass below a shield; it is
# deliberately not a measure of human reaction time or learning difficulty.
func pilot(scene: Node, seconds: float, mistake: bool) -> void:
	var body: RigidBody2D = scene.target
	if not is_instance_valid(body):
		release_all()
		return
	var shield: Dictionary = {}
	for obstacle in scene._get_active_stage().get("obstacles", []):
		if obstacle.get("blocks_beam", false):
			shield = obstacle
			break
	if shield.is_empty() or body.position.x < shield.pos.x - shield.size.x * 0.5 - 120:
		super.pilot(scene, seconds, mistake)
		return
	# Keep height while moving left into the open ascent corridor. If sight was
	# already lost, release Space and let gravity restore a visible position.
	for i in range(8):
		action(StringName("beam_%d" % (i + 1)), i == 4)
	var error: float = rad_to_deg(Vector2.DOWN.angle_to(body.position - scene.beam_emitter_pivot.global_position)) - scene.beam_angle
	steer(-signf(error) if absf(error) > 0.65 else 0.0)
	var power := 2 if body.mass > 4 else 1
	action(&"beam_power_up", scene.beam_power_index < power)
	action(&"beam_power_down", scene.beam_power_index > power)
	var preview: Dictionary = scene.beam_executor.get_aim_preview()
	action(&"beam_fire", absf(error) < 3 and int(preview.index) >= 0 and not scene.input_router.primary_needs_release)

func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/obstacles_verification"))
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	var before: Array = scene.stage_attempt_counts.duplicate()
	var selection := [{"type": 4, "mass_option": 1}, {"type": 7, "mass_option": 3}, {"type": 8, "mass_option": 6, "angle_option": 1}]
	for level in range(1, 4):
		for wind in [false, true]:
			release_all()
			scene._start_test_stage(selection, {"terrain": true, "wind": wind, "obstacle_level": level})
			var ticks := 0
			while not scene.stage_finished and ticks < 60 * 150:
				await physics_frame
				if scene.stage_finished: break
				pilot(scene, ticks / 60.0, false)
				ticks += 1
			release_all()
			var run := {"level": level, "wind": wind, "selection": selection, "success": scene.stage_success, "recovered": scene.recovered_count, "seconds": ticks / 60.0, "fuel": scene.fuel, "hull": scene.ufo_hull, "reason": scene.failure_reason}
			runs.append(run)
			print("OBSTACLE_RUN: ", JSON.stringify(run))
			check(scene.stage_success and scene.recovered_count == 3, "Input-only obstacle recovery level %d, wind %s" % [level, wind])
	check(scene.stage_attempt_counts == before, "Obstacle practice preserves mission records")
	var file := FileAccess.open("res://build/obstacles_verification/playthrough_" + ("headless" if DisplayServer.get_name() == "headless" else "rendered") + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures, "input_runs": runs}, "\t"))
	file.close()
	print("OBSTACLE_PLAYTHROUGH: ", "PASS" if failures == 0 else "FAIL")
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
