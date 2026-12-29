extends RefCounted

# Explicit component-test setup, separate from fresh-player progression tests.
const Data := preload("res://scripts/recovery/recovery_data.gd")

static func unlock_all(scene: Node, classic_keys := false) -> void:
	for stage in Data.STAGE_CONFIGS:
		scene.progress_tracker.upgrades.record_clear(stage.id)
	scene.progress_tracker.upgrades.legacy_keys = classic_keys
	scene.recovery_menu.upgrades = scene.progress_tracker.upgrades

static func three_targets(scene: Node) -> void:
	scene._start_test_stage([{"type":0},{"type":0},{"type":2}])
