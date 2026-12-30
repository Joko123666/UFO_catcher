extends Node2D

const ScreenFlow := preload("res://scripts/recovery/recovery_screen_flow.gd")
var screen_flow: ScreenFlow = ScreenFlow.new()
var help_token := 0
var collection_token := 0
var briefing_token := 0
var field_contact: bool:
	get: return stage_lifecycle.field_contact
	set(value): stage_lifecycle.field_contact = value

const TestMenu := preload("res://scripts/recovery/recovery_test_menu.gd")
var test_menu: CanvasLayer:
	get: return screen_flow.layer(&"test_menu") as CanvasLayer
	set(value): screen_flow.track_layer(&"test_menu", value, RecoveryData.MODE_TEST_MENU)
var test_stage_index := 0
var upgrade_return_mode := RecoveryData.MODE_STAGE_SELECT
var upgrade_return_focus: Control
const MissionBriefing := preload("res://scripts/recovery/recovery_mission_briefing.gd")
@export var mission_briefing_enabled := true
var mission_briefing: CanvasLayer:
	get: return screen_flow.layer(&"mission_briefing") as CanvasLayer
	set(value): screen_flow.track_layer(&"mission_briefing", value, -1, _discard_mission_briefing)
var briefing_pending_attempt: bool:
	get: return stage_lifecycle.briefing_pending_attempt
const EventFlow:=preload("res://scripts/recovery/recovery_event_flow.gd")
@export var event_scenes_enabled:=true
var event_hooks_in_tests:=false
var event_flow: Node

const HelpOverlay := preload("res://scripts/recovery/recovery_help_overlay.gd")
var help_overlay: CanvasLayer:
	get: return screen_flow.layer(&"help_overlay") as CanvasLayer
	set(value): screen_flow.track_layer(&"help_overlay", value, -1, _close_help)

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryRules := preload("res://scripts/recovery/recovery_rules.gd")
const RecoveryFieldLab := preload("res://scripts/recovery/recovery_field_lab.gd")
const RecoverySandboxSetup := preload("res://scripts/recovery/recovery_sandbox_setup.gd")
const TestPicker := preload("res://scripts/recovery/recovery_test_picker.gd")
const RecoveryTestObjects := preload("res://scripts/recovery/recovery_test_objects.gd")
const RecoveryObstacles := preload("res://scripts/recovery/recovery_obstacles.gd")
var obstacles := RecoveryObstacles.new()

