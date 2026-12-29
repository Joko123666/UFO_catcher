extends "res://scripts/verify_practice_modes.gd"

const Objects := preload("res://scripts/recovery/recovery_test_objects.gd")
const Landforms := preload("res://scripts/recovery/recovery_landforms.gd")
const Rules := preload("res://scripts/recovery/recovery_rules.gd")
var stage_output := preload("res://scripts/verify_output.gd").directory("res://build/stage_rebuild_verification")

func stage_shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await settle()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(stage_output + "/" + name + ".png") == OK, "Screenshot " + name)

func check_preset_input(setup: Node) -> void:
	var picker: OptionButton = setup.preset_picker
	var popup := picker.get_popup()
	picker.grab_focus()
	# One long press must not open and immediately confirm the current row.
	for phase in ["press", "repeat", "release"]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = phase != "release"
		event.echo = phase == "repeat"
		root.push_input(event)
	check(popup.visible and picker.has_focus(), "Held Enter opens the layout picker once")
	if failures:
		return
	# A real window can take focus back on its first rendered frame.
	await settle()
	key(KEY_HOME)
	check(popup.visible and popup.get_focused_item() == 0, "Home targets the layout popup after startup")
	if failures:
		return
	key(KEY_ESCAPE)
	await settle()
	check(not popup.visible and picker.has_focus(), "Esc returns focus to the layout picker")
	key(KEY_DOWN)
	check(setup.obstacle_picker.has_focus() and not popup.visible, "After cancel the arrow navigates the form")
	picker.grab_focus()
	key(KEY_ENTER)
	await settle()
	key(KEY_HOME)
	key(KEY_DOWN)
	key(KEY_DOWN)
	check(popup.get_focused_item() == 2, "Layout cursor reaches stage 2")
	if failures:
		return
	# Simulate a popup dismissed outside, without confirmation or Escape.
	popup.hide()
	await settle()
	key(KEY_DOWN)
	check(popup.visible and popup.get_focused_item() == 3, "Resume at the last row and apply the first arrow once")
	if failures:
		return
	key(KEY_DOWN)
	key(KEY_ENTER)
	await settle()
	check(picker.selected == 4 and setup.features.get("layout_stage", -1) == 3 and not setup.angle_pickers[1].get_popup().visible, "Interrupted navigation confirms stage 4 only")
	key(KEY_DOWN)
	check(setup.obstacle_picker.has_focus() and not popup.visible, "After confirmation the arrow navigates the form")

func stop_failed_setup(scene: Node) -> void:
	var focus := root.gui_get_focus_owner()
	push_error("Preset setup failed. Focus=%s mode=%s features=%s" % [focus, scene.ui_mode, scene.sandbox_features])
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	quit(1)

