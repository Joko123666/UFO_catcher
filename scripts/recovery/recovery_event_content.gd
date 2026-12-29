extends Control

# Custom .tscn contract: animate locally, then call complete(). No game-state API.
signal completed
var preview_mode:=false
var _completed:=false

func complete() -> void:
	if _completed:return
	_completed=true;completed.emit()
