extends SceneTree

# Presentation fixtures for the actual-flow findings; no trial wins are granted.
const Data:=preload("res://scripts/recovery/recovery_data.gd")
var scene: Node
var checks: Array=[]
var output:="res://build/training_campaign_flow_20261025/ui_checks"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	call_deferred("run")

func check(label: String, value: bool) -> void:
	checks.append({"case":label,"passed":value})
	if not value: push_error(label)

func shot(name: String) -> void:
	await process_frame;await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/"+name+".png")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.content_scale_size=Vector2i(1920,1080);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS;root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);scene.mission_briefing_enabled=false;root.add_child(scene);scene.set_physics_process(false)
	scene.training_mastered=true
	var opening: Dictionary=scene.event_flow.catalog.find("first_contact")
	check("packaged opening describes preparation before entry",opening.steps[0].text.contains("준비") and opening.steps[1].text.contains("장애물"))
	for resolution in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size=resolution
		scene._start_stage(0);scene._set_stage_phase(scene.PHASE_RECOVERY);scene._set_targets_frozen(true)
		scene.capture_controller.stable_hold=Data.RECOVERY_STABLE_DURATION*0.45
		scene.capture_controller.capture_hint="대상 1 · 회수 중 · Space 놓고 대기 45%"
		scene.beam_loadout.notify("정보 대상 1 위치에 맞춤");scene._update_hud()
		check("live capture overrides F notification "+str(resolution),scene.recovery_hud.status_label.text==scene.capture_controller.capture_hint)
		check("capture footer cannot contradict release "+str(resolution),scene.recovery_hud.help_label.text=="H 도움말")
		await shot(str(resolution.x)+"_capture_fixture")
		scene._set_stage_phase(scene.PHASE_ESCAPE)
		scene.beam_loadout.notify("정보 대상 1 위치에 맞춤");scene._update_hud()
		var text: String=scene.recovery_hud.status_label.text
		check("escape role is visible immediately "+str(resolution),text.contains("장애물") and text.contains("W/A/S/D") and not text.contains("정보 대상"))
		check("escape keeps ordinary pause help "+str(resolution),scene.recovery_hud.help_label.text.contains("Esc"))
		await shot(str(resolution.x)+"_escape_fixture")
		for control in [scene.recovery_hud.status_label,scene.recovery_hud.help_label]:
			check("visible instruction fits its panel %s %s"%[resolution,control.name],control.get_parent().get_global_rect().encloses(control.get_global_rect()))
	var failures: Array=checks.filter(func(c):return not c.passed)
	FileAccess.open(output+"/checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("CAMPAIGN_FLOW_UI: ","PASS" if failures.is_empty() else "FAIL"," (",checks.size()," checks)")
	scene.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
