extends SceneTree

const GameData := preload("res://scripts/recovery/recovery_data.gd")
const Flight := preload("res://scripts/recovery/recovery_flight_dodge.gd")
const Routes := preload("res://scripts/recovery/recovery_flight_routes.gd")
const Tracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")
const Feedback := preload("res://scripts/recovery/recovery_feedback.gd")
var output := "res://build/variety_" + str(Time.get_ticks_usec())
var checks := 0
var failed := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(message)

func tap(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func check_routes() -> void:
	var one_tap := 0
	var elapsed := 0.0
	var flight := Flight.new()
	for i in GameData.STAGE_CONFIGS.size():
		var route := Routes.for_stage(GameData.STAGE_CONFIGS[i].id)
		for escaping in [false,true]:
			flight.reset(route, escaping)
			elapsed += flight.duration
			check(not flight.snapshot().obstacles.is_empty(), "First hazard visible at launch %d/%s" % [i+1,escaping])
			check(flight.duration < 16.92, "Flight stays within the short leg budget %d/%s" % [i+1,escaping])
			var possible := false
			for ticks in range(-90,91):
				if absi(ticks) < 8: continue
				flight.reset(route, escaping)
				flight.update(2,Vector2.ZERO,1)
				flight.update(absi(ticks)/60.0, Vector2.RIGHT * signi(ticks),1)
				flight.update(flight.duration,Vector2.ZERO,1)
				if flight.hits == 0:
					possible = true
					one_tap += 1
					break
			check(possible == (i < 3), "Only introductory routes allow parking after one tap %d/%s" % [i+1,escaping])
			# Verify a feasible left/right route at default speed with actual sweeps.
			if not possible:
				flight.reset(route, escaping)
				var last := -1.0
				for obstacle: Vector4 in flight.obstacles:
					if is_equal_approx(last, obstacle.x): continue
					last = obstacle.x
					var target := 738.0 if obstacle.y < 0 else 382.0
					var move := target - flight.position.x
					flight.update(obstacle.x - 2.0 - flight.elapsed,Vector2.ZERO,1)
					flight.update(absf(move)/Flight.STEER_SPEED.x,Vector2.RIGHT*signf(move),1)
				flight.update(flight.duration,Vector2.ZERO,1)
				check(flight.hits==0 and flight.complete,"Alternating route clears every shutter %d/%s" % [i+1,escaping])
	print("FLIGHTS seconds=",elapsed," one_tap=",one_tap)

func credit(model: RefCounted) -> void:
	model.calculate_and_record_result(0,true,100,100,1,[true] as Array[bool],[100.0] as Array[float],[100.0] as Array[float],100,{"fuel_ratio":0.91})

func check_commission() -> void:
	var path := output + "/records.cfg"
	var model := Tracker.new()
	model.setup(GameData.get_stage_ids(),path)
	model.begin_stage(0)
	credit(model)
	check(not model.commissions[0] and model.last_money_reward == 284,"No first-clear stacking")
	model.begin_stage(0)
	var before: int = model.upgrades.balance()
	model.save_path = output + "/missing/records.cfg"
	credit(model)
	check(model.can_retry_settlement() and not model.commissions[0] and model.upgrades.balance()==before,"Rollback wallet and mark together")
	model.save_path = path
	credit(model)
	var expected := Economy.salvage_quotation("tutorial",true)
	check(model.commissions[0] and model.last_money_reward==expected+Economy.COMMISSION_BONUS,"Retry pays commission once")
	credit(model)
	var loaded := Tracker.new()
	loaded.setup(GameData.get_stage_ids(),path)
	check(loaded.commissions[0] and loaded.upgrades.balance()==before+expected+Economy.COMMISSION_BONUS,"Mark and matching payment survive reload")
	loaded.begin_stage(0)
	credit(loaded)
	check(loaded.last_money_reward==expected,"Normal repeat quote after commission")
	check(not Economy.commission_met("anti_combo",true,true,{"field_contact":false}),"A missed deployment is not contact")
	check(Economy.commission_met("anti_combo",true,true,{"field_contact":true}),"Field contact with intact cargo qualifies")
	check(not Economy.commission_met("relay",true,true,{"fuel_ratio":0.799}),"Fuel threshold uses actual reserve")

func check_wind_setup(scene: Node) -> void:
	scene._start_recovery_practice(13)
	scene.target_controller.select_index(0)
	scene.target.freeze = false
	scene.target.linear_velocity = Vector2.ZERO
	scene._set_selected_beam(0)
	scene._update_hud()
	var placement = scene.field_placement
	check(scene.view_state.capture_hint.contains("횡풍"), "Warn before lifting the first cargo")
	check(placement.wind_hint(0,0.0).is_empty() and placement.wind_hint(1,100).is_empty(), "Skip unaffordable or off-path advice")
	scene.target.linear_velocity = Vector2(0,-100)
	check(not placement.wind_intercept(0).is_finite(), "Moving cargo keeps normal aim")
	scene.target.linear_velocity = Vector2(140,0)
	check(placement.wind_hint(0,100).contains("정지 후") and not placement.wind_intercept(0).is_finite(), "Approaching cargo can anticipate wind without moving the actual field")
	scene.target.linear_velocity = Vector2(-140,0)
	check(placement.wind_hint(0,100).is_empty(),"No preparation advice while leaving the wind lane")
	scene.target.linear_velocity = Vector2.ZERO
	scene._set_selected_beam(7)
	check(not scene._get_field_preview().wind_setup, "Antigravity still targets cargo directly")
	scene._set_selected_beam(6)
	var preview: Dictionary = scene._get_field_preview()
	check(preview.wind_setup and preview.valid and preview.target_in_range and preview.center.is_equal_approx(Vector2(520,812.5)), "Armed slowdown covers the cargo and wind entry")
	placement.target_index = -1
	check(not scene._get_field_preview().wind_setup and placement.wind_hint(0,100).is_empty(), "Free placement keeps its normal timer and aim")
	scene._arm_field_target()
	scene._update_hud()
	var label: Rect2 = scene.world_overlay.field_label_layout().preview
	check(not label.intersects(Rect2(410,627.5,260,185)) and not label.intersects(Rect2(435,819,205,208)), "Wind preview leaves the fan and cargo identification visible")
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/wind_setup.png")
	var fuel: float = scene.fuel
	placement.deploy(scene._get_field_preview(), fuel)
	var fields = scene.field_controller
	check(fields.fields.has(6) and is_equal_approx(fields.fields[6].duration,preview.duration) and is_equal_approx(fuel-scene.fuel, preview.cost), "Displayed time and fuel match deployment")
	scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("6 → Space 상승"), "Successful preparation gives the next lift key during cooldown")
	scene.beam_loadout.upgrades.legacy_keys = true
	scene._update_hud()
	check(scene.recovery_hud.status_label.text.contains("1 → Space 상승"), "Legacy loadouts see their original lift key")
	scene.beam_loadout.upgrades.legacy_keys = false
	fields.advance(4.2)
	check(fields.get_strength(6, Vector2(520,720))>0, "A deliberate equipment change leaves real wind coverage")
	fields.advance(2.0)
	check(not fields.fields.has(6) and not placement.wind_intercept(0).is_finite(), "Limited lifetime, no repeated pre-install prompt")
	scene._start_recovery_practice(13)
	scene.target.freeze = false
	check(placement.wind_intercept(0).is_finite(), "Restart restores the preparation opportunity")
	scene._start_recovery_practice(9)
	scene.target.freeze = false
	check(placement.wind_intercept(0).is_equal_approx(Vector2(820,815)), "Stage 10 covers the table and wind before lift")
	check(not placement.wind_intercept(1).is_finite(), "The chair has a clear lane")

