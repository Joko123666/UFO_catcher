extends Node2D

const SCREEN_SIZE := Vector2(1920, 1080)
const PLAY_SIZE := Vector2(1440, 1080)
const INFO_X := 1440.0
const INFO_WIDTH := 480.0
const GROUND_Y := 1000.0
const UFO_Y := -60.0
const ENTRY_START_Y := -470.0
const ESCAPE_TARGET_Y := -500.0
const ENTRY_DESCENT_SPEED := 260.0
const ENTRY_STEER_SPEED := 420.0
const ENTRY_FUEL_PER_SEC := 2.8
const ENTRY_OBSERVATION_GAIN := 24.0
const ENTRY_OBSERVATION_DECAY := 8.0
const ESCAPE_ASCENT_SPEED := 300.0
const ESCAPE_STEER_SPEED := 470.0
const ESCAPE_FUEL_PER_SEC := 4.2
const ESCAPE_CARGO_DAMAGE_PER_SEC := 18.0
const BEAM_RANGE := 980.0
const BEAM_WIDTH := 11.0
const BEAM_TARGET_MARGIN := 16.0
const ANGLE_SPEED := 95.0
const MAX_BEAM_ANGLE := 72.0
const MINIMUM_FUEL_LINE := 20.0
const PHASE_ENTRY := 0
const PHASE_RECOVERY := 1
const PHASE_ESCAPE := 2
const PHASE_NAMES := ["진입", "회수", "이탈"]
const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryAssets := preload("res://scripts/recovery/recovery_assets.gd")
const RecoveryRules := preload("res://scripts/recovery/recovery_rules.gd")
const RecoveryHud := preload("res://scripts/recovery/recovery_hud.gd")
const RecoveryMenu := preload("res://scripts/recovery/recovery_menu.gd")
const RecoveryWorldBuilder := preload("res://scripts/recovery/recovery_world_builder.gd")
const RecoveryBeamController := preload("res://scripts/recovery/recovery_beam_controller.gd")
const RecoveryTargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const RecoveryCollisionController := preload("res://scripts/recovery/recovery_collision_controller.gd")

const BEAM_POWER_LABELS := RecoveryData.BEAM_POWER_LABELS
const BEAM_POWER_FORCE := RecoveryData.BEAM_POWER_FORCE
const BEAM_POWER_FUEL := RecoveryData.BEAM_POWER_FUEL
const BEAM_POWER_MAX_SPEED := RecoveryData.BEAM_POWER_MAX_SPEED
const FORCE_SPEED_FALLOFF_START := RecoveryData.FORCE_SPEED_FALLOFF_START
const FORCE_REVERSE_BOOST := RecoveryData.FORCE_REVERSE_BOOST
const TARGET_MAX_FALL_SPEED := RecoveryData.TARGET_MAX_FALL_SPEED
const GRAVITY_SPEED_FALLOFF_START := RecoveryData.GRAVITY_SPEED_FALLOFF_START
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
const UPRIGHT_ASSIST_TORQUE_PER_MASS := RecoveryData.UPRIGHT_ASSIST_TORQUE_PER_MASS
const UPRIGHT_ASSIST_MAX_ANGULAR_SPEED := RecoveryData.UPRIGHT_ASSIST_MAX_ANGULAR_SPEED
const UPRIGHT_ASSIST_DEADZONE := RecoveryData.UPRIGHT_ASSIST_DEADZONE
const SLOW_BEAM_INDEX := RecoveryData.SLOW_BEAM_INDEX
const SLOW_BEAM_DURATION := RecoveryData.SLOW_BEAM_DURATION
const SLOW_BEAM_LINEAR_DAMP := RecoveryData.SLOW_BEAM_LINEAR_DAMP
const SLOW_BEAM_ANGULAR_DAMP := RecoveryData.SLOW_BEAM_ANGULAR_DAMP
const RECOVERY_DURATION := RecoveryData.RECOVERY_DURATION
const RECOVERY_STABLE_DURATION := RecoveryData.RECOVERY_STABLE_DURATION
const RECOVERY_MAX_LINEAR_SPEED := RecoveryData.RECOVERY_MAX_LINEAR_SPEED
const RECOVERY_MAX_ANGULAR_SPEED := RecoveryData.RECOVERY_MAX_ANGULAR_SPEED
const RECOVERY_ATTRACT_MARGIN := RecoveryData.RECOVERY_ATTRACT_MARGIN
const RECOVERY_ATTRACT_FORCE := RecoveryData.RECOVERY_ATTRACT_FORCE
const RECOVERY_ATTRACT_MAX_SPEED := RecoveryData.RECOVERY_ATTRACT_MAX_SPEED
const RECOVERY_ATTRACT_DAMPING := RecoveryData.RECOVERY_ATTRACT_DAMPING
const WIND_MAX_SPEED := RecoveryData.WIND_MAX_SPEED
const UFO_MAX_HULL := RecoveryData.UFO_MAX_HULL
const UFO_HULL_HIT_COOLDOWN := RecoveryData.UFO_HULL_HIT_COOLDOWN
const UFO_HULL_DAMAGE_SPEED := RecoveryData.UFO_HULL_DAMAGE_SPEED
const UFO_HULL_BOUNCE_FORCE := RecoveryData.UFO_HULL_BOUNCE_FORCE
const UFO_HULL_BOUNCE_MAX_SPEED := RecoveryData.UFO_HULL_BOUNCE_MAX_SPEED
const UFO_HULL_BOUNCE_ANGULAR_SPEED := RecoveryData.UFO_HULL_BOUNCE_ANGULAR_SPEED
const UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED := RecoveryData.UFO_HULL_BOUNCE_MAX_ANGULAR_SPEED
const DAMAGE_FEEDBACK_DURATION := RecoveryData.DAMAGE_FEEDBACK_DURATION
const DAMAGE_DEBRIS_GRAVITY := RecoveryData.DAMAGE_DEBRIS_GRAVITY
const DAMAGE_EFFECT_PARTICLE_LIMIT := RecoveryData.DAMAGE_EFFECT_PARTICLE_LIMIT
const DAMAGE_SCREEN_FLASH_DURATION := RecoveryData.DAMAGE_SCREEN_FLASH_DURATION
const MODE_TITLE := RecoveryData.MODE_TITLE
const MODE_STAGE_SELECT := RecoveryData.MODE_STAGE_SELECT
const MODE_PLAYING := RecoveryData.MODE_PLAYING
const MODE_RESULT := RecoveryData.MODE_RESULT
const EMITTER_PIVOT_OFFSET := RecoveryData.EMITTER_PIVOT_OFFSET
const EMITTER_TIP_DISTANCE := RecoveryData.EMITTER_TIP_DISTANCE
const RECOVERY_ZONE_OFFSET := RecoveryData.RECOVERY_ZONE_OFFSET
const RECOVERY_ZONE_SIZE := RecoveryData.RECOVERY_ZONE_SIZE
const RECOVERY_BOX_OFFSETS := RecoveryData.RECOVERY_BOX_OFFSETS
const RECOVERY_BOX_HEIGHTS := RecoveryData.RECOVERY_BOX_HEIGHTS
const BEAMS := RecoveryData.BEAMS
const RECOVERY_OBJECTS := RecoveryData.RECOVERY_OBJECTS
const STAGE_CONFIGS := RecoveryData.STAGE_CONFIGS

