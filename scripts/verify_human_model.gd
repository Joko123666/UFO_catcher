extends SceneTree

const Vision := preload("res://scripts/verify_human_vision.gd")
const Policy := preload("res://scripts/verify_human_policy.gd")
var failures := 0
var checks: Array = []


func check(value: bool, label: String) -> void:
	checks.append({"passed": value, "check": label})
	if not value:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene._start_test_stage([{"type": 4}])
	scene.set_physics_process(false)
	for i in range(3): await physics_frame
	var profile: Dictionary = Policy.PROFILES.learning
	var before := Vision.capture(scene, 0.0, profile)
	scene.target.mass = 7.12345
	scene.target.inertia = 98765
	scene.target.linear_velocity = Vector2(234.567, -321.234)
	scene.target.angular_velocity = 4.987
	scene.target.rotation = 1.234
	var after := Vision.capture(scene, 0.0, profile)
	check(before == after, "Changing hidden mass, inertia, velocity and circle rotation cannot change perception")
	check(not after.has("mass") and not after.objects[0].has("velocity"), "Unknown mass and exact velocity are absent")
	scene.view_state.observation_target = {"known": true, "index": 0, "mass": 7.12345, "mass_center": Vector2(712.7, 801.1)}
	after = Vision.capture(scene, 0.0, profile)
	check(after.observation.mass == 7.12 and after.observation.center == Vector2(708, 804), "Only revealed observation carries rounded mass and center")
	scene.target.hide()
	check(Vision.capture(scene, 0.0, profile).objects.is_empty(), "Hidden bodies cannot be tracked")
	scene.target.show()
	scene.target.position = Vector2(-500, 500)
	check(Vision.capture(scene, 0.0, profile).objects.is_empty(), "Offscreen bodies cannot be tracked")
	var actor := Policy.new()
	actor.profile = profile
	actor.feed({"time": 0.0, "objects": [{"id": 0, "position": Vector2(100, 200)}]})
	actor.feed({"time": 0.15, "objects": [{"id": 0, "position": Vector2(124, 200)}]})
	check(actor.estimate({"id": 0, "position": Vector2(136, 200)}, 0.30).is_equal_approx(Vector2(120, 0)), "Velocity uses an older sample at least 0.20 seconds apart")
	var saved := before.duplicate(true)
	actor.feed(before)
	before.objects[0].position = Vector2(9000, 9000)
	check(actor.history.back() == saved, "Stored observations are immutable copies")
	for key in Policy.PROFILES:
		var p: Dictionary = Policy.PROFILES[key]
		check(p.s[0] > p.q and p.tap >= 0.1, "Profile maintains slower decisions and bounded key pulses: " + key)
	var source: String = Policy.new().get_script().get_source_code()
	check(not source.contains("scene.") and not source.contains("PhysicsServer") and not source.contains("get_tree("), "Policy cannot query live scene or physics")
	var keyboard = load("res://scripts/verify_human_policy_v3.gd").new()
	keyboard.profile = profile
	keyboard.focus = 0
	var keyboard_view := {"selected_target": 0, "objects": [{"id": 0, "position": Vector2(720, 900)}], "pivot": Vector2(720, 250), "field_distance": 650.0, "beam": 6, "hit": -1, "observing": false}
	check(keyboard.aim_request(keyboard_view, 0.0).is_empty(), "Field aiming uses its guide, not an absent force preview")
	keyboard_view.beam = 0
	check(keyboard.aim_request(keyboard_view, 0.0).kind == "snap", "Missed force requests a real F key instead of setting engine aim")
	keyboard_view.selected_target = 1
	check(keyboard.aim_request(keyboard_view, 0.0).kind == "target_next", "Different HUD information selection requires real Tab input")
	keyboard_view.observing = true
	check(keyboard.aim_request(keyboard_view, 0.0).is_empty(), "V reading and release cannot be blocked by an absent force preview")
	var keyboard_source: String = keyboard.get_script().get_source_code()
	check(not keyboard_source.contains("scene.") and not keyboard_source.contains("PhysicsServer") and not keyboard_source.contains("get_tree("), "Keyboard policy cannot query live scene or physics")
	scene.queue_free()
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/human_playtest"))
	var file := FileAccess.open("res://build/human_playtest/model_checks.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures}, "\t"))
	print("HUMAN_MODEL_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
