extends Node2D

@export var event_id:="first_contact"

func _ready() -> void:
	var game:=preload("res://scenes/recovery_prototype.tscn").instantiate()
	game.set_meta("test_mode",true);game.boot_to_test_menu=true;game.event_scenes_enabled=false
	add_child(game)
	if not game.event_flow.play(event_id,true):push_warning("Preview event not found: "+event_id)
