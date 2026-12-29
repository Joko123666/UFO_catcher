extends RefCounted

const RecoveryRules := preload("res://scripts/recovery/recovery_rules.gd")
const Upgrades := preload("res://scripts/recovery/recovery_upgrades.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")
const SAVE_VERSION := 6
const LIVERY_SAVE_VERSION := 7
const Campaign := preload("res://scripts/recovery/recovery_campaign.gd")
const RecordLock := preload("res://scripts/recovery/recovery_record_lock.gd")
const LEGACY_STAGE_IDS: Array[String] = ["tutorial", "island", "ranch", "resort"]

var has_played_stage := false
var last_played_stage := 0
var stage_attempt_counts: Array[int] = []
var stage_best_scores: Array[int] = []
var stage_best_ranks: Array[int] = []
var stage_perfect_marks: Array[bool] = []
var commissions: Array[bool] = []

var save_path := "":
	set(path):
		if save_path != path:
			save_path = path
			_loaded_revision = _disk_revision()
var save_error := OK
var stage_ids: Array[String] = []
var _records := ConfigFile.new()
var _writes_allowed := true
var _backup_suffix := ""
var _loaded_revision := ""

var result_score := 0
var result_rank := 0
var result_perfect := false
var upgrades: RefCounted = Upgrades.new()
var last_unlocks: Array = []
var last_money_reward := 0
var last_settlement: Dictionary = {}
var _settled_stage := -1


func setup(ids: Array[String], record_path := "") -> void:
	save_path = record_path
	_loaded_revision = _disk_revision()
	# Only a completed load may enable writes, including a fresh profile.
	save_error = ERR_INVALID_DATA
	stage_ids.assign(ids)
	_records = ConfigFile.new()
	_writes_allowed = false
	_backup_suffix = ""
	has_played_stage = false
	last_played_stage = 0
	var count := stage_ids.size()
	stage_attempt_counts.resize(count)
	stage_attempt_counts.fill(0)
	stage_best_scores.resize(count)
	stage_best_scores.fill(-1)
	stage_best_ranks.resize(count)
	stage_best_ranks.fill(0)
	stage_perfect_marks.resize(count)
	stage_perfect_marks.fill(false)
	commissions.resize(count)
	commissions.fill(false)
	reset_result()
	upgrades = Upgrades.new()
	var seen := {}
	for id in stage_ids:
		if id.is_empty() or seen.has(id):
			_writes_allowed = false
			save_error = ERR_INVALID_DATA
			return
		seen[id] = true
	if _load_records():
		save_error = OK
		_writes_allowed = true


func begin_stage(stage_index: int) -> Error:
	if stage_index < 0 or stage_index >= stage_ids.size():
		return ERR_INVALID_PARAMETER
	var previous_stage := last_played_stage
	var previously_played := has_played_stage
	last_played_stage = stage_index
	has_played_stage = true
	stage_attempt_counts[stage_index] += 1
	save_records()
	if save_error != OK:
		last_played_stage = previous_stage
		has_played_stage = previously_played
		stage_attempt_counts[stage_index] -= 1
		return save_error
	reset_result()
	return OK


func can_retry_settlement() -> bool:
	return last_settlement.get("status", "") == "save_failed" and _writes_allowed and save_error != ERR_ALREADY_IN_USE


func reset_result() -> void:
	last_unlocks.clear()
	last_money_reward = 0
	last_settlement = {}
	_settled_stage = -1
	result_score = 0
	result_rank = 0
	result_perfect = false


func get_average_cargo_condition(
	target_count: int,
	target_healths: Array[float],
	target_max_healths: Array[float],
	escape_cargo_integrity: float
) -> float:
	return RecoveryRules.average_cargo_condition(
		target_count,
		target_healths,
		target_max_healths,
		escape_cargo_integrity
	)


