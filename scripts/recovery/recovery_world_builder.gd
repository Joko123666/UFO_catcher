extends RefCounted

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryVisuals := preload("res://scripts/recovery/recovery_visuals.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const MassProfile := preload("res://scripts/recovery/recovery_mass_profile.gd")
const CenterMarker := preload("res://scripts/recovery/recovery_center_marker.gd")
const TargetAura := preload("res://scripts/recovery/recovery_target_aura.gd")
const LoadingDock := preload("res://scripts/recovery/recovery_loading_dock.gd")
const TerrainDevice := preload("res://scripts/recovery/recovery_terrain_device.gd")
const Ground := preload("res://scripts/recovery/recovery_ground.gd")
const Airflow := preload("res://scripts/recovery/recovery_airflow.gd")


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

	var ground := Ground.new()
	ground.setup(play_size.x,ground_y)
	parent.add_child(ground)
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
	var hull := RecoveryVisuals.add_sprite(ufo, textures.get("ufo"), RecoveryData.UFO_VISIBLE_SIZE, Vector2.ZERO)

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
		"hull_sprite": hull,
		"beam_emitter_pivot": emitter_pivot,
	}


static func rebuild_stage_world(
	parent: Node2D,
	stage: Dictionary,
	textures: Dictionary,
	target_collision_callback: Callable
) -> Dictionary:
	clear_stage_world(parent)
	var ground := parent.get_node_or_null("Ground") as Ground
	if ground != null:
		ground.rebuild(stage,preload("res://scripts/recovery/recovery_region.gd").edge_for(stage))

	for rock in stage.get("rocks", []):
		_create_rock(parent, rock["pos"], rock["size"], textures.get("rock"))
	for spike in stage.get("spikes", []):
		_create_spike(parent, spike["pos"], spike["size"], textures.get("spike"))
	var mechanisms: Array[Node2D] = []
	for obstacle in stage.get("obstacles", []):
		var device := _create_obstacle(parent, obstacle)
		if device != null:
			mechanisms.append(device)

	var wind_areas: Array[Area2D] = []
	for wind in stage.get("winds", []):
		wind_areas.append(_create_wind_fan(
			parent,
			wind["pos"],
			wind["size"],
			wind["force"],
			null if wind.has("airflow") else textures.get("wind_fan")
		))
		wind_areas.back().set_meta("damage_per_second", wind.get("damage_per_second", 0.8))
		var area: Area2D = wind_areas.back()
		if wind.has("airflow"):
			var flow := Airflow.new()
			flow.setup(area,wind)
			mechanisms.append(flow)
			continue
		var label := Label.new()
		label.position = -wind["size"] * 0.5 + Vector2(4, 4)
		label.size = Vector2(wind["size"].x - 8, 30)
		label.add_theme_font_size_override("font_size", 18)
		var damage := float(wind.get("damage_per_second", 0.8))
		label.text = "바람" if damage <= 0.0 else "위험 바람"
		area.add_child(label)
		var border := Line2D.new()
		var half: Vector2 = wind["size"] * 0.5
		border.points = PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y), -half])
		border.width = 2.0
		border.default_color = Color(1.0, 0.55, 0.3, 0.7) if damage > 0 else Color(0.45, 0.85, 1, 0.5)
		area.add_child(border)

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
		var masses: Array = stage.get("target_masses", [])
		if i < masses.size():
			var mass := clampf(float(masses[i]), 0.6, 8.0)
			var ratio := mass / target_body.mass
			target_body.mass = mass
			if target_body.has_meta("mass_parts"):
				var parts: Array = target_body.get_meta("mass_parts")
				for part in parts:
					part["mass"] = float(part["mass"]) * ratio
				target_body.inertia = MassProfile.calculate(parts)["inertia"]
			elif target_body.inertia > 0.0:
				target_body.inertia *= ratio
		var angles: Array = stage.get("target_angles", [])
		if i < angles.size():
			target_body.rotation = float(angles[i])
		var state := RecoveryTargetState.new(target_body, type_index, max_health)
		if stage.get("turntable", false):
			state.on_turntable = true
			target_body.gravity_scale = 0.0
		target_states.append(state)

	return {
		"target_states": target_states,
		"wind_areas": wind_areas,
		"mechanisms": mechanisms,
	}


static func clear_stage_world(parent: Node) -> void:
	for node in parent.get_children():
		if not node.is_in_group("stage_dynamic") or node.is_queued_for_deletion():
			continue
		# queue_free runs after the frame. Queries for the next mission run now.
		if node is CollisionObject2D:
			node.collision_layer = 0
			node.collision_mask = 0
		node.queue_free()


