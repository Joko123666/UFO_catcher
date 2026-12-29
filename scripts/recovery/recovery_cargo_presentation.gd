extends RefCounted

# Presentation only. Read current controllers without storing scene references.
const View := preload("res://scripts/recovery/recovery_view_state.gd")
const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const Targets := preload("res://scripts/recovery/recovery_target_controller.gd")
const Capture := preload("res://scripts/recovery/recovery_capture_controller.gd")
const Fields := preload("res://scripts/recovery/recovery_field_controller.gd")
const Placement := preload("res://scripts/recovery/recovery_field_placement.gd")
const Executor := preload("res://scripts/recovery/recovery_beam_executor.gd")
const Observation := preload("res://scripts/recovery/recovery_observation_controller.gd")
const CargoGuidance := preload("res://scripts/recovery/recovery_cargo_guidance.gd")
const TargetAura := preload("res://scripts/recovery/recovery_target_aura.gd")


static func sync_effects(view: View, preview_enabled: bool, targets: Targets,
		fields: Fields, beams: Executor, observation: Observation) -> void:
	view.affected_fields.clear()
	for index in targets.target_states.size():
		var state := targets.target_states[index]
		if not state.is_body_valid():
			continue
		if not state.is_available() or state.health <= 0 or state.body.freeze:
			TargetAura.sync(state.body, Color.TRANSPARENT, Color.TRANSPARENT, 0.0)
			continue
		var ray := Color.TRANSPARENT
		if view.observation_active and observation.hit_index == index:
			ray = Observation.BEAM_COLOR
		elif view.beam_firing and beams.last_hit_index == index:
			ray = RecoveryData.BEAMS[beams.last_hit_beam].color
		var field := Color.TRANSPARENT
		for kind in RecoveryData.FIELDS:
			var strength := fields.get_strength(kind, state.body.global_position)
			if strength > 0:
				if not state.on_turntable or kind != RecoveryData.ANTIGRAVITY_FIELD_INDEX:
					field = TargetAura.field_tint(kind, strength, field)
				var exposure := {"center": state.body.global_position, "kind": kind, "index": index}
				if kind == RecoveryData.ANTIGRAVITY_FIELD_INDEX:
					exposure["gravity"] = fields.get_gravity_multiplier(state.body.global_position)
				elif kind == RecoveryData.SLOW_FIELD_INDEX:
					for area in targets.wind_areas:
						if area.overlaps_body(state.body):
							exposure["wind"] = true
							break
				view.affected_fields.append(exposure)
		if not preview_enabled:
			field = Color.TRANSPARENT
			ray = Color.TRANSPARENT
		TargetAura.sync(state.body, ray, field, view.beam_fx_time)


static func update_guidance(view: View, preview_enabled: bool, targets: Targets, capture: Capture,
		fields: Fields, placement: Placement, beams: Executor, ground_y: float) -> void:
	var target := targets.get_selected_body()
	var selected_target := view.selected_target
	var selected_beam := view.selected_beam
	view.capture_hint = capture.capture_hint
	view.capture_detail = capture.capture_detail
	view.intake_index = capture.candidate_index
	view.intake_status = capture.intake_status
	view.cargo_guide = {}
	var ramp_lesson: bool = view.stage.get("id") in ["anti_intro","anti_practice"]
	var guided_cargo: bool = ramp_lesson or view.stage.get("turntable", false) or view.stage.get("id") in ["horizontal_intro", "horizontal_wind", "screen_lift_intro", "screen_lift_practice", "observatory"]
	if preview_enabled and guided_cargo and is_instance_valid(target):
		var anti_cost: float = fields.effective_cost(RecoveryData.ANTIGRAVITY_FIELD_INDEX) if ramp_lesson else 0.0
		if view.stage.id == "screen_lift_intro":
			view.screen_lift_cost = beams.beam_loadout.actual_fuel_cost(0)
			view.local_lift_cost = beams.beam_loadout.actual_fuel_cost(1)
		view.cargo_guide = CargoGuidance.resolve(
			view, targets.get_selected_state(), targets.collision_controller.get_target_world_bounds(selected_target),
			capture.get_recovery_zone_rect(), ground_y, view.beam_firing, anti_cost
		)
		if not view.cargo_guide.is_empty(): view.capture_hint = view.cargo_guide.text
	var selective_slowdown: bool = view.stage.get("selective_slowdown", false)
	var approach_detail: String = capture.get_field_approach_detail(selected_target, selective_slowdown)
	if selective_slowdown:
		_update_slowdown(view, preview_enabled, targets, capture, fields, placement, beams)
	if view.stage.get("field_planning",false) and not ramp_lesson:
		var anti_hint: String=capture.get_antigravity_hint(selected_target,fields.get_strength(RecoveryData.ANTIGRAVITY_FIELD_INDEX,target.global_position)>0 if is_instance_valid(target) else false)
		if not anti_hint.is_empty(): view.capture_hint=anti_hint
	if selective_slowdown and selected_beam in [0,1]:
		var recovery_hint: String = capture.get_slow_recovery_hint(selected_target)
		if recovery_hint.is_empty() and view.stage.get("central_lift_guidance",false):
			recovery_hint = capture.get_center_lift_hint(selected_target)
		if not recovery_hint.is_empty(): view.capture_hint = recovery_hint
	if view.stage.get("wind_transfer_guidance",false) and selected_beam in [0,1]:
		var wind_hint: String = capture.get_wind_lift_hint(selected_target)
		if not wind_hint.is_empty(): view.capture_hint = wind_hint
	if not approach_detail.is_empty() and capture.candidate_index < 0: view.capture_detail = approach_detail
	if selective_slowdown and not view.cargo_guide.is_empty() and view.cargo_guide.text != view.capture_hint:
		view.cargo_guide = {}
	view.transfer_support = beams.get_transfer_snapshot()
	view.stable_progress = capture.stable_hold / RecoveryData.RECOVERY_STABLE_DURATION


static func _update_slowdown(view: View, preview_enabled: bool, targets: Targets,
		capture: Capture, fields: Fields, placement: Placement, beams: Executor) -> void:
	var target := targets.get_selected_body()
	var selected_target := view.selected_target
	var slow_lesson: bool = view.stage.id in ["slow_intro","relay","anti_combo"]
	var controlled: bool = slow_lesson and beams.is_lateral_transfer(selected_target)
	var slowed: bool = is_instance_valid(target) and fields.get_strength(RecoveryData.SLOW_FIELD_INDEX, target.global_position) > 0
	var selective_hint: String = capture.get_selective_slowdown_hint(selected_target, slowed, controlled)
	var setup_hint := ""
	if view.field_mode and view.selected_beam == RecoveryData.SLOW_FIELD_INDEX and view.field_preview.get("target_armed", false):
		setup_hint = capture.get_slowdown_setup_hint(selected_target)
	var wind_setup := placement.wind_hint(selected_target, view.fuel)
	if not wind_setup.is_empty():
		view.capture_hint = wind_setup
	elif setup_hint.begins_with("상승 먼저") and not selective_hint.begins_with("감속 중"):
		view.capture_hint = setup_hint
	elif not selective_hint.is_empty(): view.capture_hint = selective_hint
	elif not setup_hint.is_empty(): view.capture_hint = setup_hint
	if preview_enabled and slow_lesson and is_instance_valid(target):
		view.cargo_guide = CargoGuidance.slow_step(view, targets.get_selected_state(),
			capture.get_recovery_zone_rect(), view.beam_firing, wind_setup, slowed)
		if not view.cargo_guide.is_empty(): view.capture_hint = view.cargo_guide.text
