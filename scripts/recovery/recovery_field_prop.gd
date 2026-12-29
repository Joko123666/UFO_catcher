extends RigidBody2D

const Aura := preload("res://scripts/recovery/recovery_target_aura.gd")
const Visuals := preload("res://scripts/recovery/recovery_visuals.gd")
const RAY_LAYER := 1 << 5
const SHARD_LIFE := 0.62
# Local sizes are world pixels. A zero break speed means the part is resilient.
const ITEMS := {
	"cone": {"label":"안전 콘", "size":Vector2(50,60), "mass":0.65, "break_speed":0.0, "frame":Rect2i(72,35,485,574)},
	"wheel": {"label":"타이어", "size":Vector2(62,62), "mass":1.65, "break_speed":0.0, "frame":Rect2i(659,50,548,549)},
	"bottle": {"label":"유리병", "size":Vector2(20,68), "mass":0.62, "break_speed":235.0, "frame":Rect2i(230,655,168,569)},
	"barricade": {"label":"나무 차단대", "size":Vector2(122,74), "mass":1.95, "break_speed":480.0, "frame":Rect2i(637,789,601,367)},
}
static var textures := {}
var kind: String
var broken := false
var sprite: Sprite2D
var previous_velocity := Vector2.ZERO
var fracture_age := 0.0
var shard_launch := Vector2.ZERO


static func texture_for(id: String) -> Texture2D:
	if textures.is_empty():
		var sheet: Image = load("res://assets/sprites/field_props.png")
		for key in ITEMS:
			var item: Dictionary = ITEMS[key]
			var img := sheet.get_region(item.frame)
			img.resize(int(item.size.x * 3), int(item.size.y * 3), Image.INTERPOLATE_BILINEAR)
			img.fix_alpha_edges()
			img.generate_mipmaps()
			textures[key] = ImageTexture.create_from_image(img)
	return textures[id]


func setup(id: String, spawn: Vector2) -> void:
	kind = id
	var item: Dictionary = ITEMS[id]
	name = id
	position = spawn
	z_index = 5
	freeze = true
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mass = item.mass
	linear_damp = 0.25
	angular_damp = 0.5
	collision_layer = 1 | RAY_LAYER
	set_meta("contact_damage_scale", 0.0)
	set_meta("rotation_support", true)
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	if item.break_speed > 0:
		max_contacts_reported = 6
	var material := PhysicsMaterial.new()
	material.bounce = 0.38 if id == "wheel" else 0.06
	material.friction = 0.75
	physics_material_override = material
	match id:
		"wheel":
			var disk := CircleShape2D.new()
			disk.radius = item.size.x * 0.5
			_add_shape(disk)
		"cone":
			_polygon([Vector2(-19,22),Vector2(-4,-30),Vector2(4,-30),Vector2(19,22)])
			_box(Vector2(0,25),Vector2(50,10))
		"bottle":
			_box(Vector2(0,-23),Vector2(10,22))
			_polygon([Vector2(-5,-13),Vector2(5,-13),Vector2(10,-1),Vector2(10,32),Vector2(8,34),Vector2(-8,34),Vector2(-10,32),Vector2(-10,-1)])
		"barricade":
			_box(Vector2(0,-24),Vector2(120,26))
			for side in [-1, 1]:
				_box(Vector2(side * 46,8),Vector2(18,38))
				_box(Vector2(side * 46,31),Vector2(28,12))
	var texture := texture_for(id)
	var aura := Aura.new()
	aura.setup(texture, item.size)
	add_child(aura)
	sprite = Visuals.add_sprite(self, texture, item.size)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _add_shape(shape: Shape2D, offset := Vector2.ZERO) -> void:
	var contact := CollisionShape2D.new()
	contact.position = offset
	contact.shape = shape
	add_child(contact)


func _box(offset: Vector2, size: Vector2) -> void:
	var box := RectangleShape2D.new()
	box.size = size
	_add_shape(box, offset)


func _polygon(points: Array) -> void:
	var hull := ConvexPolygonShape2D.new()
	hull.points = PackedVector2Array(points)
	_add_shape(hull)


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var threshold: float = ITEMS[kind].break_speed
	if broken or threshold == 0.0:
		return
	# Use the normal component of impact. Sliding along the floor is harmless.
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		var relative := previous_velocity - state.get_contact_collider_velocity_at_position(i)
		var closing := maxf(-relative.dot(normal), absf(state.get_contact_impulse(i).dot(normal)) / mass)
		if closing >= threshold:
			broken = true
			shard_launch = previous_velocity.limit_length(240) * 0.25
			_shatter.call_deferred()
			return
	previous_velocity = state.linear_velocity


func _shatter() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	freeze = true
	collision_mask = 0
	collision_layer = 0
	for child in get_children():
		if child is CollisionShape2D:
			child.disabled = true
	sprite.hide()
	get_node("TargetAura").hide()
	queue_redraw()


func advance_shards(delta: float) -> void:
	fracture_age += delta
	if fracture_age >= SHARD_LIFE:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	if not broken:
		return
	# Texture fragments follow short ballistic arcs and never create new colliders.
	var size: Vector2 = ITEMS[kind].size
	var t := fracture_age
	var fade := 1.0 - smoothstep(0.23, SHARD_LIFE, t)
	var grid := Vector2i(2,5) if kind == "bottle" else Vector2i(5,3)
	var piece := size / Vector2(grid)
	for i in grid.x * grid.y:
		var tile := Vector2(i % grid.x, i / grid.x)
		var offset := (tile + Vector2.ONE * 0.5) * piece - size * 0.5
		var speed := Vector2(signf(offset.x) * (55 + (i * 61) % 125), -95 - (i * 83) % 156)
		var drift := (speed + shard_launch) * t + Vector2.DOWN * 460 * t * t
		draw_set_transform(offset + drift.rotated(-rotation), (i % 7 - 3) * 3.0 * t)
		draw_texture_rect_region(sprite.texture, Rect2(-piece * 0.5, piece), Rect2(tile * piece * 3, piece * 3), Color(Color.WHITE, fade))
	draw_set_transform(Vector2.ZERO)
	if t < 0.15:
		draw_arc(Vector2.ZERO, 5.0 + 240 * t, 0, TAU, 32, Color(1,0.91,0.64,1.0-t/0.15), 3.0, true)
