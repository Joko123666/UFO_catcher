extends SceneTree

const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
var output := "res://build/equipment_utility_verification"
var scene: Node
var checks: Array = []
var failures := 0
var measurements: Dictionary = {"ship":[],"beams":[],"fields":[],"ranks":[]}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok: failures += 1; push_error(label)

func configure(levels: Dictionary) -> void:
	scene.progress_tracker.upgrades.levels = levels.duplicate()
	scene._start_recovery_practice(0)
	scene.set_physics_process(false)
	for state in scene.target_states: state.body.freeze = true

func run() -> void:
	scene = load("res://scenes/recovery_prototype.tscn").instantiate()
	scene.set_meta("test_mode",true); scene.mission_briefing_enabled = false
	root.add_child(scene); scene.set_physics_process(false)
	for rank in range(6):
		configure({"ship_speed":rank,"ship_fuel":rank,"ship_hull":rank,"ship_efficiency":rank})
		var model = scene.beam_loadout.upgrades
		check(is_equal_approx(scene.stage_flow.steer_multiplier,model.ship_speed()),"Installed route speed reaches stage flow rank %d" % rank)
		check(is_equal_approx(scene.fuel,model.fuel_capacity(float(Data.STAGE_CONFIGS[0].fuel))) and is_equal_approx(scene.ufo_hull,model.max_hull()),"Installed tank and hull reach live resources rank %d" % rank)
		var initial_hull: float = scene.ufo_hull
		scene.resource_state.damage_hull(20)
		check(is_equal_approx(initial_hull-scene.ufo_hull,20),"Hull adds capacity without reducing incoming damage rank %d" % rank)
		for phase in [0, 2]:
			scene.stage_flow.enter_phase(phase)
			var flight = scene.stage_flow.flight
			var before: float = scene.fuel
			if phase == 0: scene.stage_flow.update_entry(0.1, Vector2.RIGHT)
			else: scene.stage_flow.update_escape(0.1, Vector2.RIGHT)
			var displacement: float = flight.position.x - flight.launch_position.x
			var cost: float = (before-scene.fuel)/model.global_fuel()
			var rate := Data.ENTRY_FUEL_PER_SEC if phase == 0 else Data.ESCAPE_FUEL_PER_SEC
			check(is_equal_approx(displacement, 36.0 * model.ship_speed()) and is_equal_approx(cost, rate * 0.1), "Route rank changes free flight speed only: %d / %d" % [phase, rank])
			measurements.ship.append({"rank":rank,"phase":phase,"distance_in_0_1s":displacement,"raw_cost":cost,"capacity":scene.resource_state.fuel_capacity,"hull":initial_hull})
	for beam in range(6):
		var previous_effect := 0.0
		var previous_cost := INF
		for rank in [0,1,5]:
			var levels := {"ship_efficiency":rank}
			levels["beam_%d_effect" % beam] = rank
			levels["beam_%d_efficiency" % beam] = rank
			configure(levels)
			var body: RigidBody2D = scene.target_states[0].body
			body.position = Vector2(700,700); body.rotation = 0
			body.gravity_scale = 0; body.linear_damp = 0; body.angular_damp = 0
			# A high-inertia fixture exposes torque acceleration before the shared spin cap.
			if beam in [2,3]: body.inertia = 100000.0
			body.linear_velocity = Vector2.ZERO; body.angular_velocity = 0
			body.set_meta("rotation_support",false); body.freeze = false; body.sleeping = false
			scene.beam_loadout.selected_beam = beam; scene.beam_loadout.power_index = 1
			await physics_frame; await physics_frame
			for tick in range(8):
				scene.beam_executor.apply_effect(beam,0,body.global_position,Vector2.UP,1.0/60.0)
				await physics_frame
			await physics_frame
			var effect: float = absf(body.angular_velocity) if beam in [2,3] else body.linear_velocity.length()
			check(effect > previous_effect,"Paid effect raises actual acceleration beam %d rank %d" % [beam,rank])
			previous_effect = effect
			check(scene.beam_loadout.get_power_max_speed() == 1.0,"Paid effect retains transport/rotation speed limit beam %d rank %d" % [beam,rank])
			body.freeze = true
			var before: float = scene.fuel
			scene.beam_executor.update_fire(.25,true,scene.fuel)
			var spent: float = before-scene.fuel
			check(spent > 0 and spent < previous_cost,"Equipment and global efficiency reach actual fuel debit beam %d rank %d" % [beam,rank])
			previous_cost = spent
			measurements.beams.append({"beam":beam,"rank":rank,"speed_after_8_force_ticks":effect,"fuel_0_25s":spent})
			scene.beam_executor.stop()
	for kind in [6,7]:
		var previous_braking := INF
		var previous_gravity := INF
		var previous_cost := INF
		for rank in [0,1,5]:
			var levels := {"ship_efficiency":rank}
			levels["beam_%d_effect" % kind] = rank
			levels["beam_%d_efficiency" % kind] = rank
			configure(levels)
			var body: RigidBody2D = scene.target_states[0].body
			body.position = Vector2(700,650); body.freeze = false
			body.linear_velocity = Vector2(120,-120); body.angular_velocity = 3
			var before: float = scene.fuel
			check(scene.field_controller.deploy(kind,body.position,scene.fuel),"Actual upgraded field placement %d rank %d" % [kind,rank])
			var field = scene.field_controller.fields[kind]
			var cost: float = before-scene.fuel
			check(cost > 0 and cost < previous_cost,"Field efficiency reaches one-time fuel debit %d rank %d" % [kind,rank])
			previous_cost = cost
			if kind == 6:
				scene.field_controller.apply_slow(.1)
				check(absf(body.linear_velocity.x) < previous_braking and body.linear_velocity.y == -120 and body.angular_velocity < 3,"Field effect improves drift/spin braking and preserves upward motion rank %d" % rank)
				previous_braking = absf(body.linear_velocity.x)
			else:
				var gravity: float = scene.field_controller.get_gravity_multiplier(body.position,.1)
				check(gravity < previous_gravity and body.linear_velocity == Vector2(120,-120) and body.angular_velocity == 3,"Antigravity strengthens gravity reduction without stopping current motion rank %d" % rank)
				previous_gravity = gravity
			measurements.fields.append({"kind":kind,"rank":rank,"radius":field.radius,"duration":field.duration,"cost":cost,"vx_after":body.linear_velocity.x,"spin_after":body.angular_velocity,"gravity_multiplier":scene.field_controller.get_gravity_multiplier(body.position,.1)})
	# Export resolved coefficients for every catalog item/rank, including field-specific parameters.
	for item in Model.catalog():
		for rank in range(6):
			var model := Model.new(); model.levels[item.id] = rank
			var beam: int = int(item.id.split("_")[1]) if item.id.begins_with("beam_") else -1
			measurements.ranks.append({"id":item.id,"rank":rank,"effect":model.effect(beam) if beam>=0 else 1,"fuel_multiplier":model.beam_fuel(beam) if beam>=0 else model.global_fuel(),"field":model.field_config(beam) if beam in [6,7] else {},"ship_speed":model.ship_speed(),"fuel_capacity":model.fuel_capacity(100),"hull":model.max_hull()})
	var route: Dictionary = Model.catalog().filter(func(item):return item.id == "ship_speed")[0]
	check(route.description == "진입·이탈 중 이동 속도" and Model.new().describe(route).contains("진입·이탈 이동 속도"),"Maintenance descriptions match the measured free flight speed")
	scene.queue_free(); await process_frame
	FileAccess.open(output+"/equipment_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"measurements":measurements},"\t"))
	print("EQUIPMENT_UTILITY_CHECKS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
