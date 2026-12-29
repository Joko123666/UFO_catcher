extends Node

var finished := false
var success := false
var message := ""
var failure_reason := ""
var recovered_count := 0
var pending_success_message := ""


func reset() -> void:
	finished = false
	success = false
	message = ""
	failure_reason = ""
	recovered_count = 0
	pending_success_message = ""


func reset_recovery_count() -> void:
	recovered_count = 0


func record_recovery(target_count: int) -> bool:
	recovered_count += 1
	return recovered_count >= target_count


func set_message(next_message: String) -> void:
	message = next_message


func request_success(next_message: String) -> void:
	# Completion is provisional until this tick's costs and damage are resolved.
	if not finished and pending_success_message.is_empty():
		pending_success_message = next_message


func finish(next_success: bool, next_message: String) -> bool:
	if finished:
		return false
	finished = true
	success = next_success
	message = next_message
	failure_reason = next_message
	pending_success_message = ""
	return true
