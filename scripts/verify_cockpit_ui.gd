extends "res://scripts/verify_ui_ux.gd"

const Data := preload("res://scripts/recovery/recovery_data.gd")
const State := preload("res://scripts/recovery/recovery_view_state.gd")
const Guidance := preload("res://scripts/recovery/recovery_ui_guidance.gd")
var checks := 0
var captures := 0

func check(value: bool, message: String) -> void:
	checks += 1
	super.check(value, message)

func shot(label: String) -> void:
	await super.shot(label)
	if DisplayServer.get_name() != "headless":
		captures += 1
		if label.ends_with("_pause") or label.ends_with("_result"):
			var rendered_image := root.get_texture().get_image()
			var pixel := rendered_image.get_pixel(int(rendered_image.get_width() * 72.0 / 1920), int(rendered_image.get_height() * 160.0 / 1080))
			var metal := Color("293944")
			check(absf(pixel.r - metal.r) + absf(pixel.g - metal.g) + absf(pixel.b - metal.b) < 0.06, "Cockpit metal survives hidden/show and pause transitions: " + label)

func help_check(label: String) -> void:
	var focus := root.gui_get_focus_owner()
	var mode: int = scene.ui_mode
	var was_paused: bool = scene.paused
	key(KEY_H)
	await settle()
	check(is_instance_valid(scene.help_overlay) and paused, "H opens modal help and pauses tree: " + label)
	check_visible_controls(scene.help_overlay.ui)
	var fuel: float = scene.fuel
	scene._physics_process(0.5)
	check(scene.fuel == fuel, "Help reading does not consume fuel: " + label)
	key(KEY_R)
	key(KEY_U)
	check(scene.ui_mode == mode, "Help blocks underlying shortcuts: " + label)
	await shot(label + "_help")
	key(KEY_ESCAPE)
	await settle()
	check(not is_instance_valid(scene.help_overlay) and scene.ui_mode == mode and scene.paused == was_paused, "Esc closes only help: " + label)
	if is_instance_valid(focus) and focus.is_visible_in_tree():
		check(root.gui_get_focus_owner() == focus, "Help restores keyboard selection: " + label)

func guidance_checks() -> void:
	var state := State.new()
	state.fuel = 100; state.fuel_capacity = 170; state.minimum_fuel_line = 20
	state.ufo_hull = 100; state.max_hull = 100
	state.target_health = 100; state.target_max_health = 100; state.phase = 1
	state.field_mode = true
	check(Guidance.resolve(state).text.contains("Space 한 번"), "Valid field asks for one press")
	state.tutorial_hint = "4/5 테스트 실습"
	check(Guidance.resolve(state).kind == "tutorial", "Current lesson precedes ordinary install")
	state.aim_preview = {"blocked": true}
	check(Guidance.resolve(state).kind == "blocked", "Beam blocker precedes lesson")
	state.input_release_hint = "Space를 놓은 뒤 다시 조작하세요"
	check(Guidance.resolve(state).kind == "release" and Guidance.resolve(state).text.contains("Space"), "Release gate names actual key before blocker")
	state.fuel = 10
	check(Guidance.resolve(state).kind == "warning", "Failure risk precedes ordinary instructions")
	state.fuel=100;state.input_release_hint="";state.aim_preview={};state.field_mode=false;state.tutorial_hint=""
	state.action_feedback="정보 대상 1 위치에 맞춤";state.capture_hint="회수 중 · Space 놓고 대기 45%";state.stable_progress=0.45
	check(Guidance.resolve(state).kind=="capture" and Guidance.resolve(state).text==state.capture_hint,"Actual stabilization remains visible over a recent F notification")
	state.phase=2;state.action_feedback="";state.stable_progress=0
	var escape_hint: String=Guidance.resolve(state).text
	check(escape_hint.contains("장애물") and escape_hint.contains("W/A/S/D"),"Escape shows the same flight controls as entry")
	state.action_feedback="정보 대상 1 위치에 맞춤"
	check(Guidance.resolve(state).text==escape_hint,"Escape controls replace stale recovery F feedback immediately")
	state.action_feedback="";state.tutorial_hint="Enter로 출발"
	check(Guidance.resolve(state).kind=="tutorial","Untrained first mission keeps its explicit Enter instruction")
	scene._start_test_stage([{"type": 12}])
	scene._set_selected_beam(6)
	var event := InputEventKey.new(); event.keycode = KEY_SPACE; event.pressed = true
	Input.parse_input_event(event); Input.flush_buffered_events()
	scene.input_router.require_primary_release(); scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("놓고") and not scene.recovery_hud.help_label.text.contains("설치"), "Release gate suppresses ordinary install command")
	event = event.duplicate(); event.pressed = false; Input.parse_input_event(event); Input.flush_buffered_events()
	scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("한 번"), "Install command returns after actual release")

