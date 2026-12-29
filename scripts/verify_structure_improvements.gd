extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Campaign := preload("res://scripts/recovery/recovery_campaign.gd")
const Upgrades := preload("res://scripts/recovery/recovery_upgrades.gd")
const Catalog := preload("res://scripts/recovery/recovery_upgrade_catalog.gd")
const Progression := preload("res://scripts/recovery/recovery_equipment_progression.gd")
var output := "res://build/structure_improvement_20261018/checks"
var baseline_path := "res://scripts/test_data/structure_contract_v1.json"
var checks: Array = []
var failures := 0
var scene: Node

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		if arg.begins_with("--baseline="): baseline_path = arg.trim_prefix("--baseline=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed": ok, "check": label})
	if not ok: failures += 1; push_error(label)

func equivalent(left: Variant, right: Variant) -> bool:
	# JSON numbers are floats; compare numeric values without weakening other types.
	if (left is int or left is float) and (right is int or right is float): return left == right
	if left is Array and right is Array:
		if left.size() != right.size(): return false
		for index in range(left.size()):
			if not equivalent(left[index], right[index]): return false
		return true
	if left is Dictionary and right is Dictionary:
		if left.size() != right.size(): return false
		for key in left:
			if not right.has(key) or not equivalent(left[key], right[key]): return false
		return true
	return typeof(left) == typeof(right) and left == right