var fuel := 100.0
var target_health := 100.0
var target_max_health := 100.0
var ufo_hull := UFO_MAX_HULL
var ui_mode := MODE_TITLE
var selected_stage := 0
var selected_beam := 0
var selected_target := 1
var stage_phase := PHASE_ENTRY
var phase_time := 0.0
var entry_observation := 0.0
var escape_cargo_integrity := 100.0
var escape_danger := 0.0
var beam_power_index := 1
var beam_angle := 0.0
var beam_fx_time := 0.0
var stage_finished := false
var stage_message := ""
var recover_hold := 0.0
var recovery_stable_hold := 0.0
var recovery_active := false
var recovery_start_position := Vector2.ZERO
var recovered_count := 0
var stage_success := false
var failure_reason := ""
var result_score := 0
var result_rank := 0
var result_perfect := false
var stage_perfect_marks: Array[bool] = []
var target_states: Array[RecoveryTargetState] = []
var damage_debris: Array[Dictionary] = []
var damage_ripples: Array[Dictionary] = []
var damage_screen_flash := 0.0
var last_damage_message := "내구도 소모: 충돌속도 95 초과 시 감소 / 가시 x2.5 / 바람 초당 0.8"
var wind_areas: Array[Area2D] = []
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
var target: RigidBody2D
var beam_controller: Node2D
var collision_controller: Node2D
var beam_line: Line2D
var beam_fx_lines: Array[Line2D] = []
var force_fx_ring: Line2D
var force_fx_arrow: Line2D
var force_fx_sparks: Array[Line2D] = []
var recovery_hud: CanvasLayer
var recovery_menu: CanvasLayer
var paused := false
var last_played_stage := 0
var has_played_stage := false
var stage_attempt_counts: Array[int] = []
var stage_best_scores: Array[int] = []
var stage_best_ranks: Array[int] = []


func _ready() -> void:
	# Keep the controller and its menu responsive while SceneTree physics is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	stage_perfect_marks.resize(STAGE_CONFIGS.size())
	stage_perfect_marks.fill(false)
	stage_attempt_counts.resize(STAGE_CONFIGS.size())
	stage_attempt_counts.fill(0)
	stage_best_scores.resize(STAGE_CONFIGS.size())
	stage_best_scores.fill(-1)
	stage_best_ranks.resize(STAGE_CONFIGS.size())
	stage_best_ranks.fill(0)
	_load_textures()
	_build_world()
	_build_hud()
	_build_menu()
	_set_ui_mode(MODE_TITLE)
	_update_hud()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("reset_stage"):
		if paused:
			_start_stage(selected_stage)
			return
		if ui_mode == MODE_PLAYING:
			_start_stage(selected_stage)
		elif ui_mode == MODE_RESULT:
			_start_stage(selected_stage)
		else:
			_set_ui_mode(MODE_TITLE)
		return

	if paused:
		_update_beam_emitter()
		return

	if ui_mode != MODE_PLAYING:
		_update_beam_emitter()
		return

	if stage_finished:
		_update_hud()
		return

	_update_damage_feedback(delta)
	beam_fx_time += delta
	_update_beam_emitter()

	match stage_phase:
		PHASE_ENTRY:
			_update_entry_phase(delta)
		PHASE_RECOVERY:
			_update_recovery_phase(delta)
		PHASE_ESCAPE:
			_update_escape_phase(delta)

	# A phase update may finish the stage. Do not let a later failure check
	# overwrite the result that was already committed in the same physics tick.
	if stage_finished:
		_update_hud()
		queue_redraw()
		return

	_check_failure()
	_update_hud()
	queue_redraw()


func _draw() -> void:
	if ufo != null:
		if ui_mode == MODE_PLAYING and stage_phase == PHASE_RECOVERY:
			var zone_rect := _get_recovery_zone_rect()
			var box_center := zone_rect.get_center()
			var ship_anchor := ufo.global_position + Vector2(0.0, 122.0)
			draw_line(ship_anchor, box_center + Vector2(0.0, -zone_rect.size.y * 0.5), Color(0.24, 0.78, 0.88, 0.62), 9.0)
			var attract_rect := _get_recovery_attract_rect(zone_rect)
			draw_arc(attract_rect.get_center(), maxf(attract_rect.size.x, attract_rect.size.y) * 0.35, 0.0, TAU, 48, Color(0.35, 0.95, 1.0, 0.18), 3.0)
			_draw_recovery_box(zone_rect)
		if ui_mode == MODE_PLAYING:
			_draw_phase_overlay()
	_draw_target_health_bars()
	_draw_slow_effect_indicators()


func _draw_recovery_box(zone_rect: Rect2) -> void:
	if recovery_box_texture == null:
		draw_rect(zone_rect.grow(9.0), Color(0.02, 0.08, 0.11, 0.82), true)
	else:
		var module_rect := _get_recovery_module_rect(zone_rect)
		draw_texture_rect(recovery_box_texture, module_rect, false)

	draw_rect(zone_rect, Color(0.35, 0.95, 1.0, 0.08), true)
	draw_rect(zone_rect, Color(0.35, 0.95, 1.0, 0.56), false, 2.0)
	draw_line(zone_rect.position + Vector2(18.0, 18.0), zone_rect.position + Vector2(zone_rect.size.x - 18.0, 18.0), Color(0.7, 1.0, 1.0, 0.62), 2.0)


