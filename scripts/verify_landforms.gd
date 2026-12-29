extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Ground := preload("res://scripts/recovery/recovery_ground.gd")
const Landforms := preload("res://scripts/recovery/recovery_landforms.gd")
const Obstacles := preload("res://scripts/recovery/recovery_obstacles.gd")
const Props := preload("res://scripts/recovery/recovery_field_props.gd")
const Prop := preload("res://scripts/recovery/recovery_field_prop.gd")

var checks := 0
var failures := 0
var samples := 0
var ground := Ground.new()
var blockers := Obstacles.new()


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func run() -> void:
	ground.setup(1440,1000)
	root.add_child(ground)
	var profiles := {}
	for i in 16:
		var stage: Dictionary = Data.STAGE_CONFIGS[i] if i < 15 else {"training":true}
		ground.rebuild(stage,Color.WHITE)
		var line := ground.contour
		profiles[str(line)] = true
		blockers.configure(stage.get("obstacles",[]),line)
		await physics_frame
		await physics_frame
		check(line[0].x == 0 and line[-1].x == 1440 and line.size() > 2,"Full width %d" % (i+1))
		for j in range(1,line.size()):
			var a := line[j-1]
			var b := line[j]
			check(a.x <= b.x and a != b,"Ordered edge %d/%d" % [i+1,j])
			for t in [0.17,0.5,0.83]:
				probe(a.lerp(b,t),a.direction_to(b).orthogonal(),i+1)
		if i < 15:
			var pivot := Vector2(stage.anchor_x,Data.UFO_Y)+Data.EMITTER_PIVOT_OFFSET
			for j in stage.target_types.size():
				var p: Vector2 = stage.target_spawns[j]
				var size: Vector2 = Data.RECOVERY_OBJECTS[stage.target_types[j]].size
				var dir := Vector2.from_angle(stage.target_angles[j]).abs()
				var half := (dir*size.x + Vector2(dir.y,dir.x)*size.y)*0.5
				check(Landforms.floor_y(line,p.x-half.x,p.x+half.x) >= p.y+half.y-0.01,"Spawn clear M%d / %d" % [i+1,j])
				check(blockers.is_clear(pivot,p),"Unblocked initial aim M%d / %d" % [i+1,j])
			var props := Props.new()
			props.rebuild(stage,1000,1440)
			check(props.get_child_count() == stage.get("props",[]).size(),"All props M%d" % (i+1))
			for prop: Prop in props.get_children():
				var half: Vector2 = Prop.ITEMS[prop.kind].size*0.5
				var y := Landforms.flat_slot(line,prop.position.x-half.x,prop.position.x+half.x,1000)
				check(is_equal_approx(y,prop.position.y+half.y+1.0),"Level prop support M%d / %s" % [i+1,prop.kind])
			props.free()
	check(profiles.size() == 16,"Distinct landforms")
	await roll_downhill()
	ground.rebuild({"region":0,"sandbox_features":{"terrain":false}},Color.WHITE)
	await physics_frame
	await physics_frame
	var hit := ground.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(Vector2(115,600),Vector2(115,1040)))
	check(ground.contour.is_empty() and hit.position.y == 1000,"Disabling terrain restores flat ground")
	ground.queue_free()
	await process_frame
	print("LANDFORMS: ", "PASS" if failures == 0 else "FAIL", " checks=",checks," samples=",samples)
	quit(0 if failures == 0 else 1)


func probe(p: Vector2, normal: Vector2, mission: int) -> void:
	var start := p+normal*3.0
	var end := p-normal*3.0
	var query := PhysicsRayQueryParameters2D.create(start,end)
	var hit := ground.get_world_2d().direct_space_state.intersect_ray(query)
	var ray := blockers.first_block(start,end)
	var label := "M%d %s" % [mission,p]
	check(not hit.is_empty() and hit.position.distance_to(p) < 0.1,"Physics " + label)
	check(ray.get("surface",false) and ray.position.distance_to(p) < 0.1,"Beam " + label)
	samples += 1


func roll_downhill() -> void:
	ground.rebuild(Data.STAGE_CONFIGS[0],Color.WHITE)
	var wheel := Prop.new()
	wheel.setup("wheel",Vector2(144,810))
	root.add_child(wheel)
	wheel.freeze = false
	for tick in 56: await physics_frame
	check(wheel.position.x > 195 and wheel.position.y < 1000 and wheel.angular_velocity > 0,"Wheel rolls off valley slope")
	wheel.queue_free()
	await process_frame
