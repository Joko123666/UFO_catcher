extends "res://scripts/verify_entry_full_playtest.gd"

const ComparisonPolicy := preload("res://scripts/verify_field_balance_policy.gd")
const ComparisonExecutor := preload("res://scripts/verify_field_balance_executor.gd")
const ComparisonFields := preload("res://scripts/verify_field_balance_controller.gd")
var services_installed := false
var metrics: Dictionary = {}
var metric_reports: Array = []

func scenarios() -> Array:
	var result: Array=[]
	for stage in [4,5]:
		for support in (["on"] if stage==4 else ["on","off"]):
			for strategy in ["both","no_anti","no_slow","none"]:
				result.append({"id":"M%d_%s_%s" % [stage,support,strategy],"stage":stage,"observe":true,"support":support,"fields":strategy,"downgrade":-1})
	result.append({"id":"M5_rotation_off_both","stage":5,"observe":true,"support":"rotation_off","fields":"both","downgrade":-1})
	result.append({"id":"M5_on_slow_base","stage":5,"observe":true,"support":"on","fields":"both","downgrade":6})
	if plan==2: result.append({"id":"M5_on_anti_base","stage":5,"observe":true,"support":"on","fields":"both","downgrade":7})
	return result

func install_services() -> void:
	if services_installed:return
	var old: Node=scene.beam_executor
	var next:=ComparisonExecutor.new(); scene.add_child(next)
	next.setup(old.beam_controller,old.beam_loadout,old.target_controller,old.target_states,old.object_data,old.beam_range,old.target_margin)
	next.fuel_spend_requested.connect(scene.resource_state.spend_fuel)
	next.fuel_spend_requested.connect(beam_paid)
	scene.beam_executor=next;old.free()
	old=scene.field_controller
	var fields:=ComparisonFields.new();scene.add_child(fields)
	fields.setup(old.target_states,old.validate_position);fields.visibility_query=old.visibility_query;fields.upgrades=old.upgrades
	fields.fuel_spend_requested.connect(scene.resource_state.spend_fuel)
	fields.fuel_spend_requested.connect(field_paid)
	fields.field_deployed.connect(scene.tutorial_flow.notify_field_deployed)
	fields.field_deployed.connect(field_installed)
	fields.slow_applied.connect(scene.tutorial_flow.observe_field_slowdown)
	fields.slow_applied.connect(slow_contact)
	scene.field_controller=fields;scene.target_controller.field_controller=fields
	scene.field_placement.field_controller=fields
	old.free()
	services_installed=true

func prepare_scenario(scenario: Dictionary) -> bool:
	install_services()
	if not super.prepare_scenario(scenario):return false
	policy=ComparisonPolicy.new();policy.profile=profile.duplicate(true);policy.require_observation=true
	policy.omit_slow=scenario.fields in ["no_slow","none"]
	policy.omit_anti=scenario.fields in ["no_anti","none"]
	scene.beam_executor.enable_handoff=scenario.support!="off"
	scene.field_controller.downgrade_kind=int(scenario.downgrade)
	preparation_log[-1]["case_id"]=scenario.id;write_preparation()
	metrics={"case":scenario.duplicate(true),"deployments":[],"fuel_by_beam":[0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0],"slow_contact_seconds":0.0,"anti_contact_seconds":0.0,"anti_overlap_beam_support_seconds":0.0,"rotation_support_seconds":0.0,"translation_support_seconds":0.0,"max_slow_spin":0.0,"max_slow_speed":0.0}
	return true

func configure_support(scenario: Dictionary) -> void:
	# Called after world creation. No production source or policy timer changes.
	for state in scene.target_states:
		if scenario.support!="on": state.body.set_meta("rotation_support",false)
	metrics["actual_rotation_enabled"]=scene.target_states.any(func(state):return bool(state.body.get_meta("rotation_support",false)))
	metrics["actual_handoff_enabled"]=scene.beam_executor.enable_handoff

func play_briefing(scenario: Dictionary,run_seed: int,profile_name: String) -> void:
	configure_support(scenario)
	await super.play_briefing(scenario,run_seed,profile_name)

func beam_paid(amount: float) -> void:
	if metrics.is_empty():return
	metrics.fuel_by_beam[scene.selected_beam]+=amount*scene.beam_loadout.upgrades.global_fuel()
func field_paid(amount: float) -> void:
	if metrics.is_empty():return
	metrics.fuel_by_beam[scene.selected_beam]+=amount*scene.beam_loadout.upgrades.global_fuel()
func field_installed(kind: int) -> void:
	if metrics.is_empty():return
	var field=scene.field_controller.fields[kind]
	metrics.deployments.append({"time":time,"kind":kind,"center":field.global_position,"duration":field.duration,"radius":field.radius,"slow_multiplier":field.slow_multiplier,"gravity_scale":field.gravity_scale,"cost":scene.field_controller.effective_cost(kind),"selected_target":scene.selected_target})
func slow_contact(_state,delta: float,speed: float,spin: float) -> void:
	if metrics.is_empty():return
	metrics.slow_contact_seconds+=delta
	metrics.max_slow_speed=maxf(metrics.max_slow_speed,speed)
	metrics.max_slow_spin=maxf(metrics.max_slow_spin,spin)

func evaluate_tick() -> void:
	super.evaluate_tick()
	if scene.stage_phase!=1:return
	var executor=scene.beam_executor
	if executor.rotation_active:metrics.rotation_support_seconds+=1.0/60.0
	if executor.transfer_active:metrics.translation_support_seconds+=1.0/60.0
	for i in range(scene.target_states.size()):
		var state=scene.target_states[i]
		if not state.is_available() or state.health<=0 or state.body.freeze:continue
		var exposure: float=scene.field_controller.get_strength(7,state.body.global_position)/60.0
		metrics.anti_contact_seconds+=exposure
		var protected: bool=(executor.rotation_active and executor.rotation_target==i) or (executor.transfer_active and executor.transfer_target==i)
		if executor.last_hit_index==i:
			protected=protected or executor.last_hit_beam in [4,5] or (executor.last_hit_beam in [2,3] and bool(state.body.get_meta("rotation_support",false)))
		if protected:metrics.anti_overlap_beam_support_seconds+=exposure

func final_targets() -> Array:
	var result:=super.final_targets()
	metrics["id"]=entry_sessions[-1].id;metrics["success"]=scene.stage_success
	metrics["paid_levels"]=scene.beam_loadout.upgrades.levels.duplicate(true)
	metrics["resolved_slow"]=scene.field_controller.field_config(6)
	metrics["resolved_anti"]=scene.field_controller.field_config(7)
	metric_reports.append(metrics.duplicate(true))
	FileAccess.open(output+"/field_metrics.json",FileAccess.WRITE).store_string(JSON.stringify({"reports":metric_reports},"\t"))
	entry_sessions[-1]["recovery_policy"]="complex_v1_predeclared_field_omissions"
	FileAccess.open(output+"/entry_sessions.json",FileAccess.WRITE).store_string(JSON.stringify({"sessions":entry_sessions},"\t"))
	return result