func _draw_phase_overlay() -> void:
	var phase_name := _get_phase_name()
	draw_string(ThemeDB.fallback_font, Vector2(34.0, 54.0), "단계: %s" % phase_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32, Color(0.78, 1.0, 0.96, 0.96))

	if stage_phase == PHASE_RECOVERY:
		return

	var center := _get_stage_corridor_center()
	var half_width := _get_phase_safe_half_width()
	var top_y := 88.0
	var bottom_y := GROUND_Y
	var corridor_rect := Rect2(Vector2(center - half_width, top_y), Vector2(half_width * 2.0, bottom_y - top_y))
	var danger_left := Rect2(Vector2(0.0, top_y), Vector2(maxf(0.0, corridor_rect.position.x), bottom_y - top_y))
	var danger_right := Rect2(Vector2(corridor_rect.end.x, top_y), Vector2(maxf(0.0, PLAY_SIZE.x - corridor_rect.end.x), bottom_y - top_y))

	draw_rect(danger_left, Color(1.0, 0.32, 0.18, 0.08), true)
	draw_rect(danger_right, Color(1.0, 0.32, 0.18, 0.08), true)
	draw_rect(corridor_rect, Color(0.25, 0.9, 1.0, 0.06), true)
	draw_rect(corridor_rect, Color(0.35, 0.95, 1.0, 0.5), false, 3.0)
	draw_line(Vector2(center, top_y), Vector2(center, bottom_y), Color(0.35, 0.95, 1.0, 0.2), 2.0)

	if stage_phase == PHASE_ENTRY:
		_draw_phase_meter(Vector2(34.0, 76.0), "관측", entry_observation, Color(1.0, 0.46, 0.28))
		draw_string(ThemeDB.fallback_font, Vector2(center - 125.0, GROUND_Y - 20.0), "강하 지점", HORIZONTAL_ALIGNMENT_CENTER, 250.0, 20, Color(0.65, 1.0, 0.95, 0.95))
	else:
		_draw_phase_meter(Vector2(34.0, 76.0), "화물 보존", escape_cargo_integrity, Color(0.52, 1.0, 0.62))
		draw_line(Vector2(0.0, 118.0), Vector2(PLAY_SIZE.x, 118.0), Color(0.58, 1.0, 0.62, 0.58), 4.0)
		draw_string(ThemeDB.fallback_font, Vector2(center - 145.0, 112.0), "이탈 고도", HORIZONTAL_ALIGNMENT_CENTER, 290.0, 20, Color(0.7, 1.0, 0.72, 0.95))


func _draw_phase_meter(pos: Vector2, label: String, value: float, fill_color: Color) -> void:
	var size := Vector2(260.0, 18.0)
	var clamped_value := clampf(value, 0.0, 100.0)
	draw_string(ThemeDB.fallback_font, pos + Vector2(0.0, -8.0), "%s %.0f%%" % [label, clamped_value], HORIZONTAL_ALIGNMENT_LEFT, size.x, 18, Color(0.9, 0.98, 1.0, 0.95))
	draw_rect(Rect2(pos + Vector2(0.0, 12.0), size), Color(0.02, 0.04, 0.05, 0.72), true)
	draw_rect(Rect2(pos + Vector2(0.0, 12.0), Vector2(size.x * clamped_value / 100.0, size.y)), fill_color, true)
	draw_rect(Rect2(pos + Vector2(0.0, 12.0), size), Color(0.8, 0.95, 1.0, 0.75), false, 2.0)


func _draw_target_health_bars() -> void:
	for i in range(target_states.size()):
		var state: RecoveryTargetState = target_states[i]
		if not state.is_available():
			continue
		if state.damage_timer <= 0.0:
			continue

		var data: Dictionary = _get_target_data(i)
		var size: Vector2 = data["size"]
		var bar_width := clampf(size.x * 1.7, 58.0, 110.0)
		var bar_height := 8.0
		var bar_pos := state.body.global_position + Vector2(-bar_width * 0.5, -size.y * 0.95 - 30.0)
		var health_ratio := clampf(state.health / state.max_health, 0.0, 1.0)
		var alpha := clampf(state.damage_timer / DAMAGE_FEEDBACK_DURATION, 0.0, 1.0)
		var fill_color := Color(0.34, 1.0, 0.55)
		if health_ratio < 0.35:
			fill_color = Color(1.0, 0.25, 0.2)
		elif health_ratio < 0.65:
			fill_color = Color(1.0, 0.72, 0.18)
		fill_color.a = alpha

		draw_rect(Rect2(bar_pos - Vector2(2.0, 2.0), Vector2(bar_width + 4.0, bar_height + 4.0)), Color(0.02, 0.03, 0.04, 0.82 * alpha), true)
		draw_rect(Rect2(bar_pos, Vector2(bar_width, bar_height)), Color(0.12, 0.12, 0.13, 0.9 * alpha), true)
		draw_rect(Rect2(bar_pos, Vector2(bar_width * health_ratio, bar_height)), fill_color, true)
		if i == selected_target:
			draw_rect(Rect2(bar_pos - Vector2(3.0, 3.0), Vector2(bar_width + 6.0, bar_height + 6.0)), Color(0.4, 0.95, 1.0, 0.95 * alpha), false, 2.0)

		if state.damage_timer > 0.0:
			var text_pos := bar_pos + Vector2(bar_width + 10.0, 6.0 - (1.0 - alpha) * 18.0)
			draw_string(ThemeDB.fallback_font, text_pos, "-%.1f" % state.last_damage, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(1.0, 0.34, 0.22, alpha))


func _draw_slow_effect_indicators() -> void:
	for i in range(target_states.size()):
		var state: RecoveryTargetState = target_states[i]
		if not state.is_available():
			continue
		if state.slow_timer <= 0.0:
			continue

		var data: Dictionary = _get_target_data(i)
		var size: Vector2 = data["size"]
		var remaining := state.slow_timer
		var ratio := clampf(remaining / SLOW_BEAM_DURATION, 0.0, 1.0)
		var center := state.body.global_position + Vector2(0.0, -size.y * 0.95 - 56.0)
		var radius := 17.0
		var color: Color = BEAMS[SLOW_BEAM_INDEX]["color"]
		color.a = 0.92

		draw_circle(center, radius + 4.0, Color(0.02, 0.04, 0.06, 0.78))
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, color, 4.0)
		draw_line(center, center + Vector2(0.0, -radius + 5.0).rotated(-TAU * ratio), Color.WHITE, 2.0)
		draw_string(ThemeDB.fallback_font, center + Vector2(-13.0, 7.0), "%.1f" % remaining, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.88, 0.96, 1.0, 0.96))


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
	beam_emitter_pivot = base_world["beam_emitter_pivot"]

	collision_controller = RecoveryCollisionController.new()
	collision_controller.name = "CollisionController"
	add_child(collision_controller)
	collision_controller.setup(ufo, target_states, PLAY_SIZE)
	collision_controller.target_damaged.connect(_on_collision_target_damaged)
	collision_controller.ufo_damage_requested.connect(_damage_ufo_hull)
	damage_debris = collision_controller.damage_debris
	damage_ripples = collision_controller.damage_ripples

	beam_controller = RecoveryBeamController.new()
	beam_controller.name = "BeamController"
	add_child(beam_controller)
	beam_controller.setup(ufo, beam_emitter_pivot, GROUND_Y, BEAM_WIDTH)
	beam_line = beam_controller.beam_line
	beam_fx_lines.assign(beam_controller.beam_fx_lines)
	force_fx_ring = beam_controller.force_fx_ring
	force_fx_arrow = beam_controller.force_fx_arrow
	force_fx_sparks.assign(beam_controller.force_fx_sparks)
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
	target = null
	target_states.clear()
	wind_areas.clear()
	collision_controller.clear_feedback()
	damage_screen_flash = collision_controller.damage_screen_flash
	recovered_count = 0
	recover_hold = 0.0
	recovery_stable_hold = 0.0
	recovery_active = false
	recovery_start_position = Vector2.ZERO

	var stage_world := RecoveryWorldBuilder.rebuild_stage_world(
		self,
		STAGE_CONFIGS[selected_stage],
		_get_world_textures(),
		_on_target_body_entered
	)
	target_states.assign(stage_world["target_states"])
	wind_areas.assign(stage_world["wind_areas"])

	selected_target = 0
	_select_next_available_target()
	_mark_hud_static_dirty()


