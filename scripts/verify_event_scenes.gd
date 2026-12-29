extends SceneTree

const Catalog:=preload("res://scripts/recovery/recovery_event_catalog.gd")
const Tracker:=preload("res://scripts/recovery/recovery_progress_tracker.gd")
const Data:=preload("res://scripts/recovery/recovery_data.gd")
var failures:=0
var checks: Array=[]
var output:="res://build/event_scenes_20261017/checks"
var scene: Node

func check(ok: bool,label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok:failures+=1;push_error(label)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output));call_deferred("run")
	if DisplayServer.get_name()!="headless":DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)

func settle(frames:=24) -> void:
	for frame in range(frames):await physics_frame

func key(code: Key,pressed:=true,echo:=false) -> void:
	var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=pressed;event.echo=echo
	Input.parse_input_event(event);Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code);await settle(3);key(code,false);await settle(3)

func advance() -> void:
	await settle(24);await tap(KEY_ENTER)

func shot(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/"+name+".png")

func run() -> void:
	var catalog:=Catalog.new()
	check(catalog.load_file() and catalog.events.size()==4,"Production event JSON and referenced assets load")
	var original:=catalog.events.duplicate(true)
	for mutation in ["duplicate","trigger","stage","text","image","duration","remote","flag","sound","scene"]:
		var entries:=original.duplicate(true)
		match mutation:
			"duplicate":entries.append(entries[0].duplicate(true))
			"trigger":entries[0].trigger="typo"
			"stage":entries[0].stage_id="missing_stage"
			"text":entries[0].steps[0].text=""
			"image":entries[0].steps=[{"type":"image"}]
			"duration":entries[0].steps=[{"type":"wait","duration":-1}]
			"remote":entries[0].steps[0].portrait="https://example.invalid/portrait.png"
			"flag":entries[0].once="true"
			"sound":entries[0].steps[0].sound="res://assets/ui/flight/recovery.svg"
			"scene":entries[0].steps=[{"type":"scene","scene":"res://scenes/recovery_prototype.tscn"}]
		check(not catalog.load_data({"version":1,"events":entries}) and not catalog.errors.is_empty(),"Invalid authoring is diagnosed: "+mutation)
	check(not catalog.load_data({"version":true,"events":[]}),"Boolean schema version is invalid")
	catalog.load_data({"version":1,"events":original})
	var tracker:=Tracker.new();tracker.setup(Data.get_stage_ids())
	check(catalog.for_hook("before_stage","tutorial",tracker).size()==1,"First-stage hook is available")
	tracker.upgrades.record_clear("tutorial")
	check(catalog.for_hook("before_stage","tutorial",tracker).is_empty(),"Existing completed tutorial does not gain a forced new opening")
	check(catalog.for_hook("after_clear","resort",tracker).is_empty(),"Disabled sample never runs in campaign")
	check(catalog.preview_items().size()==4,"Disabled drafts remain available for preview")
	check(catalog.for_hook("after_clear","anti_advanced",tracker).size()==1,"Final delivery triggers the ending")
	tracker.mark_event_seen("earth_collection_return")
	check(catalog.for_hook("after_clear","anti_advanced",tracker).is_empty(),"Final transmission plays only once")
	tracker.setup(Data.get_stage_ids(),output+"/records.cfg")
	tracker.upgrades.credit(1234);tracker.upgrades.record_clear("tutorial")
	var wallet: Dictionary=tracker.upgrades.snapshot();tracker.save_records()
	check(tracker.mark_event_seen("persisted_event"),"Seen flag uses the existing atomic save path")
	var loaded:=Tracker.new();loaded.setup(Data.get_stage_ids(),output+"/records.cfg")
	check(loaded.is_event_seen("persisted_event") and loaded.upgrades.snapshot()==wallet,"Seen flag round-trip preserves exact wallet and unlocks")
	var file:=ConfigFile.new();file.load(output+"/records.cfg")
	check(file.get_value("records","version")==6 and file.get_value("upgrades","version")==4,"Optional event section does not migrate financial schemas")
	var broken:=Tracker.new();broken.setup(Data.get_stage_ids(),output+"/missing/records.cfg")
	broken.upgrades.credit(77)
	check(not broken.mark_event_seen("unsaved_event") and not broken.is_event_seen("unsaved_event") and broken.upgrades.balance()==77,"Failed flag save rolls back without touching cash")
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);root.add_child(scene)
	scene.event_hooks_in_tests=true
	var original_wallet: Dictionary=scene.progress_tracker.upgrades.snapshot()
	scene._start_stage(0)
	check(scene.event_flow.is_active() and not is_instance_valid(scene.mission_briefing),"Opening runs before briefing and stage initialization")
	check(scene.stage_attempt_counts[0]==0 and scene.paused and paused,"No attempt or simulation time is spent on an event")
	var fuel: float=scene.fuel;var position: Vector2=scene.ufo.position
	await settle(30);await shot("opening")
	await tap(KEY_R);await tap(KEY_H);await tap(KEY_6)
	check(scene.event_flow.is_active() and not is_instance_valid(scene.help_overlay) and scene.fuel==fuel and scene.ufo.position==position,"Gameplay, restart and help are blocked behind the overlay")
	key(KEY_ENTER);await settle(3)
	check(scene.event_flow.player.step_index==1,"Enter advances exactly one event step")
	await settle(40);key(KEY_ENTER,true,true);await settle(3)
	check(scene.event_flow.player.step_index==1,"Held/repeated Enter cannot consume multiple steps")
	key(KEY_ENTER,false);await advance()
	check(not scene.event_flow.is_active() and is_instance_valid(scene.mission_briefing) and scene.stage_attempt_counts[0]==0,"Event completion opens briefing without counting departure")
	check(scene.progress_tracker.is_event_seen("first_contact") and scene.progress_tracker.upgrades.snapshot()==original_wallet,"Opening completion records only its seen flag")
	scene.mission_briefing.elapsed=3;scene.mission_briefing._process(.01)
	await tap(KEY_ENTER)
	check(scene.stage_attempt_counts[0]==1 and not is_instance_valid(scene.mission_briefing),"Following briefing starts the original stage exactly once")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT);scene._start_stage(0)
	check(not scene.event_flow.is_active() and is_instance_valid(scene.mission_briefing),"Seen opening does not repeat on retry")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT);scene._open_test_menu()
	await shot("test_room")
	scene.test_menu.event_picker.select(1);scene.test_menu.event_button.grab_focus()
	var attempts: Array=scene.stage_attempt_counts.duplicate();wallet=scene.progress_tracker.upgrades.snapshot()
	await tap(KEY_ENTER);await settle(24)
	check(scene.event_flow.is_active() and scene.event_flow.preview and scene.event_flow.player.audio.stream!=null,"Keyboard test-room preview plays disabled draft with audio")
	await advance();await shot("image")
	check(scene.event_flow.player.art.texture!=null,"Image step uses a project texture")
	await advance()
	check(scene.event_flow.player.event_data.steps[scene.event_flow.player.step_index].type=="wait","Timed step starts without advancing gameplay")
	await settle(45)
	check(scene.event_flow.player.step_index==3,"Wait step advances on its own while the world remains paused")
	await tap(KEY_ESCAPE)
	check(not scene.event_flow.is_active() and not paused and scene.test_menu.event_button.has_focus(),"Preview skip restores test-room focus and previous pause state")
	check(not scene.progress_tracker.is_event_seen("recovery_report_example") and scene.stage_attempt_counts==attempts and scene.progress_tracker.upgrades.snapshot()==wallet,"Preview never changes campaign flags, attempts, unlocks or money")
	scene.test_menu.event_picker.select(2);scene.test_menu.event_button.grab_focus();await tap(KEY_ENTER);await settle(10)
	check(is_instance_valid(scene.event_flow.player.custom_content) and scene.event_flow.player.custom_content.preview_mode,"Custom .tscn receives preview context in its isolated content slot")
	await shot("custom_scene");await settle(90)
	check(scene.event_flow.player.step_index==1 and paused,"Custom animation completion advances the event without resuming the world")
	await tap(KEY_ESCAPE)
	scene.test_menu.event_picker.grab_focus();await tap(KEY_ENTER);await tap(KEY_ESCAPE)
	check(is_instance_valid(scene.test_menu) and not scene.test_menu.event_picker.get_popup().visible,"Event picker Esc closes only its native popup")
	# Enable only the draft's hook for this fixture; production JSON stays untouched.
	scene.event_flow.catalog.events[1].enabled=true;scene.mission_briefing_enabled=false
	for i in range(2):scene.progress_tracker.upgrades.record_clear(Data.STAGE_CONFIGS[i].id)
	scene._start_stage(2);scene._finish_stage(true,"fixture")
	check(scene.ui_mode==Data.MODE_RESULT and scene.event_flow.is_active(),"Clear hook opens after the settled result screen")
	var balance: int=scene.progress_tracker.upgrades.balance();attempts=scene.stage_attempt_counts.duplicate()
	await tap(KEY_ESCAPE)
	scene._finish_stage(true,"duplicate fixture")
	check(scene.progress_tracker.upgrades.balance()==balance and scene.stage_attempt_counts==attempts and scene.progress_tracker.is_event_seen("recovery_report_example"),"Clear skip neither duplicates reward nor starts the next stage")
	var manual: Dictionary=original[1].duplicate(true);manual.id="cancel_test";manual.trigger="manual";manual.enabled=true
	scene.event_flow.catalog.load_data({"version":1,"events":[manual]})
	check(scene.event_flow.play("cancel_test"),"Manual insertion API starts a validated event")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	check(not scene.event_flow.is_active() and not paused and not scene.progress_tracker.is_event_seen("cancel_test"),"Navigation abort cleans overlays without marking unfinished event seen")
	var first: Dictionary=manual.duplicate(true);first.id="queued_first";first.trigger="after_failure";first.stage_id="tutorial"
	var second: Dictionary=first.duplicate(true);second.id="queued_second"
	scene.event_flow.catalog.load_data({"version":1,"events":[first,second]})
	scene._start_stage(0);scene._finish_stage(false,"failure fixture")
	check(scene.event_flow.queue.size()==2 and scene.event_flow.player.event_data.id=="queued_first","Multiple failure hooks follow authoring order")
	await tap(KEY_ESCAPE)
	check(scene.event_flow.player.event_data.id=="queued_second" and scene.progress_tracker.is_event_seen("queued_first"),"Skipping one event proceeds to the next queued event")
	await tap(KEY_ESCAPE)
	check(not scene.event_flow.is_active() and scene.ui_mode==Data.MODE_RESULT,"Queued failure events return to the same settled result")
	scene.event_flow.catalog.load_data({"version":1,"events":[manual]})
	scene._start_stage(0,true)
	var previous_scene_time: float=scene.stage_flow.phase_time;fuel=scene.fuel;position=scene.target.position
	key(KEY_SPACE);await settle(2)
	scene.event_flow.play("cancel_test",true);await settle(30)
	check(scene.fuel==fuel and scene.stage_flow.phase_time==previous_scene_time and scene.target.position==position,"Manual in-stage event freezes physical objects, timers and fuel")
	await tap(KEY_ESCAPE)
	check(not scene.input_router.is_primary_action_pressed(),"Held Space cannot leak from event into gameplay")
	key(KEY_SPACE,false);await settle(3)
	scene._set_paused(true);scene.event_flow.play("cancel_test",true);await tap(KEY_ESCAPE)
	check(scene.paused and paused,"Closing an event restores an already paused game")
	scene._set_paused(false);scene.event_flow.play("cancel_test",true);scene.queue_free();await process_frame
	check(not paused,"Scene replacement cannot leave SceneTree paused")
	var preview_scene: Node=load("res://scenes/event_preview.tscn").instantiate();root.add_child(preview_scene);await settle(3)
	var preview_game: Node=preview_scene.get_child(0)
	check(preview_game.has_meta("test_mode") and preview_game.event_flow.is_active() and preview_game.event_flow.preview,"F6 preview scene starts without accessing the real save")
	preview_scene.queue_free();await process_frame;await process_frame
	check(not paused,"Closing standalone preview restores the tree")
	FileAccess.open(output+"/event_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("EVENT_SCENE_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
