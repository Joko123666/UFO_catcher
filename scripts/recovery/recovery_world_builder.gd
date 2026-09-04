extends RefCounted

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryVisuals := preload("res://scripts/recovery/recovery_visuals.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")


static func build_base_world(
	parent: Node2D,
	screen_size: Vector2,
	play_size: Vector2,
	ground_y: float,
	ufo_y: float,
	textures: Dictionary
) -> Dictionary:
	var background := Sprite2D.new()
	background.name = "RecoveryBackground"
	background.texture = textures.get("background")
	background.centered = false
	if background.texture != null:
		background.scale = Vector2(
			play_size.x / background.texture.get_width(),
			play_size.y / background.texture.get_height()
		)
	background.z_index = -100
	parent.add_child(background)

	RecoveryVisuals.create_static_box(
		parent,
		"Ground",
		Vector2(play_size.x * 0.5, ground_y + 38.0),
		Vector2(play_size.x, 76.0),
		Color.TRANSPARENT
	)
	RecoveryVisuals.create_static_box(
		parent,
		"LeftWall",
		Vector2(-24.0, screen_size.y * 0.5),
		Vector2(48.0, screen_size.y),
		Color.TRANSPARENT
	)
	RecoveryVisuals.create_static_box(
		parent,
		"RightWall",
		Vector2(play_size.x + 24.0, screen_size.y * 0.5),
		Vector2(48.0, screen_size.y),
		Color.TRANSPARENT
	)

	var ufo := Node2D.new()
	ufo.name = "UFO"
	ufo.global_position = Vector2(play_size.x * 0.5, ufo_y)
	ufo.z_index = 10
	parent.add_child(ufo)
	RecoveryVisuals.add_sprite(ufo, textures.get("ufo"), RecoveryData.UFO_VISIBLE_SIZE, Vector2.ZERO)

	var emitter_pivot := Node2D.new()
	emitter_pivot.name = "BeamEmitterPivot"
	emitter_pivot.position = RecoveryData.EMITTER_PIVOT_OFFSET
	emitter_pivot.visible = true
	ufo.add_child(emitter_pivot)
	RecoveryVisuals.add_sprite(
		emitter_pivot,
		textures.get("beam_emitter"),
		RecoveryData.EMITTER_VISIBLE_SIZE,
		RecoveryData.EMITTER_SPRITE_OFFSET
	)

	return {
		"background": background,
		"ufo": ufo,
		"beam_emitter_pivot": emitter_pivot,
	}


static func rebuild_stage_world(
	parent: Node2D,
	stage: Dictionary,
	textures: Dictionary,
	target_collision_callback: Callable
) -> Dictionary:
	clear_stage_world(parent)

	for rock in stage.get("rocks", []):
		_create_rock(parent, rock["pos"], rock["size"], textures.get("rock"))
	for spike in stage.get("spikes", []):
		_create_spike(parent, spike["pos"], spike["size"], textures.get("spike"))

	var wind_areas: Array[Area2D] = []
	for wind in stage.get("winds", []):
		wind_areas.append(_create_wind_fan(
			parent,
			wind["pos"],
			wind["size"],
			wind["force"],
			textures.get("wind_fan")
		))

	var target_states: Array = []
	var stage_target_types: Array = stage.get("target_types", [])
	var stage_spawns: Array = stage.get("target_spawns", [])
	var target_textures: Array = textures.get("targets", [])
	for i in range(mini(stage_target_types.size(), stage_spawns.size())):
		var type_index := int(stage_target_types[i])
		var target_texture: Texture2D = null
		if type_index >= 0 and type_index < target_textures.size():
			target_texture = target_textures[type_index]
		var target_body := _create_target_body(
			parent,
			i,
			type_index,
			stage_spawns[i],
			target_texture,
			target_collision_callback
		)
		var max_health := float(RecoveryData.RECOVERY_OBJECTS[type_index]["health"])
		target_states.append(RecoveryTargetState.new(target_body, type_index, max_health))

	return {
		"target_states": target_states,
		"wind_areas": wind_areas,
	}