func _select_target_index(index: int) -> bool:
	if index < 0 or index >= target_states.size() or not target_states[index].is_available():
		return false

	var state: RecoveryTargetState = target_states[index]
	var previous_target := selected_target
	selected_target = index
	target = state.body
	target_health = state.health
	target_max_health = state.max_health
	if selected_target != previous_target:
		_mark_hud_static_dirty()
	return true


func _select_next_available_target() -> bool:
	for i in range(target_states.size()):
		var index := wrapi(selected_target + i, 0, target_states.size())
		if _select_target_index(index):
			return true
	target = null
	target_health = 0.0
	target_max_health = 0.0
	return false


func _get_target_index(body: Node) -> int:
	if body == null or not body.has_meta("target_index"):
		return -1
	return int(body.get_meta("target_index"))


func _is_available_target(body: Node) -> bool:
	var index := _get_target_index(body)
	return index >= 0 and index < target_states.size() and target_states[index].is_available()


func _get_stage_target_count() -> int:
	return target_states.size()


func _get_target_data(index: int) -> Dictionary:
	if index >= 0 and index < target_states.size():
		return RECOVERY_OBJECTS[target_states[index].type_index]
	return RECOVERY_OBJECTS[0]


func _get_target_bodies() -> Array[RigidBody2D]:
	var bodies: Array[RigidBody2D] = []
	for state in target_states:
		bodies.append(state.body)
	return bodies


func _get_target_type_indices() -> Array[int]:
	var type_indices: Array[int] = []
	for state in target_states:
		type_indices.append(state.type_index)
	return type_indices


func _get_target_health_values() -> Array[float]:
	var health_values: Array[float] = []
	for state in target_states:
		health_values.append(state.health)
	return health_values


func _get_target_max_health_values() -> Array[float]:
	var max_health_values: Array[float] = []
	for state in target_states:
		max_health_values.append(state.max_health)
	return max_health_values


func _get_target_recovered_flags() -> Array[bool]:
	var recovered_flags: Array[bool] = []
	for state in target_states:
		recovered_flags.append(state.recovered)
	return recovered_flags


func _find_beam_target(origin: Vector2, direction: Vector2) -> Dictionary:
	return beam_controller.find_target(
		origin,
		direction,
		target_states,
		RECOVERY_OBJECTS,
		BEAM_RANGE,
		BEAM_TARGET_MARGIN
	)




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


func _build_menu() -> void:
	recovery_menu = RecoveryMenu.new()
	recovery_menu.name = "MenuLayer"
	add_child(recovery_menu)
	recovery_menu.setup(SCREEN_SIZE)
	recovery_menu.start_stage_requested.connect(_start_stage)
	recovery_menu.mode_requested.connect(_set_ui_mode)
	recovery_menu.pause_requested.connect(_set_paused)
	recovery_menu.quit_requested.connect(func(): get_tree().quit())


func _get_menu_state() -> Dictionary:
	return {
		"has_played_stage": has_played_stage,
		"last_played_stage": last_played_stage,
		"active_stage": selected_stage,
		"stage_attempt_counts": stage_attempt_counts,
		"stage_best_scores": stage_best_scores,
		"stage_best_ranks": stage_best_ranks,
		"stage_perfect_marks": stage_perfect_marks,
	}


func _set_ui_mode(next_mode: int) -> void:
	ui_mode = next_mode
	# Every non-pause mode must leave the tree running. This also covers stage
	# restarts and navigation away from the pause menu.
	get_tree().paused = false
	paused = false
	if recovery_menu != null:
		recovery_menu.apply_mode(ui_mode, _get_menu_state())
	queue_redraw()


func _set_paused(next_paused: bool) -> void:
	if ui_mode != MODE_PLAYING or stage_finished:
		return

	paused = next_paused
	get_tree().paused = paused
	if recovery_menu != null:
		recovery_menu.apply_pause(paused, _get_menu_state())
	if paused:
		_hide_beam_lines()
	queue_redraw()


func _start_stage(stage_index: int) -> void:
	selected_stage = clampi(stage_index, 0, STAGE_CONFIGS.size() - 1)
	last_played_stage = selected_stage
	has_played_stage = true
	if selected_stage >= 0 and selected_stage < stage_attempt_counts.size():
		stage_attempt_counts[selected_stage] += 1
	fuel = float(STAGE_CONFIGS[selected_stage]["fuel"])
	ufo_hull = UFO_MAX_HULL
	stage_finished = false
	stage_message = ""
	stage_success = false
	failure_reason = ""
	result_score = 0
	result_rank = 0
	result_perfect = false
	stage_phase = PHASE_ENTRY
	phase_time = 0.0
	entry_observation = 0.0
	escape_cargo_integrity = 100.0
	escape_danger = 0.0
	selected_beam = _get_first_available_beam()
	beam_power_index = 1
	selected_target = 0
	beam_angle = 0.0
	recover_hold = 0.0
	recovery_stable_hold = 0.0
	recovery_active = false
	_mark_hud_static_dirty()
	_hide_beam_lines()
	_rebuild_stage_world()
	_set_stage_phase(PHASE_ENTRY)
	_set_ui_mode(MODE_PLAYING)
	_update_hud()


func _set_stage_phase(next_phase: int) -> void:
	stage_phase = clampi(next_phase, PHASE_ENTRY, PHASE_ESCAPE)
	phase_time = 0.0
	recover_hold = 0.0
	recovery_stable_hold = 0.0
	recovery_active = false
	_hide_beam_lines()
	_hide_force_effects()
	_mark_hud_static_dirty()

	match stage_phase:
		PHASE_ENTRY:
			entry_observation = 0.0
			_set_targets_frozen(true)
			if ufo != null:
				ufo.global_position = Vector2(_get_stage_corridor_center(), ENTRY_START_Y)
			stage_message = "진입 단계: A/D로 관측 구역을 피하며 강하하세요. Space는 빠른 강하입니다."
		PHASE_RECOVERY:
			_set_targets_frozen(false)
			if ufo != null:
				ufo.global_position = Vector2(_get_stage_corridor_center(), UFO_Y)
			beam_angle = 0.0
			selected_target = 0
			_select_next_available_target()
			stage_message = "회수 단계: 광선으로 모든 대상을 회수 모듈까지 유도하세요."
		PHASE_ESCAPE:
			_set_targets_frozen(true)
			target = null
			if ufo != null:
				ufo.global_position = Vector2(clampf(ufo.global_position.x, 160.0, PLAY_SIZE.x - 160.0), UFO_Y)
			stage_message = "이탈 단계: A/D로 안전 항로를 유지하며 목표 고도까지 상승하세요."


