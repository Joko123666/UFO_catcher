extends "res://scripts/verify_human_playtest.gd"

# Evaluation-only instrumentation: these exact values never enter the policy.
var diagnostic: Array = []
var last_lesson := ""
var next_record := 0.0

func _initialize() -> void:
	profiles = ["learning"]
	repetitions = 1
	filter = "T0"
	super._initialize()

func update_controller() -> void:
	if time < next_record: next_record = minf(next_record, time + 1.0)
	var lesson := str(scene.view_state.tutorial_hint)
	if time >= next_record or lesson != last_lesson:
		last_lesson = lesson
		next_record = time + 1.0
		var body: RigidBody2D = scene.target
		var preview: Dictionary = scene.beam_executor.get_aim_preview()
		var minimum_range: float = body.global_position.distance_to(scene.beam_emitter_pivot.global_position) - scene.EMITTER_TIP_DISTANCE
		diagnostic.append({"profile": profiles[0], "time": time, "lesson": lesson, "position": body.global_position, "velocity": body.linear_velocity,
			"rotation_deg": rad_to_deg(body.rotation), "angular_velocity": body.angular_velocity, "beam": scene.selected_beam,
			"minimum_center_range": minimum_range, "beam_range": scene.BEAM_RANGE, "preview_hit": preview.index,
			"actual_hit_beam": scene.beam_executor.last_hit_beam, "fuel": scene.fuel, "health": scene.target_states[0].health,
			"transport_used": scene.tutorial_flow.transport_used, "transport_start_x": scene.tutorial_flow.transport_start_x})
		var file := FileAccess.open(output + "/diagnostic_" + profiles[0] + ".json", FileAccess.WRITE)
		file.store_string(JSON.stringify(diagnostic, "\t"))
	super.update_controller()
