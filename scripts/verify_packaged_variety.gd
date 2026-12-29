extends SceneTree

# Run from an empty directory with the editor console and --main-pack <EXE>.
# That prevents fallback to local res:// source files during the package check.
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func tap(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func run() -> void:
	check(not FileAccess.file_exists("res://scripts/verify_gameplay_variety.gd"),"Development scripts are excluded")
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true)
	scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene.set_physics_process(false)
	check(scene.progress_tracker.save_path.is_empty(), "Fixture has no player save path")
	check(scene.event_flow.catalog.events.size()==4, "Packaged JSON includes the final hook")
	check(scene.feedback.hum.stream is AudioStreamWAV and scene.feedback.hum.stream.get_length()>0, "Packaged synth is ready")
	tap(KEY_T)
	check(scene.training_course.lesson_id()=="first_load" and scene.target_states.size()==1,"T opens the first lift")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	tap(KEY_G)
	var gallery = scene.screen_flow.layer(&"collection")
	check(gallery != null and gallery.items.size()==20 and gallery.collected==0, "Fresh game has all collection slots")
	tap(KEY_ESCAPE)
	check(not paused and scene.screen_flow.layer(&"collection")==null,"G and Esc restore mission selection")
	for stage in scene.STAGE_CONFIGS: scene.progress_tracker.upgrades.record_clear(stage.id)
	for stage in [1,2]:
		scene._start_recovery_practice(stage)
		tap(KEY_F)
		scene._update_hud()
		check(scene.target_states[0].on_turntable and scene.view_state.cargo_guide.get("key")==str(stage+1), "Packaged rotation lesson follows the cargo's tilt")
	scene._start_recovery_practice(3)
	scene._update_hud()
	check(scene.view_state.capture_hint=="F 조준 → 5 우로" and scene.STAGE_CONFIGS[3].obstacles[0].loading_dock,"Packaged crate lesson cues aim before push")
	check(scene.view_state.cargo_guide.get("key")=="F","Cargo marker agrees with the cockpit")
	var overlay = scene.world_overlay
	check(overlay.intake.visible and overlay.intake.z_index + overlay.z_index < scene.target.z_index,"Intake renders behind cargo")
	var capture = scene.capture_controller
	var suction: Rect2 = capture.get_recovery_attract_rect(capture.get_recovery_zone_rect())
	check(scene._get_target_world_bounds(1).position.x > suction.end.x,"Sign begins clear of automatic suction")
	check(scene.progress_tracker.upgrades.transport_plan(7).cost==940,"Packaged maintenance computes all missing M8 ranks")
	scene._complete_recovery(0)
	scene._update_hud()
	check(scene.selected_target==1 and scene.view_state.cargo_guide.has("turn_point"),"Packaged sign route follows the crate")
	scene._start_recovery_practice(6)
	tap(KEY_F)
	scene._update_hud()
	check(scene.view_state.cargo_guide.has("local_up"),"Packaged washer shows both lift directions")
	scene._start_recovery_practice(8)
	tap(KEY_F)
	scene._update_hud()
	check(scene.view_state.cargo_guide.get("key")=="5","Packaged statue begins with a rightwards transfer")
	scene._start_recovery_practice(12)
	scene._set_selected_beam(7)
	var cart_preview: Dictionary = scene._get_field_preview()
	check(cart_preview.valid and cart_preview.target_in_range,"Packaged handcart is reachable")
	scene.field_placement.deploy(cart_preview,scene.fuel)
	scene._update_hud()
	check(scene.view_state.cargo_guide.get("key")=="5","Packaged field hands off to side travel")
	scene.mission_briefing_enabled = true
	scene._start_stage(11)
	var picture: TextureRect = scene.mission_briefing.ui.find_children("Picture","TextureRect",true,false)[1]
	check(picture.get_child_count()==1 and picture.get_child(0).cargo==scene.target_textures[31],"Packaged field diagram uses the car")
	tap(KEY_ESCAPE)
	scene.mission_briefing_enabled = false
	scene._start_recovery_practice(11)
	check(scene.view_state.cargo_guide.get("key")=="8" and scene.view_state.intake_index==-1, "Car starts clear of suction with field advice")
	scene._set_selected_beam(7)
	var placement: Dictionary = scene._get_field_preview()
	check(placement.valid and placement.target_in_range, "Raised ramp allows aimed installation")
	scene.field_placement.deploy(placement,scene.fuel)
	scene._update_hud()
	check(scene.view_state.cargo_guide.get("key")=="6" and is_equal_approx(scene.view_state.affected_fields[0].gravity,0.25), "Installed field shows gravity and next key")
	scene._start_stage(14)
	check(not overlay.intake.visible,"Flight hides the intake")
	check(scene.STAGE_CONFIGS[14].central_lift_guidance,"Packaged final lane provides conditional lift guidance")
	check(scene.stage_flow.flight.obstacles.size()==3 and scene.stage_flow.flight.drift>0,"Last flight has three moving encounters")
	check(scene.STAGE_CONFIGS[14].obstacles.filter(func(item): return item.get("blocks_beam",false)).size()==2,"Both final blockers are packaged")
	check(scene.STAGE_CONFIGS[14].obstacles.filter(func(item): return item.get("device","")=="belt").size()==2,"Both final belts are packaged")
	check(scene.get_node("Ground").contour.size() > 2, "Packaged floor includes side walls")
	check(load("res://assets/backgrounds/terrain_materials.png").get_width() == 1536, "Packaged terrain atlas")
	for stage in scene.STAGE_CONFIGS:
		scene.region_art.rebuild(scene.recovery_background,stage,scene.background_texture)
		check(scene.recovery_background.texture is AtlasTexture and scene.recovery_background.texture.get_width() > 600, "Packaged region " + stage.id)
	check(scene.STAGE_CONFIGS[13].first_clear_bonus==140 and scene.STAGE_CONFIGS[14].first_clear_bonus==160,"Late first-clear curve is packaged")
	scene._start_recovery_practice(9)
	scene._set_selected_beam(6)
	var table: Dictionary = scene._get_field_preview()
	check(table.wind_setup and table.valid and table.target_in_range,"Table can prepare before entering the wind")
	scene.field_placement.deploy(table,scene.fuel)
	scene._update_hud()
	check(scene.view_state.cargo_guide.get("key")=="6" and scene.recovery_hud.beam_label.text.contains("설치 완료"),"Packaged table directs lift after deployment")
	scene._start_recovery_practice(10)
	scene._update_hud()
	check(scene.view_state.cargo_guide.get("text","").contains("설치 생략"),"Packaged relay offers a direct lift")
	# The old M4 dock contains the M14 vent. Switch without a physics tick.
	scene._start_recovery_practice(3)
	scene._start_recovery_practice(13)
	scene.target.freeze = false
	scene._set_selected_beam(6)
	var preview: Dictionary = scene._get_field_preview()
	check(preview.valid and preview.wind_setup and is_equal_approx(preview.duration,5.5),"Wind preparation is available in the package")
	scene.field_placement.deploy(preview,scene.fuel)
	scene._sync_field_aim()
	check(scene._get_field_center().is_equal_approx(preview.center),"Packaged cow keeps wind entry aim after deployment")
	scene._set_selected_beam(0)
	check(scene.beam_executor.get_aim_preview().index==0,"Prepared lift still hits the cow")
	scene._start_recovery_practice(13)
	scene._set_selected_beam(4)
	scene.target.linear_velocity = Vector2(140,0)
	scene._update_hud()
	check(scene.view_state.capture_hint.contains("정지 후") and not scene.field_placement.wind_intercept(0).is_finite(),"Wind preparation notice precedes stationary placement")
	scene.target_controller.select_index(1)
	scene._update_hud()
	check(scene.target.position.y < 627.5 and scene.view_state.cargo_guide.get("text","").contains("설치 생략"),"Tractor starts on the clear upper route")
	scene.target.position.x = 660
	scene._update_hud()
	check(scene.view_state.cargo_guide.get("key")=="6","Packaged tractor guide hands off at the intake edge")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	tap(KEY_G)
	gallery = scene.screen_flow.layer(&"collection")
	check(gallery != null and gallery.collected==20, "Complete collection uses cleared stage IDs")
	tap(KEY_ESCAPE)
	check(scene.event_flow.play_hook("after_clear","anti_advanced") and scene.event_flow.is_active(),"Return transmission opens")
	tap(KEY_ESCAPE)
	check(not scene.event_flow.is_active() and scene.progress_tracker.is_event_seen("earth_collection_return"),"Skip marks ending exactly once")
	check(not scene.event_flow.play_hook("after_clear","anti_advanced"),"No second ending")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	scene._open_upgrades()
	tap(KEY_HOME)
	tap(KEY_DOWN)
	check(scene.upgrade_menu.selected()==1, "Packaged maintenance advances one row on a short press")
	tap(KEY_UP)
	check(scene.upgrade_menu.selected()==0, "Packaged maintenance can return to the first row")
	tap(KEY_Q)
	check(scene.upgrade_menu.category == 3 and scene.upgrade_menu.items.size()==5, "The optional paint catalog is packaged")
	scene.progress_tracker.upgrades.credit(1700)
	check(scene.progress_tracker.change_livery("return") and scene.progress_tracker.upgrades.balance()==0,"Final finish charges its quoted price")
	scene._start_stage(14,true)
	scene._update_hud()
	check(scene.field_props.get_child_count() == 4, "Final stage has all four field props")
	for prop in scene.field_props.get_children():
		check(prop.sprite.texture.get_width() > 0 and prop.freeze, "Packaged prop texture and entry freeze")
	check(scene.view_state.flight.livery=="return" and scene.ship_appearance.hull.material is ShaderMaterial, "Packaged shader and flight palette use the equipped finish")
	await scene.feedback.shutdown()
	scene.queue_free()
	await process_frame
	print("PACKAGED_VARIETY: ", "PASS" if failures==0 else "FAIL", " checks=",checks)
	quit(0 if failures==0 else 1)
