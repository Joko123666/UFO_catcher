extends Node2D

const Visuals := preload("res://scripts/recovery/recovery_upgrade_visuals.gd")
var appearance: Dictionary = Visuals.state(null, 1)
var emitter: Node2D
var hull: Sprite2D
var is_emitter := false

func attach(pivot: Node2D, sprite: Sprite2D) -> void:
	hull = sprite
	emitter = get_script().new()
	emitter.name = "EmitterUpgradeAppearance"
	emitter.is_emitter = true
	pivot.add_child(emitter)

func apply(model: RefCounted, beam: int) -> void:
	appearance = Visuals.state(model, beam)
	hull.material = Visuals.paint_material(appearance.livery)
	queue_redraw()
	if is_instance_valid(emitter):
		emitter.appearance = appearance.duplicate()
		emitter.queue_redraw()

func _draw() -> void:
	if is_emitter: Visuals.draw_emitter_modules(self, appearance)
	else: Visuals.draw_ship_modules(self, appearance)
