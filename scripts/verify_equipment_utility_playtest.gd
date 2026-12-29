extends "res://scripts/verify_campaign_balance_playtest.gd"

const ComparisonFields := preload("res://scripts/verify_field_balance_controller.gd")
var downgrade_kind := -1
var services_installed := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--base-field="):
			downgrade_kind = int(arg.trim_prefix("--base-field="))
			if downgrade_kind not in [6,7]: push_error("Invalid field baseline"); quit(1); return
	super._initialize()

func prepare_scenario(scenario: Dictionary) -> bool:
	if not services_installed:
		var old: Node = scene.field_controller
		var fields := ComparisonFields.new(); scene.add_child(fields)
		fields.setup(old.target_states,old.validate_position)
		fields.visibility_query = old.visibility_query; fields.upgrades = old.upgrades
		fields.fuel_spend_requested.connect(scene.resource_state.spend_fuel)
		fields.field_deployed.connect(scene.tutorial_flow.notify_field_deployed)
		fields.slow_applied.connect(scene.tutorial_flow.observe_field_slowdown)
		scene.field_controller = fields; scene.target_controller.field_controller = fields
		scene.field_placement.field_controller = fields
		old.free(); services_installed = true
	scene.field_controller.downgrade_kind = downgrade_kind
	if not super.prepare_scenario(scenario): return false
	telemetry["base_field"] = downgrade_kind
	telemetry["paid_levels"] = scene.progress_tracker.upgrades.levels.duplicate()
	telemetry["anti_weighted_contact"] = 0.0
	telemetry["anti_overlap_support"] = 0.0
	telemetry["slow_overlap_lateral_brake"] = 0.0
	telemetry["deployments"] = []
	return true

func on_deployed(kind: int) -> void:
	super.on_deployed(kind)
	var field = scene.field_controller.fields[kind]
	telemetry.deployments.append({"time":time,"kind":kind,"radius":field.radius,
		"duration":field.duration,"slow_multiplier":field.slow_multiplier,"gravity_scale":field.gravity_scale})

func on_slow(state: RefCounted, delta: float, speed: float, spin: float) -> void:
	super.on_slow(state,delta,speed,spin)
	# A geometric overlap indicator; this does not claim equal braking strength.
	var capture = scene.capture_controller
	var automatic: bool = capture.get_approach_rect().has_point(state.body.global_position)
	if automatic and capture.visibility_query.is_valid():
		automatic = capture.visibility_query.call(capture.get_recovery_zone_rect().get_center(),state.body.global_position)
	var executor = scene.beam_executor
	var index: int = scene.target_states.find(state)
	automatic = automatic or (executor.lateral_braking and executor.transfer_target == index)
	if automatic: telemetry.slow_overlap_lateral_brake += delta

func evaluate_tick() -> void:
	super.evaluate_tick()
	if scene.stage_phase != 1: return
	var executor = scene.beam_executor
	for i in range(scene.target_states.size()):
		var state = scene.target_states[i]
		if not state.is_available() or state.health <= 0 or state.body.freeze: continue
		var exposure: float = scene.field_controller.get_strength(7,state.body.global_position)/60.0
		telemetry.anti_weighted_contact += exposure
		var supported: bool = (executor.rotation_active and executor.rotation_target == i) or (executor.transfer_active and executor.transfer_target == i)
		if executor.last_hit_index == i:
			supported = supported or executor.last_hit_beam in [4,5] or (executor.last_hit_beam in [2,3] and bool(state.body.get_meta("rotation_support",false)))
		if supported: telemetry.anti_overlap_support += exposure
