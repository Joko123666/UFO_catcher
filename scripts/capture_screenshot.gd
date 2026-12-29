extends SceneTree

const SCENE_PATH := "res://scenes/recovery_prototype.tscn"
const OUTPUT_PATH := "res://build/verification/recovery_screenshot.png"
const BEAM_OUTPUT_PATH := "res://build/verification/recovery_beam_screenshot.png"
const DEVICE_OUTPUT_PATH := "res://build/verification/recovery_device_screenshot.png"
const OUTPUT_DIR := "res://build/verification"


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var scene: Node = load(SCENE_PATH).instantiate()
	root.size = Vector2i(1920, 1080)
	scene.set_meta("test_mode", true)
	scene.mission_briefing_enabled = false
	root.add_child(scene)

	await process_frame
	preload("res://scripts/verify_scene_fixtures.gd").three_targets(scene)

	await process_frame
	await process_frame
	await process_frame

	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	image.save_png(OUTPUT_PATH)

	scene.stage_finished = true
	scene.selected_beam = 2
	scene._select_target_index(2)
	scene._damage_target(2, 12.0, "capture impact", "hazard", Vector2(-1.0, -0.35), scene.target.global_position + Vector2(65.0, -8.0))
	scene._update_damage_feedback(0.16)
	scene.beam_angle = -24.0
	scene.beam_emitter_pivot.visible = true
	scene.beam_emitter_pivot.rotation = deg_to_rad(scene.beam_angle)
	var direction := Vector2.DOWN.rotated(deg_to_rad(scene.beam_angle))
	var origin: Vector2 = scene._get_beam_origin(direction)
	scene._set_beam_visual(scene.selected_beam, origin, origin + direction * scene.BEAM_RANGE, true)
	scene._update_force_effect(scene.selected_beam, scene.target.global_position, direction)
	scene.queue_redraw()

	await process_frame
	await process_frame

	var beam_image := root.get_texture().get_image()
	beam_image.save_png(BEAM_OUTPUT_PATH)

	scene.beam_line.visible = false
	for fx_line in scene.beam_fx_lines:
		fx_line.visible = false
	scene.recover_hold = 0.75
	scene.target.visible = true
	var zone_rect: Rect2 = scene._get_recovery_zone_rect()
	scene.target.global_position = zone_rect.get_center() + Vector2(0.0, zone_rect.size.y + 55.0)
	scene.target.rotation = 0.0
	scene.target.z_index = 30
	scene.queue_redraw()

	await process_frame
	await process_frame

	var device_image := root.get_texture().get_image()
	device_image.save_png(DEVICE_OUTPUT_PATH)
	quit()