static func clear_stage_world(parent: Node) -> void:
	for node in parent.get_children():
		if node.is_in_group("stage_dynamic") and is_instance_valid(node):
			node.queue_free()


static func _create_target_body(
	parent: Node2D,
	index: int,
	type_index: int,
	spawn_position: Vector2,
	texture: Texture2D,
	target_collision_callback: Callable
) -> RigidBody2D:
	var data: Dictionary = RecoveryData.RECOVERY_OBJECTS[type_index]
	var target_body := RigidBody2D.new()
	target_body.name = data["name"]
	target_body.process_mode = Node.PROCESS_MODE_PAUSABLE
	target_body.add_to_group("stage_dynamic")
	target_body.global_position = spawn_position
	target_body.z_index = 5
	target_body.mass = float(data["mass"])
	target_body.gravity_scale = 1.0
	target_body.linear_damp = 0.25
	target_body.angular_damp = 0.58
	target_body.contact_monitor = true
	target_body.max_contacts_reported = 8
	target_body.set_meta("target_index", index)
	if target_collision_callback.is_valid():
		target_body.body_entered.connect(target_collision_callback.bind(target_body))
	parent.add_child(target_body)

	var collision_shape := CollisionShape2D.new()
	var size: Vector2 = data["size"]
	if data["shape"] == "box":
		var rectangle := RectangleShape2D.new()
		rectangle.size = size
		collision_shape.shape = rectangle
	else:
		var capsule := CapsuleShape2D.new()
		capsule.radius = size.x * 0.5
		capsule.height = size.y
		collision_shape.shape = capsule
	target_body.add_child(collision_shape)
	RecoveryVisuals.add_sprite(target_body, texture, size * 1.45)
	return target_body


static func _create_rock(parent: Node2D, pos: Vector2, size: Vector2, texture: Texture2D) -> void:
	var rock := RecoveryVisuals.create_static_box(parent, "Rock", pos, size, Color(0.38, 0.38, 0.35))
	rock.add_to_group("stage_dynamic")
	rock.add_to_group("hazard")
	rock.set_meta("damage_multiplier", 1.0)
	RecoveryVisuals.add_sprite(rock, texture, size * 1.45)


static func _create_spike(parent: Node2D, pos: Vector2, size: Vector2, texture: Texture2D) -> void:
	var spike := RecoveryVisuals.create_static_box(parent, "Spike", pos, size, Color(0.52, 0.16, 0.2))
	spike.add_to_group("stage_dynamic")
	spike.add_to_group("hazard")
	spike.set_meta("damage_multiplier", 2.5)
	RecoveryVisuals.add_sprite(spike, texture, size * 1.42)


static func _create_wind_fan(
	parent: Node2D,
	pos: Vector2,
	size: Vector2,
	force: Vector2,
	texture: Texture2D
) -> Area2D:
	var area := Area2D.new()
	area.name = "WindFan"
	area.add_to_group("stage_dynamic")
	area.global_position = pos
	area.monitoring = true
	area.z_index = 2
	area.set_meta("force", force)
	parent.add_child(area)
	var collision_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collision_shape.shape = rectangle
	area.add_child(collision_shape)
	RecoveryVisuals.add_sprite(area, texture, size)
	var arrow := Line2D.new()
	arrow.width = 5.0
	arrow.default_color = Color(0.45, 0.85, 1.0, 0.68)
	arrow.add_point(Vector2(-54.0, 18.0))
	arrow.add_point(Vector2(42.0, -10.0))
	arrow.add_point(Vector2(24.0, -27.0))
	arrow.add_point(Vector2(42.0, -10.0))
	arrow.add_point(Vector2(18.0, -2.0))
	area.add_child(arrow)
	return area
