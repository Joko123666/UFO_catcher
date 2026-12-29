extends Node2D

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Fields := preload("res://scripts/recovery/recovery_field_controller.gd")
const INK := Color("08182c")
var platform: StaticBody2D
var size: Vector2
var kind: String
var speed := 0.0
var after_first := false
var power := 0.0
var travel := 0.0
var belt_time := 0.0


func setup(body: StaticBody2D, spec: Dictionary) -> void:
	platform = body
	size = spec.size
	kind = spec.get("device", "shield" if spec.get("blocks_beam",false) else "rail")
	after_first = spec.get("after_first",false)
	speed = spec.get("speed", 40.0 if kind == "drive" else 0.0)
	if kind in ["spring","grip"]:
		var material := PhysicsMaterial.new()
		material.bounce = 0.40 if kind == "spring" else 0.0
		material.rough = kind == "grip"
		material.friction = 1.0
		platform.physics_material_override = material
	body.add_child(self)


func advance(delta: float, recovered: int, fields: Fields, targets: Array, props: Node2D) -> void:
	if kind not in ["lift","drive","belt"]:
		return
	var strength := 0.0 if after_first and recovered == 0 else 1.0
	if after_first and recovered > 0:
		# One short feed keeps waiting cargo away from the platform edge.
		belt_time += delta
		strength = smoothstep(0.0,0.3,belt_time) * (1.0 - smoothstep(0.65,1.1,belt_time))
	if kind in ["lift","drive"]:
		strength = fields.get_strength(Data.ANTIGRAVITY_FIELD_INDEX, global_position)
	if strength != power or strength > 0:
		queue_redraw()
	if kind == "belt" and strength > 0 and (after_first or power == 0):
		# Changing a static surface velocity does not wake sleeping contacts.
		for target in targets:
			if target.is_available():
				_wake_contact(target.body)
		for prop in props.get_children():
			if not prop.broken:
				_wake_contact(prop)
	power = strength
	if kind in ["lift","drive"] and power > 0:
		for target in targets:
			if target.is_available():
				_assist_launch(target.body, fields, delta)
		for prop in props.get_children():
			if not prop.broken:
				_assist_launch(prop, fields, delta)
	elif kind == "belt":
		platform.constant_linear_velocity = Vector2.RIGHT.rotated(platform.rotation) * speed * power
	travel = fposmod(travel + (speed if speed != 0 else 55.0) * delta * power, 32.0)


func _wake_contact(body: RigidBody2D) -> void:
	if body.sleeping and not body.freeze and absf(to_local(body.global_position).x) <= size.x * 0.5 + 80:
		if body.global_position.y >= global_position.y - size.y * 0.5 - 140:
			body.sleeping = false


func _assist_launch(body: RigidBody2D, fields: Fields, delta: float) -> void:
	# A powered deck assists an existing ascent, never launches resting cargo.
	if body.freeze:
		return
	var point := to_local(body.global_position)
	if absf(point.x) > size.x * 0.5 or point.y > 0 or point.y < -150:
		return
	var coverage := fields.get_strength(Data.ANTIGRAVITY_FIELD_INDEX, body.global_position)
	if kind == "drive":
		# A powered ramp must not drag the wheel down its slope during aiming.
		if body.linear_velocity.x > 35.0 and body.linear_velocity.x < 115.0:
			body.linear_velocity.x += minf(48.0 * power * coverage * delta, 115.0 - body.linear_velocity.x)
	elif body.linear_velocity.y < -8.0 and body.linear_velocity.y > -210.0:
		body.linear_velocity.y -= minf(115.0 * power * coverage * delta, 210.0 + body.linear_velocity.y)


func _draw() -> void:
	var vertical := size.y > size.x
	if vertical:
		draw_set_transform(Vector2.ZERO, PI * 0.5)
	var span := Vector2(size.y,size.x) if vertical else size
	var rect := Rect2(-span * 0.5,span)
	var left := rect.position.x
	var top := rect.position.y
	var accent := Color("7feac4")
	match kind:
		"shield": accent = Color("ff805a")
		"grip": accent = Color("ffd67b")
		"spring": accent = Color("ffa85e")
		"drive","lift": accent = Color("ad93ff").lerp(Color("70fff2"),power)
		"belt": accent = Color("8096ac").lerp(Color("ffd370"),power)
	draw_rect(rect,INK)
	draw_rect(rect.grow(-3),Color("364e65"))
	draw_rect(rect.grow(-6),INK)
	draw_rect(Rect2(left,top,span.x,4),accent)
	draw_rect(Rect2(left,rect.end.y-4,span.x,3),accent.darkened(0.55))
	for x in [left+8,-left-8]:
		draw_circle(Vector2(x,0),5,INK)
		draw_circle(Vector2(x,0),3,accent)
	match kind:
		"belt","drive","lift":
			for i in range(-1,ceili(span.x/32.0)):
				var x := left + 16 + 32.0*i + travel
				if x < left+16 or x > -left-16: continue
				var p := Vector2(x,0)
				var tip := Vector2(0,-4) if kind == "lift" else Vector2(signf(speed)*5,0)
				var wing := tip.orthogonal() * minf(2.0,(span.y-9)*0.1)
				draw_polyline(PackedVector2Array([p-tip+wing,p+tip,p-tip-wing]),accent,3.5,true)
		"spring":
			for x in range(int(left)+28, int(-left)-15, 34):
				var coil := PackedVector2Array()
				for i in 7:
					coil.append(Vector2(x+(-7 if i%2 else 7),lerpf(top+9,-top-9,i/6.0)))
				draw_polyline(coil,accent,4,true)
		"shield","grip":
			for x in range(int(left)+16,int(-left)-19,14):
				draw_line(Vector2(x,-top-7),Vector2(x+8,top+7),accent,5)
		_:
			for x in range(int(left)+15,int(-left)-16,28):
				draw_rect(Rect2(x,top+6,minf(24,-left-x-12),span.y-12),accent.darkened(0.34))