func run_checks() -> void:
	output_dir = preload("res://scripts/verify_output.gd").directory("res://build/cockpit_ui_20261012/screens")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	root.content_scale_size = Vector2i(1920, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false; root.add_child(scene); preload("res://scripts/verify_scene_fixtures.gd").unlock_all(scene, true); scene.set_physics_process(false)
	await settle()
	guidance_checks()
	for resolution in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		root.size = resolution
		var prefix := str(resolution.x)
		scene._set_ui_mode(scene.MODE_TITLE)
		check(scene.recovery_menu.title_backdrop.visible and not scene.recovery_menu.cockpit_frame.visible, "Title retains original background")
		key(KEY_H); check(not is_instance_valid(scene.help_overlay), "Title stays outside cockpit help")
		await shot(prefix + "_title")
		scene._set_ui_mode(scene.MODE_STAGE_SELECT)
		check(scene.recovery_menu.cockpit_frame.visible and not scene.recovery_menu.title_backdrop.visible, "Mission uses cockpit frame")
		await shot(prefix + "_mission"); check_visible_controls(scene.recovery_menu.stage_panel)
		await help_check(prefix + "_mission")
		key(KEY_DOWN); key(KEY_TAB)
		check(root.gui_get_focus_owner() == scene.recovery_menu.stage_start_button, "Mission selection Tab focuses explicit start")
		key(KEY_ENTER); check(scene.ui_mode == scene.MODE_PLAYING, "Keyboard starts selected mission")
		scene._start_stage(0); scene._set_stage_phase(scene.PHASE_RECOVERY)
		await shot(prefix + "_tutorial"); check_visible_controls(scene.recovery_hud.get_node("InfoPanel"))
		await help_check(prefix + "_tutorial")
		scene._set_paused(true); await shot(prefix + "_pause")
		check_visible_controls(scene.recovery_menu.pause_panel)
		await help_check(prefix + "_pause")
		key(KEY_ESCAPE); check(not scene.paused, "Esc still resumes after help in pause")
		scene._start_stage(3); scene._finish_stage(true, "완료")
		await shot(prefix + "_result"); check_visible_controls(scene.recovery_menu.result_panel)
		check(scene.recovery_menu.result_summary_label.text.contains("보유"), "Reward remains visible outside detail scroll")
		await help_check(prefix + "_result")
		key(KEY_U); await shot(prefix + "_upgrades")
		check_visible_controls(scene.upgrade_menu.ui); await help_check(prefix + "_upgrades")
		key(KEY_ESCAPE); scene._open_test_setup()
		await shot(prefix + "_sandbox"); check_visible_controls(scene.sandbox_setup.ui)
		check(scene.sandbox_setup.summary_label.text.contains("연료 %.0f" % scene.progress_tracker.upgrades.fuel_capacity(240)), "Sandbox shows actual upgraded capacity")
		await help_check(prefix + "_sandbox")
		var picker: OptionButton = scene.sandbox_setup.mass_pickers[0]
		picker.select(0); picker.grab_focus(); key(KEY_ENTER); await settle()
		check(picker.get_popup().visible, "Keyboard opens native mass picker")
		key(KEY_DOWN); key(KEY_ENTER); await settle()
		check(not picker.get_popup().visible and picker.selected == 1, "Native mass choice confirms without starting stage")
		key(KEY_ENTER); await settle(); key(KEY_ESCAPE); await settle()
		check(scene.ui_mode == Data.MODE_SANDBOX_SETUP, "First Esc closes picker only")
		key(KEY_ESCAPE); scene._open_field_lab()
		await shot(prefix + "_lab"); check_visible_controls(scene.field_lab.ui)
		key(KEY_ENTER); await physics_frame; await physics_frame; await physics_frame
		key(KEY_H); var elapsed: float = scene.field_lab.elapsed
		for _tick in range(6): await physics_frame
		check(scene.field_lab.elapsed == elapsed, "Help pauses live experiment and rigid bodies")
		key(KEY_ESCAPE); await help_check(prefix + "_lab")
		key(KEY_ESCAPE)
		scene._start_stage(2)
		scene._finish_stage(false, "실패 이유: 긴 조건\n".repeat(35))
		key(KEY_H); await settle()
		check(scene.help_overlay.scroll.get_v_scroll_bar().max_value > 700, "Complete long failure cause remains scrollable")
		key(KEY_PAGEDOWN); check(scene.help_overlay.scroll.scroll_vertical > 0, "PgDn scrolls help without moving action focus")
		key(KEY_ESCAPE)
		# Presentation fixture for the recovery-to-flight handoff. This is not
		# a simulated clear; continuous real wins are tested separately.
		scene._start_stage(0);scene.training_mastered=true
		scene._set_stage_phase(scene.PHASE_ESCAPE)
		scene.beam_loadout.notify("정보 대상 1 위치에 맞춤")
		await shot(prefix+"_escape_instruction")
		check(scene.recovery_hud.status_label.text.contains("장애물") and scene.recovery_hud.status_label.text.contains("W/A/S/D"),"Flight instructions remain visible immediately over previous F feedback: "+prefix)
		check_visible_controls(scene.recovery_hud.get_node("InfoPanel"))
		scene.training_mastered=false
	var report := {"failures": failures, "checks": checks, "screenshots": captures, "resolutions": [1280, 1366, 1920], "player_save_used": false}
	var file := FileAccess.open(output_dir + ("/rendered_report.json" if DisplayServer.get_name() != "headless" else "/headless_report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	print("COCKPIT_UI: ", "PASS" if failures == 0 else "FAIL", " (", checks, " checks)")
	quit(0 if failures == 0 else 1)
