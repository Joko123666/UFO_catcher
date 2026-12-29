extends Node2D

const Prop := preload("res://scripts/recovery/recovery_field_prop.gd")
const Landforms := preload("res://scripts/recovery/recovery_landforms.gd")
const Aura := preload("res://scripts/recovery/recovery_target_aura.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Fields := preload("res://scripts/recovery/recovery_field_controller.gd")
const Beams := preload("res://scripts/recovery/recovery_beam_controller.gd")
const Observation := preload("res://scripts/recovery/recovery_observation_controller.gd")

# Field props are separate physics bodies. They never occupy a cargo slot.
func rebuild(stage: Dictionary, floor_y: float, width: float) -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	if stage.get("props", []).is_empty():
		return
	var occupied: Array[Rect2] = []
	for block in stage.get("rocks", []) + stage.get("obstacles", []):
		occupied.append(Rect2(block.pos - block.size * 0.5, block.size))
	for i in stage.target_types.size():
		var size: Vector2 = Data.RECOVERY_OBJECTS[stage.target_types[i]].size
		var axis := Vector2.from_angle(stage.target_angles[i]).abs()
		var extent := (axis * size.x + Vector2(axis.y, axis.x) * size.y) * 0.5
		occupied.append(Rect2(stage.target_spawns[i] - extent, extent * 2))
	var contour := Landforms.outline(Landforms.region(stage))
	for entry in stage.get("props", []):
		var item: Dictionary = Prop.ITEMS[entry.kind]
		var point := Vector2(entry.x, floor_y - item.size.y * 0.5 - 1.0)
		var slot := _free_slot(point, item.size, width, occupied, contour)
		if not slot.has_area():
			continue
		occupied.append(slot)
		var prop := Prop.new()
		prop.setup(entry.kind, slot.get_center())
		add_child(prop)


# Custom practice rosters can occupy a preset's intended prop location.
func _free_slot(point: Vector2, size: Vector2, width: float, occupied: Array[Rect2], contour: PackedVector2Array) -> Rect2:
	for step in range(ceili(width / 12.0) * 2 + 1):
		var offset := ceilf(step * 0.5) * (12.0 if step % 2 else -12.0)
		var slot := Rect2(point + Vector2(offset, 0) - size * 0.5, size)
		if slot.position.x < 16 or slot.end.x > width - 16:
			continue
		var surface := Landforms.flat_slot(contour,slot.position.x-2,slot.end.x+2,point.y + size.y*0.5 + 1)
		if not is_finite(surface): continue
		slot.position.y = surface - size.y - 1
		if not occupied.any(func(box: Rect2): return box.grow(10.0).intersects(slot)):
			return slot
	return Rect2()


func set_frozen(value: bool) -> void:
	for body: Prop in get_children():
		if not body.broken:
			body.freeze = value
			if value:
				body.linear_velocity = Vector2.ZERO
				body.angular_velocity = 0.0
				body.previous_velocity = Vector2.ZERO


func intercept(origin: Vector2, end: Vector2) -> Dictionary:
	if get_child_count() == 0 or origin.is_equal_approx(end):
		return {}
	# Clip the query at the existing target or shield. No assisted radius on props.
	var query := PhysicsRayQueryParameters2D.create(origin, end, Prop.RAY_LAYER)
	query.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	var prop := hit.get("collider") as Prop
	if prop == null or prop.broken or prop.freeze or prop.get_parent() != self:
		return {}
	var item: Dictionary = Prop.ITEMS[prop.kind]
	return {"index": -1, "blocked": false, "position": hit.position, "prop": prop,
		"prop_label": item.label, "fragile": item.break_speed > 0.0, "center": prop.global_position}


func advance(delta: float, winds: Array[Area2D], fields: Fields, beams: Beams) -> void:
	for body: Prop in get_children():
		if body.broken:
			body.advance_shards(delta)
			continue
		if body.freeze:
			continue
		body.gravity_scale = fields.get_gravity_multiplier(body.global_position, delta)
		for wind in winds:
			if wind.overlaps_body(body):
				beams.apply_speed_limited_force(body, wind.get_meta("force"), Data.WIND_MAX_SPEED, delta)
		fields.brake_body(body, delta)


func update_glow(fields: Fields, hit_id: int, beam: int, scan: Dictionary, clock: float, active: bool) -> void:
	for body: Prop in get_children():
		if body.broken:
			continue
		var ray := Color.TRANSPARENT
		var field := Color.TRANSPARENT
		if active and not body.freeze:
			if scan.get("prop_id", 0) == body.get_instance_id():
				ray = Observation.BEAM_COLOR
			elif hit_id == body.get_instance_id():
				ray = Data.BEAMS[beam].color
			for kind in Data.FIELDS:
				var strength := fields.get_strength(kind, body.global_position)
				if strength > 0:
					field = Aura.field_tint(kind, strength, field)
		Aura.sync(body, ray, field, clock)
