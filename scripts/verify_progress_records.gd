extends SceneTree

const Tracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const RecordLock := preload("res://scripts/recovery/recovery_record_lock.gd")
var failures := 0


class UncommittedTracker extends Tracker:
	func _write_records() -> Error:
		return OK


func _initialize() -> void:
	call_deferred("run_checks")


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func run_checks() -> void:
	var path := "user://progress_migration_test_%d.cfg" % Time.get_ticks_usec()
	var old := ConfigFile.new()
	old.set_value("records", "version", 1)
	old.set_value("records", "recent", 2)
	old.set_value("2", "attempts", 7)
	old.set_value("2", "score", 94)
	old.set_value("2", "rank", 3)
	old.set_value("2", "perfect", true)
	old.set_value("3", "score", 88)
	check(old.save(path) == OK, "Fixture save must succeed")
	var original := FileAccess.get_file_as_string(path)
	var tracker := Tracker.new()
	tracker.setup(["ranch", "new_stage", "tutorial", "island"], path)
	check(tracker.last_played_stage == 0 and tracker.stage_best_scores[0] == 94, "Legacy indices must use the original ID mapping")
	check(tracker.stage_attempt_counts[0] == 7 and tracker.stage_perfect_marks[0], "Legacy records must migrate together")
	check(tracker.stage_best_scores[1] == -1, "New stage must not inherit another stage's score")
	tracker.begin_stage(0)
	check(tracker.save_error == OK, "Migrated records must save")
	check(FileAccess.get_file_as_string(path + ".v1.bak") == original, "Migration must preserve the v1 source")
	var saved := ConfigFile.new()
	check(saved.load(path) == OK and saved.get_value("records", "version") == Tracker.SAVE_VERSION, "Records must use the current schema")
	check(saved.get_value("stage/resort", "score", -1) == 88, "Temporarily absent stages must retain records")
	var reordered := Tracker.new()
	reordered.setup(["tutorial", "resort", "island", "new_stage", "ranch"], path)
	check(reordered.last_played_stage == 4 and reordered.stage_best_scores[4] == 94, "Reordering must preserve recent mission and score")
	check(reordered.stage_attempt_counts[4] == 8 and reordered.stage_best_scores[1] == 88, "Reintroduced stage must restore its record")
	reordered.begin_stage(2)
	check(reordered.save_error == OK, "Repeated v2 writes must succeed")

	var before_invalid_ids := FileAccess.get_file_as_string(path)
	var invalid := Tracker.new()
	invalid.setup(["ranch", "ranch"], path)
	invalid.save_records()
	check(invalid.save_error != OK and FileAccess.get_file_as_string(path) == before_invalid_ids, "Duplicate IDs must not overwrite records")

	saved.set_value("records", "version", 99)
	check(saved.save(path) == OK, "Future version fixture must save")
	var future_source := FileAccess.get_file_as_string(path)
	var future := Tracker.new()
	future.setup(["tutorial", "ranch"], path)
	future.begin_stage(1)
	future.save_records()
	check(future.save_error != OK, "Unknown schema must report read-only records")
	check(FileAccess.get_file_as_string(path) == future_source, "Unknown schema must remain untouched")

	# A blocked backup destination must prevent replacement of the source.
	var blocked_path := path + ".blocked"
	check(old.save(blocked_path) == OK, "Blocked migration fixture must save")
	check(DirAccess.make_dir_absolute(blocked_path + ".v1.bak") == OK, "Backup collision fixture must exist")
	var blocked_source := FileAccess.get_file_as_string(blocked_path)
	var blocked := Tracker.new()
	blocked.setup(["ranch"], blocked_path)
	blocked.begin_stage(0)
	check(blocked.save_error != OK and FileAccess.get_file_as_string(blocked_path) == blocked_source, "Failed backup must preserve original save")
	DirAccess.remove_absolute(blocked_path + ".v1.bak")
	DirAccess.remove_absolute(blocked_path)
	for suffix in ["", ".tmp", ".v1.bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	check_settlement_transactions(path + ".settlement")
	check_ledger_versions(path + ".ledger")
	check_overlapping_writes(path + ".shared")
	print("PROGRESS_RECORD_CHECKS: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


func settle_first_stage(tracker: RefCounted) -> void:
	var recovered: Array[bool] = [true]
	var health: Array[float] = [100.0]
	tracker.calculate_and_record_result(0, true, 100.0, 100.0, 1, recovered, health, health, 100.0)


func check_ledger_versions(path: String) -> void:
	var ids := Data.get_stage_ids()
	var tracker := Tracker.new()
	tracker.setup(ids)
	var config := ConfigFile.new()
	check(tracker.upgrades.credit(750) and tracker.upgrades.write_config(config), "Seed the test wallet")
	config.set_value("records", "version", Tracker.SAVE_VERSION)
	for version in ["4", 4.0, true, {}, [], 5, null]:
		config.set_value("upgrades", "version", version)
		check(config.save(path) == OK, "Save malformed ledger fixture")
		var before := FileAccess.get_file_as_bytes(path)
		tracker.setup(ids, path)
		check(not tracker._writes_allowed and tracker.save_error == ERR_INVALID_DATA, "Reject mismatched ledger before departure")
		check(tracker.begin_stage(0) == ERR_INVALID_DATA and tracker.stage_attempt_counts[0] == 0, "Reject invalid departure without counting an attempt")
		settle_first_stage(tracker)
		check(tracker.last_settlement.status == "save_failed" and tracker.last_money_reward == 0 and not tracker.can_retry_settlement(), "Invalid ledger cannot pay or retry")
		check(not tracker.upgrades.can_start_stage(1) and FileAccess.get_file_as_bytes(path) == before, "Preserve malformed file without unlocking stages")
	config.set_value("upgrades", "version", 4)
	check(config.save(path) == OK, "Restore a valid ledger")
	var interrupted := UncommittedTracker.new()
	interrupted.setup(ids, path)
	settle_first_stage(interrupted)
	check(interrupted.save_error != OK and interrupted.can_retry_settlement() and interrupted.upgrades.balance() == 750, "An OK return without a commit cannot pay")
	tracker.setup(ids, path)
	check(tracker.begin_stage(0) == OK, "Valid profile can depart again")
	settle_first_stage(tracker)
	check(tracker.last_settlement.status == "paid" and tracker.last_money_reward == 284, "Confirm payment after replacement")
	tracker.setup(ids, path)
	check(tracker.upgrades.balance() == 1034 and tracker.upgrades.can_start_stage(1), "Reopen the credited wallet and unlock")
	DirAccess.remove_absolute(path)


func check_settlement_transactions(path: String) -> void:
	var tracker := Tracker.new()
	tracker.setup(Data.get_stage_ids(), path)
	tracker.begin_stage(0)
	var before := FileAccess.get_file_as_bytes(path)
	var temp_collision := path + ".tmp"
	check(DirAccess.make_dir_absolute(temp_collision) == OK, "Write failure fixture must exist")
	settle_first_stage(tracker)
	check(tracker.save_error != OK and tracker.last_settlement.status == "save_failed" and FileAccess.get_file_as_bytes(path) == before, "Failed settlement leaves the saved file untouched")
	check(tracker.stage_best_scores[0] == -1 and tracker.stage_best_ranks[0] == 0 and not tracker.stage_perfect_marks[0], "Failed settlement rolls back all best-record fields")
	check(tracker.upgrades.balance() == 0 and not tracker.upgrades.can_start_stage(1), "Failed settlement leaves credits and unlocking pending")
	DirAccess.remove_absolute(temp_collision)
	check(tracker.mark_event_seen("after_failed_settlement"), "An unrelated later save still works")
	var reread := Tracker.new()
	reread.setup(Data.get_stage_ids(), path)
	check(reread.stage_best_scores[0] == -1 and not reread.stage_perfect_marks[0] and reread.upgrades.balance() == 0, "A later save cannot persist the rolled-back score")
	settle_first_stage(tracker)
	settle_first_stage(tracker)
	reread.setup(Data.get_stage_ids(), path)
	check(reread.stage_best_scores[0] == 100 and reread.stage_best_ranks[0] == 3 and reread.stage_perfect_marks[0] and reread.upgrades.balance() == 284 and reread.upgrades.can_start_stage(1), "Retry persists the ranking, first reward and unlock together, exactly once")
	DirAccess.remove_absolute(path)


func check_overlapping_writes(path: String) -> void:
	var ids := Data.get_stage_ids()
	var first := Tracker.new()
	first.setup(ids, path)
	first.begin_stage(0)
	var second := Tracker.new()
	second.setup(ids, path)
	var active_lock := RecordLock.new()
	check(active_lock.acquire(path) == OK, "Can acquire the write lock")
	second.begin_stage(0)
	check(second.save_error == ERR_BUSY, "A live owner excludes another writer")
	active_lock.release()
	settle_first_stage(first)
	var settled := FileAccess.get_file_as_bytes(path)
	second.begin_stage(0)
	check(second.save_error == ERR_ALREADY_IN_USE and FileAccess.get_file_as_bytes(path) == settled, "A stale session cannot replace a successful settlement")
	check(not second.mark_event_seen("stale_session") and not second.is_event_seen("stale_session"), "A stale session cannot commit an event flag")
	second.setup(ids, path)
	check(second.stage_best_scores[0] == 100 and second.upgrades.balance() == 284 and second.upgrades.can_start_stage(1), "Reopening reads the earlier session's intact save")
	# A dead process after publishing its lock must not permanently block saves.
	var orphan := path + ".lock"
	check(DirAccess.make_dir_absolute(orphan) == OK, "Abandoned lock fixture must exist")
	var dead_marker := FileAccess.open(orphan.path_join("owner-2147483647-1"), FileAccess.WRITE)
	check(dead_marker != null, "Abandoned owner marker must exist")
	if dead_marker != null:
		dead_marker.close()
	second.begin_stage(1)
	check(second.save_error == OK and not DirAccess.dir_exists_absolute(orphan), "An abandoned lock is recovered during the next save")
	DirAccess.remove_absolute(path)
