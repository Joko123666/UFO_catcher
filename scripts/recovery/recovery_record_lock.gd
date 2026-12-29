extends RefCounted

var _path := ""
var _owner := ""


func acquire(save_path: String) -> Error:
	_path = ProjectSettings.globalize_path(save_path) + ".lock"
	_owner = "owner-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_remove_abandoned_lock()
	if DirAccess.dir_exists_absolute(_path):
		return ERR_BUSY
	# Publish a nonempty directory atomically so another writer never sees
	# a newly acquired lock without its owner, even if this process exits.
	var candidate := _path + "." + _owner
	var error := DirAccess.make_dir_absolute(candidate)
	if error != OK:
		return error
	var marker := FileAccess.open(candidate.path_join(_owner), FileAccess.WRITE)
	if marker == null:
		error = FileAccess.get_open_error()
		DirAccess.remove_absolute(candidate)
		return error
	marker.close()
	error = DirAccess.rename_absolute(candidate, _path)
	if error != OK:
		DirAccess.remove_absolute(candidate.path_join(_owner))
		DirAccess.remove_absolute(candidate)
		if DirAccess.dir_exists_absolute(_path):
			return ERR_BUSY
	return error


func release() -> void:
	# Remove only this acquisition's marker. A new owner's nonempty
	# directory cannot be removed by a late cleanup.
	if DirAccess.remove_absolute(_path.path_join(_owner)) == OK:
		DirAccess.remove_absolute(_path)


func _remove_abandoned_lock() -> void:
	if not DirAccess.dir_exists_absolute(_path):
		return
	var files := DirAccess.get_files_at(_path)
	if files.is_empty():
		DirAccess.remove_absolute(_path)
		return
	if files.size() != 1:
		return
	var parts := files[0].split("-")
	if parts.size() != 3 or parts[0] != "owner" or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return
	var owner_pid := int(parts[1])
	if owner_pid > 0 and not OS.is_process_running(owner_pid):
		if DirAccess.remove_absolute(_path.path_join(files[0])) == OK:
			DirAccess.remove_absolute(_path)