func is_perfect_recovery(
	stage_success: bool,
	target_count: int,
	target_recovered: Array[bool],
	target_healths: Array[float],
	target_max_healths: Array[float],
	escape_cargo_integrity: float
) -> bool:
	return RecoveryRules.is_perfect_recovery(
		stage_success,
		target_count,
		target_recovered,
		target_healths,
		target_max_healths,
		escape_cargo_integrity
	)


func calculate_and_record_result(
	stage_index: int,
	stage_success: bool,
	ufo_hull: float,
	ufo_max_hull: float,
	target_count: int,
	target_recovered: Array[bool],
	target_healths: Array[float],
	target_max_healths: Array[float],
	escape_cargo_integrity: float,
	run: Dictionary = {}
) -> void:
	# Reopening this result (e.g. returning from maintenance) cannot pay twice.
	if _settled_stage == stage_index: return
	var result := RecoveryRules.calculate_result(
		stage_success,
		ufo_hull,
		ufo_max_hull,
		target_count,
		target_recovered,
		target_healths,
		target_max_healths,
		escape_cargo_integrity
	)
	result_score = int(result["score"])
	result_rank = int(result["rank"])
	result_perfect = bool(result["perfect"])
	if not stage_success or stage_index < 0 or stage_index >= stage_best_scores.size():
		last_money_reward = 0
		last_settlement = {"amount": 0, "status": "no_reward"}
		_settled_stage = stage_index
		return

	# Eligibility is saved atomically with the wallet. Existing cleared IDs
	# remain cleared; failed saves leave the first-clear bonus available.
	var first_clear: bool = not upgrades.claimed_stages.has(stage_ids[stage_index])
	for old_id in Campaign.BONUS_ALIASES.get(stage_ids[stage_index],[]):
		if upgrades.claimed_stages.has(old_id): first_clear=false
	last_settlement = Economy.settlement(stage_ids[stage_index], true, target_count, target_recovered, target_healths, target_max_healths, escape_cargo_integrity, first_clear)
	var eligible: bool = upgrades.claimed_stages.has(stage_ids[stage_index]) and not commissions[stage_index] and not run.is_empty()
	if eligible: last_settlement.commission_goal = Economy.commission_name(stage_ids[stage_index])
	var earned := eligible and Economy.commission_met(
		stage_ids[stage_index], result_perfect, ufo_hull >= ufo_max_hull, run)
	if earned:
		last_settlement.commission = Economy.COMMISSION_BONUS
		last_settlement.amount += Economy.COMMISSION_BONUS
	var before: Dictionary = upgrades.snapshot()
	var before_beams: Array = upgrades.available_beams()
	if not _writes_allowed or not upgrades.credit(int(last_settlement.amount)):
		last_money_reward = 0; last_settlement.status = "save_failed"
		return
	var old_score := stage_best_scores[stage_index]
	var old_rank := stage_best_ranks[stage_index]
	var old_perfect := stage_perfect_marks[stage_index]
	if earned: commissions[stage_index] = true
	if result_perfect:
		stage_perfect_marks[stage_index] = true
	if result_score > old_score:
		stage_best_scores[stage_index] = result_score
		stage_best_ranks[stage_index] = result_rank
	var new_finish: String = upgrades.new_livery_for_clear(stage_ids[stage_index])
	upgrades.record_clear(stage_ids[stage_index])
	save_records()
	if save_error != OK:
		upgrades.restore(before)
		stage_best_scores[stage_index] = old_score
		stage_best_ranks[stage_index] = old_rank
		stage_perfect_marks[stage_index] = old_perfect
		if earned: commissions[stage_index] = false
		last_money_reward = 0; last_settlement.status = "save_failed"
		return
	last_unlocks = upgrades.available_beams().filter(func(beam):return not before_beams.has(beam))
	last_money_reward = int(last_settlement.amount)
	last_settlement.status = "paid"
	if not new_finish.is_empty(): last_settlement.unlocked_livery = new_finish
	_settled_stage = stage_index


