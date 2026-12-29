extends SceneTree
var scene: Node
var checks: Array = []
var failures := 0
var output := "res://build/review_fixes_20261014/checks"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check": label, "passed": ok})
	if not ok: failures += 1; push_error(label)

func prepare() -> void:
	scene._start_recovery_practice(4)
	scene.set_physics_process(false)

func arm_translation(index: int) -> void:
	scene.beam_executor.last_hit_index = index
	scene.beam_executor.last_hit_beam = 0
	scene.beam_executor.update_transfer_support(0.35, true)
	scene.beam_executor.last_hit_index = -1
	scene.beam_executor.last_hit_beam = -1
	scene.beam_executor.update_transfer_support(1.0 / 60, false)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	prepare(); await physics_frame
	var old_body: RigidBody2D = scene.target_states[0].body
	old_body.linear_velocity = Vector2(300, 0)
	prepare()
	var health: float = scene.target_states[0].health
	check(old_body.is_queued_for_deletion(), "Rebuild retires the old body")
	check(int(old_body.get_meta("target_index")) == int(scene.target_states[0].body.get_meta("target_index")), "Reproducer reuses the same target slot")
	old_body.emit_signal("impact", scene.get_node("Ground"), 300.0, Vector2.UP, old_body.position)
	check(scene.target_states[0].health == health, "Late old collision signal cannot damage replacement cargo")
	check(scene.collision_controller.get_target_index(old_body) == -1 and scene.target_controller.get_target_index(old_body) == -1, "Both controllers reject the retired body")
	var impostor := RigidBody2D.new(); impostor.set_meta("target_index", 0)
	check(scene.collision_controller.get_target_index(impostor) == -1, "Live body with copied metadata cannot impersonate current cargo")
	impostor.free()
	var current: RigidBody2D = scene.target_states[0].body
	current.linear_velocity = Vector2(300, 0)
	current.emit_signal("impact", scene.get_node("Ground"), 300.0, Vector2.UP, current.position)
	check(scene.target_states[0].health < health, "Genuine current-body collision still applies damage")
	current.linear_velocity = Vector2.ZERO
	await physics_frame
	arm_translation(0)
	check(scene.beam_executor.transfer_active, "Reproducer qualifies a real translation reserve")
	scene._complete_recovery(0)
	check(not scene.beam_executor.transfer_active and scene.beam_executor.transfer_target == -1, "Capture immediately invalidates its translation reserve")
	check(scene.beam_executor.get_transfer_snapshot().is_empty(), "Queued capture has no presentation snapshot")
	await process_frame; await process_frame
	check(not is_instance_valid(current), "Reproducer reaches the freed-object boundary")
	check(scene.beam_executor.get_transfer_snapshot().is_empty(), "Freed capture snapshot remains safe")
	scene._set_paused(true)
	check(scene.paused, "Pause and HUD refresh after capture are safe")
	scene._set_paused(false)
	prepare(); await physics_frame
	arm_translation(1)
	var remaining: float = scene.beam_executor.transfer_remaining
	scene._complete_recovery(0)
	check(scene.beam_executor.transfer_active and scene.beam_executor.transfer_target == 1 and scene.beam_executor.transfer_remaining == remaining, "Capturing another object preserves its neighbor's legitimate reserve")
	check(int(scene.beam_executor.get_transfer_snapshot().get("index", -1)) == 1, "Neighbor's reserve is still shown")
	prepare(); await physics_frame
	scene.target_states[0].body.set_meta("rotation_support", true)
	scene.beam_executor.last_hit_index = 0; scene.beam_executor.last_hit_beam = 2
	scene.beam_executor.update_transfer_support(0.2, true)
	scene.beam_executor.last_hit_index = -1; scene.beam_executor.last_hit_beam = -1
	scene.beam_executor.update_transfer_support(1.0 / 60, false)
	check(scene.beam_executor.rotation_active, "Rotation reserve qualifies independently")
	scene._complete_recovery(0)
	await process_frame; await process_frame
	check(not scene.beam_executor.rotation_active and scene.beam_executor.get_transfer_snapshot().is_empty(), "Capture clears rotation reserve before body destruction")
	# Defensive presentation guard also protects callers which retire a body directly.
	prepare(); await physics_frame
	arm_translation(0)
	scene.target_states[0].body.queue_free()
	check(scene.beam_executor.get_transfer_snapshot().is_empty(), "Snapshot rejects a queued body even without capture notification")
	await process_frame; await process_frame
	check(scene.beam_executor.get_transfer_snapshot().is_empty(), "Snapshot rejects a directly freed body")
	scene.beam_executor.transfer_target = 999
	check(scene.beam_executor.get_transfer_snapshot().is_empty(), "Snapshot rejects an invalid slot")
	prepare(); await physics_frame
	var body: RigidBody2D = scene.target_states[0].body
	body.freeze = true; body.position = Vector2(552, 380)
	scene.target_controller.select_index(0); scene._set_selected_beam(6)
	var angle: float = scene.beam_angle; var distance: float = scene.beam_loadout.field_distance
	var center: Vector2 = scene._get_field_center()
	body.position += Vector2(60, 0)
	scene._get_field_preview(); scene._update_hud(); scene._get_field_center()
	check(scene.beam_angle == angle and scene.beam_loadout.field_distance == distance and scene._get_field_center() == center, "HUD and preview queries cannot mutate placement")
	scene._sync_field_aim(); scene._update_hud()
	check(scene.view_state.field_preview.center.distance_to(body.position) < 0.01, "Explicit gameplay update still tracks the target")
	body.position = Vector2(552, 380); scene._sync_field_aim(); scene._update_hud()
	var overlay = scene.world_overlay
	var stable: Rect2 = overlay.stability_label_rect()
	var layout: Dictionary = overlay.field_label_layout()
	check(not stable.intersects(layout.preview), "Review's intake preview does not overlap the stability panel")
	var geometry_ok := true
	for x in [20, 360, 552, 720, 1080, 1420]:
		for y in [240, 380, 550, 800, 980]:
			scene.view_state.field_preview.center = Vector2(x, y)
			scene.view_state.active_fields.assign([{"kind":6, "center":Vector2(x,y), "radius":150.0, "remaining":3.0}, {"kind":7, "center":Vector2(x,y), "radius":160.0, "remaining":3.0}])
			layout = overlay.field_label_layout()
			var occupied: Array[Rect2] = [stable, layout.preview]
			var bounds := Rect2(20, 240, 1400, scene.GROUND_Y - 260)
			if stable.intersects(layout.preview) or not bounds.encloses(layout.preview): geometry_ok = false
			for rect in layout.active:
				for area in occupied:
					if area.intersects(rect): geometry_ok = false
				if not bounds.encloses(rect): geometry_ok = false
				occupied.append(rect)
	check(geometry_ok, "Preview plus both active fields stay separate and in bounds across 30 positions")
	scene._update_hud()
	if DisplayServer.get_name() != "headless":
		for size in [Vector2i(1280,720), Vector2i(1366,768), Vector2i(1920,1080)]:
			DisplayServer.window_set_size(size)
			await process_frame; await process_frame; await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output + "/field_labels_%dx%d.png" % [size.x, size.y])
	FileAccess.open(output + "/review_fix_checks.json", FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures}, "\t"))
	print("REVIEW_FIX_CHECKS: ", "PASS" if failures == 0 else "FAIL", " checks=", checks.size())
	scene.queue_free(); await process_frame; quit(0 if failures == 0 else 1)
