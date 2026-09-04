extends RefCounted

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")


static func load_all() -> Dictionary:
	var target_textures: Array[Texture2D] = []
	for path in RecoveryData.TARGET_TEXTURE_PATHS:
		target_textures.append(_load_texture(path))

	return {
		"background": _load_texture(RecoveryData.BACKGROUND_TEXTURE_PATH),
		"alien": _load_texture(RecoveryData.ALIEN_TEXTURE_PATH),
		"ufo": _load_texture(RecoveryData.UFO_TEXTURE_PATH),
		"beam_emitter": _load_texture(RecoveryData.BEAM_EMITTER_TEXTURE_PATH),
		"recovery_box": _load_texture(RecoveryData.RECOVERY_BOX_TEXTURE_PATH),
		"targets": target_textures,
		"rock": _load_texture(RecoveryData.ROCK_TEXTURE_PATH),
		"spike": _load_texture(RecoveryData.SPIKE_TEXTURE_PATH),
		"wind_fan": _load_texture(RecoveryData.WIND_FAN_TEXTURE_PATH),
	}


static func _load_texture(path: String) -> Texture2D:
	var texture := ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE) as Texture2D
	if texture == null:
		push_warning("Texture load failed: %s" % path)
	return texture
