extends RefCounted

# Session-only progress. Never retain scene nodes, live cargo or the save ledger.
const Lessons := preload("res://scripts/recovery/recovery_training_lessons.gd")
const Tutorial := preload("res://scripts/recovery/recovery_tutorial_flow.gd")

var completed: Array[bool] = []
var training_checkpoint := 0
var training_mastered := false


func confirm_departure(stage_index: int) -> void:
	if stage_index == Tutorial.TUTORIAL_STAGE_INDEX:
		completed.clear()


func remember(flow: Tutorial, finished: bool, remaining_practice: bool) -> void:
	if training_mastered or flow.stage_index != Tutorial.TUTORIAL_STAGE_INDEX:
		return
	if finished or remaining_practice or flow.completed.has(true):
		completed.assign(flow.completed)


func can_resume() -> bool:
	return not training_mastered and completed.has(false)


func resume(flow: Tutorial, replay_success := false) -> int:
	# Only a successful 5/5 result starts a fresh drill. A fatal final tick
	# retains the earned lessons and still requires a safe recovery on retry.
	if replay_success and not completed.has(false):
		completed.fill(false)
	flow.resume_lessons(completed)
	return flow.lesson_beam()


func begin_training() -> int:
	if training_checkpoint >= Lessons.LESSONS.size():
		training_checkpoint = 0
	return training_checkpoint


func record_training(index: int) -> void:
	training_checkpoint = index
	if index >= Lessons.LESSONS.size():
		training_mastered = true