static func _create_obstacle(parent: Node2D, data: Dictionary) -> TerrainDevice:
	var blocked: bool = data.get("blocks_beam", false)
	var padded := float(data.get("damage_scale", 1.0)) == 0.0
	var color := Color(0.22, 0.55, 0.68) if blocked else (Color(0.28, 0.62, 0.4) if padded else Color(0.48, 0.5, 0.55))
	var body := RecoveryVisuals.create_static_box(parent, "BeamShield" if blocked else "PracticeObstacle", data["pos"], data["size"], color)
	# Padded angled rests preserve the visible initial pose without pinning cargo.
	body.rotation = float(data.get("rotation", 0.0)) if not blocked else 0.0
	# Shields must remain visible when their collision area overlaps wind art.
	body.z_index = 3
	body.add_to_group("stage_dynamic")
	body.set_meta("contact_damage_scale", data.get("damage_scale", 1.0))
	body.set_meta("blocks_beam", blocked)
	if data.get("loading_dock", false) or data.get("dock_rail", false):
		var dock := LoadingDock.new()
		dock.size = data["size"]
		dock.is_rail = data.get("dock_rail", false)
		dock.position = -dock.size * 0.5
		body.add_child(dock)
		return null
	var device := TerrainDevice.new()
	device.setup(body,data)
	if not blocked:
		return device
	var label := Label.new()
	label.text = "차단"
	label.position = Vector2(float(data.size.x) * 0.5 + 8, -float(data.size.y) * 0.5)
	label.size = Vector2(60, 30)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.05))
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(label)
	return device


static func _create_target_body(
	parent: Node2D,
	index: int,
	type_index: int,
	spawn_position: Vector2,
	texture: Texture2D,
	target_collision_callback: Callable
) -> RigidBody2D:
	var data: Dictionary = RecoveryData.RECOVERY_OBJECTS[type_index]
	var target_body := preload("res://scripts/recovery/recovery_cargo_body.gd").new()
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
	target_body.set_meta("rotation_support", bool(data.get("geometry_visual", false)))
	if target_collision_callback.is_valid():
		target_body.impact.connect(target_collision_callback.bind(target_body))
	parent.add_child(target_body)
	var center_marker := CenterMarker.new()
	center_marker.name = "DeveloperCenter"
	target_body.add_child(center_marker)
	if texture != null:
		var aura := TargetAura.new()
		aura.setup(texture, data["size"])
		target_body.add_child(aura)
	var sprite := RecoveryVisuals.add_sprite(target_body, texture, data["size"])
	if data.get("earth_object", false):
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if data.has("mass_parts"):
		var parts: Array = data["mass_parts"]
		var profile := MassProfile.calculate(parts)
		target_body.mass = profile["mass"]
		target_body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		target_body.center_of_mass = profile["center"]
		target_body.inertia = profile["inertia"]
		target_body.set_meta("mass_parts", parts.duplicate(true))
		for part in parts:
			# Detailed outlines are authored in the sprite's local coordinates.
			# Multiple contact surfaces still share one observed mass and inertia.
			if part.has("hulls"):
				for points in part.hulls:
					var hull := ConvexPolygonShape2D.new()
					hull.points = PackedVector2Array(points)
					var contact := CollisionShape2D.new()
					contact.shape = hull
					target_body.add_child(contact)
				continue
			var shape := CollisionShape2D.new()
			if part.get("shape","") == "circle":
				var disk := CircleShape2D.new(); disk.radius = float(part.size.x)*.5
				shape.shape = disk
			else:
				var rectangle := RectangleShape2D.new()
				rectangle.size = part["size"]
				shape.shape = rectangle
			shape.position = part["position"]
			target_body.add_child(shape)
		return target_body

	var collision_shape := CollisionShape2D.new()
	var size: Vector2 = data["size"]
	if data["shape"] == "box":
		var rectangle := RectangleShape2D.new()
		rectangle.size = size
		collision_shape.shape = rectangle
	elif data["shape"] == "circle":
		var circle := CircleShape2D.new()
		circle.radius = size.x * 0.5
		collision_shape.shape = circle
	elif data["shape"] == "polygon":
		var polygon := ConvexPolygonShape2D.new()
		polygon.points = PackedVector2Array(data["points"])
		collision_shape.shape = polygon
		var profile := MassProfile.calculate_polygon(polygon.points, target_body.mass)
		target_body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		target_body.center_of_mass = profile["center"]
		target_body.inertia = profile["inertia"]
	else:
		var capsule := CapsuleShape2D.new()
		capsule.radius = size.x * 0.5
		capsule.height = size.y
		collision_shape.shape = capsule
	target_body.add_child(collision_shape)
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
	if texture == null:
		return area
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
