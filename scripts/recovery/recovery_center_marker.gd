extends Node2D

const MassProfile := preload("res://scripts/recovery/recovery_mass_profile.gd")
const COLOR := Color(1.0,0.35,0.78)
var enabled := false

func _ready() -> void:
	name = "DeveloperCenter"
	z_as_relative = false; z_index = 25
	set_enabled(enabled)

func set_enabled(value: bool) -> void:
	enabled = value
	visible = value
	set_process(value)
	queue_redraw()

func world_center() -> Vector2:
	var body := get_parent() as RigidBody2D
	if not is_instance_valid(body) or body.is_queued_for_deletion(): return Vector2.ZERO
	return MassProfile.world_center(body)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var body := get_parent() as RigidBody2D
	if not enabled or not is_instance_valid(body) or body.is_queued_for_deletion(): return
	var point := to_local(world_center())
	if point.length() > 2:
		draw_dashed_line(Vector2.ZERO,point,Color(1,1,1,.65),1.2,3)
	draw_circle(point,12,Color(.02,.04,.07,.95))
	draw_arc(point,10,0,TAU,32,COLOR,2,true)
	draw_line(point-Vector2(15,0),point+Vector2(15,0),Color.WHITE,1.5,true)
	draw_line(point-Vector2(0,15),point+Vector2(0,15),Color.WHITE,1.5,true)
	draw_circle(point,3,COLOR)
