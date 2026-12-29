extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Builder := preload("res://scripts/recovery/recovery_world_builder.gd")
const Assets := preload("res://scripts/recovery/recovery_assets.gd")
const Art := preload("res://scripts/recovery/recovery_target_art.gd")
const MassProfile := preload("res://scripts/recovery/recovery_mass_profile.gd")
var output := "res://build/object_visuals_developer_20261021/checks"
var contract_path := "res://scripts/test_data/target_physics_contract_v1.json"
var capture_builder := ""
var checks: Array = []
var failures := 0
var scene: Node

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		if arg.begins_with("--capture-builder="): capture_builder = arg.trim_prefix("--capture-builder=")
		if arg.begins_with("--contract="): contract_path = arg.trim_prefix("--contract=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok: failures += 1; push_error(label)

func settle() -> void:
	await process_frame; await process_frame; await process_frame

func key(code: Key) -> void:
	var event := InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=true
	Input.parse_input_event(event);Input.flush_buffered_events()
	event=event.duplicate();event.pressed=false;Input.parse_input_event(event);Input.flush_buffered_events()

func shot(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await settle();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/"+label+".png")

func physical_snapshot(body: RigidBody2D, state: RefCounted) -> Dictionary:
	var shapes: Array = []
	for child in body.get_children():
		if not child is CollisionShape2D: continue
		var shape: Shape2D = child.shape
		var properties: Dictionary = {}
		if shape is RectangleShape2D: properties["size"] = shape.size
		elif shape is CapsuleShape2D: properties = {"radius":shape.radius,"height":shape.height}
		elif shape is CircleShape2D: properties["radius"] = shape.radius
		elif shape is ConvexPolygonShape2D: properties["points"] = Array(shape.points)
		shapes.append({"class":shape.get_class(),"position":child.position,"rotation":child.rotation,"shape":properties})
	return {"mass":body.mass,"center_mode":body.center_of_mass_mode,"center":body.center_of_mass,
		"actual_center_local":body.to_local(MassProfile.world_center(body)),"inertia":body.inertia,
		"linear_damp":body.linear_damp,"angular_damp":body.angular_damp,"gravity":body.gravity_scale,
		"rotation":body.rotation,"position":body.position,"layer":body.collision_layer,"mask":body.collision_mask,
		"max_health":state.max_health,"mass_parts":body.get_meta("mass_parts",[]),"shapes":shapes}

func physics_cases(builder) -> Array:
	var result: Array = []
	var textures: Array = Assets.load_all().targets
	for type in range(Data.LEGACY_RECOVERY_OBJECTS.size()):
		for mass in [.6,float(Data.RECOVERY_OBJECTS[type].mass),8.0]:
			for angle in [-.7,0.0,1.1]:
				var parent := Node2D.new();root.add_child(parent)
				var stage := {"target_types":[type],"target_masses":[mass],"target_angles":[angle],"target_spawns":[Vector2(720,450)]}
				var world: Dictionary = builder.rebuild_stage_world(parent,stage,{"targets":textures},Callable())
				var state: RefCounted = world.target_states[0]
				state.body.freeze = true
				await physics_frame
				result.append(physical_snapshot(state.body,state))
				if capture_builder.is_empty():
					var marker: Node2D = state.body.get_node("DeveloperCenter")
					marker.set_enabled(true)
					var direct := PhysicsServer2D.body_get_direct_state(state.body.get_rid())
					check(marker.world_center().distance_to(state.body.to_global(direct.center_of_mass_local)) < .0001,"Marker follows engine COM at type%d mass%.2f angle%.1f" % [type,mass,angle])
				parent.free()
	return result

func run() -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	if not capture_builder.is_empty():
		var old = load(capture_builder)
		var rows: Array = await physics_cases(old)
		FileAccess.open(contract_path,FileAccess.WRITE).store_string(JSON.stringify(rows,"\t"))
		print("TARGET_PHYSICS_CAPTURE: ",rows.size()," cases from pre-change builder");quit(0);return
	var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string(contract_path))
	var actual: Array = await physics_cases(Builder)
	check(expected is Array and JSON.parse_string(JSON.stringify(actual)) == expected,"All 144 geometry, mass, inertia and health fixtures match the pre-change builder")
	var textures: Array = Assets.load_all().targets
	var hashes: Array = []
	for i in range(textures.size()):
		var image: Image = textures[i].get_image()
		check(image.get_size() == Vector2i(Data.RECOVERY_OBJECTS[i].size*3),"Artwork retains collision aspect at type%d" % i)
		var hash := image.get_data().hex_encode().sha256_text()
		check(not hashes.has(hash),"Each target has distinct artwork type%d" % i);hashes.append(hash)
		if Data.RECOVERY_OBJECTS[i].get("earth_object", false):
			image.save_png(output + "/target_%02d.png" % i)
		else:
			FileAccess.open(output+"/target_%02d.svg" % i,FileAccess.WRITE).store_string(Art.to_svg(Data.RECOVERY_OBJECTS[i]))
	for item in [[8,Vector2(25,-25)],[13,Vector2(25,0)],[14,Vector2(0,-30)],[15,Vector2(55,43)]]:
		var i: int = item[0];var pixel: Vector2i = (Vector2(item[1])+Data.RECOVERY_OBJECTS[i].size*.5)*3
		check(textures[i].get_image().get_pixelv(pixel).a == 0,"Open compound gap remains transparent type%d" % i)
	scene=load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);root.add_child(scene);scene.set_physics_process(false)
	await settle()
	check(not scene.developer_mode and scene.recovery_menu.developer_mode_button.text.contains("OFF"),"New sessions default to developer mode OFF")
	var wallet: Dictionary = scene.progress_tracker.upgrades.snapshot()
	key(KEY_DOWN)
	check(root.gui_get_focus_owner() == scene.recovery_menu.developer_mode_button,"Keyboard navigation reaches developer mode after tutorial")
	key(KEY_ENTER)
	check(scene.developer_mode and scene.recovery_menu.developer_mode_button.text.contains("ON"),"Enter on the actual main-menu button enables developer mode")
	for resolution in [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1920,1080)]:
		root.size=resolution;await settle()
		check(root.get_visible_rect().encloses(scene.recovery_menu.developer_mode_button.get_global_rect()),"Main-menu toggle fits viewport %d" % resolution.x)
		await shot("title_on_%d" % resolution.x)
	scene.mission_briefing_enabled=false
	scene._start_test_stage([{"type":13,"mass_option":0,"angle_option":3},{"type":15,"mass_option":0,"angle_option":1},{"type":7,"mass_option":0,"angle_option":2}])
	scene.set_physics_process(false);await physics_frame
	for state in scene.target_states:
		check(state.body.get_node("DeveloperCenter").visible and not state.observed,"All targets show COM without granting observation knowledge")
	var marker: Node2D = scene.target_states[0].body.get_node("DeveloperCenter")
	var body: RigidBody2D = scene.target_states[0].body
	var position: Vector2 = body.position;var velocity: Vector2 = body.linear_velocity;var fuel: float = scene.fuel
	key(KEY_F2)
	check(scene.developer_mode,"Gameplay F2 does not change the main-menu-only setting")
	scene._set_developer_mode(false)
	check(not marker.visible and not marker.is_processing() and body.position==position and body.linear_velocity==velocity and scene.fuel==fuel,"Turning off markers changes no physics or resources and stops their processing")
	scene._set_ui_mode(scene.MODE_TITLE);key(KEY_F2)
	check(scene.developer_mode,"Main-menu F2 enables developer mode")
	scene._start_test_stage([{"type":13,"mass_option":0,"angle_option":3},{"type":15,"mass_option":0,"angle_option":1},{"type":7,"mass_option":0,"angle_option":2}])
	scene.set_physics_process(false)
	for i in range(scene.target_states.size()):
		var b: RigidBody2D = scene.target_states[i].body;b.freeze=true;b.position=Vector2(350+i*350,620)
	scene._update_hud();await shot("centers_on")
	var retired: Node = scene.target_states[0].body.get_node("DeveloperCenter")
	scene._restart_current_stage();scene.set_physics_process(false)
	check(retired.is_queued_for_deletion() or retired.get_parent().is_queued_for_deletion(),"Restart retires markers with their original body")
	check(scene.target_states[0].body.get_node("DeveloperCenter").enabled,"Restart inherits session developer mode")
	scene._open_field_lab()
	check(scene.field_lab.states.all(func(state):return state.body.get_node("DeveloperCenter").enabled),"Equipment comparison includes physical COM when developer mode is enabled")
	scene.field_lab.reset_comparison(7)
	check(scene.field_lab.states.all(func(state):return state.body.get_node("DeveloperCenter").enabled),"Comparison resets preserve marker state")
	scene._request_ui_mode(scene.MODE_TITLE);key(KEY_F2)
	check(not scene.developer_mode,"Main-menu F2 switches developer mode back off")
	scene._start_recovery_practice(0);scene.set_physics_process(false)
	check(not scene.target_states[0].body.get_node("DeveloperCenter").visible,"Later missions inherit OFF with no leaked center markers")
	check(scene.progress_tracker.upgrades.snapshot() == wallet,"Visual settings preserve wallet, upgrade levels and unlocks")
	scene.queue_free();await process_frame
	FileAccess.open(output+"/target_visuals_developer_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("TARGET_VISUALS_DEVELOPER_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size());quit(0 if failures==0 else 1)
