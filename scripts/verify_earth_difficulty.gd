extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Difficulty := preload("res://scripts/recovery/recovery_object_difficulty.gd")
var output := "res://build/earth20_20261021/difficulty_checks"
var checks: Array = []
var failures := 0
var rows: Array = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok: failures += 1;push_error(label)

func run() -> void:
	var expected_ids := ["milk_can","scarecrow","safe","washing_machine","hay_bale","gas_cylinder","bench","road_sign","chair","table","barbell","statue","wooden_crate","cow","tractor","car","ceramic_vase","potted_tree","floor_lamp","wheelbarrow"]
	check(Data.EarthObjects.OBJECTS.map(func(data):return data.id) == expected_ids,"Existing sixteen IDs remain in place and four new Earth IDs append")
	var centers := {};var tiers := {};var losses := {};var profiles := {}
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true);root.add_child(scene);scene.set_physics_process(false)
	var wall := Node2D.new();root.add_child(wall)
	for type in Data.EarthObjects.indices():
		var data: Dictionary = Data.RECOVERY_OBJECTS[type]
		var p := Difficulty.profile(data)
		profiles[data.id] = p
		centers[p.center_kind] = int(centers.get(p.center_kind,0))+1
		tiers[p.durability] = int(tiers.get(p.durability,0))+1
		check(p.difficulty >= 1 and p.difficulty <= 5 and Difficulty.profile(data,8.0).difficulty >= p.difficulty,"Heavier practice load cannot reduce estimated difficulty: "+data.id)
		scene._start_test_stage([{"type":type}]);scene.set_physics_process(false);scene._set_targets_frozen(true)
		await physics_frame
		var body: RigidBody2D = scene.target_states[0].body
		var state: RefCounted = scene.target_states[0]
		var direct := PhysicsServer2D.body_get_direct_state(body.get_rid())
		check(p.center.distance_to(direct.center_of_mass_local) < .001,"Displayed center agrees with the physics engine: "+data.id)
		check(is_equal_approx(state.max_health,float(data.health)),"Authored durability is used by the live objective: "+data.id)
		# Use the production collision entry point with identical impact speed.
		# This is an isolated collision fixture, not a human playtest.
		scene.collision_controller.handle_impact(wall, body, 400.0, Vector2.LEFT, body.position)
		var loss: float = 1.0-state.health/state.max_health
		losses[data.id] = loss
		check(is_equal_approx(state.health,float(data.health)-12.2*float(data.fragility)),"Actual impact applies the object's health and fragility: "+data.id)
		rows.append({"index":type,"id":data.id,"name":data.name,"mass":data.mass,"health":data.health,"fragility":data.fragility,
			"center":[p.center.x,p.center.y],"center_kind":p.center_kind,"center_label":p.center_label,"durability":p.durability,
			"impact_budget":p.impact_budget,"difficulty":p.difficulty,"impact_400_loss_percent":loss*100.0})
	check(centers.keys().size() == 5,"Catalog covers balanced, upper, lower, left and right centers")
	check(tiers.get("취약",0) >= 4 and tiers.get("보통",0) >= 6 and tiers.get("튼튼",0) >= 6,"Durability variety spans fragile, ordinary and sturdy items")
	for pair in [["floor_lamp","upper"],["table","upper"],["potted_tree","lower"],["statue","lower"],["gas_cylinder","lower"],["wheelbarrow","left"],["car","right"],["washing_machine","right"],["wooden_crate","balanced"]]:
		check(profiles[pair[0]].center_kind == pair[1],"Expected center role: "+pair[0])
	check(profiles.floor_lamp.difficulty > profiles.potted_tree.difficulty,"Upper-heavy fragile lamp is harder than lower-heavy potted tree")
	check(losses.ceramic_vase > losses.wooden_crate*2 and losses.wooden_crate > losses.safe*2,"Same collision visibly differentiates fragile, ordinary and sturdy damage ratios")
	check(losses.floor_lamp > losses.wheelbarrow*2,"Fragile lamp and sturdy side-heavy cart have distinct impact risk")
	check(Difficulty.profile(Data.RECOVERY_OBJECTS[35],8.0).difficulty == 5,"Expert practice remains available by choosing a heavy eccentric load")
	var expected_rosters := {4:[29,32],8:[27,33],10:[26,34],12:[35,28]}
	for stage in expected_rosters:
		check(Data.STAGE_CONFIGS[stage].target_types == expected_rosters[stage],"Campaign introduces new difficulty axis at stage%d" % (stage+1))
		# Let the new introductions settle without pilot input. Authored spawn
		# clearance must not take away condition before the player can react.
		scene._start_recovery_practice(stage);scene.set_physics_process(false)
		for frame in range(120): await physics_frame
		check(scene.target_states.all(func(target):return is_equal_approx(target.health,target.max_health)),"New-item introduction settles without unavoidable damage at stage%d" % (stage+1))
	scene._open_test_setup();await process_frame
	var setup: Node = scene.sandbox_setup
	setup._change(0,"type",34)
	check(setup.details[0].text.contains("취약") and setup.details[0].text.contains("상단 중심"),"Practice preview explains the selected lamp's two risk factors")
	var text: String = setup.details[0].text
	setup._change(0,"mass_option",6)
	check(setup.details[0].text != text and setup.details[0].text.contains("난도 5"),"Practice difficulty responds to the selected weight")
	check(setup.details[0].size.y == 96 and setup.details[0].text.split("\n").size() == 2,"Concise two-line assessment fits the existing practice card")
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
		await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output+"/lamp_practice.png")
	scene.queue_free();wall.free();await process_frame
	FileAccess.open(output+"/catalog.json",FileAccess.WRITE).store_string(JSON.stringify({"objects":rows,"center_counts":centers,"durability_counts":tiers},"\t"))
	FileAccess.open(output+"/difficulty_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("EARTH_DIFFICULTY_CHECKS: ","PASS" if failures == 0 else "FAIL"," checks=",checks.size())
	quit(0 if failures == 0 else 1)