const SCREEN_SIZE := Vector2(1920, 1080)
const PLAY_SIZE := Vector2(1440, 1080)
const INFO_X := 1440.0
const INFO_WIDTH := 480.0
const GROUND_Y := 1000.0
const UFO_Y := RecoveryData.UFO_Y
const ENTRY_START_Y := RecoveryData.ENTRY_START_Y
const ESCAPE_TARGET_Y := RecoveryData.ESCAPE_TARGET_Y
const BEAM_RANGE := 980.0
const BEAM_WIDTH := 11.0
const BEAM_TARGET_MARGIN := 16.0
const MINIMUM_FUEL_LINE := RecoveryData.ESCAPE_FUEL_RESERVE
const PHASE_ENTRY := RecoveryData.PHASE_ENTRY
const PHASE_RECOVERY := RecoveryData.PHASE_RECOVERY
const PHASE_ESCAPE := RecoveryData.PHASE_ESCAPE
const PHASE_NAMES := RecoveryData.PHASE_NAMES
const RecoveryAssets := preload("res://scripts/recovery/recovery_assets.gd")
const RecoveryHud := preload("res://scripts/recovery/recovery_hud.gd")
const RecoveryMenu := preload("res://scripts/recovery/recovery_menu.gd")
const RecoveryWorldBuilder := preload("res://scripts/recovery/recovery_world_builder.gd")
const RecoveryBeamController := preload("res://scripts/recovery/recovery_beam_controller.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const RecoveryTargetController := preload("res://scripts/recovery/recovery_target_controller.gd")
const RecoveryCollisionController := preload("res://scripts/recovery/recovery_collision_controller.gd")
const RecoveryCaptureController := preload("res://scripts/recovery/recovery_capture_controller.gd")
const CargoPresentation := preload("res://scripts/recovery/recovery_cargo_presentation.gd")
const HudPresenter := preload("res://scripts/recovery/recovery_hud_presenter.gd")
const RecoveryStageFlow := preload("res://scripts/recovery/recovery_stage_flow.gd")
const StageLifecycle := preload("res://scripts/recovery/recovery_stage_lifecycle.gd")
const RecoveryViewState := preload("res://scripts/recovery/recovery_view_state.gd")
const RecoveryWorldOverlay := preload("res://scripts/recovery/recovery_world_overlay.gd")
const RecoveryProgressTracker := preload("res://scripts/recovery/recovery_progress_tracker.gd")
const RecoveryInputRouter := preload("res://scripts/recovery/recovery_input_router.gd")
const RecoveryBeamLoadout := preload("res://scripts/recovery/recovery_beam_loadout.gd")
const RecoveryFieldPlacement := preload("res://scripts/recovery/recovery_field_placement.gd")
const RecoveryFieldController := preload("res://scripts/recovery/recovery_field_controller.gd")
const RecoveryBeamExecutor := preload("res://scripts/recovery/recovery_beam_executor.gd")
const RecoveryObservationController := preload("res://scripts/recovery/recovery_observation_controller.gd")

const FieldProps := preload("res://scripts/recovery/recovery_field_props.gd")
const Region := preload("res://scripts/recovery/recovery_region.gd")
const RecoveryTutorialFlow := preload("res://scripts/recovery/recovery_tutorial_flow.gd")
const PracticeProgress := preload("res://scripts/recovery/recovery_practice_progress.gd")
const RecoveryResourceState := preload("res://scripts/recovery/recovery_resource_state.gd")
const RecoveryMissionState := preload("res://scripts/recovery/recovery_mission_state.gd")
const RecoveryUpgradeMenu := preload("res://scripts/recovery/recovery_upgrade_menu.gd")
const RecoveryUpgrades := preload("res://scripts/recovery/recovery_upgrades.gd")
const ShipAppearance := preload("res://scripts/recovery/recovery_ship_appearance.gd")
var ship_appearance: Node2D

const FORCE_SPEED_FALLOFF_START := RecoveryData.FORCE_SPEED_FALLOFF_START
const FORCE_REVERSE_BOOST := RecoveryData.FORCE_REVERSE_BOOST
const TARGET_MAX_FALL_SPEED := RecoveryData.TARGET_MAX_FALL_SPEED
const BEAM_FORCE_SCREEN_UP := RecoveryData.BEAM_FORCE_SCREEN_UP
const BEAM_FORCE_SCREEN_UP_MASS_ASSIST := RecoveryData.BEAM_FORCE_SCREEN_UP_MASS_ASSIST
const BEAM_FORCE_SCREEN_UP_MAX_SPEED := RecoveryData.BEAM_FORCE_SCREEN_UP_MAX_SPEED
const BEAM_FORCE_LOCAL_UP := RecoveryData.BEAM_FORCE_LOCAL_UP
const BEAM_FORCE_LOCAL_UP_MASS_ASSIST := RecoveryData.BEAM_FORCE_LOCAL_UP_MASS_ASSIST
const BEAM_FORCE_LOCAL_UP_MAX_SPEED := RecoveryData.BEAM_FORCE_LOCAL_UP_MAX_SPEED
const BEAM_FORCE_HORIZONTAL := RecoveryData.BEAM_FORCE_HORIZONTAL
const BEAM_FORCE_HORIZONTAL_MASS_ASSIST := RecoveryData.BEAM_FORCE_HORIZONTAL_MASS_ASSIST
const BEAM_FORCE_HORIZONTAL_MAX_SPEED := RecoveryData.BEAM_FORCE_HORIZONTAL_MAX_SPEED
const BEAM_FORCE_MAX_ANGULAR_SPEED := RecoveryData.BEAM_FORCE_MAX_ANGULAR_SPEED
const BEAM_ROTATION_TORQUE := RecoveryData.BEAM_ROTATION_TORQUE
const BEAM_ROTATION_MAX_SPEED := RecoveryData.BEAM_ROTATION_MAX_SPEED
const SLOW_FIELD_INDEX := RecoveryData.SLOW_FIELD_INDEX
const RECOVERY_DURATION := RecoveryData.RECOVERY_DURATION
const RECOVERY_STABLE_DURATION := RecoveryData.RECOVERY_STABLE_DURATION
const RECOVERY_MAX_LINEAR_SPEED := RecoveryData.RECOVERY_MAX_LINEAR_SPEED
const RECOVERY_MAX_ANGULAR_SPEED := RecoveryData.RECOVERY_MAX_ANGULAR_SPEED
const RECOVERY_ATTRACT_MARGIN := RecoveryData.RECOVERY_ATTRACT_MARGIN
const RECOVERY_ATTRACT_FORCE := RecoveryData.RECOVERY_ATTRACT_FORCE
const RECOVERY_ATTRACT_MAX_SPEED := RecoveryData.RECOVERY_ATTRACT_MAX_SPEED
const RECOVERY_ATTRACT_DAMPING := RecoveryData.RECOVERY_ATTRACT_DAMPING
const UFO_MAX_HULL := RecoveryData.UFO_MAX_HULL
const UFO_HULL_HIT_COOLDOWN := RecoveryData.UFO_HULL_HIT_COOLDOWN
const UFO_HULL_DAMAGE_SPEED := RecoveryData.UFO_HULL_DAMAGE_SPEED
const UFO_HULL_BOUNCE_FORCE := RecoveryData.UFO_HULL_BOUNCE_FORCE
const UFO_HULL_BOUNCE_MAX_SPEED := RecoveryData.UFO_HULL_BOUNCE_MAX_SPEED
const UFO_HULL_BOUNCE_ANGULAR_SPEED := RecoveryData.UFO_HULL_BOUNCE_ANGULAR_SPEED
const UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED := RecoveryData.UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED
const DAMAGE_DEBRIS_GRAVITY := RecoveryData.DAMAGE_DEBRIS_GRAVITY
const DAMAGE_EFFECT_PARTICLE_LIMIT := RecoveryData.DAMAGE_EFFECT_PARTICLE_LIMIT
const DAMAGE_SCREEN_FLASH_DURATION := RecoveryData.DAMAGE_SCREEN_FLASH_DURATION
const MODE_TITLE := RecoveryData.MODE_TITLE
const MODE_STAGE_SELECT := RecoveryData.MODE_STAGE_SELECT
const MODE_PLAYING := RecoveryData.MODE_PLAYING
const MODE_RESULT := RecoveryData.MODE_RESULT
const EMITTER_PIVOT_OFFSET := RecoveryData.EMITTER_PIVOT_OFFSET
const EMITTER_TIP_DISTANCE := RecoveryData.EMITTER_TIP_DISTANCE
const RECOVERY_BOX_OFFSETS := RecoveryData.RECOVERY_BOX_OFFSETS
const RECOVERY_BOX_HEIGHTS := RecoveryData.RECOVERY_BOX_HEIGHTS
const BEAMS := RecoveryData.BEAMS
const RECOVERY_OBJECTS := RecoveryData.RECOVERY_OBJECTS
const STAGE_CONFIGS := RecoveryData.STAGE_CONFIGS

var resource_state: RecoveryResourceState = RecoveryResourceState.new()
var fuel: float:
	get:
		return resource_state.fuel
	set(value):
		resource_state.fuel = value
var target_controller: RecoveryTargetController = RecoveryTargetController.new()
var selected_target: int:
	get:
		return target_controller.selected_index
	set(value):
		target_controller.selected_index = value
var target: RigidBody2D:
	get:
		return target_controller.get_selected_body()
var target_health: float:
	get:
		return target_controller.get_selected_health()
var target_max_health: float:
	get:
		return target_controller.get_selected_max_health()
var ufo_hull: float:
	get:
		return resource_state.ufo_hull
	set(value):
		resource_state.ufo_hull = value
var last_damage_message: String:
	get:
		return resource_state.last_damage_message
	set(value):
		resource_state.last_damage_message = value
var ui_mode: int:
	get: return screen_flow.mode
	set(value): screen_flow.mode = value
var selected_stage: int:
	get: return stage_lifecycle.selected_stage
	set(value): stage_lifecycle.selected_stage = value
var beam_loadout: RecoveryBeamLoadout = RecoveryBeamLoadout.new()
var selected_beam: int:
	get:
		return beam_loadout.selected_beam
	set(value):
		beam_loadout.selected_beam = value
var beam_power_index: int:
	get:
		return beam_loadout.power_index
	set(value):
		beam_loadout.power_index = value
var beam_angle: float:
	get:
		return beam_loadout.angle
	set(value):
		beam_loadout.angle = value
var stage_flow: RecoveryStageFlow = RecoveryStageFlow.new()
var stage_phase: int:
	get:
		return stage_flow.phase
	set(value):
		stage_flow.phase = value
var phase_time: float:
	get:
		return stage_flow.phase_time
	set(value):
		stage_flow.phase_time = value
var escape_cargo_integrity: float:
	get:
		return stage_flow.escape_cargo_integrity
	set(value):
		stage_flow.escape_cargo_integrity = value
var mission_state: RecoveryMissionState = RecoveryMissionState.new()
var stage_finished: bool:
	get:
		return mission_state.finished
	set(value):
		mission_state.finished = value
var stage_message: String:
	get:
		return mission_state.message
	set(value):
		mission_state.message = value
var capture_controller: RecoveryCaptureController = RecoveryCaptureController.new()
var recover_hold: float:
	get:
		return capture_controller.recover_hold
	set(value):
		capture_controller.recover_hold = value
var recovery_stable_hold: float:
	get:
		return capture_controller.stable_hold
	set(value):
		capture_controller.stable_hold = value
var recovered_count: int:
	get:
		return mission_state.recovered_count
	set(value):
		mission_state.recovered_count = value
var stage_success: bool:
	get:
		return mission_state.success
	set(value):
		mission_state.success = value
var failure_reason: String:
	get:
		return mission_state.failure_reason
	set(value):
		mission_state.failure_reason = value
var progress_tracker: RecoveryProgressTracker = RecoveryProgressTracker.new()
var result_score: int:
	get:
		return progress_tracker.result_score
	set(value):
		progress_tracker.result_score = value
var result_rank: int:
	get:
		return progress_tracker.result_rank
	set(value):
		progress_tracker.result_rank = value
var result_perfect: bool:
	get:
		return progress_tracker.result_perfect
	set(value):
		progress_tracker.result_perfect = value
var stage_perfect_marks: Array[bool]:
	get:
		return progress_tracker.stage_perfect_marks
	set(value):
		progress_tracker.stage_perfect_marks = value
var last_played_stage: int:
	get:
		return progress_tracker.last_played_stage
	set(value):
		progress_tracker.last_played_stage = value
var has_played_stage: bool:
	get:
		return progress_tracker.has_played_stage
	set(value):
		progress_tracker.has_played_stage = value
var stage_attempt_counts: Array[int]:
	get:
		return progress_tracker.stage_attempt_counts
	set(value):
		progress_tracker.stage_attempt_counts = value
var stage_best_scores: Array[int]:
	get:
		return progress_tracker.stage_best_scores
	set(value):
		progress_tracker.stage_best_scores = value
var stage_best_ranks: Array[int]:
	get:
		return progress_tracker.stage_best_ranks
	set(value):
		progress_tracker.stage_best_ranks = value
var target_states: Array[RecoveryTargetState] = []
var developer_mode := false
var collision_controller: RecoveryCollisionController = RecoveryCollisionController.new()
var damage_debris: Array[Dictionary]:
	get:
		return collision_controller.damage_debris
	set(value):
		collision_controller.damage_debris = value
var damage_ripples: Array[Dictionary]:
	get:
		return collision_controller.damage_ripples
	set(value):
		collision_controller.damage_ripples = value
var damage_screen_flash: float:
	get:
		return collision_controller.damage_screen_flash
	set(value):
		collision_controller.damage_screen_flash = value
var wind_areas: Array[Area2D] = []
var field_props := FieldProps.new()
var region_art := Region.new()
var mechanisms: Array[Node2D] = []
var recovery_background: Sprite2D
var background_texture: Texture2D
var alien_texture: Texture2D
var ufo_texture: Texture2D
var beam_emitter_texture: Texture2D
var recovery_box_texture: Texture2D
var target_textures: Array[Texture2D] = []
var rock_texture: Texture2D
var spike_texture: Texture2D
var wind_fan_texture: Texture2D

var ufo: Node2D
var beam_emitter_pivot: Node2D
var beam_controller: Node2D
var field_controller: RecoveryFieldController = RecoveryFieldController.new()
# Preview follows an explicitly armed target; deployed fields stay fixed.
var field_placement: RecoveryFieldPlacement = RecoveryFieldPlacement.new()
var field_target_index: int:
	get: return field_placement.target_index
	set(value): field_placement.target_index = value
var beam_executor: Node
var observation_controller: RecoveryObservationController = RecoveryObservationController.new()
var world_overlay: Node2D
var input_router: Node
var beam_line: Line2D
var feedback := preload("res://scripts/recovery/recovery_feedback.gd").new()
var closing_game := false
var beam_fx_lines: Array[Line2D] = []
var force_fx_ring: Line2D
var force_fx_arrow: Line2D
var force_fx_sparks: Array[Line2D] = []
var recovery_hud: CanvasLayer
var recovery_menu: CanvasLayer
var view_state: RecoveryViewState = RecoveryViewState.new()
var paused: bool:
	get: return screen_flow.paused
	set(value): screen_flow.paused = value
var practice_mode: bool:
	get: return stage_lifecycle.practice_mode
var recovery_practice: bool:
	get: return stage_lifecycle.recovery_practice
	set(value): stage_lifecycle.recovery_practice = value
var field_lab: RecoveryFieldLab:
	get: return screen_flow.layer(&"field_lab") as RecoveryFieldLab
	set(value): screen_flow.track_layer(&"field_lab", value, RecoveryData.MODE_FIELD_LAB)
var sandbox_setup: RecoverySandboxSetup:
	get: return screen_flow.layer(&"sandbox_setup") as RecoverySandboxSetup
	set(value): screen_flow.track_layer(&"sandbox_setup", value, RecoveryData.MODE_SANDBOX_SETUP)
var upgrade_menu: CanvasLayer:
	get: return screen_flow.layer(&"upgrade_menu") as CanvasLayer
	set(value): screen_flow.track_layer(&"upgrade_menu", value, RecoveryData.MODE_UPGRADES)
var sandbox_selection: Array[Dictionary] = [{"type": 28}, {"type": 29}, {"type": 31}]
var sandbox_features: Dictionary = RecoveryTestObjects.DEFAULT_FEATURES.duplicate()
var custom_stage: Dictionary:
	get: return stage_lifecycle.custom_stage
	set(value): stage_lifecycle.custom_stage = value
var practice_progress := PracticeProgress.new()
var practice_checkpoint: Array[bool]:
	get: return practice_progress.completed
const TrainingConsole := preload("res://scenes/ui/training_console.tscn")
const TrainingLessons := preload("res://scripts/recovery/recovery_training_lessons.gd")
var training_course: CanvasLayer
var training_checkpoint: int:
	get: return practice_progress.training_checkpoint
	set(value): practice_progress.training_checkpoint = value
var training_mastered: bool:
	get: return practice_progress.training_mastered
	set(value): practice_progress.training_mastered = value
var tutorial_flow: RecoveryTutorialFlow = RecoveryTutorialFlow.new()
var stage_lifecycle := StageLifecycle.new(progress_tracker, practice_progress, mission_state,
	stage_flow, tutorial_flow, target_controller)
var tutorial_step: int:
	get:
		return tutorial_flow.step
	set(value):
		tutorial_flow.step = value
var tutorial_waiting: bool:
	get:
		return tutorial_flow.waiting
	set(value):
		tutorial_flow.waiting = value


@export var boot_to_test_menu := false
@export var boot_to_training := false

func _ready() -> void:
	# Keep the controller and its menu responsive while SceneTree physics is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	progress_tracker.setup(RecoveryData.get_stage_ids(), "" if has_meta("test_mode") else "user://mission_records.cfg")
	_build_mission_state()
	_build_resource_state()
	_build_tutorial_flow()
	_build_beam_loadout()
	_build_input_router()
	screen_flow.name = "ScreenFlow"
	add_child(screen_flow)
	screen_flow.setup(input_router)
	screen_flow.suspension_started.connect(_prepare_screen_suspension)
	_load_textures()
	add_child(feedback)
	_build_world()
	stage_lifecycle.configure_equipment.connect(_configure_stage_equipment)
	stage_lifecycle.stage_stopped.connect(_stop_stage_world)
	stage_lifecycle.result_ready.connect(_show_result_screen)
	_build_hud()
	_build_menu()
	event_flow=EventFlow.new();event_flow.name="EventScenes";add_child(event_flow);event_flow.setup(screen_flow,progress_tracker)
	_set_ui_mode(MODE_TITLE)
	_update_hud()
	if boot_to_training:
		_start_training_course()
	elif boot_to_test_menu:
		_open_test_menu()


func _physics_process(delta: float) -> void:
	if paused:
		_update_beam_emitter()
		return

	if ui_mode != MODE_PLAYING:
		_update_beam_emitter()
		return

	if stage_finished:
		_update_hud()
		return
	if _training_active() and training_course.before_tick(delta):
		feedback.stop_beam()
		_update_hud()
		return

	if tutorial_waiting:
		_update_hud()
		return
	_update_damage_feedback(delta)
	beam_loadout.advance_feedback(delta)
	_update_beam_emitter()

	match stage_phase:
		PHASE_ENTRY:
			_update_entry_phase(delta)
		PHASE_RECOVERY:
			_update_recovery_phase(delta)
		PHASE_ESCAPE:
			_update_escape_phase(delta)

	_check_failure()
	if not stage_finished and _training_active(): training_course.after_tick(delta)
	_sync_field_aim()
	_update_hud()


func _build_mission_state() -> void:
	mission_state.name = "MissionState"
	add_child(mission_state)


func _build_resource_state() -> void:
	resource_state.name = "ResourceState"
	add_child(resource_state)


func _build_tutorial_flow() -> void:
	tutorial_flow.name = "TutorialFlow"
	add_child(tutorial_flow)


func _build_beam_loadout() -> void:
	beam_loadout.name = "BeamLoadout"
	add_child(beam_loadout)
	beam_loadout.static_state_changed.connect(_mark_hud_static_dirty)
	beam_loadout.locked_beam_requested.connect(_on_locked_beam_requested)
	beam_loadout.equipment_changed.connect(_on_equipment_changed)


func _on_locked_beam_requested(beam_name: String) -> void:
	stage_message = "%s은 아직 해금되지 않았습니다." % beam_name
	beam_loadout.notify(stage_message)


func _build_input_router() -> void:
	input_router = RecoveryInputRouter.new()
	input_router.name = "InputRouter"
	add_child(input_router)
	input_router.reset_requested.connect(_on_reset_requested)
	input_router.target_next_requested.connect(_on_target_next_requested)
	input_router.beam_cycle_requested.connect(_select_next_available_beam)
	input_router.beam_power_step_requested.connect(_on_beam_power_step_requested)
	input_router.beam_selected.connect(_on_beam_selected)


func _on_reset_requested() -> void:
	if paused or ui_mode == MODE_PLAYING or ui_mode == MODE_RESULT:
		_restart_current_stage()
	else:
		_set_ui_mode(MODE_TITLE)


func _build_world() -> void:
	var base_world := RecoveryWorldBuilder.build_base_world(
		self,
		SCREEN_SIZE,
		PLAY_SIZE,
		GROUND_Y,
		UFO_Y,
		_get_world_textures()
	)
	ufo = base_world["ufo"]
	recovery_background = base_world.background
	region_art.z_index = -90
	add_child(region_art)
	beam_emitter_pivot = base_world["beam_emitter_pivot"]
	ship_appearance = ShipAppearance.new()
	ship_appearance.name = "ShipUpgradeAppearance"
	ufo.add_child(ship_appearance)
	ship_appearance.attach(beam_emitter_pivot, base_world.hull_sprite)

	collision_controller.name = "CollisionController"
	add_child(collision_controller)
	collision_controller.setup(ufo, target_states, PLAY_SIZE)
	collision_controller.target_damaged.connect(_on_collision_target_damaged)
	collision_controller.ufo_damage_requested.connect(resource_state.damage_hull)

	beam_controller = RecoveryBeamController.new()
	beam_controller.name = "BeamController"
	add_child(beam_controller)
	beam_controller.setup(ufo, beam_emitter_pivot, GROUND_Y, BEAM_WIDTH)
	beam_controller.lift_clearance_query = func(body: RigidBody2D) -> float: return collision_controller.get_lift_clearance(body, _get_recovery_zone_rect())
	beam_controller.obstruction_query = obstacles.first_block
	beam_line = beam_controller.beam_line
	beam_fx_lines.assign(beam_controller.beam_fx_lines)
	force_fx_ring = beam_controller.force_fx_ring
	force_fx_arrow = beam_controller.force_fx_arrow
	force_fx_sparks.assign(beam_controller.force_fx_sparks)

	target_controller.name = "TargetController"
	add_child(target_controller)
	target_controller.setup(target_states, wind_areas, beam_controller, collision_controller)
	target_controller.target_selected.connect(_on_target_selected)
	target_controller.target_selection_cleared.connect(_on_target_selection_cleared)

	beam_executor = RecoveryBeamExecutor.new()
	beam_executor.name = "BeamExecutor"
	add_child(beam_executor)
	beam_executor.setup(
		beam_controller,
		beam_loadout,
		target_controller,
		target_states,
		RECOVERY_OBJECTS,
		BEAM_RANGE,
		BEAM_TARGET_MARGIN
	)
	beam_executor.fuel_spend_requested.connect(resource_state.spend_fuel)
	field_props.name = "FieldProps"
	add_child(field_props)
	beam_executor.prop_query = field_props.intercept
	observation_controller.name = "ObservationController"
	add_child(observation_controller)
	observation_controller.setup(target_states)

	field_controller.name = "FieldController"
	add_child(field_controller)
	field_controller.setup(target_states, _field_position_error)
	field_controller.visibility_query = obstacles.is_clear
	field_controller.fuel_spend_requested.connect(resource_state.spend_fuel)
	field_controller.field_deployed.connect(tutorial_flow.notify_field_deployed)
	field_controller.field_deployed.connect(func(kind: int): feedback.cue("slow" if kind == 6 else "float"))
	field_controller.slow_applied.connect(tutorial_flow.observe_field_slowdown)
	target_controller.field_controller = field_controller
	field_placement.setup(beam_loadout, target_controller, target_states, field_controller, obstacles, beam_emitter_pivot)

	capture_controller.name = "CaptureController"
	add_child(capture_controller)
	capture_controller.setup(ufo, target_states, collision_controller, beam_controller)
	capture_controller.capture_completed.connect(_on_capture_completed)

	world_overlay = RecoveryWorldOverlay.new()
	world_overlay.name = "WorldOverlay"
	add_child(world_overlay)
	world_overlay.setup(ufo, target_states, capture_controller, recovery_box_texture, PLAY_SIZE, GROUND_Y)

	stage_flow.name = "StageFlow"
	add_child(stage_flow)
	stage_flow.setup(ufo, target_states, PLAY_SIZE)
	stage_flow.phase_change_requested.connect(_set_stage_phase)
	stage_flow.stage_finish_requested.connect(_finish_stage)
	stage_flow.fuel_spend_requested.connect(resource_state.spend_fuel)
	stage_flow.ufo_damage_requested.connect(resource_state.damage_hull)
	stage_flow.stage_message_requested.connect(mission_state.set_message)
	stage_flow.damage_message_requested.connect(resource_state.set_damage_message)
	_rebuild_stage_world()


func _get_world_textures() -> Dictionary:
	return {
		"background": background_texture,
		"ufo": ufo_texture,
		"beam_emitter": beam_emitter_texture,
		"targets": target_textures,
		"rock": rock_texture,
		"spike": spike_texture,
		"wind_fan": wind_fan_texture,
	}


func _rebuild_stage_world() -> void:
	capture_controller.clear_slow_recovery()
	capture_controller.clear_wind_lift()
	observation_controller.clear()
	_clear_fields()
	target_controller.clear_selection(false)
	target_states.clear()
	wind_areas.clear()
	collision_controller.clear_feedback()
	mission_state.reset_recovery_count()
	_reset_capture_progress()

	var stage_world := RecoveryWorldBuilder.rebuild_stage_world(
		self,
		_get_active_stage(),
		_get_world_textures(),
		_on_target_impact
	)
	target_states.assign(stage_world["target_states"])
	mechanisms.assign(stage_world.mechanisms)
	region_art.rebuild(recovery_background, _get_active_stage(), background_texture)
	field_props.rebuild(_get_active_stage(), GROUND_Y, PLAY_SIZE.x)
	_update_developer_markers()
	obstacles.configure(_get_active_stage().get("obstacles", []), $Ground.contour)
	capture_controller.approach_brake = _get_active_stage().get("approach_brake", {}).duplicate()
	capture_controller.visibility_query = obstacles.is_clear
	wind_areas.assign(stage_world["wind_areas"])

	selected_target = 0
	_select_next_available_target()
	_mark_hud_static_dirty()


func _select_target_index(index: int) -> bool:
	return target_controller.select_index(index)


func _select_next_available_target() -> bool:
	return target_controller.select_next_available()


func _on_target_selected(_index: int, _body: RigidBody2D, _health: float, _max_health: float) -> void:
	_mark_hud_static_dirty()


func _on_target_selection_cleared() -> void:
	_mark_hud_static_dirty()


func _get_stage_target_count() -> int:
	return target_controller.get_target_count()


func _get_target_data(index: int) -> Dictionary:
	return target_controller.get_target_data(index)


func _get_target_bodies() -> Array[RigidBody2D]:
	return target_controller.get_target_bodies()


func _get_target_type_indices() -> Array[int]:
	return target_controller.get_type_indices()


func _get_target_health_values() -> Array[float]:
	return target_controller.get_health_values()


func _get_target_max_health_values() -> Array[float]:
	return target_controller.get_max_health_values()


func _get_target_recovered_flags() -> Array[bool]:
	return target_controller.get_recovered_flags()


func _find_beam_target(origin: Vector2, direction: Vector2) -> Dictionary:
	return beam_executor.find_target(origin, direction)




func _load_textures() -> void:
	var textures := RecoveryAssets.load_all()
	background_texture = textures["background"]
	alien_texture = textures["alien"]
	ufo_texture = textures["ufo"]
	beam_emitter_texture = textures["beam_emitter"]
	recovery_box_texture = textures["recovery_box"]
	target_textures = textures["targets"]
	rock_texture = textures["rock"]
	spike_texture = textures["spike"]
	wind_fan_texture = textures["wind_fan"]


func _build_hud() -> void:
	recovery_hud = RecoveryHud.new()
	recovery_hud.name = "HUD"
	add_child(recovery_hud)
	recovery_hud.setup(
		SCREEN_SIZE,
		INFO_X,
		INFO_WIDTH,
		alien_texture,
		wind_fan_texture,
		target_textures
	)


func _quit_game() -> void:
	if closing_game: return
	closing_game = true
	set_physics_process(false)
	await feedback.shutdown()
	get_tree().quit()


func _build_menu() -> void:
	recovery_menu = RecoveryMenu.new()
	recovery_menu.name = "MenuLayer"
	add_child(recovery_menu)
	recovery_menu.setup(SCREEN_SIZE)
	recovery_menu.upgrades = progress_tracker.upgrades
	recovery_menu.start_stage_requested.connect(_start_stage)
	recovery_menu.training_requested.connect(_start_training_course)
	recovery_menu.restart_requested.connect(_restart_current_stage)
	recovery_menu.settlement_retry_requested.connect(_retry_settlement)
	recovery_menu.upgrades_requested.connect(_open_upgrades)
	recovery_menu.help_requested.connect(_open_help)
	recovery_menu.mode_requested.connect(_request_ui_mode)
	recovery_menu.pause_requested.connect(_set_paused)
	recovery_menu.quit_requested.connect(_quit_game)
	if get_tree().current_scene == self and not has_meta("test_mode"):
		get_tree().auto_accept_quit = false
		get_tree().root.close_requested.connect(_quit_game)
	recovery_menu.developer_mode_requested.connect(_set_developer_mode)
	recovery_menu.set_developer_mode(developer_mode)

func _set_developer_mode(enabled: bool) -> void:
	developer_mode = enabled
	view_state.developer_mode = enabled
	if is_instance_valid(recovery_menu): recovery_menu.set_developer_mode(enabled)
	_update_developer_markers()

func _update_developer_markers() -> void:
	for state in target_states:
		if not state.is_available(): continue
		var marker := state.body.get_node_or_null("DeveloperCenter")
		if marker != null: marker.set_enabled(developer_mode)


func _get_menu_state() -> RecoveryViewState:
	view_state.developer_mode = developer_mode
	view_state.has_played_stage = progress_tracker.has_played_stage
	view_state.last_played_stage = progress_tracker.last_played_stage
	view_state.active_stage = selected_stage
	view_state.stage_attempt_counts = progress_tracker.stage_attempt_counts
	view_state.stage_best_scores = progress_tracker.stage_best_scores
	view_state.stage_best_ranks = progress_tracker.stage_best_ranks
	view_state.stage_perfect_marks = progress_tracker.stage_perfect_marks
	view_state.commissions = progress_tracker.commissions
	view_state.record_save_failed = progress_tracker.save_error != OK
	view_state.record_save_conflict = progress_tracker.save_error == ERR_ALREADY_IN_USE
	view_state.settlement_retry_allowed = progress_tracker.can_retry_settlement()
	view_state.wallet_balance = progress_tracker.upgrades.balance()
	view_state.money_reward = progress_tracker.last_money_reward
	view_state.settlement = progress_tracker.last_settlement.duplicate(true)
	HudPresenter.set_modes(view_state, practice_mode, recovery_practice, not custom_stage.is_empty())
	return view_state


func _leave_recovery_world() -> void:
	# Stop physics before transition releases the pause. Help and pause only
	# suspend the current mode and must preserve the pilot's velocities.
	_set_targets_frozen(true)
	_hide_beam_lines()
	_hide_force_effects()
	beam_executor.clear_transfer_support()
	collision_controller.clear_feedback()


func _set_ui_mode(next_mode: int) -> void:
	if next_mode != MODE_PLAYING:
		_record_active_practice()
		if ui_mode == MODE_PLAYING and not stage_finished:
			_leave_recovery_world()
		feedback.reset()
	screen_flow.transition(next_mode)
	if next_mode != MODE_PLAYING:
		observation_controller.clear()
		_clear_fields()
	input_router.observation_enabled = ui_mode == MODE_PLAYING and stage_phase == PHASE_RECOVERY
	if recovery_hud != null:
		recovery_hud.visible = ui_mode == MODE_PLAYING
	if recovery_menu != null:
		recovery_menu.apply_mode(ui_mode, _get_menu_state())
	if world_overlay != null:
		world_overlay.set_ui_mode(ui_mode)


func _set_paused(next_paused: bool) -> void:
	if is_instance_valid(event_flow) and event_flow.is_active():return
	if ui_mode != MODE_PLAYING or stage_finished or is_instance_valid(mission_briefing):
		return

	screen_flow.set_game_paused(next_paused)
	observation_controller.stop()
	input_router.observation_enabled = not paused and stage_phase == PHASE_RECOVERY
	input_router.require_controls_release()
	if recovery_menu != null:
		recovery_menu.apply_pause(paused, _get_menu_state())
	if paused:
		_hide_beam_lines()
	_update_hud()


func _get_active_stage() -> Dictionary:
	return stage_lifecycle.active_stage()


func _start_stage(stage_index: int, as_practice := false, stage_override: Dictionary = {}) -> void:
	if is_instance_valid(event_flow):
		event_flow.cancel()
	if _event_hooks_allowed():
		var intro := stage_lifecycle.intro_stage_id(stage_index, as_practice, stage_override)
		if not intro.is_empty() and event_flow.play_hook("before_stage", intro, _start_stage_now.bind(stage_index)):
			return
	_start_stage_now(stage_index, as_practice, stage_override)


func _event_hooks_allowed() -> bool:
	return event_scenes_enabled and is_instance_valid(event_flow) and (not has_meta("test_mode") or event_hooks_in_tests)


func _start_stage_now(stage_index: int, as_practice := false, stage_override: Dictionary = {}) -> void:
	feedback.reset()
	if is_instance_valid(training_course):
		training_course.queue_free()
		training_course = null
	_discard_mission_briefing()
	if not stage_lifecycle.start(stage_index, as_practice, stage_override, mission_briefing_enabled, resource_state):
		_set_ui_mode(MODE_STAGE_SELECT)
		return
	beam_loadout.reset_for_stage(selected_stage)
	ship_appearance.apply(beam_loadout.upgrades, beam_loadout.selected_beam)
	selected_target = 0
	_reset_capture_progress()
	_mark_hud_static_dirty()
	_hide_beam_lines()
	_rebuild_stage_world()
	_set_stage_phase(PHASE_ENTRY)
	_set_ui_mode(MODE_PLAYING)
	input_router.require_primary_release()
	_update_hud()
	if briefing_pending_attempt:
		_open_mission_briefing()


func _configure_stage_equipment(stage: Dictionary, upgrades: RecoveryUpgrades) -> void:
	field_placement.configure_stage(stage)
	beam_loadout.upgrades = upgrades
	beam_loadout.free_equipment = practice_mode
	input_router.beam_index_by_slot = beam_loadout.key_slots()
	tutorial_flow.key_slots = beam_loadout.key_slots()
	capture_controller.available_beams = beam_loadout.get_available_beams()
	field_controller.upgrades = upgrades


func _record_active_practice() -> void:
	if ui_mode == MODE_PLAYING and not briefing_pending_attempt and not recovery_practice and custom_stage.is_empty():
		practice_progress.remember(tutorial_flow, stage_finished, practice_mode)


func _start_tutorial_practice() -> void:
	_record_active_practice()
	if practice_checkpoint.is_empty():
		return
	_begin_tutorial_practice()


func _training_active() -> bool:
	return is_instance_valid(training_course) and not training_course.is_queued_for_deletion() and custom_stage.get("training",false)


func _start_training_course() -> void:
	_start_stage(0, true, TrainingLessons.make_stage(practice_progress.begin_training()))
	# Stable base equipment in the simulator; never edit the player's upgrades.
	beam_loadout.upgrades = RecoveryUpgrades.new()
	beam_loadout.free_equipment = false
	beam_loadout.reset_for_stage(0)
	input_router.beam_index_by_slot = beam_loadout.key_slots()
	capture_controller.available_beams = beam_loadout.get_available_beams()
	field_controller.upgrades = beam_loadout.upgrades
	stage_flow.steer_multiplier = beam_loadout.upgrades.ship_speed()
	resource_state.reset_for_stage(180.0)
	ship_appearance.apply(beam_loadout.upgrades, selected_beam)
	training_course = TrainingConsole.instantiate()
	add_child(training_course)
	training_course.checkpoint_changed.connect(practice_progress.record_training)
	training_course.retry_requested.connect(_start_training_course)
	training_course.mission_requested.connect(func():
		_set_ui_mode(MODE_STAGE_SELECT)
		recovery_menu._select_menu_stage(0,true)
		recovery_menu.stage_start_button.grab_focus()
	)
	training_course.setup(self, training_checkpoint)
	_update_hud()


func _start_recovery_practice(stage_index: int) -> void:
	_start_stage(stage_index, true)
	recovery_practice = true
	_set_stage_phase(PHASE_RECOVERY)
	mission_state.set_message("회수부터 연습 · 기록 제외 · R로 같은 임무 다시 연습")
	_update_hud()


func _open_upgrades() -> void:
	if ui_mode not in [MODE_TITLE, MODE_STAGE_SELECT, MODE_RESULT]: return
	if ui_mode == MODE_RESULT and practice_mode: return
	upgrade_return_mode = ui_mode if ui_mode == MODE_RESULT else MODE_STAGE_SELECT
	upgrade_return_focus = get_viewport().gui_get_focus_owner()
	var stage_index: int = selected_stage if ui_mode == MODE_RESULT else recovery_menu.selected_menu_stage
	var recommendation_stage := stage_index + (1 if ui_mode == MODE_RESULT and stage_success else 0)
	var fuel_stage := mini(recommendation_stage, STAGE_CONFIGS.size() - 1)
	_set_ui_mode(RecoveryData.MODE_UPGRADES)
	upgrade_menu = RecoveryUpgradeMenu.new()
	add_child(upgrade_menu)
	if upgrade_return_mode == MODE_RESULT and not practice_mode and progress_tracker.last_settlement.has("unlocked_livery"):
		upgrade_menu.remembered[RecoveryUpgradeMenu.PAINT_TAB] = progress_tracker.last_settlement.unlocked_livery
	upgrade_menu.setup(progress_tracker.upgrades, recovery_menu._menu_theme(), float(STAGE_CONFIGS[fuel_stage].fuel), not progress_tracker._writes_allowed or progress_tracker.save_error != OK, recommendation_stage)
	upgrade_menu.back_button.text = "결과로 돌아가기" if upgrade_return_mode == MODE_RESULT else "임무 선택"
	upgrade_menu.closed.connect(_return_from_upgrades)
	upgrade_menu.livery_requested.connect(_change_livery)
	upgrade_menu.purchase_requested.connect(func(id: String):
		if ui_mode != RecoveryData.MODE_UPGRADES: return
		var bought: bool = progress_tracker.purchase_upgrade(id)
		if bought: feedback.cue("upgrade")
		upgrade_menu.save_blocked = progress_tracker.save_error != OK or not progress_tracker._writes_allowed
		upgrade_menu.refresh("구매 완료 · 다음 임무부터 적용" if bought else "구매 불가 · 잔액과 저장 상태 확인")
	)
	upgrade_menu.refund_requested.connect(func():
		if ui_mode != RecoveryData.MODE_UPGRADES: return
		var refunded: bool = progress_tracker.refund_upgrades()
		upgrade_menu.save_blocked = progress_tracker.save_error != OK or not progress_tracker._writes_allowed
		upgrade_menu.refresh("초기화 완료 · 지불한 우주달러 반환" if refunded else "저장 오류 · 초기화하지 못했습니다")
	)


func _change_livery(id: String, return_paint: bool) -> void:
	if ui_mode != RecoveryData.MODE_UPGRADES or not is_instance_valid(upgrade_menu): return
	var changed: bool = progress_tracker.change_livery(id, return_paint)
	upgrade_menu.save_blocked = progress_tracker.save_error != OK or not progress_tracker._writes_allowed
	if changed:
		feedback.cue("upgrade")
		upgrade_menu.refresh("도색 비용 반환 완료" if return_paint else "다음 출발부터 적용")
	else:
		upgrade_menu.refresh("도색 변경 실패")


func _open_field_lab() -> void:
	_set_ui_mode(RecoveryData.MODE_FIELD_LAB)
	if is_instance_valid(field_lab):
		return
	field_lab = RecoveryFieldLab.new()
	add_child(field_lab)
	field_lab.closed.connect(_open_test_menu)
	field_lab.practice_requested.connect(func(kind: int):
		var id: String = "slow_intro" if kind==RecoveryData.SLOW_FIELD_INDEX else "anti_intro"
		_start_recovery_practice(RecoveryData.get_stage_ids().find(id))
		_set_selected_beam(kind)
		_update_hud()
	)
	field_lab.setup(target_textures[1], recovery_menu.menu_root.theme, developer_mode)


func _open_test_setup() -> void:
	_set_ui_mode(RecoveryData.MODE_SANDBOX_SETUP)
	if is_instance_valid(sandbox_setup):
		return
	sandbox_setup = RecoverySandboxSetup.new()
	add_child(sandbox_setup)
	sandbox_setup.closed.connect(_open_test_menu)
	sandbox_setup.selection_changed.connect(func(selection: Array): sandbox_selection.assign(selection))
	sandbox_setup.features_changed.connect(func(features: Dictionary): sandbox_features = features.duplicate())
	sandbox_setup.start_requested.connect(_start_test_stage)
	sandbox_setup.setup(target_textures, recovery_menu.menu_root.theme, sandbox_selection, sandbox_features, progress_tracker.upgrades.fuel_capacity(240.0))


func _start_test_stage(selection: Array, features: Dictionary = {}) -> void:
	if not features.is_empty():
		sandbox_features = RecoveryTestObjects.normalize_features(features)
	sandbox_selection = RecoveryTestObjects.normalize_selection(selection)
	# Use the fully equipped recovery controller without adding a persistent mission ID.
	_start_stage(2, true, RecoveryTestObjects.make_stage(sandbox_selection, sandbox_features))
	recovery_practice = true
	_set_stage_phase(PHASE_RECOVERY)
	mission_state.set_message("테스트 연습 · V 관찰 · R 같은 구성 · Esc에서 환경/대상 설정")
	_update_hud()


func _begin_tutorial_practice() -> void:
	var replay_success := stage_finished and stage_success and practice_mode
	_start_stage(0, true)
	var lesson_beam := practice_progress.resume(tutorial_flow, replay_success)
	_set_stage_phase(PHASE_RECOVERY)
	_set_selected_beam(lesson_beam)
	beam_loadout.field_distance = target.global_position.distance_to(beam_emitter_pivot.global_position)
	mission_state.set_message("남은 실습 연습 · 기록 제외 · R 같은 조건 다시 시작")
	_update_hud()


func _restart_current_stage() -> void:
	if _training_active():
		_start_training_course()
	elif not custom_stage.is_empty():
		_start_test_stage(sandbox_selection)
	elif recovery_practice:
		_start_recovery_practice(selected_stage)
	elif practice_mode:
		_start_tutorial_practice()
	else:
		_record_active_practice()
		_start_stage(selected_stage)


func _set_stage_phase(next_phase: int) -> void:
	feedback.stop_beam()
	capture_controller.clear_slow_recovery()
	capture_controller.clear_wind_lift()
	_discard_mission_briefing()
	beam_executor.clear_transfer_support()
	observation_controller.clear()
	_clear_fields()
	input_router.require_controls_release()
	tutorial_flow.enter_phase(selected_stage, next_phase, not practice_mode)
	if training_mastered and not practice_mode and selected_stage==0: tutorial_flow.waiting=false
	stage_flow.selected_stage = selected_stage
	stage_flow.enter_phase(next_phase)
	ufo.visible = stage_phase == PHASE_RECOVERY
	_reset_capture_progress()
	_hide_beam_lines()
	_hide_force_effects()
	_mark_hud_static_dirty()

	match stage_phase:
		PHASE_ENTRY:
			_set_targets_frozen(true)
		PHASE_RECOVERY:
			if _get_active_stage().has("recovery_anchor"):
				ufo.position = _get_active_stage()["recovery_anchor"]
			_set_targets_frozen(tutorial_waiting)
			beam_loadout.reset_angle()
			selected_target = 0
			_select_next_available_target()
		PHASE_ESCAPE:
			_set_targets_frozen(true)
			target_controller.clear_selection()
	mission_state.set_message(stage_flow.get_phase_message())
	input_router.observation_enabled = ui_mode == MODE_PLAYING and stage_phase == PHASE_RECOVERY and not paused

func _update_entry_phase(delta: float) -> void:
	_hide_beam_lines()
	if _training_active() and training_course.lesson_id() == "entry_steer":
		stage_flow.flight.update(delta, input_router.get_flight_axis(), stage_flow.steer_multiplier, true)
		return
	var before: int = stage_flow.flight.hits
	stage_flow.update_entry(delta, input_router.get_flight_axis())
	if stage_flow.flight.hits > before: feedback.cue("impact")


func _update_recovery_phase(delta: float) -> void:
	_handle_selection()
	_handle_beam_angle(delta)
	_handle_observation(delta)
	_handle_field(delta)
	_update_target_gravity_response(delta)
	_apply_upright_assist()
	for device in mechanisms:
		device.advance(delta, recovered_count, field_controller, target_states, field_props)
	_apply_environment(delta)
	field_props.advance(delta, wind_areas, field_controller, beam_controller)
	field_controller.apply_slow(delta)
	if not field_contact and not field_controller.fields.is_empty():
		for cargo in target_states:
			if not cargo.is_available() or cargo.body.freeze: continue
			var point := cargo.body.global_position
			if field_controller.get_strength(6, point) > 0 or field_controller.get_strength(7, point) > 0:
				field_contact = true
				break
	_handle_beam(delta)
	if not _training_active():
		_update_tutorial(delta)
		if practice_mode and not recovery_practice and tutorial_flow.earned_all_this_attempt():
			mission_state.request_success("실습 완료")
	_apply_ufo_hull_collision(delta)
	_check_recovery(delta)
	var hit: int = beam_executor.last_hit_index
	var mass := 0.0
	if hit >= 0 and hit < target_states.size() and target_states[hit].is_available():
		mass = target_states[hit].body.mass
	feedback.update_beam(delta, selected_beam if beam_line.visible else -1, hit, mass,
		recovery_stable_hold / RECOVERY_STABLE_DURATION, _get_recovery_zone_rect().get_center())
	field_controller.advance(delta)


func _update_escape_phase(delta: float) -> void:
	_hide_beam_lines()
	if _training_active() and training_course.lesson_id() == "escape_steer":
		stage_flow.flight.update(delta, input_router.get_flight_axis(), stage_flow.steer_multiplier, true)
		return
	var before: int = stage_flow.flight.hits
	stage_flow.update_escape(delta, input_router.get_flight_axis())
	if stage_flow.flight.hits > before: feedback.cue("impact")


func _get_stage_corridor_center() -> float:
	stage_flow.selected_stage = selected_stage
	return stage_flow.get_stage_corridor_center()


func _set_targets_frozen(frozen: bool) -> void:
	target_controller.set_targets_frozen(frozen)
	field_props.set_frozen(frozen)


func _get_phase_name() -> String:
	return stage_flow.get_phase_name()


func _input(event: InputEvent) -> void:
	# Menus and gameplay use one keyboard-only input policy.
	if event is InputEventMouse or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventScreenTouch or event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	if screen_flow.route_modal_key(event):
		get_viewport().set_input_as_handled()
		return
	# A held arrow may be the first key after a popup loses window focus.
	# Offer it to the focused picker before filtering repeated menu actions.
	if event.pressed and ui_mode in [RecoveryData.MODE_TEST_MENU, RecoveryData.MODE_SANDBOX_SETUP]:
		var picker := get_viewport().gui_get_focus_owner() as TestPicker
		if picker and picker.resume_navigation(event):
			get_viewport().set_input_as_handled()
			return
	# Held accept keys must not buy multiple ranks through native Button repeats.
	if ui_mode == RecoveryData.MODE_UPGRADES and event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		get_viewport().set_input_as_handled()
		return
	# Keep arrow-key repeats in the same single-row handler as the first tap.
	var repeat_row: bool = ui_mode == RecoveryData.MODE_UPGRADES and event.keycode in [KEY_UP, KEY_DOWN]
	if not event.pressed or (event.echo and not repeat_row):
		return
	if ui_mode == MODE_STAGE_SELECT and event.keycode == KEY_G:
		_open_collection()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_H and ui_mode != MODE_TITLE and not _help_popup_open():
		_open_help()
		get_viewport().set_input_as_handled()
		return
	if ui_mode == MODE_PLAYING and not paused and _training_active() and training_course.handle_key(event):
		get_viewport().set_input_as_handled()
		return
	if ui_mode == RecoveryData.MODE_TEST_MENU:
		if is_instance_valid(test_menu) and test_menu.handle_key(event): get_viewport().set_input_as_handled()
		return
	if ui_mode == RecoveryData.MODE_UPGRADES:
		if is_instance_valid(upgrade_menu) and upgrade_menu.handle_key(event): get_viewport().set_input_as_handled()
		return
	if ui_mode == RecoveryData.MODE_SANDBOX_SETUP:
		if is_instance_valid(sandbox_setup) and sandbox_setup.handle_key(event):
			get_viewport().set_input_as_handled()
		return
	if ui_mode == RecoveryData.MODE_FIELD_LAB:
		if is_instance_valid(field_lab):
			field_lab.handle_key(event)
		get_viewport().set_input_as_handled()
		return
	if ui_mode == MODE_PLAYING and not paused and event.is_action_pressed(&"reset_stage"):
		input_router.route_action(&"reset_stage")
		get_viewport().set_input_as_handled()
		return
	if ui_mode == MODE_PLAYING and not paused and tutorial_waiting and event.keycode == KEY_ENTER:
		tutorial_flow.continue_from_wait()
		if stage_phase == PHASE_RECOVERY:
			_set_targets_frozen(false)
		input_router.require_controls_release()
		get_viewport().set_input_as_handled()
		return
	if ui_mode == MODE_PLAYING and stage_phase == PHASE_RECOVERY and not paused and not stage_finished and not tutorial_waiting and not Input.is_action_pressed(&"beam_observe") and event.keycode == KEY_F:
		var selected := target_controller.get_selected_body()
		if is_instance_valid(selected):
			if beam_loadout.is_field():
				field_target_index = selected_target
				_aim_field_at(field_placement.aim_point(selected_target), true)
			else:
				var offset := selected.global_position - beam_emitter_pivot.global_position
				var desired := rad_to_deg(Vector2.DOWN.angle_to(offset))
				beam_angle = clampf(desired, -beam_loadout.MAX_BEAM_ANGLE, beam_loadout.MAX_BEAM_ANGLE)
				_update_beam_emitter()
				if selected_beam in [0, 1, 4, 5]: beam_executor.begin_handoff(selected_target)
				var aim: Dictionary = beam_executor.get_aim_preview()
				beam_loadout.notify("차단판 뒤 · 우회해 조준하세요" if aim.get("blocked", false) else ("정보 대상 · 조준 범위 밖" if not is_equal_approx(desired, beam_angle) else "정보 대상 %d 위치에 맞춤" % (selected_target + 1)))
			# Reaiming a force beam preserves Space; fields need a fresh press.
			if beam_loadout.is_field():
				input_router.require_primary_release()
		else:
			beam_loadout.notify("위치를 맞출 정보 대상이 없습니다")
		get_viewport().set_input_as_handled()
		return
	if recovery_menu != null:
		if recovery_menu.handle_key(event, ui_mode, paused):
			get_viewport().set_input_as_handled()




func _update_damage_feedback(delta: float) -> void:
	collision_controller.update_feedback(delta)


func _damage_target(index: int, amount: float, reason: String, effect_kind := "impact", impact_direction := Vector2.ZERO, effect_position := Vector2.ZERO) -> void:
	collision_controller.damage_target(index, amount, reason, effect_kind, impact_direction, effect_position)


func _on_collision_target_damaged(_index: int, _health: float, message: String) -> void:
	feedback.cue("impact")
	resource_state.set_damage_message(message)


func _spawn_damage_effect(position: Vector2, amount: float, effect_kind := "impact", impact_direction := Vector2.ZERO, destroyed := false) -> void:
	collision_controller.spawn_damage_effect(position, amount, effect_kind, impact_direction, destroyed)


func _get_available_beams() -> Array:
	beam_loadout.stage_index = selected_stage
	return beam_loadout.get_available_beams()


func _format_available_beams() -> String:
	beam_loadout.stage_index = selected_stage
	return beam_loadout.format_available_beams()


func _select_next_available_beam(direction: int) -> void:
	beam_loadout.stage_index = selected_stage
	beam_loadout.select_next_available(direction)


func _set_selected_beam(index: int) -> void:
	beam_loadout.set_selected_beam(index)


func _handle_selection() -> void:
	input_router.poll_recovery_actions()


func _on_target_next_requested() -> void:
	target_controller.select_next()
	if beam_loadout.is_field(): _arm_field_target()


func _on_beam_power_step_requested(direction: int) -> void:
	if not beam_loadout.is_field() and not input_router.is_observation_pressed():
		beam_loadout.step_power(direction)


func _on_beam_selected(index: int) -> void:
	beam_loadout.stage_index = selected_stage
	beam_loadout.select_available_beam(index)


func _handle_beam_angle(delta: float) -> void:
	if beam_loadout.is_field() and not is_zero_approx(input_router.get_steer_axis()):
		field_target_index = -1
	beam_loadout.apply_angle_input(input_router.get_steer_axis(), delta, input_router.is_precision_aim_pressed())
	_update_beam_emitter()


func _handle_beam(delta: float) -> void:
	beam_loadout.stage_index = selected_stage
	beam_executor.update_fire(
		delta,
		input_router.is_primary_action_pressed(),
		fuel
	)
	beam_executor.update_transfer_support(delta, input_router.is_primary_action_pressed())


func _handle_observation(delta: float) -> void:
	input_router.observation_enabled = ui_mode == MODE_PLAYING and stage_phase == PHASE_RECOVERY and not paused and not stage_finished and not tutorial_waiting
	var scanning: bool = input_router.is_observation_pressed()
	if scanning:
		input_router.require_primary_release()
		input_router.require_distance_release()
	observation_controller.update_scan(delta, scanning, beam_executor.get_aim_preview(true) if scanning else {})


func _apply_environment(delta: float) -> void:
	target_controller.apply_environment(delta)


func _apply_beam_effect(index: int, hit_position: Vector2, beam_direction: Vector2, delta: float) -> void:
	beam_executor.apply_effect(index, selected_target, hit_position, beam_direction, delta)


func _get_beam_power_force() -> float:
	return beam_loadout.get_power_force()


func _get_beam_power_fuel() -> float:
	return beam_loadout.get_power_fuel()


func _get_force_speed_multiplier(directional_speed: float, max_speed: float, falloff_start := FORCE_SPEED_FALLOFF_START, reverse_boost := FORCE_REVERSE_BOOST) -> float:
	return beam_controller.get_force_speed_multiplier(directional_speed, max_speed, falloff_start, reverse_boost)


func _apply_speed_limited_force(body: RigidBody2D, force: Vector2, max_speed: float, delta: float, offset := Vector2.ZERO, max_angular_speed := INF) -> Vector2:
	return beam_controller.apply_speed_limited_force(body, force, max_speed, delta, offset, max_angular_speed)


func _update_target_gravity_response(delta := 0.0) -> void:
	target_controller.update_gravity_response(delta)


func _apply_upright_assist() -> void:
	target_controller.apply_upright_assist()


func _reset_capture_progress() -> void:
	capture_controller.reset_progress()


func _check_recovery(delta: float) -> void:
	capture_controller.update_recovery(delta)


func _on_capture_completed(index: int) -> void:
	_complete_recovery(index)


func _get_target_world_bounds(index: int) -> Rect2:
	return collision_controller.get_target_world_bounds(index)


func _complete_recovery(completed_index: int) -> void:
	if completed_index < 0 or completed_index >= target_states.size():
		return
	var completed_state: RecoveryTargetState = target_states[completed_index]
	if completed_state.recovered or completed_state.health <= 0.0:
		_reset_capture_progress()
		return
	# The dedicated course keeps practice targets until its capture lesson.
	var training := _training_active()
	if training and completed_state.is_body_valid() and not training_course.accept_capture(completed_state.body, completed_index):
		_reset_capture_progress()
		return

	feedback.capture(_get_recovery_zone_rect().get_center(), completed_state.health >= completed_state.max_health)
	completed_state.mark_recovered()
	beam_executor.invalidate_target(completed_index)
	if selected_stage == 0:
		tutorial_flow.completed[4] = true
	var all_recovered := mission_state.record_recovery(_get_stage_target_count())
	_mark_hud_static_dirty()
	_reset_capture_progress()
	_hide_beam_lines()

	if completed_state.is_body_valid():
		completed_state.body.visible = false
		completed_state.body.queue_free()

	if all_recovered:
		# The course advances to escape after confirming the cargo lesson.
		if training:
			return
		if practice_mode:
			mission_state.request_success("연습 회수 완료")
			return
		stage_flow.escape_requested = true
		return

	mission_state.set_message("적재 완료: %s. 남은 대상을 계속 회수하세요." % _get_target_data(completed_index)["name"])
	if selected_target == completed_index or target_controller.get_selected_state() == null:
		target_controller.selected_index = completed_index
		target_controller.select_next()


func _apply_ufo_hull_collision(_delta: float) -> void:
	collision_controller.apply_ufo_hull_collision(_get_recovery_zone_rect())


func _is_in_recovery_intake(bounds: Rect2, zone_rect: Rect2) -> bool:
	return collision_controller.is_in_recovery_intake(bounds, zone_rect)


func _check_failure() -> void:
	stage_flow.resolve_outcome(fuel, ufo_hull, SCREEN_SIZE.y + 160.0, mission_state.pending_success_message)


func _show_result_screen(retried: bool) -> void:
	if recovery_menu != null:
		var result_state := _get_menu_state()
		stage_lifecycle.fill_result(result_state, resource_state)
		recovery_menu.show_result(result_state)
	_set_ui_mode(MODE_RESULT)
	if stage_success and not retried:
		feedback.cue("perfect" if result_perfect else "cargo")
	if _event_hooks_allowed():
		var hook := stage_lifecycle.result_hook()
		if not hook.is_empty():
			event_flow.play_hook(hook, STAGE_CONFIGS[selected_stage].id)


func _retry_settlement() -> void:
	stage_lifecycle.retry_settlement(ui_mode, resource_state)


func _finish_stage(success: bool, message: String) -> void:
	var training := _training_active()
	if training:
		if stage_finished:
			return
		if success:
			if training_course.lesson_id() != "exit":
				return
			training_course.advance()
		else:
			training_course.show_failure(message)
		feedback.stop_beam()
	stage_lifecycle.finish(success, message, resource_state, training)


func _stop_stage_world() -> void:
	_hide_beam_lines()
	_freeze_remaining_targets()


func _freeze_remaining_targets() -> void:
	target_controller.freeze_remaining_targets()
	field_props.set_frozen(true)


func _on_target_impact(body: Node, speed: float, normal: Vector2, point: Vector2, damaged_target: RigidBody2D) -> void:
	if ui_mode != MODE_PLAYING or stage_phase != PHASE_RECOVERY or paused or stage_finished or tutorial_waiting:
		return
	collision_controller.handle_impact(body, damaged_target, speed, normal, point)


func _update_hud() -> void:
	HudPresenter.set_modes(view_state, practice_mode, recovery_practice, not custom_stage.is_empty())
	if recovery_hud == null and world_overlay == null:
		return

	# Keep input gating and live effects in the scene, outside snapshot assembly.
	view_state.precision_aim = input_router.is_precision_aim_pressed()
	view_state.input_release_hint = input_router.get_release_hint()
	var preview_enabled := ui_mode == MODE_PLAYING and stage_phase == PHASE_RECOVERY and not paused and not stage_finished
	input_router.observation_enabled = preview_enabled and not tutorial_waiting
	beam_loadout.stage_index = selected_stage
	stage_flow.selected_stage = selected_stage
	HudPresenter.update_status(view_state, resource_state, mission_state, target_controller, stage_flow)
	HudPresenter.update_equipment(view_state, beam_loadout, beam_executor, observation_controller, preview_enabled, beam_line.visible)
	field_props.update_glow(field_controller, beam_executor.last_prop_id, selected_beam,
		view_state.observation_ray, view_state.beam_fx_time, preview_enabled)
	HudPresenter.update_preview(view_state, preview_enabled, beam_executor, observation_controller, field_controller, field_placement)
	CargoPresentation.sync_effects(view_state, preview_enabled, target_controller,
		field_controller, beam_executor, observation_controller)
	HudPresenter.update_route(view_state, stage_flow, _get_active_stage(), wind_areas,
		ship_appearance.appearance.livery, Input.is_action_pressed(&"beam_fire"))
	view_state.recover_hold = recover_hold
	view_state.tutorial_hint = _tutorial_hint()
	CargoPresentation.update_guidance(view_state, preview_enabled, target_controller,
		capture_controller, field_controller, field_placement, beam_executor, GROUND_Y)
	if world_overlay != null:
		world_overlay.update_view(view_state)
	if recovery_hud != null:
		recovery_hud.update_view(view_state)


func _mark_hud_static_dirty() -> void:
	if recovery_hud != null:
		recovery_hud.mark_static_dirty()


func _get_recovery_zone_rect() -> Rect2:
	return capture_controller.get_recovery_zone_rect()


func _get_selected_target_type_index() -> int:
	return target_controller.get_selected_type_index()


func _get_beam_origin(direction: Vector2) -> Vector2:
	return beam_executor.get_beam_origin(direction)


func _hide_beam_lines() -> void:
	beam_executor.stop()


func _update_beam_emitter() -> void:
	beam_controller.update_emitter(beam_angle)


func _set_beam_visual(index: int, origin: Vector2, hit_position: Vector2, hit_target: bool) -> void:
	beam_executor.set_beam_visual(index, origin, hit_position, hit_target)


func _update_force_effect(index: int, contact_position: Vector2, beam_direction: Vector2) -> void:
	beam_executor.update_force_effect(index, contact_position, beam_direction, target)


func _hide_force_effects() -> void:
	beam_controller.hide_force_effects()


func _update_tutorial(delta: float) -> void:
	var hit_index: int = beam_executor.last_hit_index
	var observed_state = target_states[hit_index] if hit_index >= 0 else (target_states[selected_target] if selected_target >= 0 and selected_target < target_states.size() else tutorial_flow.sampled_target)
	tutorial_flow.update_progress(
		delta,
		beam_angle,
		beam_executor.last_hit_beam,
		observed_state
	)


func _tutorial_hint() -> String:
	if training_mastered and not practice_mode and selected_stage==0: return ""
	if _training_active(): return ""
	# The live capture status must remain visible even if cargo reached the
	# intake before the ordered lessons were completed.
	if selected_stage == 0 and stage_phase == PHASE_RECOVERY and capture_controller.stable_hold > 0:
		return ""
	return tutorial_flow.get_hint()


func _on_equipment_changed(previous: int, current: int) -> void:
	ship_appearance.apply(beam_loadout.upgrades, current)
	if _get_active_stage().get("wind_transfer_guidance",false) and previous in [4,5] and current in [0,1]:
		capture_controller.start_wind_lift(selected_target)
	elif current not in [0,1]:
		capture_controller.clear_wind_lift()
	if previous == 6 and current in [0,1] and _get_active_stage().get("selective_slowdown",false) and not field_controller.fields.has(6):
		capture_controller.start_slow_recovery(field_target_index)
	elif current not in [0,1]:
		capture_controller.clear_slow_recovery()
	if previous in [0, 1, 4, 5] and current in [0, 1, 4, 5]: beam_executor.begin_handoff(selected_target)
	if RecoveryData.FIELDS.has(previous) or RecoveryData.FIELDS.has(current):
		input_router.require_primary_release()
		input_router.require_distance_release()
		beam_executor.stop()
	field_target_index = -1
	if beam_loadout.is_field():
		_arm_field_target()
		beam_loadout.field_distance_initialized = true


func _arm_field_target() -> void:
	field_placement.arm()
	_update_beam_emitter()


func _field_target_error() -> String:
	return field_placement.target_error()


func _sync_field_aim() -> void:
	if not preview_enabled_for_field(): return
	# For the steep lift in the field review lesson, keep the wind entry
	# in the sight only if the normal ray still hits the intended cargo.
	if _get_active_stage().get("id") == "anti_combo" and field_placement.at_prepared_entry(selected_target):
		if beam_executor.get_aim_preview().index == selected_target: return
	if field_placement.sync_aim(): _update_beam_emitter()


func _handle_field(delta: float) -> void:
	if not beam_loadout.is_field() or input_router.is_observation_pressed():
		return
	if not is_zero_approx(input_router.get_distance_axis()): field_target_index = -1
	beam_loadout.apply_distance_input(input_router.get_distance_axis(), delta, input_router.is_precision_aim_pressed())
	_sync_field_aim()
	if input_router.is_primary_action_just_pressed():
		var preview := _get_field_preview()
		if preview.valid: field_placement.deploy(preview, fuel)
		else: beam_loadout.notify(preview.reason)


func preview_enabled_for_field() -> bool:
	return ui_mode == MODE_PLAYING and stage_phase == PHASE_RECOVERY and not paused and not stage_finished and not input_router.is_observation_pressed()


func _get_field_center() -> Vector2:
	return field_placement.get_center()


func _get_field_preview() -> Dictionary:
	return field_placement.get_preview(fuel)


func _field_position_error(center: Vector2) -> String:
	if not Rect2(20, 40, PLAY_SIZE.x - 40, GROUND_Y - 40).has_point(center):
		return "설치 중심을 지면 위·화면 안으로 옮기세요"
	if not obstacles.is_clear(beam_emitter_pivot.global_position, center):
		return "광선 차단 · 설치 위치를 옮기세요"
	if not _get_recovery_zone_rect().has_point(center):
		for hull_rect in collision_controller.get_ufo_damage_rects():
			if hull_rect.has_point(center):
				return "선체 내부에는 설치할 수 없습니다"
	if obstacles.contains_solid(center):
		return "장애물 내부에는 설치할 수 없습니다"
	var query := PhysicsPointQueryParameters2D.new()
	query.position = center
	query.collide_with_areas = false
	for hit in get_world_2d().direct_space_state.intersect_point(query, 32):
		if hit["collider"] is StaticBody2D and not hit.collider.is_queued_for_deletion():
			return "장애물 내부에는 설치할 수 없습니다"
	return ""


func _clear_fields() -> void:
	field_target_index = -1
	field_controller.clear()
	if target_controller.force_controller != null:
		target_controller.update_gravity_response()


func _aim_field_at(point: Vector2, report_limit := false) -> void:
	var limited := field_placement.aim_at(point)
	if report_limit:
		beam_loadout.notify("정보 대상 %d · 조준 범위 밖" % (selected_target + 1) if limited else "정보 대상 %d 위치에 맞춤" % (selected_target + 1))
	_update_beam_emitter()


func _help_popup_open() -> bool:
	if is_instance_valid(test_menu) and test_menu.stage_picker.get_popup().visible: return true
	if is_instance_valid(test_menu) and is_instance_valid(test_menu.event_picker) and test_menu.event_picker.get_popup().visible:return true
	if not is_instance_valid(sandbox_setup): return false
	for picker in [sandbox_setup.count_picker, sandbox_setup.obstacle_picker, sandbox_setup.preset_picker] + sandbox_setup.type_pickers + sandbox_setup.mass_pickers + sandbox_setup.angle_pickers:
		if picker.get_popup().visible: return true
	return false


func _open_collection() -> void:
	var gallery := preload("res://scripts/recovery/recovery_collection.gd").new()
	collection_token = screen_flow.suspend(&"collection", gallery.handle_key)
	screen_flow.track_layer(&"collection", gallery, -1, _close_collection)
	add_child(gallery)
	gallery.closed.connect(_close_collection)
	gallery.setup(progress_tracker, target_textures, recovery_menu.selected_menu_stage)


func _close_collection(stage := -1) -> void:
	screen_flow.discard_layer(&"collection")
	screen_flow.resume(collection_token, stage < 0)
	collection_token = 0
	if stage >= 0: recovery_menu._select_menu_stage(stage, true)


func _open_help() -> void:
	if is_instance_valid(event_flow) and event_flow.is_active():return
	if ui_mode == MODE_TITLE or is_instance_valid(help_overlay) or is_instance_valid(mission_briefing): return
	help_token = screen_flow.suspend(&"help", func(event: InputEventKey):
		if is_instance_valid(help_overlay): help_overlay.handle_key(event)
	)
	help_overlay = HelpOverlay.new()
	add_child(help_overlay)
	help_overlay.closed.connect(_close_help)
	help_overlay.setup(_help_text())


func _close_help() -> void:
	screen_flow.discard_layer(&"help_overlay")
	screen_flow.resume(help_token)
	help_token = 0


func _help_text() -> String:
	var navigation := "Tab / Shift+Tab 이동 · Enter 실행 · Esc 뒤로\nH / Esc 닫기 · PgUp / PgDn 설명 스크롤"
	match ui_mode:
		MODE_STAGE_SELECT:
			return navigation + "\n\n" + recovery_menu.stage_extra_details
		MODE_RESULT:
			return navigation + "\n\n" + recovery_menu.result_full_details
		RecoveryData.MODE_TEST_MENU:
			return navigation + "\n\n회수 연습: 임무를 고르고 회수부터 시작합니다.\n자유 구성: 형태·무게·각도·대상 수와 지형·바람을 직접 설정합니다.\n장비 비교: 감속장과 반중력장의 기본 효과를 비교합니다.\n남은 실습: 완료하지 않은 튜토리얼 실습부터 이어서 연습합니다.\n모든 테스트는 정규 임무 기록과 보상에서 제외됩니다.\n각 도구의 Esc는 테스트룸으로 돌아갑니다."
		RecoveryData.MODE_UPGRADES:
			return navigation + "\n\nQ/E 분류 · ↑↓ 강화 선택 · → 구매 / ← 목록 · Tab 이동\nHome/End 처음·끝 · PgUp/PgDn 페이지 이동\n목록에서 Enter는 구매 버튼으로 이동합니다. 다시 눌러 구매합니다.\n현재와 구매 후 이미지를 비교합니다. 미리보기는 장착 상태를 바꾸지 않습니다.\n연료통·장갑·동력부·추진부의 모양과 표시 수가 강화 단계입니다.\n발사기 띠·필드의 윗줄은 효과, 녹색 표시·아랫줄 마름모는 연비입니다.\n구매 후 그림의 노란 부품 표시는 새 단계입니다.\n운반 권장 금액은 남은 강화 비용입니다. F로 항목을 찾고 선택 구매합니다.\n임무를 완료할 때마다 회수품 상태·이탈 보존율에 따라 우주달러를 받습니다.\n각 임무의 첫 성공에는 고정 보너스를 추가로 받습니다.\n실패·연습·테스트는 정산하지 않습니다.\n해당 항목의 단계가 높을수록 비용이 오릅니다. 다른 강화의 가격은 변하지 않습니다.\n장비 해금은 무료이며 학습 완료로 구매 상한이 열립니다.\n효과와 연비는 각각 강화하며 다음 임무나 재시작부터 적용됩니다.\n강화 초기화와 도색 반환은 각각 지불한 금액을 돌려받습니다."
		RecoveryData.MODE_SANDBOX_SETUP:
			return navigation + "\n\nEnter 선택창 열기 · ↑↓ 항목 선택 · Enter 확정\nEsc로 선택창을 닫은 뒤 다시 Esc로 테스트룸\n대상·지형·바람을 각각 켜고 끌 수 있습니다.\n대상을 꺼도 설정은 보존됩니다. 기본 지면은 유지됩니다.\n모든 장비 사용 · 현재 강화 적용 · 임무 기록 제외\n\n" + "\n".join(RecoveryData.RECOVERY_OBJECTS.map(func(data): return str(data.name) + ": " + str(data.description)))
		RecoveryData.MODE_FIELD_LAB:
			return navigation + "\n\n7 감속장 · 8 반중력장 · R 초기화\n같은 물체를 동시에 놓아 기본 성능을 비교합니다.\n현재 강화는 비교에 적용되지 않습니다. 직접 설치 연습에서는 적용됩니다.\n감속장: 이동과 회전을 줄이고 중력은 유지합니다.\n반중력장: 중력을 25%로 줄입니다. 자동 상승이나 회전 제동은 없습니다.\n필드는 설치 위치에 고정되며 원 안에서만 작용합니다.\n회수구 밖 비교 · 자세 보정 제외 · 기록 제외"
	var context := "\n\n" + view_state.tutorial_hint if not view_state.tutorial_hint.is_empty() else "\n\n회수 조건\n" + view_state.capture_detail
	var equipment := "\n\n장비 효과\n" + "\n".join(beam_loadout.get_available_beams().map(func(index): return "%d %s: %s" % [beam_loadout.key_slots().find(index)+1, RecoveryData.BEAMS[index].name, RecoveryData.BEAMS[index].description]))
	return "조종\n진입·이탈: W/A/S/D 유지로 이동 · 키를 놓으면 정지\n회수: A/D 조준 · Shift 정밀 조준\nQ/E 또는 1~8 장비 선택 · W/S 출력 또는 설치 거리\nSpace 유지: 빔 발사 · Space 한 번: 필드 설치\nF: 정보 대상 위치로 재조준 (Space 유지 중에도 사용 가능)\nV 유지: 무게 관찰 (연료 무료) · Tab: 정보 대상 변경\n좌우 빔을 놓으면 좌우 제동 · 연속 명중 후 {transfer_seconds}초 낙하 완충\n명중 후 F/이동 빔 전환: 한 번 {handoff_seconds}초 준비 여유 · 상승 빔은 동체 앞에서 감속\n복합 회수품: 회전광선 명중 중 낙하 완충 · 0.2초 연속 명중 후 2.4초 전환 여유\n회수구 안에서 빔을 놓고 안정화를 기다리세요.\n\n재입력 안내가 나오면 해당 키를 놓고 다시 누르세요.\n차단판은 빔·관찰·필드 설치를 모두 막습니다.\n7/8 선택 시 대상 맞춤 · Space 한 번 설치\nA/D·W/S는 자유 배치 · F로 대상 다시 맞춤\n감속장은 회수 전 이동·회전 제동, 반중력장은 준비 중 낙하 완화에 사용합니다.\n설치된 필드는 움직이지 않으며 원 안에서만 작용합니다.\n파랑 경량 · 노랑 표준 · 주황 중량\n\nEsc 일시정지 · R 재시작\nH / Esc 닫기 · PgUp / PgDn 설명 스크롤".format({"transfer_seconds": "%.1f" % RecoveryBeamExecutor.TRANSFER_DURATION, "handoff_seconds": "%.1f" % RecoveryBeamExecutor.HANDOFF_DURATION}) + context + equipment


func _request_ui_mode(next_mode: int) -> void:
	if next_mode == RecoveryData.MODE_TEST_MENU: _open_test_menu()
	else: _set_ui_mode(next_mode)


func _open_test_menu() -> void:
	if is_instance_valid(test_menu): return
	var origin := ui_mode
	var focus_key := "lab" if origin == RecoveryData.MODE_FIELD_LAB else ("sandbox" if origin == RecoveryData.MODE_SANDBOX_SETUP or (origin in [MODE_PLAYING, MODE_RESULT] and not custom_stage.is_empty()) else "recovery")
	if origin == MODE_STAGE_SELECT: test_stage_index = recovery_menu.selected_menu_stage
	elif origin in [MODE_PLAYING, MODE_RESULT] and custom_stage.is_empty(): test_stage_index = selected_stage
	_set_ui_mode(RecoveryData.MODE_TEST_MENU)
	test_menu = TestMenu.new()
	add_child(test_menu)
	test_menu.closed.connect(func():
		_set_ui_mode(MODE_STAGE_SELECT)
		recovery_menu.test_room_button.grab_focus()
	)
	test_menu.stage_changed.connect(func(index: int): test_stage_index = index)
	test_menu.recovery_requested.connect(_start_recovery_practice)
	test_menu.sandbox_requested.connect(_open_test_setup)
	test_menu.lab_requested.connect(_open_field_lab)
	test_menu.lesson_requested.connect(_start_tutorial_practice)
	test_menu.training_requested.connect(_start_training_course)
	var resume_lesson := practice_progress.can_resume()
	test_menu.event_requested.connect(func(id: String):event_flow.play(id,true))
	test_menu.setup(test_stage_index, resume_lesson, focus_key,event_flow.catalog.preview_items())


func _return_from_upgrades() -> void:
	_set_ui_mode(upgrade_return_mode)
	if upgrade_return_mode == MODE_RESULT: recovery_menu.show_result(_get_menu_state())
	if is_instance_valid(upgrade_return_focus) and upgrade_return_focus.is_visible_in_tree(): upgrade_return_focus.grab_focus()
	upgrade_return_focus = null


func _open_mission_briefing() -> void:
	briefing_token = screen_flow.suspend(&"briefing", func(event: InputEventKey):
		if is_instance_valid(mission_briefing): mission_briefing.handle_key(event)
	)
	mission_briefing = MissionBriefing.new()
	add_child(mission_briefing)
	var stage := _get_active_stage()
	var heading := str(stage.title)
	if stage.id in progress_tracker.upgrades.claimed_stages and not progress_tracker.commissions[selected_stage]:
		heading += "     /     선택 특송 · " + progress_tracker.Economy.commission_name(stage.id)
	mission_briefing.key_slots = beam_loadout.key_slots()
	var lesson_cargo: Texture2D = null
	if not stage.get("target_types",[]).is_empty():
		lesson_cargo = target_textures[stage.target_types[stage.get("briefing_target",0)]]
	mission_briefing.setup(heading, str(stage.get("briefing_hint", "")), stage, lesson_cargo)
	mission_briefing.departure_requested.connect(_depart_after_briefing)
	mission_briefing.cancelled.connect(func():
		_set_ui_mode(MODE_STAGE_SELECT)
		recovery_menu._select_menu_stage(selected_stage, true)
	)


func _discard_mission_briefing() -> void:
	screen_flow.discard_layer(&"mission_briefing")
	if briefing_token != 0:
		stage_lifecycle.briefing_pending_attempt = false
	screen_flow.resume(briefing_token)
	briefing_token = 0


func _depart_after_briefing() -> void:
	if not is_instance_valid(mission_briefing): return
	var error := stage_lifecycle.depart_after_briefing(mission_briefing.selected_site)
	if error != OK:
		mission_briefing.show_departure_error(error, progress_tracker._writes_allowed)
		return
	_discard_mission_briefing()
	# The picture replaces the tutorial's entry Enter prompt, so departure is once.
	if tutorial_waiting: tutorial_flow.continue_from_wait()
	input_router.require_controls_release()
	_update_hud()


func _prepare_screen_suspension() -> void:
	feedback.stop_beam()
	observation_controller.stop()
	_hide_beam_lines()
	_hide_force_effects()