func _update_entry_phase(delta: float) -> void:
	phase_time += delta
	_hide_beam_lines()

	var steer := Input.get_axis("beam_angle_left", "beam_angle_right")
	var fast_descent := Input.is_action_pressed("beam_fire")
	var descent_multiplier := 1.45 if fast_descent else 1.0
	if ufo != null:
		ufo.global_position.x = clampf(ufo.global_position.x + steer * ENTRY_STEER_SPEED * delta, 160.0, PLAY_SIZE.x - 160.0)
		ufo.global_position.y = minf(UFO_Y, ufo.global_position.y + ENTRY_DESCENT_SPEED * descent_multiplier * delta)

	_spend_fuel((ENTRY_FUEL_PER_SEC * descent_multiplier + absf(steer) * 1.35) * delta)
	_update_entry_observation(delta)

	if entry_observation >= 100.0:
		_finish_stage(false, "실패: 진입 중 관측 게이지가 한계에 도달했습니다.")
		return
	if ufo != null and ufo.global_position.y >= UFO_Y:
		_set_stage_phase(PHASE_RECOVERY)


func _update_recovery_phase(delta: float) -> void:
	_handle_selection()
	_handle_beam_angle(delta)
	_update_target_gravity_response()
	_apply_upright_assist()
	_apply_environment(delta)
	_update_slow_effects(delta)
	_handle_beam(delta)
	_check_recovery(delta)
	_apply_ufo_hull_collision(delta)


func _update_escape_phase(delta: float) -> void:
	phase_time += delta
	_hide_beam_lines()

	var steer := Input.get_axis("beam_angle_left", "beam_angle_right")
	var stabilize := Input.is_action_pressed("beam_fire")
	if ufo != null:
		ufo.global_position.x = clampf(ufo.global_position.x + steer * ESCAPE_STEER_SPEED * delta, 160.0, PLAY_SIZE.x - 160.0)
		ufo.global_position.y = maxf(ESCAPE_TARGET_Y, ufo.global_position.y - ESCAPE_ASCENT_SPEED * delta)

	var fuel_cost := ESCAPE_FUEL_PER_SEC + absf(steer) * 1.55
	if stabilize:
		fuel_cost += 2.5
	_spend_fuel(fuel_cost * delta)

	var danger := _get_corridor_danger()
	if stabilize:
		danger *= 0.45
	escape_danger = lerpf(escape_danger, danger, clampf(delta * 4.0, 0.0, 1.0))
	if escape_danger > 0.01:
		var cargo_damage := escape_danger * ESCAPE_CARGO_DAMAGE_PER_SEC * delta
		escape_cargo_integrity = maxf(0.0, escape_cargo_integrity - cargo_damage)
		last_damage_message = "화물 보존율 감소: 이탈 항로 이탈 %.1f" % cargo_damage
	if escape_danger > 0.62:
		_damage_ufo_hull(escape_danger * 4.0 * delta)

	if escape_cargo_integrity <= 0.0:
		_finish_stage(false, "실패: 이탈 중 회수 화물이 파손되었습니다.")
		return
	if ufo != null and ufo.global_position.y <= ESCAPE_TARGET_Y:
		_finish_stage(true, "임무 완료: 진입, 회수, 이탈을 모두 완료했습니다.")


func _update_entry_observation(delta: float) -> void:
	var danger := _get_corridor_danger()
	entry_observation = RecoveryRules.update_entry_observation(
		entry_observation,
		danger,
		ENTRY_OBSERVATION_GAIN,
		ENTRY_OBSERVATION_DECAY,
		delta
	)
	if danger > 0.01:
		stage_message = "진입 단계: 관측 위험 %.0f%%. 안전 항로 중앙으로 복귀하세요." % [danger * 100.0]


func _get_corridor_danger() -> float:
	if ufo == null:
		return 0.0
	return RecoveryRules.corridor_danger(
		ufo.global_position.x,
		_get_stage_corridor_center(),
		_get_phase_safe_half_width(),
		PLAY_SIZE.x
	)


func _get_stage_corridor_center() -> float:
	return RecoveryRules.stage_corridor_center(selected_stage, PLAY_SIZE.x)


func _get_phase_safe_half_width() -> float:
	return RecoveryRules.phase_safe_half_width(selected_stage, stage_phase == PHASE_ESCAPE)


func _set_targets_frozen(frozen: bool) -> void:
	for state in target_states:
		state.set_frozen(frozen)


func _get_phase_name() -> String:
	if stage_phase >= 0 and stage_phase < PHASE_NAMES.size():
		return PHASE_NAMES[stage_phase]
	return "알 수 없음"


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	if not event.pressed or event.echo:
		return
	if recovery_menu != null:
		recovery_menu.handle_key(event, ui_mode, paused)




func _update_damage_feedback(delta: float) -> void:
	collision_controller.update_feedback(delta)
	damage_screen_flash = collision_controller.damage_screen_flash


func _damage_target(index: int, amount: float, reason: String, effect_kind := "impact", impact_direction := Vector2.ZERO, effect_position := Vector2.ZERO) -> void:
	collision_controller.damage_target(index, amount, reason, effect_kind, impact_direction, effect_position)
	damage_screen_flash = collision_controller.damage_screen_flash


func _on_collision_target_damaged(index: int, health: float, message: String) -> void:
	last_damage_message = message
	if index == selected_target:
		target_health = health


func _spawn_damage_effect(position: Vector2, amount: float, effect_kind := "impact", impact_direction := Vector2.ZERO, destroyed := false) -> void:
	collision_controller.spawn_damage_effect(position, amount, effect_kind, impact_direction, destroyed)
	damage_screen_flash = collision_controller.damage_screen_flash


func _get_available_beams() -> Array:
	var stage: Dictionary = STAGE_CONFIGS[selected_stage]
	if stage.has("available_beams"):
		return stage["available_beams"]

	var beams := []
	for i in range(BEAMS.size()):
		beams.append(i)
	return beams


func _is_beam_available(index: int) -> bool:
	return _get_available_beams().has(index)


func _get_first_available_beam() -> int:
	var available_beams := _get_available_beams()
	if available_beams.is_empty():
		return 0
	return int(available_beams[0])


func _format_available_beams() -> String:
	var names: Array[String] = []
	for beam_index in _get_available_beams():
		var index := int(beam_index)
		if index >= 0 and index < BEAMS.size():
			names.append(str(BEAMS[index]["short"]))
	return ", ".join(names)


func _select_next_available_beam(direction: int) -> void:
	var available_beams := _get_available_beams()
	if available_beams.is_empty():
		_set_selected_beam(0)
		return

	var current_slot := available_beams.find(selected_beam)
	if current_slot < 0:
		_set_selected_beam(int(available_beams[0]))
		return

	_set_selected_beam(int(available_beams[wrapi(current_slot + direction, 0, available_beams.size())]))