func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(stage_output))
	var catalog: Array = Data.STAGE_CONFIGS.duplicate(true)
	var scene: Node = load("res://scenes/recovery_test.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	check(scene.ui_mode == Data.MODE_TEST_MENU and is_instance_valid(scene.test_menu), "F6 test scene opens the central test room")
	scene.test_menu.sandbox_button.pressed.emit()
	var attempts: Array = scene.stage_attempt_counts.duplicate()
	for index in range(Data.STAGE_CONFIGS.size()):
		var preset := Objects.preset(index)
		var stage := Objects.make_stage(preset.selection, preset.features)
		var source: Dictionary = catalog[index]
		check(stage.target_types == source.target_types, "Preset target roster " + str(index))
		check(stage.target_masses == source.target_masses, "Preset target masses " + str(index))
		for i in stage.target_types.size():
			check(is_equal_approx(stage.target_angles[i],source.target_angles[i]), "Preset angles %d/%d" % [index,i])
		check(stage.get("turntable",false) == source.get("turntable",false), "Preset bearing " + str(index))
		check(stage.target_spawns == Data.STAGE_CONFIGS[index].target_spawns, "Preset spawn positions " + str(index))
		check(stage.obstacles == Data.STAGE_CONFIGS[index].obstacles, "Shared obstacle layout " + str(index))
		check(stage.winds == Data.STAGE_CONFIGS[index].winds, "Shared wind layout " + str(index))
		check(stage.recovery_anchor == Vector2(float(Data.STAGE_CONFIGS[index].get("anchor_x",Rules.stage_corridor_center(index,1440))),Data.UFO_Y), "Matching recovery position " + str(index))
		for mask in range(8):
			var features: Dictionary = preset.features.duplicate()
			features.objects = bool(mask & 1)
			features.terrain = bool(mask & 2)
			features.wind = bool(mask & 4)
			var test := Objects.make_stage(preset.selection, features)
			check(test.target_types.size() == (preset.selection.size() if features.objects else 0), "Preset objects switch %d/%d" % [index, mask])
			check(test.obstacles == (Data.STAGE_CONFIGS[index].obstacles if features.terrain else []), "Preset terrain switch %d/%d" % [index, mask])
			check(Landforms.region(test) == (index if features.terrain else -1), "Terrain profile switch %d/%d" % [index, mask])
			check(test.winds == (Data.STAGE_CONFIGS[index].winds if features.wind else []), "Preset wind switch %d/%d" % [index, mask])
			check(test.sandbox_features.wind == (not test.winds.is_empty()), "Wind setting matches active areas %d/%d" % [index, mask])
			if not features.terrain:
				check(not test.get("turntable",false), "No floating bearing %d/%d" % [index,mask])
				for i in test.target_types.size():
					var size: Vector2 = Data.RECOVERY_OBJECTS[test.target_types[i]].size
					var axis := Vector2.from_angle(test.target_angles[i]).abs()
					var bottom: float = test.target_spawns[i].y + 0.5 * (axis.y * size.x + axis.x * size.y)
					check(is_equal_approx(bottom,994.0), "Flat spawn M%d/%d" % [index+1,i])
	check(Objects.normalize_features({"layout_stage": 99}) == Objects.DEFAULT_FEATURES, "Invalid preset is discarded without altering free mode")
	# Changed target counts and rotated large shapes must not overlap at spawn.
	for index in range(Data.STAGE_CONFIGS.size()):
		var contour := Landforms.outline(index)
		for count in range(1, 4):
			for type in range(Data.RECOVERY_OBJECTS.size()):
				for angle in range(Objects.ANGLE_OPTIONS.size()):
					var selection: Array = []
					for slot in range(count):
						selection.append({"type": type, "angle_option": angle})
					var test := Objects.make_stage(selection, Objects.preset(index).features)
					var radians := deg_to_rad(Objects.ANGLE_OPTIONS[angle])
					var size: Vector2 = Data.RECOVERY_OBJECTS[type].size
					var bounds := Vector2(absf(cos(radians)) * size.x + absf(sin(radians)) * size.y, absf(sin(radians)) * size.x + absf(cos(radians)) * size.y)
					var clear := true
					var previous: Array[Rect2] = []
					for spawn in test.target_spawns:
						var rect := Rect2(spawn - bounds * 0.5, bounds)
						clear = clear and rect.end.y <= 994.001
						clear = clear and rect.end.y <= Landforms.floor_y(contour,rect.position.x,rect.end.x) - 5.99
						for other in previous:
							clear = clear and not rect.intersects(other)
						for obstacle in test.obstacles:
							clear = clear and not preload("res://scripts/recovery/recovery_obstacles.gd").overlaps_target(spawn,size,radians,obstacle)
						previous.append(rect)
					check(clear, "Safe preset customization stage/count/type/angle %d/%d/%d/%d" % [index, count, type, angle])
	# Use keyboard navigation, including the native popup, to choose stage 4.
	var setup = scene.sandbox_setup
	for index in catalog.size():
		setup._apply_preset(index + 1)
		var toggle: CheckButton = setup.feature_toggles.wind
		var empty: bool = catalog[index].winds.is_empty()
		check(toggle.disabled == empty and toggle.button_pressed != empty and toggle.text == ("바람 없음" if empty else "바람"), "Wind availability M%d" % (index + 1))
	setup._apply_preset(6)
	setup.feature_toggles.wind.grab_focus()
	key(KEY_ENTER)
	check(not setup.features.wind and setup.features.layout_stage == 5, "Wind can be disabled independently on a windy layout")
	setup._apply_preset(0)
	check(not setup.feature_toggles.wind.disabled, "Free configuration always allows wind")
	await check_preset_input(setup)
	if failures:
		await stop_failed_setup(scene)
		return
	setup.preset_picker.select(0)
	setup._apply_preset(0)
	setup.preset_picker.grab_focus()
	key(KEY_ENTER)
	await settle()
	key(KEY_HOME)
	for i in range(4):
		key(KEY_DOWN)
	key(KEY_ENTER)
	await settle()
	check(setup.features.get("layout_stage", -1) == 3 and setup.count == Data.STAGE_CONFIGS[3].target_types.size(), "Keyboard preset selects stage 4 with its objects")
	if failures:
		await stop_failed_setup(scene)
		return
	for size in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = size
		await settle()
		check_layout(setup.ui)
		await stage_shot("preset_%d" % size.x)
	check(setup.feature_toggles.wind.disabled and not setup.features.wind and setup.features.layout_stage == 3, "Windless layout cannot advertise active wind")
	setup.start_button.grab_focus()
	key(KEY_ENTER)
	await settle()
	check(scene.recovery_practice and scene.stage_phase == Data.PHASE_RECOVERY and scene.custom_stage.get("obstacles") == Data.STAGE_CONFIGS[3].obstacles and scene.wind_areas.is_empty(), "Keyboard starts selected layout with independent switches")
	if failures:
		await stop_failed_setup(scene)
		return
	check(scene.ufo.position == Vector2(float(Data.STAGE_CONFIGS[3].get("anchor_x",Rules.stage_corridor_center(3,1440))),Data.UFO_Y), "Test recovery anchor matches stage 4")
	for node in scene.get_children():
		if node is StaticBody2D and node.get_meta("blocks_beam", false):
			check(node.z_index > 2, "Shield draws above wind images")
	key(KEY_R)
	var restored: Dictionary = scene.custom_stage.get("sandbox_features", {})
	check(restored.get("layout_stage", -1) == 3 and not restored.get("wind", true), "R preserves preset and environment switches")
	key(KEY_ESCAPE)
	scene._open_test_setup()
	check(scene.sandbox_setup.preset_picker.selected == 4 and not scene.sandbox_setup.features.wind, "Reopening configuration restores preset selection")
	scene.sandbox_setup.obstacle_picker.item_selected.emit(1)
	check(not scene.sandbox_features.has("layout_stage") and scene.sandbox_setup.preset_picker.selected == 0, "Changing obstacle level returns to editable free layout")
	check(scene.stage_attempt_counts == attempts, "Test scene and retries preserve mission records")
	# A clear starting rectangle can still fall from a missing bearing, a ledge
	# or the end of a conveyor. Run real physics without any pilot input.
	scene.set_physics_process(true)
	for pair in [[3,1], [3,3], [4,3], [15,2]]:
		var crates: Array = []
		for i in pair[1]: crates.append({"type":28})
		scene._start_test_stage(crates, Objects.preset(pair[0] - 1).features)
		for tick in 160: await physics_frame
		check(scene.target_states.size() == pair[1] and not scene.stage_finished, "Custom roster active M%d x%d" % pair)
		for cargo in scene.target_states:
			check(cargo.is_available() and cargo.health == cargo.max_health and not cargo.on_turntable and not cargo.body.freeze, "Custom crate settles without damage M%d x%d" % pair)
	# The three widths together exceed the stationary part of M3's belt layout.
	for mixed in [[{"type":28}, {"type":18}, {"type":19}], [{"type":22}, {"type":23}, {"type":24}]]:
		scene._start_test_stage(mixed, Objects.preset(2).features)
		var supports: Array = scene.custom_stage.obstacles.slice(catalog[2].obstacles.size())
		check(not supports.is_empty() and supports.all(func(block): return block.damage_scale == 1.0), "Extra practice supports keep normal collision damage")
		for tick in 160: await physics_frame
		for cargo in scene.target_states:
			check(cargo.is_available() and cargo.health == cargo.max_health and not cargo.body.freeze, "Mixed roster settles intact between moving belts")
	# Real physics during briefing cannot consume fuel, advance lessons or move bodies.
	scene._start_stage(0)
	scene._set_stage_phase(Data.PHASE_RECOVERY)
	scene.set_physics_process(true)
	var position: Vector2 = scene.target.position
	var fuel: float = scene.fuel
	await settle(30)
	check(scene.tutorial_waiting and scene.target.freeze and scene.target.position == position and scene.fuel == fuel and scene.tutorial_step == 0, "Tutorial reading time freezes physics and resources")
	for hint in scene.tutorial_flow.RECOVERY_HINTS + [scene.tutorial_flow.get_hint()]:
		check(ThemeDB.fallback_font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x <= 730, "Tutorial hint fits without text clipping: " + hint)
	await stage_shot("tutorial_briefing")
	key(KEY_ENTER)
	check(not scene.tutorial_waiting and not scene.target.freeze, "Enter starts tutorial practice")
	scene.set_physics_process(false)
	for index in range(1, 4):
		scene._start_recovery_practice(index)
		scene._set_targets_frozen(true)
		scene._update_hud()
		await stage_shot("stage_%d" % index)
	check(Data.STAGE_CONFIGS == catalog, "Preset customization never mutates campaign definitions")
	var file := FileAccess.open(stage_output + ("/headless.json" if DisplayServer.get_name() == "headless" else "/rendered.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks": checks, "failures": failures}, "\t"))
	scene.queue_free()
	await process_frame
	print("STAGE_REBUILD_CHECKS: ", "PASS" if failures == 0 else "FAIL", " (", checks.size(), ")")
	quit(0 if failures == 0 else 1)
