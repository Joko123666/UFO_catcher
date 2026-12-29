extends "res://scripts/verify_transfer_tuning_playtest.gd"

const EntryPolicy := preload("res://scripts/verify_entry_minigame_policy.gd")
var entry_sessions: Array = []
func prepare_scenario(scenario: Dictionary) -> bool:
	if not super.prepare_scenario(scenario):return false
	policy=EntryPolicy.new();policy.profile=profile.duplicate(true)
	return true
func final_targets() -> Array:
	var result := super.final_targets()
	entry_sessions.append({"id":"%s_%s_none_%d" % [profiles[0],active_deployment.id,rng.seed],"entry_hits":arrival.get("entry_hits",-1),"arrival":arrival.duplicate(true),"entry_policy":"visible_lane_dodge_v1","recovery_policy":"unchanged_v3","success":scene.stage_success})
	FileAccess.open(output+"/entry_sessions.json",FileAccess.WRITE).store_string(JSON.stringify({"sessions":entry_sessions},"\t"))
	return result