func change_livery(id: String, return_paint := false) -> bool:
	if not _writes_allowed or save_error != OK: return false
	var before: Dictionary = upgrades.snapshot()
	if not upgrades.change_livery(id, return_paint): return false
	save_records()
	if save_error != OK:
		upgrades.restore(before)
		return false
	return true


func purchase_upgrade(id: String) -> bool:
	if not _writes_allowed: return false
	var before: Dictionary = upgrades.snapshot()
	if not upgrades.purchase(id): return false
	save_records()
	if not save_path.is_empty() and save_error != OK:
		upgrades.restore(before)
		return false
	return true

func refund_upgrades() -> bool:
	if not _writes_allowed: return false
	var before: Dictionary = upgrades.snapshot()
	upgrades.refund()
	save_records()
	if not save_path.is_empty() and save_error != OK:
		upgrades.restore(before)
		return false
	return true


func is_event_seen(id: String) -> bool:
	var value: Variant=_records.get_value("events",id,false)
	return value is bool and value


func mark_event_seen(id: String) -> bool:
	if not _writes_allowed or id.is_empty() or id.length()>64 or not id.is_valid_identifier():return false
	if is_event_seen(id):return true
	var existed:=_records.has_section_key("events",id)
	var previous: Variant=_records.get_value("events",id,false)
	_records.set_value("events",id,true)
	save_records()
	if not save_path.is_empty() and save_error!=OK:
		if existed:_records.set_value("events",id,previous)
		else:_records.erase_section_key("events",id)
		return false
	return true


func save_records() -> void:
	if not _writes_allowed:
		if save_error == OK:
			save_error = ERR_UNAUTHORIZED
		return
	if save_path.is_empty():
		save_error = OK
		return
	var lock := RecordLock.new()
	save_error = ERR_FILE_CANT_WRITE
	var error := lock.acquire(save_path)
	if error == OK:
		var previous := _records
		error = _write_records()
		lock.release()
		# A failed script call can return the default Error value (OK).
		# Only a successful atomic replacement publishes a new ConfigFile.
		if error == OK and _records == previous:
			error = ERR_FILE_CANT_WRITE
	save_error = error
	if save_error != OK:
		push_warning("임무 기록을 저장하지 못했습니다: %s" % error_string(save_error))


func _disk_revision() -> String:
	if save_path.is_empty() or not FileAccess.file_exists(save_path):
		return "missing"
	return FileAccess.get_sha256(save_path)


func _write_records() -> Error:
	var revision := _disk_revision()
	if revision.is_empty():
		return ERR_FILE_CANT_READ
	if revision != _loaded_revision:
		return ERR_ALREADY_IN_USE
	if _records.get_value("records","version",0) == SAVE_VERSION and not upgrades.livery_payments.is_empty() and _backup_suffix.is_empty():
		_backup_suffix = ".v6.bak"
	# Preserve legacy/corrupt files before their first replacement. Failure to
	# make a backup leaves the source file untouched and reports a save error.
	if not _backup_suffix.is_empty():
		var backup_path := save_path + _backup_suffix
		if DirAccess.dir_exists_absolute(backup_path):
			return ERR_ALREADY_EXISTS
		var backup_index := 0
		while FileAccess.file_exists(backup_path) and FileAccess.get_file_as_string(backup_path) != FileAccess.get_file_as_string(save_path):
			backup_index += 1
			backup_path = save_path + _backup_suffix + ".%d" % backup_index
		if not FileAccess.file_exists(backup_path):
			var backup_error := DirAccess.copy_absolute(save_path, backup_path)
			if backup_error != OK:
				return backup_error
		_backup_suffix = ""
	# Publish the new format in memory only when its atomic replacement succeeds.
	var pending := ConfigFile.new()
	for section in _records.get_sections():
		for key in _records.get_section_keys(section):
			pending.set_value(section, key, _records.get_value(section, key))
	if not upgrades.write_config(pending):
		return ERR_INVALID_DATA
	var version := LIVERY_SAVE_VERSION if pending.get_value("upgrades","version") == 5 else SAVE_VERSION
	pending.set_value("records", "version", version)
	pending.set_value("records", "recent", stage_ids[last_played_stage] if has_played_stage else "")
	for i in range(stage_attempt_counts.size()):
		var section := "stage/" + stage_ids[i]
		pending.set_value(section, "attempts", stage_attempt_counts[i])
		pending.set_value(section, "score", stage_best_scores[i])
		pending.set_value(section, "rank", stage_best_ranks[i])
		pending.set_value(section, "perfect", stage_perfect_marks[i])
		pending.set_value(section, "commission", commissions[i])
	var temporary_path := save_path + ".tmp"
	var write_error := pending.save(temporary_path)
	if write_error != OK:
		return write_error
	var written_revision := FileAccess.get_sha256(temporary_path)
	if written_revision.is_empty():
		return ERR_FILE_CANT_READ
	write_error = DirAccess.rename_absolute(temporary_path, save_path)
	if write_error == OK:
		_records = pending
		_loaded_revision = written_revision
	return write_error


