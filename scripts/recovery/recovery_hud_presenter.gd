extends RefCounted

# Fill the existing shared snapshot. No scene root, signals or cached body references.
const View := preload("res://scripts/recovery/recovery_view_state.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Resources := preload("res://scripts/recovery/recovery_resource_state.gd")
const Mission := preload("res://scripts/recovery/recovery_mission_state.gd")
const Stage := preload("res://scripts/recovery/recovery_stage_flow.gd")
const Targets := preload("res://scripts/recovery/recovery_target_controller.gd")
const Loadout := preload("res://scripts/recovery/recovery_beam_loadout.gd")
const Executor := preload("res://scripts/recovery/recovery_beam_executor.gd")
const Observation := preload("res://scripts/recovery/recovery_observation_controller.gd")
const Fields := preload("res://scripts/recovery/recovery_field_controller.gd")
const Placement := preload("res://scripts/recovery/recovery_field_placement.gd")


static func set_modes(view: View, practice: bool, recovery: bool, sandbox: bool) -> void:
	view.practice_mode = practice
	view.recovery_practice = recovery
	view.sandbox_mode = sandbox


static func update_status(view: View, resources: Resources, mission: Mission, targets: Targets, flow: Stage) -> void:
	view.fuel_capacity = resources.fuel_capacity
	view.fuel = resources.fuel
	view.ufo_hull = resources.ufo_hull
	view.max_hull = resources.max_hull
	view.minimum_fuel_line = Data.ESCAPE_FUEL_RESERVE * resources.fuel_multiplier
	view.last_damage_message = resources.last_damage_message
	view.stage_finished = mission.finished
	view.stage_message = mission.message
	view.recovered_count = mission.recovered_count
	view.selected_target = targets.selected_index
	view.selected_target_type_index = targets.get_selected_type_index()
	view.target_type_indices = targets.get_type_indices()
	view.target_recovered = targets.get_recovered_flags()
	view.target_data = targets.get_target_data(targets.selected_index)
	view.target_count = targets.get_target_count()
	var escaping := flow.phase == Data.PHASE_ESCAPE
	view.target_health = flow.escape_cargo_integrity if escaping else targets.get_selected_health()
	view.target_max_health = 100.0 if escaping else targets.get_selected_max_health()


static func update_equipment(view: View, loadout: Loadout, executor: Executor, observation: Observation,
		preview_enabled: bool, firing: bool) -> void:
	view.beam_fuel_cost = loadout.actual_fuel_cost()
	view.selected_beam = loadout.selected_beam
	view.beam_power_index = loadout.power_index
	view.beam_power_force = loadout.get_power_force()
	view.beam_power_fuel = loadout.get_power_fuel()
	view.beam_angle = loadout.angle
	view.beam_key_slots = loadout.key_slots()
	view.available_beams = loadout.get_available_beams()
	view.available_beam_names = loadout.format_available_beams()
	view.beam_firing = firing
	view.beam_fx_time = executor.fx_time
	view.observation_active = preview_enabled and observation.active
	view.observation_ray = observation.ray if view.observation_active else {}
	view.field_mode = loadout.is_field()
	view.field_distance = loadout.field_distance
	view.action_feedback = loadout.feedback


static func update_preview(view: View, preview_enabled: bool, executor: Executor, observation: Observation,
		fields: Fields, placement: Placement) -> void:
	var aim := executor.get_aim_preview() if preview_enabled else {}
	aim.erase("prop")
	view.observation_target = observation.get_display(int(aim.get("index", -1)), view.selected_target) if preview_enabled else {}
	var show_aim := preview_enabled and not view.observation_active
	view.aim_preview = aim if show_aim and not view.field_mode else {}
	view.field_preview = placement.get_preview(view.fuel) if show_aim and view.field_mode else {}
	view.active_fields = fields.get_snapshot()
	view.field_feedback = fields.feedback


static func update_route(view: View, flow: Stage, stage: Dictionary, winds: Array[Area2D],
		livery: String, fire_pressed: bool) -> void:
	view.stage = stage
	view.wind_force = Vector2.ZERO
	for area in winds:
		var force: Vector2 = area.get_meta("force")
		if force.length_squared() > view.wind_force.length_squared():
			view.wind_force = force
	view.phase = flow.phase
	view.phase_name = flow.get_phase_name()
	view.deployment_label = flow.deployment_label
	view.deployment_anchor = flow.deployment_anchor
	view.arrival_notice = flow.has_deployment and flow.phase == Data.PHASE_RECOVERY and flow.phase_time < 4.0 and not fire_pressed
	view.corridor_center = flow.get_stage_corridor_center()
	view.flight = flow.flight.snapshot() if flow.phase != Data.PHASE_RECOVERY else {}
	if not view.flight.is_empty():
		view.flight.livery = livery
	view.escape_cargo_integrity = flow.escape_cargo_integrity