func _set_selected_beam(index: int) -> void:
	if selected_beam == index:
		return
	selected_beam = index
	_mark_hud_static_dirty()


func _handle_selection() -> void:
	if recovery_active:
		return

	if Input.is_action_just_pressed("target_next"):
		if _get_stage_target_count() <= 0:
			return
		selected_target = wrapi(selected_target + 1, 0, _get_stage_target_count())
		_select_next_available_target()

	if Input.is_action_just_pressed("beam_select_next"):
		_select_next_available_beam(1)
	if Input.is_action_just_pressed("beam_select_previous"):
		_select_next_available_beam(-1)

	if Input.is_action_just_pressed("beam_power_up"):
		var next_power := clampi(beam_power_index + 1, 0, BEAM_POWER_LABELS.size() - 1)
		if next_power != beam_power_index:
			beam_power_index = next_power
			_mark_hud_static_dirty()
	if Input.is_action_just_pressed("beam_power_down"):
		var previous_power := clampi(beam_power_index - 1, 0, BEAM_POWER_LABELS.size() - 1)
		if previous_power != beam_power_index:
			beam_power_index = previous_power
			_mark_hud_static_dirty()

	for i in range(BEAMS.size()):
		if Input.is_action_just_pressed("beam_%d" % [i + 1]):
			if _is_beam_available(i):
				_set_selected_beam(i)
			else:
				var beam: Dictionary = BEAMS[i]
				stage_message = "%s은 아직 해금되지 않았습니다." % beam["short"]


func _handle_beam_angle(delta: float) -> void:
	var angle_direction := Input.get_axis("beam_angle_left", "beam_angle_right")
	if is_zero_approx(angle_direction):
		return

	beam_angle = clampf(beam_angle - angle_direction * ANGLE_SPEED * delta, -MAX_BEAM_ANGLE, MAX_BEAM_ANGLE)


func _handle_beam(delta: float) -> void:
	if recovery_active:
		_hide_beam_lines()
		return

	if not Input.is_action_pressed("beam_fire"):
		_hide_beam_lines()
		return

	if not _is_beam_available(selected_beam):
		_set_selected_beam(_get_first_available_beam())

	var beam: Dictionary = BEAMS[selected_beam]
	if not _spend_fuel(float(beam["fuel"]) * _get_beam_power_fuel() * delta):
		_hide_beam_lines()
		return

	var direction := Vector2.DOWN.rotated(deg_to_rad(beam_angle))
	var origin := _get_beam_origin(direction)
	var end := origin + direction * BEAM_RANGE
	var beam_target := _find_beam_target(origin, direction)
	var hit_index := int(beam_target["index"])
	var effect_position: Vector2 = beam_target["position"]
	var hit_target := false

	if hit_index >= 0:
		_select_target_index(hit_index)
		hit_target = true

	_set_beam_visual(selected_beam, origin, effect_position if hit_target else end, hit_target)

	if hit_target:
		_apply_beam_effect(selected_beam, effect_position, direction, delta)
		if selected_beam == SLOW_BEAM_INDEX:
			_hide_force_effects()
		else:
			_update_force_effect(selected_beam, effect_position, direction)
	else:
		_hide_force_effects()


func _apply_environment(delta: float) -> void:
	if recovery_active:
		return

	for i in range(target_states.size()):
		var state: RecoveryTargetState = target_states[i]
		if not state.is_available():
			continue
		var target_body := state.body

		for area in wind_areas:
			if area.overlaps_body(target_body):
				var force: Vector2 = area.get_meta("force")
				_apply_speed_limited_force(target_body, force, WIND_MAX_SPEED, delta)
				_damage_target(i, 0.8 * delta, "바람 압력")

	if target != null and selected_target < target_states.size():
		target_health = target_states[selected_target].health


func _update_slow_effects(delta: float) -> void:
	for state in target_states:
		state.update_slow(delta, SLOW_BEAM_LINEAR_DAMP, SLOW_BEAM_ANGULAR_DAMP)


func _apply_beam_effect(index: int, hit_position: Vector2, beam_direction: Vector2, delta: float) -> void:
	var applied_slow: bool = beam_controller.apply_beam_effect(
		index,
		target,
		hit_position,
		beam_direction,
		_get_beam_power_force(),
		_get_beam_power_max_speed(),
		delta
	)
	if applied_slow:
		_apply_slow_debuff(selected_target)


func _apply_slow_debuff(index: int) -> void:
	if index < 0 or index >= target_states.size():
		return
	target_states[index].apply_slow(SLOW_BEAM_DURATION)


func _get_mass_assisted_force(base_force: float, mass_assist: float) -> float:
	return beam_controller.get_mass_assisted_force(target, base_force, mass_assist)


func _get_beam_power_force() -> float:
	return float(BEAM_POWER_FORCE[beam_power_index])


func _get_beam_power_fuel() -> float:
	return float(BEAM_POWER_FUEL[beam_power_index])


func _get_beam_power_max_speed() -> float:
	return float(BEAM_POWER_MAX_SPEED[beam_power_index])


func _get_force_speed_multiplier(directional_speed: float, max_speed: float, falloff_start := FORCE_SPEED_FALLOFF_START, reverse_boost := FORCE_REVERSE_BOOST) -> float:
	return beam_controller.get_force_speed_multiplier(directional_speed, max_speed, falloff_start, reverse_boost)


func _apply_speed_limited_force(body: RigidBody2D, force: Vector2, max_speed: float, delta: float, offset := Vector2.ZERO, max_angular_speed := INF) -> Vector2:
	return beam_controller.apply_speed_limited_force(body, force, max_speed, delta, offset, max_angular_speed)


func _apply_speed_limited_torque(body: RigidBody2D, torque: float, max_angular_speed: float) -> float:
	return beam_controller.apply_speed_limited_torque(body, torque, max_angular_speed)


func _update_target_gravity_response() -> void:
	for state in target_states:
		if not state.is_available():
			continue
		var target_body: RigidBody2D = state.body
		if target_body.linear_velocity.y > TARGET_MAX_FALL_SPEED:
			target_body.linear_velocity.y = TARGET_MAX_FALL_SPEED
		target_body.gravity_scale = _get_force_speed_multiplier(target_body.linear_velocity.y, TARGET_MAX_FALL_SPEED, GRAVITY_SPEED_FALLOFF_START, 1.0)


func _apply_upright_assist() -> void:
	for state in target_states:
		if not state.is_available():
			continue
		var target_body: RigidBody2D = state.body
		var assist_torque := _get_upright_assist_torque(target_body)
		if not is_zero_approx(assist_torque):
			target_body.apply_torque(assist_torque)