func _load_records() -> bool:
	if save_path.is_empty():
		return true
	var config := ConfigFile.new()
	var load_error := config.load(save_path)
	if load_error != OK:
		if load_error == ERR_FILE_NOT_FOUND:
			return true
		if load_error == ERR_PARSE_ERROR:
			_backup_suffix = ".invalid.bak"
			return true
		save_error = load_error
		return false
	var version: Variant = config.get_value("records", "version", 0)
	if not (version is int) or version not in [1, 2, 3, 4, 5, SAVE_VERSION, LIVERY_SAVE_VERSION]:
		# Never replace an unknown/future schema with default records.
		save_error = ERR_UNAVAILABLE
		return false
	if version == 1:
		_backup_suffix = ".v1.bak"
		for i in range(LEGACY_STAGE_IDS.size()):
			for key in ["attempts", "score", "rank", "perfect"]:
				if config.has_section_key(str(i), key):
					_records.set_value("stage/" + LEGACY_STAGE_IDS[i], key, config.get_value(str(i), key))
		var legacy_recent: Variant = config.get_value("records", "recent", -1)
		if legacy_recent is int and legacy_recent >= 0 and legacy_recent < LEGACY_STAGE_IDS.size():
			_records.set_value("records", "recent", LEGACY_STAGE_IDS[legacy_recent])
	else:
		_records = config
		if version < SAVE_VERSION: _backup_suffix = ".v%d.bak" % version
	var ledger_versions := {4:2, 5:3, SAVE_VERSION:4, LIVERY_SAVE_VERSION:5}
	if ledger_versions.has(version):
		var ledger_version: Variant = config.get_value("upgrades", "version", 0)
		if not ledger_version is int or ledger_version != ledger_versions[version]:
			return false
	if not upgrades.read_config(_records):
		return false
	var recent: Variant = _records.get_value("records", "recent", "")
	if recent is String and not stage_ids.has(recent):
		recent = Campaign.RETIRED_RECENT.get(recent,recent)
	if recent is String and stage_ids.has(recent):
		last_played_stage = stage_ids.find(recent)
		has_played_stage = true
	for i in range(stage_attempt_counts.size()):
		var section := "stage/" + stage_ids[i]
		var attempts: Variant = _records.get_value(section, "attempts", 0)
		var score: Variant = _records.get_value(section, "score", -1)
		var rank: Variant = _records.get_value(section, "rank", 0)
		var perfect: Variant = _records.get_value(section, "perfect", false)
		if attempts is int:
			stage_attempt_counts[i] = maxi(0, attempts)
		if score is int:
			stage_best_scores[i] = clampi(score, -1, 100)
		if rank is int:
			stage_best_ranks[i] = clampi(rank, 0, 3)
		if perfect is bool:
			stage_perfect_marks[i] = perfect
		var commission: Variant = _records.get_value(section, "commission", false)
		commissions[i] = commission is bool and commission
	return true
