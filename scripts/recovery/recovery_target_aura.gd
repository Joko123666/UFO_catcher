extends Node2D

const GLOW := preload("res://scripts/recovery/recovery_target_aura.gdshader")
const PADDING := 15.0
const Data := preload("res://scripts/recovery/recovery_data.gd")

var artwork: Texture2D
var bounds: Rect2
var glow := ShaderMaterial.new()


func setup(texture: Texture2D, size: Vector2) -> void:
	name = "TargetAura"
	visible = false
	artwork = texture
	bounds = Rect2(-size * 0.5, size).grow(PADDING)
	glow.shader = GLOW
	glow.set_shader_parameter("artwork_size", size)
	glow.set_shader_parameter("padding", PADDING)
	material = glow


func _draw() -> void:
	draw_texture_rect(artwork, bounds, false)


# Both fields can affect the same cargo. Weight their colours by local coverage.
static func field_tint(kind: int, strength: float, other := Color.TRANSPARENT) -> Color:
	var tint := Color(Data.BEAMS[kind].color, sqrt(strength))
	if other.a == 0.0:
		return tint
	return Color(other.lerp(tint, tint.a / (other.a + tint.a)), maxf(other.a, tint.a))


# Only the target owns the material. Menu thumbnails share the unchanged texture.
static func sync(body: RigidBody2D, ray: Color, field: Color, clock: float) -> void:
	var aura := body.get_node_or_null("TargetAura") as Node2D
	if aura == null:
		return
	aura.visible = ray.a > 0.0 or field.a > 0.0
	if not aura.visible:
		return
	var shader := aura.material as ShaderMaterial
	shader.set_shader_parameter("rim", ray if ray.a > 0.0 else field)
	shader.set_shader_parameter("halo", field if field.a > 0.0 else ray)
	shader.set_shader_parameter("pulse", 0.5 + 0.5 * sin(clock * 6.0))
