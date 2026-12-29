extends SceneTree

# Real physics regression: no beam, field, transfer reserve or synthetic capture.
# Placement is a fixture, not a human playtest. Capture must settle itself.
const Data := preload("res://scripts/recovery/recovery_data.gd")
var scene: Node
var checks: Array = []
var failures := 0
var output := "res://build/recovery_flow_audit_20261023/capture"
var diagnostic := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		if arg == "--diagnostic": diagnostic = true
	call_deferred("run")

func run() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	if not diagnostic:
		for type in range(16, Data.RECOVERY_OBJECTS.size()):
			await release_case(type, Vector2.ZERO, 0.0)
	# Corner approach and already moving cargo must also settle without support.
	await release_case(28, Vector2(75, 65), 0.0)
	await release_case(28, Vector2(-75, 65), 0.0)
	await release_case(27, Vector2.ZERO, deg_to_rad(12))
	await release_case(27, Vector2(0, 20), deg_to_rad(-12))
	await release_case(31, Vector2(0, 20), 0.0, Vector2(50,-100))
	await oversized_then_align()
	await multiple_cargo()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var file := FileAccess.open(output.path_join("checks.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"failures": failures, "checks": checks}, "\t"))
	print("CAPTURE_RELEASE: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), " cases)")
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)

func release_case(type: int, offset: Vector2, angle: float, velocity := Vector2.ZERO) -> void:
	scene._start_test_stage([{"type": type}], {"objects":true,"terrain":false,"wind":false})
	var state = scene.target_states[0]
	var body: RigidBody2D = state.body
	body.freeze = true
	body.global_position = scene._get_recovery_zone_rect().get_center() + offset
	body.rotation = angle
	await physics_frame
	body.freeze = false
	body.sleeping = false
	body.linear_velocity = velocity
	var elapsed := 0.0
	var peak_hold := 0.0
	var enclosed_frames := 0
	var low_y := INF
	var high_y := -INF
	var final_angle := body.rotation
	for tick in range(480):
		await physics_frame
		if state.recovered: break
		scene._update_target_gravity_response(1.0/60.0)
		final_angle = body.rotation
		scene._check_recovery(1.0/60.0)
		elapsed += 1.0/60.0
		peak_hold = maxf(peak_hold, scene.capture_controller.stable_hold)
		if state.is_body_valid():
			if scene._get_recovery_zone_rect().encloses(scene._get_target_world_bounds(0)): enclosed_frames += 1
			low_y = minf(low_y, body.global_position.y)
			high_y = maxf(high_y, body.global_position.y)
	scene._check_failure()
	var passed: bool = state.recovered and scene.stage_finished and scene.stage_success and absf(final_angle-angle)<0.001
	var item := {"id":Data.RECOVERY_OBJECTS[type].id, "offset":str(offset), "angle":angle,"final_angle":final_angle,"passed":passed,
		"captured":state.recovered, "seconds":elapsed, "peak_hold":peak_hold,
		"hint":scene.capture_controller.capture_hint,"enclosed_frames":enclosed_frames,"y_range":[low_y,high_y]}
	if state.is_body_valid():
		item["position"] = str(body.global_position)
		item["velocity"] = str(body.linear_velocity)
		item["final_angle"] = body.rotation
		item["bounds"] = str(scene._get_target_world_bounds(0))
		item["zone"] = str(scene._get_recovery_zone_rect())
	checks.append(item)
	if not passed: failures += 1
	print("CAPTURE_CASE: ", JSON.stringify(item))

func record(label: String, passed: bool) -> void:
	checks.append({"case":label,"passed":passed})
	if not passed: failures += 1
	print("CAPTURE_GUARD: ",label," ",passed)

func oversized_then_align() -> void:
	# The table now fits at 45 degrees. A tilted tractor still exceeds the bay.
	scene._start_test_stage([{"type":30}], {"objects":true,"terrain":false,"wind":false})
	var state = scene.target_states[0]
	var body: RigidBody2D = state.body
	body.freeze = true
	body.global_position = scene._get_recovery_zone_rect().get_center()
	body.rotation = PI/4
	record("Tilted tractor exceeds bay height", scene._get_target_world_bounds(0).size.y > scene._get_recovery_zone_rect().size.y)
	await physics_frame
	body.freeze = false
	for tick in range(120):
		await physics_frame
		scene._update_target_gravity_response(1.0/60.0)
		scene._check_recovery(1.0/60.0)
	record("Unfit angle keeps full-body capture requirement", not state.recovered and scene.capture_controller.capture_hint.contains("회전"))
	# Player rotation is represented by a fixture here; no automatic rotation.
	body.freeze = true
	body.rotation = 0
	await physics_frame
	body.freeze = false
	for tick in range(360):
		await physics_frame
		if state.recovered: break
		scene._update_target_gravity_response(1.0/60.0)
		scene._check_recovery(1.0/60.0)
	record("Corrected angle resumes capture without restart",state.recovered)

func multiple_cargo() -> void:
	preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene)
	scene._start_stage(3)
	scene._set_stage_phase(scene.PHASE_RECOVERY)
	var count: int = scene.target_states.size()
	# Recover in reverse inspection order to cover capture/selection decoupling.
	for index in range(count-1,-1,-1):
		for other in range(count):
			var cargo = scene.target_states[other]
			if cargo.is_available(): cargo.body.freeze = true
		var state = scene.target_states[index]
		var body: RigidBody2D = state.body
		body.global_position = scene._get_recovery_zone_rect().get_center()
		body.rotation = 0
		await physics_frame
		body.freeze = false
		for tick in range(360):
			await physics_frame
			if state.recovered: break
			scene._update_target_gravity_response(1.0/60.0)
			scene._check_recovery(1.0/60.0)
		record("Cargo %d completes without selecting it" % index,state.recovered and scene.recovered_count==count-index)
	scene._check_failure()
	record("Final cargo enters escape once",scene.stage_phase==scene.PHASE_ESCAPE and not scene.stage_finished)
