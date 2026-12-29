extends SceneTree

const Flow := preload("res://scripts/recovery/recovery_tutorial_flow.gd")
const PolicyV1 := preload("res://scripts/verify_human_policy.gd")
const PolicyV2 := preload("res://scripts/verify_human_policy_v2.gd")
const Vision := preload("res://scripts/verify_human_vision.gd")
var checks: Array = []
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func record(label: String, value: Variant, expected: Variant = true) -> void:
	checks.append({"case": label, "result": value, "expected": expected, "passed": value == expected})
	if value != expected:
		failures += 1
		push_error(label)

func run() -> void:
	var scene: Node = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode", true); scene.mission_briefing_enabled = false
	root.add_child(scene)
	scene._start_recovery_practice(0)
	scene.set_physics_process(false)
	scene.target.freeze = true
	var state = scene.target_states[0]
	# Controlled fixtures isolate completion predicates; not human play results.
	var flow := Flow.new()
	flow.enter_phase(0, 1)
	flow.update_progress(0.3, 0, 0, state)
	record("force hits do not complete observation", flow.step == 0)
	state.observed = true
	flow.update_progress(0.016, 0, -1, state)
	record("actual scan completes observation", flow.step == 1)
	flow.update_progress(0.3,0,1,state)
	state.body.position.y-=24
	flow.update_progress(0.3,0,1,state)
	record("early lift earns independent credit without replacing clockwise",flow.step==1 and flow.completed[3])
	flow.update_progress(0.05,0,3,state)
	state.body.rotation=deg_to_rad(6)
	flow.update_progress(0.2,0,3,state)
	record("actual clockwise motion advances the lesson",flow.step==2)
	flow.update_progress(0.05,0,2,state)
	state.body.rotation=0
	flow.update_progress(0.2,0,2,state)
	record("guidance skips the already completed early lift",flow.step==4)
	verify_orders(state)
	verify_contact_guards(state)
	state.body.position = Vector2(1356, 972)
	scene.ufo.position.x = 648.0
	var hits := 0
	for tick in range(577):
		scene.beam_loadout.angle = -72.0 + tick * 0.25
		if scene.beam_executor.get_aim_preview().index >= 0: hits += 1
	record("snapshot wall position: hit angles among 577 samples", hits, 0)
	state.body.position = Vector2(900, 800)
	for tick in range(577):
		scene.beam_loadout.angle = -72.0 + tick * 0.25
		if scene.beam_executor.get_aim_preview().index >= 0: hits += 1
	record("reachable control adds valid hit angles", hits > 0)
	var output := preload("res://scripts/verify_output.gd").directory("res://build/stage_rebuild_verification")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var file := FileAccess.open(output.path_join("tutorial_predicates.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(checks, "\t"))
	for item in checks: print(JSON.stringify(item))
	flow.free()
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)

func permutations(prefix: Array, remaining: Array) -> Array:
	if remaining.is_empty(): return [prefix]
	var result: Array=[]
	for item in remaining:
		var rest:=remaining.duplicate();rest.erase(item)
		result.append_array(permutations(prefix+[item],rest))
	return result

func perform(flow: Node, state: RefCounted, lesson: int) -> void:
	if lesson==0:
		state.observed=true;flow.update_progress(0.05,0,-1,state);return
	var beam: int=[-1,3,2,1][lesson]
	flow.update_progress(0.05,0,beam,state)
	if lesson==3: state.body.position.y-=24
	else: state.body.rotation+=deg_to_rad(6 if lesson==1 else -6)
	flow.update_progress(0.25,0,beam,state)

func verify_orders(state: RefCounted) -> void:
	for order in permutations([], [0,1,2,3]):
		var flow:=Flow.new();flow.enter_phase(0,1)
		state.observed=false;state.body.position=Vector2(550,900);state.body.rotation=0
		var expected: Array[bool]=[false,false,false,false,false]
		for lesson in order:
			perform(flow,state,lesson);expected[lesson]=true
			record("actual credit in order %s after %d" % [str(order),lesson],flow.completed==expected)
			record("next unfinished prompt in order %s after %d" % [str(order),lesson],flow.step==expected.find(false))
		flow.free()

func verify_contact_guards(state: RefCounted) -> void:
	var flow:=Flow.new();flow.enter_phase(0,1);state.observed=false
	state.body.position.y-=100;state.body.rotation=0.5
	flow.update_progress(1,0,-1,state)
	record("passive motion earns no beam lesson",flow.completed==[false,false,false,false,false])
	flow.update_progress(0.3,0,1,state)
	record("previous rise is not credited on first lift contact",not flow.completed[3])
	state.body.position.y-=24;flow.update_progress(0.3,0,0,state)
	record("screen-up cannot replace local-up training",not flow.completed[3])
	flow.update_progress(0.02,0,3,state);state.body.rotation+=0.2;flow.update_progress(0.02,0,3,state)
	record("short rotation contact does not qualify",not flow.completed[1])
	flow.update_progress(0.2,0,-1,state);flow.update_progress(0.2,0,3,state)
	record("missed contact resets pose and hold",not flow.completed[1])
	state.body.rotation-=0.3;flow.update_progress(0.2,0,3,state)
	record("wrong rotation direction earns neither turn",not flow.completed[1] and not flow.completed[2])
	flow.update_progress(0.02,0,1,state);state.body.position.y-=24;flow.update_progress(0.02,0,1,state)
	record("short lift contact does not qualify",not flow.completed[3])
	var other_body:=RigidBody2D.new()
	var other:=preload("res://scripts/recovery/recovery_target_state.gd").new(other_body,1,100)
	flow.update_progress(0.3,0,1,other)
	record("changing target cannot inherit lift displacement",not flow.completed[3])
	other_body.position.y-=24;flow.update_progress(0.1,0,1,other)
	record("new target actual lift qualifies",flow.completed[3])
	flow.reset_for_stage(0);flow.enter_phase(0,1)
	state.body.rotation=deg_to_rad(179);flow.update_progress(0.05,0,3,state)
	state.body.rotation=deg_to_rad(-175);flow.update_progress(0.1,0,3,state)
	record("clockwise crossing angle wrap qualifies",flow.completed[1])
	flow.resume_lessons([true,false,true,true,true])
	record("resume preserves independent credits and selects only missing lesson",flow.completed==[true,false,true,true,true] and flow.step==1 and flow.hit_hold==0)
	flow.update_progress(0.3,0,3,state)
	record("resume cannot inherit an old turn",not flow.completed[1])
	state.body.rotation+=deg_to_rad(6);flow.update_progress(0.2,0,3,state)
	record("remaining practice completes without repeating credited lessons",flow.missing_lessons().is_empty())
	flow.reset_for_stage(0)
	record("restart clears credits and contact samples",flow.completed==[false,false,false,false,false] and flow.active_hit_beam==-1 and flow.step==0)
	flow.enter_phase(0,0);perform(flow,state,1)
	record("waiting entry cannot earn a beam lesson",not flow.completed[1])
	flow.reset_for_stage(1);flow.enter_phase(1,1);perform(flow,state,1)
	record("later missions do not write tutorial credits",not flow.completed[1])
	other_body.free();flow.free()