func run() -> void:
	check_routes()
	check_commission()
	var scene := load("res://scenes/recovery_prototype.tscn").instantiate() as Node
	scene.set_meta("test_mode",true)
	root.add_child(scene)
	scene.set_physics_process(false)
	var sound: Feedback = scene.feedback
	for sample: AudioStreamWAV in Feedback.sounds.values():
		check(sample.data.size()>1000 and sample.get_length()>0 and sample.data.count(0) < sample.data.size()/2,"Synthesized waveform has audible signal")
	sound.audio_enabled = true
	sound.update_beam(0.016,1,0,1.0,0.0,Vector2.ZERO)
	check(sound.hum.playing and sound.contact==0,"Beam starts with a hit")
	var first_pitch := sound.hum.pitch_scale
	var next_voice := sound.voice
	sound.update_beam(0.3,1,0,1.0,0.0,Vector2.ZERO)
	sound.update_beam(0.05,1,-1,1.0,0.0,Vector2.ZERO)
	sound.update_beam(0.05,1,0,1.0,0.0,Vector2.ZERO)
	check(sound.voice == next_voice, "Short edge misses do not retrigger a contact tone")
	sound.update_beam(0.2,1,-1,1.0,0.0,Vector2.ZERO)
	sound.update_beam(0.05,1,0,1.0,0.0,Vector2.ZERO)
	check(sound.voice != next_voice, "Reacquiring a lost target is audible")
	sound.cue("impact")
	next_voice = sound.voice
	sound.cue("impact")
	check(sound.voice == next_voice, "Overlapping damage events produce one sound")
	sound.update_beam(0.15,1,0,5.0,0.0,Vector2.ZERO)
	check(sound.hum.pitch_scale < first_pitch,"Heavy cargo lowers pitch")
	sound.update_beam(0.2,-1,-1,0.0,0.8,Vector2.ZERO)
	check(sound.progress==0.8 and sound.hum.pitch_scale>first_pitch,"Intake rises in pitch")
	sound.capture(Vector2(420,200),true)
	check(not sound.hum.playing and sound.burst>0,"Intake ends the loop and emits a pulse")
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	check(sound.burst==0 and not sound.voices.any(func(player):return player.playing),"No lingering world feedback")
	for stage in GameData.STAGE_CONFIGS:
		scene.progress_tracker.upgrades.record_clear(stage.id)
	scene.progress_tracker.stage_perfect_marks[0] = true
	scene._set_ui_mode(scene.MODE_STAGE_SELECT)
	var original := root.gui_get_focus_owner()
	tap(KEY_G)
	var gallery = scene.screen_flow.layer(&"collection")
	check(gallery!=null and paused,"Gallery suspends navigation")
	if gallery!=null:
		check(gallery.layer > scene.recovery_menu.layer and gallery.visible,"Gallery appears above the mission console")
		check(gallery.items.size()==20 and gallery.collected==20 and gallery.items[0].perfect,"Current IDs grant all 20 finds and perfect marks")
		await process_frame
		await process_frame
		check(gallery.route.get_global_rect().end.y < 1010,"Grid and details fit the cockpit")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output+"/collection.png")
		tap(KEY_RIGHT)
		tap(KEY_ESCAPE)
		check(not paused and root.gui_get_focus_owner()==original,"Escape restores stage focus")
		tap(KEY_G)
		tap(KEY_RIGHT)
		tap(KEY_ENTER)
		check(not paused and scene.recovery_menu.selected_menu_stage==1 and scene.ui_mode==scene.MODE_STAGE_SELECT,"Enter locates a mission without starting")
	await check_wind_setup(scene)
	sound.cue("perfect")
	sound.update_beam(0.016,1,0,1.0,0,Vector2.ZERO)
	check(not sound.pending_playbacks.is_empty(), "Test exits with both live cue and loop")
	var drained: bool = await sound.shutdown()
	check(drained and not sound.hum.playing and sound.pending_playbacks.is_empty(), "Mixer releases all voices before exit")
	scene.queue_free()
	await process_frame
	print("GAMEPLAY_VARIETY: ", "PASS" if failed==0 else "FAIL"," checks=",checks)
	quit(0 if failed==0 else 1)
