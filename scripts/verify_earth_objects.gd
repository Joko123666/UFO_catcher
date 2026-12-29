extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Builder := preload("res://scripts/recovery/recovery_world_builder.gd")
const Assets := preload("res://scripts/recovery/recovery_assets.gd")
const Art := preload("res://scripts/recovery/recovery_target_art.gd")
const Mass := preload("res://scripts/recovery/recovery_mass_profile.gd")
const Bounds := preload("res://scripts/recovery/recovery_shape_bounds.gd")
const Objects := preload("res://scripts/recovery/recovery_test_objects.gd")
var output := "res://build/earth20_20261021/earth_checks"
var checks: Array = []
var failures := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok: failures += 1; push_error(label)

func run() -> void:
	var textures: Array = Assets.load_all().targets
	var atlas: Image = load(Art.EarthArt.ATLAS_PATH)
	var bounds := Rect2i(Vector2i.ZERO, atlas.get_size())
	check(Data.RECOVERY_OBJECTS.size() == 36 and Data.LEGACY_RECOVERY_OBJECTS.size() == 16,"Twenty Earth items append after the original sixteen experimental IDs")
	var ids: Array = []
	for type in Data.EarthObjects.indices():
		var data: Dictionary = Data.RECOVERY_OBJECTS[type]
		check(data.earth_object and not ids.has(data.id),"Unique stable Earth identity: "+data.id);ids.append(data.id)
		var image: Image = textures[type].get_image()
		check(image.get_size() == Vector2i(data.size*3) and not image.is_invisible(),"Recognizable artwork is present at collision scale: "+data.id)
		check(bounds.encloses(Art.EarthArt.FRAMES[data.id]) and image.has_mipmaps(), "Earth sprite is loaded from the atlas: " + data.id)
		image.save_png(output + "/" + data.id + ".png")
		if data.has("mass_parts"):
			check(is_equal_approx(float(Mass.calculate(data.mass_parts).mass),float(data.mass)),"Authored part weights add to total mass: "+data.id)
		if data.shape == "polygon":
			check(Geometry2D.convex_hull(PackedVector2Array(data.points)).size() == data.points.size()+1,"Polygon silhouette is convex before sending it to the physics engine: "+data.id)
		for weight in [.6,float(data.mass),8.0]:
			for angle in [0.0,.7]:
				var parent := Node2D.new();root.add_child(parent)
				var stage := {"target_types":[type],"target_masses":[weight],"target_angles":[angle],"target_spawns":[Vector2(720,450)]}
				var world := Builder.rebuild_stage_world(parent,stage,{"targets":textures},Callable())
				var body: RigidBody2D = world.target_states[0].body
				body.freeze = true;await physics_frame
				var state := PhysicsServer2D.body_get_direct_state(body.get_rid())
				check(is_equal_approx(body.mass,weight) and body.get_node("DeveloperCenter").world_center().distance_to(body.to_global(state.center_of_mass_local)) < .001,"Engine weight and developer center: %s %.2f %.1f" % [data.id,weight,angle])
				var world_bounds := Bounds.world_bounds(body)
				check(world_bounds.has_area() and world_bounds.get_center().distance_to(body.position) < data.size.length(),"Every part contributes to recoverable bounds: %s %.2f %.1f" % [data.id,weight,angle])
				if data.has("mass_parts"):
					var profile := Mass.calculate(body.get_meta("mass_parts"))
					check(body.center_of_mass.distance_to(profile.center) < .001 and is_equal_approx(body.inertia,profile.inertia),"Custom center and inertia scale with selected mass: %s %.2f %.1f" % [data.id,weight,angle])
				parent.free()
	check(ids.has("cow") and ids.has("car") and ids.has("statue"),"Requested cow, car and statue are distinct authored objects")
	check(is_equal_approx(Mass.calculate([{"position":Vector2.ZERO,"size":Vector2(20,20),"mass":2.0,"shape":"circle"}]).inertia,100.0),"Disk inertia uses one half mass times radius squared")
	check(Mass.calculate(Data.RECOVERY_OBJECTS[31].mass_parts).center.x > 10,"Car engine shifts weight toward the bonnet")
	check(Mass.calculate(Data.RECOVERY_OBJECTS[27].mass_parts).center.y > 10,"Statue pedestal lowers the center of mass")
	check(Data.RECOVERY_OBJECTS[16].shape == "polygon","Beginner milk can has a stable flat base")
	for gap in [[22,Vector2(0,28)],[24,Vector2(0,40)],[25,Vector2(0,20)],[27,Vector2(-35,35)],[29,Vector2(0,38)],[31,Vector2(-65,-38)]]:
		var data: Dictionary = Data.RECOVERY_OBJECTS[gap[0]]
		var pixel: Vector2i = (Vector2(gap[1])+data.size*.5)*3
		check(textures[gap[0]].get_image().get_pixelv(pixel).a == 0,"Object gaps remain visually open: "+data.id)
	for stage in range(Data.STAGE_CONFIGS.size()):
		var config: Dictionary = Data.STAGE_CONFIGS[stage]
		check(config.target_types.all(func(type):return Data.RECOVERY_OBJECTS[type].get("earth_object",false)),"Campaign uses only Earth cargo: M%d" % (stage+1))
		var preset := Objects.preset(stage)
		check(preset.selection.map(func(entry):return entry.type) == config.target_types,"Test preset uses the current Earth roster: M%d" % (stage+1))
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);root.add_child(scene);scene.set_physics_process(false)
	scene._open_test_setup();await process_frame
	var picker: OptionButton = scene.sandbox_setup.type_pickers[0]
	check(picker.item_count == 36 and picker.get_item_text(0).begins_with("실험 · ") and picker.get_item_text(29) == "젖소","Earth items and legacy physics experiments are clearly distinguished")
	check(scene.sandbox_setup.get_selection().map(func(entry):return entry.type) == [28,29,31],"Free practice defaults to crate, cow and car")
	scene.event_scenes_enabled = false;scene._start_stage(0)
	await process_frame;await process_frame
	# The current entry minigame uses picture cards. Older/optional deployment
	# layouts can still use the map, so exercise that renderer independently.
	var map := preload("res://scripts/recovery/recovery_deployment_map.gd").new()
	map.stage = Data.STAGE_CONFIGS[0].duplicate(true)
	map.stage["deployment_sites"] = [{"anchor":Vector2(850,-60),"label":"중앙"}]
	map.size = Vector2(600,280);root.add_child(map);await process_frame
	check(map.target_textures[28] == textures[28],"Optional departure map uses the same crate artwork as the live objective")
	map.free()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/earth_briefing.png")
	scene._start_test_stage([{"type":29},{"type":31},{"type":27}]);scene.set_physics_process(false)
	scene._set_targets_frozen(true)
	for i in range(3):
		scene.target_states[i].body.position = Vector2(420+i*290,550)
	scene._set_developer_mode(true)
	await physics_frame;await process_frame
	check(scene.target_states.all(func(target):return target.body.get_node("DeveloperCenter").enabled),"Developer mode reaches all new compound targets")
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/earth_centers.png")
	scene.queue_free();await process_frame
	FileAccess.open(output+"/earth_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("EARTH_OBJECT_CHECKS: ","PASS" if failures == 0 else "FAIL"," checks=",checks.size())
	quit(0 if failures == 0 else 1)
