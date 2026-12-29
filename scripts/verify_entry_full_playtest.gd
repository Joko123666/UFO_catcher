extends "res://scripts/verify_entry_minigame_playtest.gd"

const CombinedPolicy := preload("res://scripts/verify_entry_complex_policy.gd")
var entry_trace: Array = []
func scenarios() -> Array:
	return [{"id":"T0","stage":0},{"id":"M1_central","stage":1,"deployment_site":0},
		{"id":"M2_central","stage":2,"deployment_site":0},{"id":"M3","stage":3},
		{"id":"M4","stage":4,"observe":true},{"id":"M5","stage":5,"observe":true}]

func prepare_scenario(scenario: Dictionary) -> bool:
	if not super.prepare_scenario(scenario):return false
	entry_trace=[]
	if scenario.stage>=4:
		policy=CombinedPolicy.new();policy.profile=profile.duplicate(true);policy.require_observation=true
	return true

func execute(command: Dictionary) -> void:
	if command.kind=="power":
		tap("beam_power_up" if command.direction>0 else "beam_power_down")
		policy.applied(command)
	else:super.execute(command)

func evaluate_tick() -> void:
	super.evaluate_tick()
	# Output only: exact evaluation never reaches the delayed policy.
	if scene.stage_phase==0:
		var state: Dictionary = scene.stage_flow.flight.snapshot()
		state.time = time
		entry_trace.append(state)

func final_targets() -> Array:
	var result := super.final_targets()
	var id: String=entry_sessions[-1].id
	entry_sessions[-1]["recovery_policy"]="complex_v1" if active_deployment.stage>=4 else "v3"
	# The free-flight approach records its first visible frame in entry_trace.
	entry_sessions[-1]["approach_start"] = {} if entry_trace.is_empty() else entry_trace[0].duplicate(true)
	entry_sessions[-1]["minigame_completed"]=not arrival.is_empty()
	FileAccess.open(output+"/entry_sessions.json",FileAccess.WRITE).store_string(JSON.stringify({"sessions":entry_sessions},"\t"))
	FileAccess.open(output+"/"+id+"_entry_evaluation.json",FileAccess.WRITE).store_string(JSON.stringify({"samples":entry_trace},"\t"))
	for i in range(result.size()):
		var body=scene.target_states[i].body
		result[i]["angle_radians"]=body.rotation if is_instance_valid(body) else null
	return result
