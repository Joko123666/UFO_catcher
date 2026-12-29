extends RefCounted

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const TargetArt := preload("res://scripts/recovery/recovery_target_art.gd")
static var cached_targets: Array[Texture2D] = []


static func load_all() -> Dictionary:
	if cached_targets.is_empty():
		var atlas: Image = load(TargetArt.EarthArt.ATLAS_PATH)
		for data in RecoveryData.RECOVERY_OBJECTS:
			cached_targets.append(TargetArt.make_texture(data, atlas))

	return {
		"background": _load_texture(RecoveryData.BACKGROUND_TEXTURE_PATH),
		"alien": _load_texture(RecoveryData.ALIEN_TEXTURE_PATH),
		"ufo": _load_texture(RecoveryData.UFO_TEXTURE_PATH),
		"beam_emitter": _load_texture(RecoveryData.BEAM_EMITTER_TEXTURE_PATH),
		"recovery_box": _load_texture(RecoveryData.RECOVERY_BOX_TEXTURE_PATH),
		"targets": cached_targets.duplicate(),
		"rock": _load_texture(RecoveryData.ROCK_TEXTURE_PATH),
		"spike": _load_texture(RecoveryData.SPIKE_TEXTURE_PATH),
		"wind_fan": _load_texture(RecoveryData.WIND_FAN_TEXTURE_PATH),
	}


static func _load_texture(path: String) -> Texture2D:
	var texture := ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE) as Texture2D
	if texture == null:
		push_warning("Texture load failed: %s" % path)
	return texture