func expected_stage_contract(serialized: String) -> Dictionary:
	# Preserve the pre-refactor fixture and list the level changes explicitly.
	var stage: Dictionary = str_to_var(serialized)
	match stage.id:
		"ranch", "resort":
			stage["turntable"] = true
			stage["approach_brake"] = {"margin":145.0,"depth":320.0,"strength":8.0,"max_acceleration":1800.0}
			if stage.id == "ranch":
				stage.target_angles = [PI*13.5/180.0]
				stage.briefing_hint = "F 조준 · {ccw} 반시계 · Space 짧게"
				stage["briefing_followup"] = "뚜껑이 위로 향하면 {up} · Space"
			else:
				stage.target_angles = [PI*-11.0/180.0]
				stage.briefing_hint = "세탁기 윗면을 수평으로"
				stage["briefing_followup"] = "짧게 회전 → {up} 위로"
		"horizontal_intro":
			stage.mission = "상자는 우로 · 표지판은 좌로"
			stage.briefing_hint = "먼저 상자를 오른쪽으로"
			stage["briefing_followup"] = "{right} 우로 · Space 짧게 → {up} 위로"
			stage.obstacles = [
				{"pos":Vector2(480,812),"size":Vector2(340,376),"label":"운반대","damage_scale":0.0,"loading_dock":true},
				{"pos":Vector2(638,589),"size":Vector2(24,70),"label":"완충 난간","damage_scale":0.0,"dock_rail":true}
			]
			stage["briefing_tools"] = [4,5]
		"screen_lift_intro":
			stage.briefing_hint = "기울어도 {lift} 상승은 수직"
			stage["briefing_followup"] = "곧게 선 가스통은 {up} 위로"
			stage.target_types = [12,0]; stage.target_masses = [2.4,1.2]
			stage.target_spawns = [Vector2(574,758.4),Vector2(820,948)]
			stage.target_angles = [PI*30.0/180.0,0.0]
		"relay":
			stage.briefing_hint = "약한 바람 · 먼저 {lift} 상승"
			stage["briefing_followup"] = "안정되면 감속장 생략"
			stage["wind_transfer_guidance"] = true
			stage.winds[0].force = Vector2(300,-20)
		"anti_intro":
			stage.summary = "반중력으로 자동차 기울기 줄이기"
			stage.mission = "경사대에서 반중력장 설치 후 상승"
			stage.briefing_hint = "기울기 완화 · {anti} → Space 한 번"
			stage["briefing_followup"] = "{lift} 상승 · Space 유지"
			stage.obstacles[0].pos = Vector2(550,600)
			stage.target_types = [15,0]; stage.target_masses = [5.0,1.2]
			stage.target_spawns = [Vector2(584,541.1),Vector2(820,948)]
			stage.target_angles = [PI*30.0/180.0,0.0]
	# Explicit Earth-object substitution contract; economy, progression, terrain,
	# forces and all other fields are still compared to the frozen fixture.
	var earth := {
		"tutorial":[[28],[Vector2(550,916)]],
		"ranch":[[16],[Vector2(530,865)]],
		"resort":[[19],[Vector2(580,865)]],
		"horizontal_intro":[[28,23],[Vector2(388,588),Vector2(935,950)]],
		"horizontal_wind":[[29,32],[Vector2(460,942),Vector2(820,926)]],
		"transport_combo":[[17,20],[Vector2(460,932),Vector2(820,908)]],
		"screen_lift_intro":[[19,21],[Vector2(574,758.4),Vector2(820,856)]],
		"screen_lift_practice":[[22,18],[Vector2(520,930),Vector2(1040,932)]],
		"observatory":[[27,33],[Vector2(364,548),Vector2(752,546)]],
		"slow_intro":[[25,24],[Vector2(820,940),Vector2(550,896)]],
		"relay":[[26,34],[Vector2(520,892),Vector2(820,930)]],
		"anti_intro":[[31,16],[Vector2(584,541.1),Vector2(820,864)]],
		"anti_practice":[[35,28],[Vector2(424,536),Vector2(830,884)]],
		"anti_combo":[[29,30],[Vector2(520,942),Vector2(1040,548)]],
		"anti_advanced":[[27,31],[Vector2(346,914.8),Vector2(1040,912.3)]],
	}
	stage.target_types = earth[stage.id][0]
	stage.target_spawns = earth[stage.id][1]
	match stage.id:
		"horizontal_intro": stage.summary = "상자·표지판으로 좌우 운반"
		"transport_combo":
			stage.summary = "허수아비·건초의 형태와 바람"
			stage.briefing_hint = "허수아비는 세워서 · 바람 전에 높이 확보"
			stage.target_angles = [0.0,0.0]
		"screen_lift_practice":
			stage.summary = "벤치 회수 후 차단판 우회"
			stage.briefing_hint = "벤치 회수 후 금고 운반"
			stage["briefing_followup"] = "차단판 아래서 {left} 좌로 → {lift} 상승"
			stage["briefing_target"] = 1
			stage.target_masses = [1.8,2.4]
			stage.target_angles = [0.0,0.0]
		"observatory":
			stage.mission = "동상은 우로 · 화분은 좌로"
			stage.briefing_hint = "동상 · {right} 우로 → {lift} 수직 상승"
			stage["briefing_followup"] = "팔·가지 끝까지 회수구 안에"
			stage.target_angles = [PI/8,0.0]
			stage.obstacles.push_front({"pos":Vector2(334,621),"size":Vector2(190,20),"rotation":PI/8,"label":"동상 받침","damage_scale":0.0})
			stage.obstacles.insert(1,{"pos":Vector2(752,624),"size":Vector2(138,20),"label":"화분 받침","damage_scale":0.0})
		"slow_intro":
			stage.winds[0].force = Vector2(520,-20)
			stage.winds[0].pos = Vector2(820,720)
			stage["field_planning"] = true
			stage.obstacles.append({"pos":Vector2(445,940),"size":Vector2(30,108),"label":"완충 난간","damage_scale":0})
			stage.summary = "식탁은 횡풍 대비 · 의자는 바로 상승"
			stage.mission = "식탁을 올리기 전 횡풍 입구에 감속장 설치"
			stage.briefing_hint = "식탁 · {slow} → Space 한 번"
			stage["briefing_followup"] = "감속장 설치 후 {lift} 상승"
			stage.hazard_hint = "식탁 위 횡풍"
			stage.target_masses = [3.2,1.8]
			stage.target_angles = [0.0,0.0]
		"relay": stage.summary = "튼튼한 바벨·취약한 스탠드 구별"
		"anti_combo":
			stage.summary = "젖소와 트랙터의 운반 경로 비교"
			stage.mission = "횡풍에는 감속장 · 기울어져 낙하하면 반중력장"
			stage.briefing_hint = "젖소 · 횡풍 전에 감속장"
			stage["briefing_followup"] = "트랙터 · 바람 위로 {left} 좌로"
			stage.target_angles = [0.0,0.0]
			stage.obstacles[0].pos = Vector2(1040,350)
			stage.obstacles.append({"pos":Vector2(1040,615),"size":Vector2(198,20),"label":"트랙터 받침","damage_scale":0.0})
			stage.winds = [{"pos":Vector2(540,720),"size":Vector2(260,185),"force":Vector2(860,-20),"damage_per_second":0.0}]
		"anti_advanced":
			stage["central_lift_guidance"] = true
			stage.summary = "양쪽 차단판 사이로 동상과 자동차 회수"
			stage.briefing_hint = "동상은 우로 · 자동차는 좌로 · 중앙에서 상승"
			stage.obstacles.append({"pos":Vector2(330,550),"size":Vector2(128,28),"label":"차단판","damage_scale":0.35,"blocks_beam":true})
	if stage.id == "anti_practice":
		stage.title = "스테이지 13 - 편중 화물 회수"
		stage.mission = "반중력장 안에서 손수레를 우로"
		stage.briefing_hint = "손수레 · {anti} 반중력으로 기울기 완화"
		stage["briefing_followup"] = "{right} 우로 → {lift} 상승"
		stage.target_angles = [deg_to_rad(30.0),0.0]
		stage.obstacles = [{"pos":Vector2(406,593),"size":Vector2(166,20),"rotation":deg_to_rad(24.0),"label":"하역 경사대","damage_scale":0.0}]
	# Repeat rates, salvage quotes and the introductory six payouts are unchanged.
	var late_bonuses := {
		"screen_lift_intro":210, "screen_lift_practice":150, "observatory":100,
		"slow_intro":200, "relay":110, "anti_intro":200, "anti_practice":100,
		"anti_combo":140, "anti_advanced":160,
	}
	if late_bonuses.has(stage.id): stage.first_clear_bonus = late_bonuses[stage.id]
	if stage.id in ["tutorial","ranch","resort","horizontal_intro","horizontal_wind","transport_combo"]: stage.repeat_rate = 0.65
	preload("res://scripts/test_data/field_contract.gd").apply_to(stage)
	return stage

