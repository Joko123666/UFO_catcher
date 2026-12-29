extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Difficulty := preload("res://scripts/recovery/recovery_object_difficulty.gd")
var output := "res://build/earth_campaign20_20261021/checks"
var checks: Array = []
var rows: Array = []
var failures := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"check":label,"passed":ok})
	if not ok: failures += 1;push_error(label)

func run() -> void:
	var expected_first := [["wooden_crate"],["milk_can"],["washing_machine"],["road_sign"],["cow","ceramic_vase"],["scarecrow","hay_bale"],["gas_cylinder"],["bench","safe"],["statue","potted_tree"],["table","chair"],["barbell","floor_lamp"],["car"],["wheelbarrow"],["tractor"],[]]
	var seen: Array = [];var total := 0
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate();scene.set_meta("test_mode",true);root.add_child(scene)
	scene.set_physics_process(false)
	for stage in range(Data.STAGE_CONFIGS.size()):
		var config: Dictionary = Data.STAGE_CONFIGS[stage]
		var introduced: Array = [];var objects: Array = []
		check(config.target_types.size() <= 2,"No mission combines more than two objectives: M%d" % (stage+1))
		for i in range(config.target_types.size()):
			var data: Dictionary = Data.RECOVERY_OBJECTS[config.target_types[i]]
			var profile := Difficulty.profile(data,float(config.target_masses[i]))
			var first := not seen.has(data.id)
			if first: introduced.append(data.id);seen.append(data.id)
			if stage < 4: check(profile.difficulty <= 2 and profile.durability != "취약","First four missions teach controls with forgiving objects: M%d" % (stage+1))
			if first and profile.durability == "취약": check(stage >= 4,"Fragile objectives wait until basic transport is learned: "+data.id)
			if first and profile.center_kind == "upper": check(config.available_beams.has(6),"First upper-heavy objective can use slowdown: "+data.id)
			if first and profile.center_kind == "left": check(stage >= 12 and config.available_beams.has(7),"Opposite eccentric load follows antigravity instruction: "+data.id)
			if first and float(config.target_masses[i]) >= 5.0: check(config.available_beams.has(7),"Heavy introductory load has access to antigravity: "+data.id)
			objects.append({"id":data.id,"type":config.target_types[i],"name":data.name,"mass":config.target_masses[i],"durability":profile.durability,"center":profile.center_label,"difficulty":profile.difficulty,"first":first})
			total += 1
		check(introduced == expected_first[stage],"Authored introduction order: M%d" % (stage+1))
		scene._start_recovery_practice(stage);scene.set_physics_process(false)
		for frame in range(120): await physics_frame
		check(scene.target_states.all(func(target):return is_equal_approx(target.health,target.max_health)),"Unforced two-second settling preserves object condition: M%d" % (stage+1))
		rows.append({"stage":stage+1,"id":config.id,"title":config.title,"objects":objects,"first":introduced,"fuel":config.fuel,"reward_value":config.reward_value,"first_clear_bonus":config.first_clear_bonus})
	check(seen.size() == 20 and Data.EarthObjects.OBJECTS.all(func(data):return seen.has(data.id)),"All twenty Earth objects occur in the main campaign")
	check(total == 27 and rows[14].first.is_empty(),"Twenty introductions and seven familiar returns; final mission consolidates learned items")
	check(rows[5].first.size() == 2 and rows[7].first.size() == 2 and rows[9].first.size() == 2,"Paired shape and durability contrasts occur after basic controls")
	scene.queue_free();await process_frame
	FileAccess.open(output+"/campaign_earth_manifest.json",FileAccess.WRITE).store_string(JSON.stringify({"stages":rows,"unique":seen.size(),"total":total},"\t"))
	FileAccess.open(output+"/campaign_earth_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("CAMPAIGN_EARTH_CHECKS: ","PASS" if failures == 0 else "FAIL"," checks=",checks.size())
	quit(0 if failures == 0 else 1)