func _get_upright_assist_torque(target_body: RigidBody2D) -> float:
	var angle_error := wrapf(target_body.rotation, -PI, PI)
	if absf(angle_error) <= UPRIGHT_ASSIST_DEADZONE:
		return 0.0
	var torque := -angle_error * UPRIGHT_ASSIST_TORQUE_PER_MASS * target_body.mass
	var torque_direction := signf(torque)
	var directional_speed := target_body.angular_velocity * torque_direction
	return torque * _get_force_speed_multiplier(directional_speed, UPRIGHT_ASSIST_MAX_ANGULAR_SPEED)


func _check_recovery(delta: float) -> void:
	if target == null:
		return
	if selected_target < 0 or selected_target >= target_states.size() or target_states[selected_target].health <= 0.0:
		recover_hold = 0.0
		recovery_stable_hold = 0.0
		return

	var data: Dictionary = _get_target_data(selected_target)
	var zone_rect := _get_recovery_zone_rect()
	var target_bounds := _get_target_world_bounds(selected_target)
	var attract_rect := _get_recovery_attract_rect(zone_rect)

	if attract_rect.intersects(target_bounds):
		_apply_recovery_suction(target, zone_rect, delta)

		var centered_ratio := clampf(1.0 - target_bounds.get_center().distance_to(zone_rect.get_center()) / maxf(attract_rect.size.x, attract_rect.size.y), 0.0, 1.0)
		var stable_in_zone := (
			zone_rect.encloses(target_bounds)
			and target.linear_velocity.length() <= RECOVERY_MAX_LINEAR_SPEED
			and absf(target.angular_velocity) <= RECOVERY_MAX_ANGULAR_SPEED
		)
		if stable_in_zone:
			recovery_stable_hold = clampf(recovery_stable_hold + delta, 0.0, RECOVERY_STABLE_DURATION)
		else:
			recovery_stable_hold = maxf(0.0, recovery_stable_hold - delta * 0.75)

		var stable_ratio := recovery_stable_hold / RECOVERY_STABLE_DURATION
		recover_hold = maxf(centered_ratio * 0.45, stable_ratio)
		if recovery_stable_hold >= RECOVERY_STABLE_DURATION:
			_complete_current_recovery(data)
	else:
		recover_hold = 0.0
		recovery_stable_hold = 0.0


func _apply_recovery_suction(target_body: RigidBody2D, zone_rect: Rect2, delta: float) -> void:
	var zone_center := zone_rect.get_center()
	var to_center := zone_center - target_body.global_position
	var distance := maxf(1.0, to_center.length())
	var pull_ratio := clampf(1.0 - distance / maxf(zone_rect.size.x + RECOVERY_ATTRACT_MARGIN, zone_rect.size.y + RECOVERY_ATTRACT_MARGIN), 0.18, 1.0)
	var pull_force := to_center.normalized() * RECOVERY_ATTRACT_FORCE * pull_ratio * target_body.mass
	_apply_speed_limited_force(target_body, pull_force, RECOVERY_ATTRACT_MAX_SPEED, delta)
	target_body.linear_velocity *= pow(RECOVERY_ATTRACT_DAMPING, delta * 60.0)
	target_body.angular_velocity *= pow(0.94, delta * 60.0)


func _get_recovery_attract_rect(zone_rect: Rect2) -> Rect2:
	return zone_rect.grow(RECOVERY_ATTRACT_MARGIN)


func _get_recovery_module_rect(zone_rect: Rect2) -> Rect2:
	var module_width := clampf(zone_rect.size.x * 1.7, 270.0, 360.0)
	var module_size := Vector2(module_width, module_width)
	return Rect2(zone_rect.get_center() - module_size * 0.5 + Vector2(0.0, 5.0), module_size)


func _get_target_world_bounds(index: int) -> Rect2:
	return collision_controller.get_target_world_bounds(index)


func _complete_current_recovery(data: Dictionary) -> void:
	var completed_index := selected_target
	if completed_index < 0 or completed_index >= target_states.size():
		return
	var completed_state: RecoveryTargetState = target_states[completed_index]
	if completed_state.health <= 0.0:
		recover_hold = 0.0
		recovery_stable_hold = 0.0
		return

	completed_state.mark_recovered()
	recovered_count += 1
	_mark_hud_static_dirty()
	recovery_active = false
	recover_hold = 0.0
	recovery_stable_hold = 0.0
	_hide_beam_lines()

	if target != null and is_instance_valid(target):
		target.visible = false
		target.queue_free()
	target = null

	if recovered_count >= _get_stage_target_count():
		_set_stage_phase(PHASE_ESCAPE)
		return

	stage_message = "적재 완료: %s. 남은 대상을 계속 회수하세요." % data["name"]
	selected_target = wrapi(completed_index + 1, 0, _get_stage_target_count())
	_select_next_available_target()


func _apply_ufo_hull_collision(_delta: float) -> void:
	collision_controller.apply_ufo_hull_collision(_get_recovery_zone_rect())
	damage_screen_flash = collision_controller.damage_screen_flash


func _is_in_recovery_intake(bounds: Rect2, zone_rect: Rect2) -> bool:
	return collision_controller.is_in_recovery_intake(bounds, zone_rect)


func _get_ufo_damage_rects() -> Array[Rect2]:
	return collision_controller.get_ufo_damage_rects()


func _bounce_target_from_ufo(target_body: RigidBody2D, source_rect: Rect2) -> void:
	collision_controller.bounce_target_from_ufo(target_body, source_rect)


func _separate_target_from_rect(target_body: RigidBody2D, source_rect: Rect2) -> Vector2:
	return collision_controller.separate_target_from_rect(target_body, source_rect)


func _damage_ufo_hull(amount: float) -> void:
	if amount <= 0.0:
		return
	ufo_hull = maxf(0.0, ufo_hull - amount)
	last_damage_message = "선체 손상: UFO 동체 충돌 %.1f 감소 / 선체 %.0f%%" % [amount, ufo_hull]


func _check_failure() -> void:
	var target_positions: Array[Vector2] = []
	var target_position_valid: Array[bool] = []
	for state in target_states:
		var valid: bool = state.is_body_valid()
		target_position_valid.append(valid)
		target_positions.append(state.body.global_position if valid else Vector2.ZERO)

	var failure := RecoveryRules.find_failure_reason(
		fuel,
		ufo_hull,
		_get_target_health_values(),
		_get_target_recovered_flags(),
		target_positions,
		target_position_valid,
		SCREEN_SIZE.y + 160.0
	)
	if not failure.is_empty():
		_finish_stage(false, failure)


func _get_average_cargo_condition() -> float:
	return RecoveryRules.average_cargo_condition(
		_get_stage_target_count(),
		_get_target_health_values(),
		_get_target_max_health_values(),
		escape_cargo_integrity
	)


func _is_perfect_recovery() -> bool:
	return RecoveryRules.is_perfect_recovery(
		stage_success,
		_get_stage_target_count(),
		_get_target_recovered_flags(),
		_get_target_health_values(),
		_get_target_max_health_values(),
		escape_cargo_integrity
	)