func settle(frames := 3) -> void:
	for frame in range(frames): await physics_frame

func key(code: Key, pressed := true, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code; event.physical_keycode = code; event.pressed = pressed; event.echo = echo
	Input.parse_input_event(event); Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code); await settle(); key(code, false); await settle()

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output + "/" + name + ".png")

func new_game() -> Node:
	var game: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	game.set_meta("test_mode", true); root.add_child(game)
	return game

func run() -> void:
	var baseline: Variant = JSON.parse_string(FileAccess.get_file_as_string(baseline_path))
	check(baseline is Dictionary, "Pre-refactor behavior contract is available")
	if not baseline is Dictionary: quit(1); return
	check(equivalent(Catalog.PRICES, baseline.prices) and equivalent(Catalog.EFFECT_UNITS, baseline.units), "All prices and effect ranks are unchanged")
	check(Data.STAGE_CONFIGS.size() == baseline.stages.size(), "Campaign length is unchanged")
	for index in range(Data.STAGE_CONFIGS.size()):
		var stage: Dictionary = Data.STAGE_CONFIGS[index].duplicate(true); stage.erase("growth")
		var expected := expected_stage_contract(baseline.stages[index])
		var differences: Array[String] = []
		for key in expected:
			if not stage.has(key) or not equivalent(stage[key], expected[key]):
				differences.append(key)
		for key in stage:
			if not expected.has(key): differences.append("+" + key)
		check(differences.is_empty(), "Stage %s changed [%s]" % [stage.id, ", ".join(differences)])
		check(Upgrades.purchases_after_clear(index) == baseline.recommendations[index], "Purchase recommendation preserved: " + stage.id)
	for beam in range(8): check(Progression.unlock_hint(beam) == baseline.hints[beam], "Unlock hint preserved: %d" % beam)
	for case in baseline.cases:
		var wallet := Upgrades.new(); wallet.claimed_stages.assign(case.completed); wallet.legacy_keys = case.legacy
		if case.legacy: wallet.legacy_beams.assign([0,1,2,3,4,5,6,7]); wallet.retained_caps = {"beam_7_effect":5}
		var caps: Dictionary = {}; var starts: Array = []
		for item in wallet.catalog(): caps[item.id] = wallet.rank_cap(item.id)
		for index in range(Data.STAGE_CONFIGS.size()): starts.append(wallet.can_start_stage(index))
		check(equivalent(wallet.available_beams(), case.beams) and equivalent(caps, case.caps) and equivalent(starts, case.starts),
			"Exact unlock, training and mission access preserved: %s legacy=%s" % [str(case.completed), str(case.legacy)])
	check(Campaign.validate_growth(Catalog.PRICES.keys()).is_empty(), "Campaign growth metadata validates")
	for kind in ["missing", "typo", "recommendation", "duplicate_recommendation", "cap", "duplicate_unlock", "early_training", "beam_type", "hint_type", "duplicate_id"]:
		var stages: Array = Campaign.STAGES.duplicate(true)
		match kind:
			"missing": stages[0].erase("growth")
			"typo": stages[0].growth["unlock"] = [4]
			"recommendation": stages[0].growth.recommended = ["ship_missing"]
			"duplicate_recommendation": stages[0].growth.recommended = ["ship_fuel", "ship_fuel"]
			"cap": stages[2].growth.global_cap = true
			"duplicate_unlock": stages[3].growth.unlocks = [4]
			"early_training": stages[0].growth.trains = [7]
			"beam_type": stages[2].growth.unlocks = [4.0]
			"hint_type": stages[2].growth.unlock_hint = 1
			"duplicate_id": stages[1].id = stages[0].id
		check(not Campaign.validate_growth(Catalog.PRICES.keys(), stages).is_empty(), "Invalid growth authoring is diagnosed: " + kind)
	var reordered: Array = Campaign.STAGES.duplicate(true)
	reordered.push_front(reordered.pop_back())
	check(Campaign.recommendations(reordered)[0] == baseline.recommendations[14], "Recommendations move with stage IDs when the campaign is reordered")
	var copy := Campaign.recommendations(); copy[0].clear()
	var unlocks := Campaign.unlocks(); unlocks.resort.clear()
	var training := Campaign.training(); training[7].clear()
	check(Campaign.recommendations()[0] == baseline.recommendations[0] and Campaign.unlocks().resort == [4,5] and Campaign.training()[7].size() == 4, "Derived rule data cannot mutate the campaign source")

	scene = new_game(); scene._start_recovery_practice(0); await settle()
	var focus := Button.new(); focus.text = "fixture focus"; scene.add_child(focus); focus.grab_focus(); await settle()
	var fuel: float = scene.fuel; var elapsed: float = scene.phase_time
	await tap(KEY_H)
	await shot("help")
	check(is_instance_valid(scene.help_overlay) and scene.screen_flow.is_suspended() and scene.paused and paused, "Keyboard help acquires a shared suspension")
	await settle(18)
	check(scene.fuel == fuel and scene.phase_time == elapsed, "Help freezes physical mission time and fuel")
	check(scene.event_flow.play("first_contact", true), "An event can cover an existing help modal")
	await shot("nested_event")
	scene._close_help()
	check(scene.event_flow.is_active() and scene.paused and paused, "Closing a covered modal cannot resume the visible event")
	await tap(KEY_ESCAPE)
	check(not scene.screen_flow.is_suspended() and not scene.paused and not paused and focus.has_focus() and scene.input_router.observation_enabled, "Nested modal closure restores original focus and observation state")
	scene._set_paused(true); await tap(KEY_H); await tap(KEY_ESCAPE)
	check(scene.paused and paused and not is_instance_valid(scene.help_overlay), "Help over the pause screen restores the paused state")
	scene._set_paused(false); scene._open_help()
	var old_token: int = scene.help_token
	scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene.screen_flow.resume(old_token)
	check(not scene.paused and not paused and not scene.screen_flow.is_suspended() and not is_instance_valid(scene.help_overlay), "Navigation invalidates old suspension tokens and removes the old modal")
	scene._open_upgrades(); scene._open_help(); scene._set_ui_mode(Data.MODE_TITLE)
	check(not is_instance_valid(scene.upgrade_menu) and not is_instance_valid(scene.help_overlay), "Screen transition removes both a menu and its help layer")
	scene._open_test_menu(); var test_layer: Node = scene.test_menu
	scene._set_ui_mode(Data.MODE_TEST_MENU)
	check(scene.test_menu == test_layer, "Staying in the same menu preserves its existing instance")
	scene._open_test_setup(); scene._open_field_lab(); await settle()
	check(not is_instance_valid(scene.test_menu) and not is_instance_valid(scene.sandbox_setup) and is_instance_valid(scene.field_lab), "All test screens use the same lifetime policy")
	scene._set_ui_mode(Data.MODE_STAGE_SELECT)
	scene._open_help(); scene.help_overlay.queue_free(); await settle()
	check(not scene.paused and not paused and not scene.screen_flow.is_suspended() and scene.help_token == 0, "Unexpected layer removal also releases its suspension")
	key(KEY_SPACE); await settle()
	scene._open_help(); await tap(KEY_ESCAPE)
	check(not scene.input_router.is_primary_action_pressed(), "Closing a modal cannot leak held Space into the game")
	key(KEY_SPACE, false); await settle()
	var bottom: int = scene.screen_flow.suspend(&"first")
	var top: int = scene.screen_flow.suspend(&"second")
	scene.screen_flow.set_game_paused(false)
	check(paused and scene.paused, "A modal cannot be resumed by the normal pause toggle")
	scene.screen_flow.resume(bottom); scene.screen_flow.resume(top); scene.screen_flow.resume(top)
	check(not paused and not scene.paused and not scene.screen_flow.is_suspended(), "Out-of-order and repeated closure restores the base state once")
	scene._start_stage(0); await settle()
	await shot("briefing")
	check(is_instance_valid(scene.mission_briefing) and scene.screen_flow.is_suspended(), "Mission briefing uses the shared suspension system")
	scene.queue_free(); await process_frame; await process_frame
	check(not paused, "Removing an owner during briefing cannot leave the tree paused")
	scene = new_game(); scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._open_help(); scene.queue_free()
	await process_frame; await process_frame
	check(not paused, "Removing an owner during help cannot leave the tree paused")
	scene = new_game(); scene._set_ui_mode(Data.MODE_STAGE_SELECT); scene._open_help(); scene.free()
	check(not paused, "Immediate owner disposal avoids callbacks into freed controls")
	FileAccess.open(output + "/structure_checks.json", FileAccess.WRITE).store_string(JSON.stringify({"checks":checks, "failures":failures}, "\t"))
	print("STRUCTURE_CHECKS: ", "PASS" if failures == 0 else "FAIL", " checks=", checks.size())
	quit(0 if failures == 0 else 1)