func _calculate_result() -> void:
	var result := RecoveryRules.calculate_result(
		stage_success,
		ufo_hull,
		UFO_MAX_HULL,
		_get_stage_target_count(),
		_get_target_recovered_flags(),
		_get_target_health_values(),
		_get_target_max_health_values(),
		escape_cargo_integrity
	)
	result_score = int(result["score"])
	result_rank = int(result["rank"])
	result_perfect = bool(result["perfect"])
	if not stage_success:
		return

	if result_perfect and selected_stage >= 0 and selected_stage < stage_perfect_marks.size():
		stage_perfect_marks[selected_stage] = true
	if selected_stage >= 0 and selected_stage < stage_best_scores.size() and result_score > stage_best_scores[selected_stage]:
		stage_best_scores[selected_stage] = result_score
		stage_best_ranks[selected_stage] = result_rank


func _show_result_screen() -> void:
	_calculate_result()
	var cargo_condition := _get_average_cargo_condition()
	var cargo_damage := (1.0 - cargo_condition) * 100.0
	if recovery_menu != null:
		var result_state := _get_menu_state()
		result_state.merge({
			"stage_success": stage_success,
			"result_rank": result_rank,
			"result_score": result_score,
			"result_perfect": result_perfect,
			"ufo_hull": ufo_hull,
			"cargo_damage": cargo_damage,
			"escape_cargo_integrity": escape_cargo_integrity,
			"phase_name": _get_phase_name(),
			"failure_reason": failure_reason,
			"recovered_count": recovered_count,
			"target_count": _get_stage_target_count(),
		})
		recovery_menu.show_result(result_state)
	_set_ui_mode(MODE_RESULT)


func _finish_stage(success: bool, message: String) -> void:
	if stage_finished:
		return
	stage_finished = true
	stage_success = success
	stage_message = message
	failure_reason = message
	recovery_active = false
	_hide_beam_lines()
	_freeze_remaining_targets()
	_show_result_screen()


func _freeze_remaining_targets() -> void:
	for state in target_states:
		if not state.recovered:
			state.set_frozen(true)


func _on_target_body_entered(body: Node, damaged_target: RigidBody2D) -> void:
	if paused or stage_finished or recovery_active:
		return
	collision_controller.handle_target_body_entered(body, damaged_target)
	damage_screen_flash = collision_controller.damage_screen_flash


func _spend_fuel(amount: float) -> bool:
	if fuel <= 0.0:
		return false

	fuel = maxf(0.0, fuel - amount)
	return fuel > 0.0


func _update_hud() -> void:
	if stage_phase == PHASE_ESCAPE:
		target_health = escape_cargo_integrity
		target_max_health = 100.0
	elif target != null and selected_target < target_states.size():
		target_health = target_states[selected_target].health
		target_max_health = target_states[selected_target].max_health

	if recovery_hud == null:
		return

	var entry_progress := 0.0
	var escape_progress := 0.0
	if ufo != null:
		entry_progress = clampf((ufo.global_position.y - ENTRY_START_Y) / (UFO_Y - ENTRY_START_Y), 0.0, 1.0)
		escape_progress = clampf((UFO_Y - ufo.global_position.y) / (UFO_Y - ESCAPE_TARGET_Y), 0.0, 1.0)

	recovery_hud.update_view({
		"fuel": fuel,
		"hull": ufo_hull,
		"target_health": target_health,
		"target_max_health": target_max_health,
		"selected_beam": selected_beam,
		"beam_power_index": beam_power_index,
		"beam_power_force": _get_beam_power_force(),
		"beam_power_fuel": _get_beam_power_fuel(),
		"beam_angle": beam_angle,
		"minimum_fuel_line": MINIMUM_FUEL_LINE,
		"selected_target": selected_target,
		"selected_target_type_index": _get_selected_target_type_index(),
		"target_type_indices": _get_target_type_indices(),
		"target_recovered": _get_target_recovered_flags(),
		"target_data": _get_target_data(selected_target),
		"target_count": _get_stage_target_count(),
		"recovered_count": recovered_count,
		"stage": STAGE_CONFIGS[selected_stage],
		"phase": stage_phase,
		"phase_name": _get_phase_name(),
		"available_beams": _get_available_beams(),
		"available_beam_names": _format_available_beams(),
		"safe_corridor_width": _get_phase_safe_half_width() * 2.0,
		"entry_observation": entry_observation,
		"entry_progress": entry_progress,
		"escape_danger": escape_danger,
		"escape_target_y": ESCAPE_TARGET_Y,
		"escape_progress": escape_progress,
		"escape_cargo_integrity": escape_cargo_integrity,
		"last_damage_message": last_damage_message,
		"stage_finished": stage_finished,
		"stage_message": stage_message,
		"recover_hold": recover_hold,
	})


func _mark_hud_static_dirty() -> void:
	if recovery_hud != null:
		recovery_hud.mark_static_dirty()


func _get_recovery_zone_rect() -> Rect2:
	if ufo == null:
		return Rect2(Vector2.ZERO, RECOVERY_ZONE_SIZE)
	return Rect2(ufo.global_position + RECOVERY_ZONE_OFFSET, RECOVERY_ZONE_SIZE)


func _get_selected_target_type_index() -> int:
	if selected_target >= 0 and selected_target < target_states.size():
		return target_states[selected_target].type_index
	return 1


func _get_beam_origin(direction: Vector2) -> Vector2:
	return beam_controller.get_beam_origin(direction)


func _hide_beam_lines() -> void:
	beam_controller.hide_beam_lines()


func _update_beam_emitter() -> void:
	beam_controller.update_emitter(beam_angle)


func _set_beam_visual(index: int, origin: Vector2, hit_position: Vector2, hit_target: bool) -> void:
	beam_controller.set_beam_visual(
		index,
		origin,
		hit_position,
		hit_target,
		_get_beam_power_force(),
		beam_power_index,
		beam_fx_time
	)


func _clip_beam_to_ground(origin: Vector2, target_position: Vector2) -> Vector2:
	return beam_controller.clip_beam_to_ground(origin, target_position)


func _update_force_effect(index: int, contact_position: Vector2, beam_direction: Vector2) -> void:
	beam_controller.update_force_effect(index, contact_position, beam_direction, target, beam_fx_time)


func _get_beam_force_direction(index: int, contact_position: Vector2, beam_direction: Vector2) -> Vector2:
	return beam_controller.get_beam_force_direction(index, target, contact_position, beam_direction)


func _hide_force_effects() -> void:
	beam_controller.hide_force_effects()


func _make_wavy_points(origin: Vector2, target_position: Vector2, amplitude: float, phase: float) -> Array:
	return beam_controller.make_wavy_points(origin, target_position, amplitude, phase)


func _make_offset_points(origin: Vector2, target_position: Vector2, offset: Vector2) -> Array:
	return beam_controller.make_offset_points(origin, target_position, offset)
