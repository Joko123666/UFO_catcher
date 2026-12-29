extends CanvasLayer

const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")

signal closed
signal practice_requested(kind: int)

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Builder := preload("res://scripts/recovery/recovery_world_builder.gd")
const TargetState := preload("res://scripts/recovery/recovery_target_state.gd")
const TargetAura := preload("res://scripts/recovery/recovery_target_aura.gd")
const FieldController := preload("res://scripts/recovery/recovery_field_controller.gd")
const TargetController := preload("res://scripts/recovery/recovery_target_controller.gd")
const BeamController := preload("res://scripts/recovery/recovery_beam_controller.gd")
const DURATION := 1.0
const STARTS := [Vector2(500, 345), Vector2(1210, 345)]
const INITIAL_VELOCITY := Vector2(120, 80)
const INITIAL_SPIN := 2.4

var kind := Data.SLOW_FIELD_INDEX
var running := false
var finished := false
var elapsed := 0.0
var warmup_ticks := 0
var comparison_cost := 0.0
var world: Node2D
var ui: Control
var fields := FieldController.new()
var targets := TargetController.new()
var force := BeamController.new()
var states: Array[TargetState] = []
var traces: Array[Line2D] = []
var metrics: Array[Dictionary] = []
var buttons: Array[Button] = []
var stats_labels: Array[Label] = []
var treated_label: Label
var status_label: Label
var explanation_label: Label
var run_button: Button
var practice_button: Button
var texture: Texture2D
var developer_mode := false


func setup(target_texture: Texture2D, menu_theme: Theme, show_centers := false) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	layer = 30
	texture = target_texture
	developer_mode = show_centers
	ui = Control.new()
	ui.size = Vector2(1920, 1080)
	ui.theme = menu_theme
	add_child(ui)
	_panel(Vector2.ZERO, Vector2(1920, 1080), Color(0.018, 0.04, 0.065))
	_label("장비 비교", Vector2(230, 60), Vector2(1450, 65), 44)
	_label("기본 성능 비교 · 기록 제외 · Tab 이동 · Enter 실행 · H 도움말 · Esc 뒤로", Vector2(232, 132), Vector2(1450, 42), 24)
	_button("7  감속장", Vector2(230, 190), Vector2(325, 55), func(): reset_comparison(6))
	_button("8  반중력장", Vector2(575, 190), Vector2(325, 55), func(): reset_comparison(7))
	for i in range(2):
		var x := 230.0 + 710 * i
		_panel(Vector2(x, 265), Vector2(680, 475), Color(0.04, 0.09, 0.13))
		var heading := _label("필드 없음" if i == 0 else "", Vector2(x + 25, 278), Vector2(630, 45), 28)
		if i == 1:
			treated_label = heading
		stats_labels.append(_label("", Vector2(x + 25, 753), Vector2(635, 76), 23))
	world = Node2D.new()
	add_child(world)
	world.add_child(fields)
	world.add_child(force)
	world.add_child(targets)
	fields.setup(states, Callable())
	fields.fuel_spend_requested.connect(func(amount: float): comparison_cost += amount)
	var empty_winds: Array[Area2D] = []
	targets.setup(states, empty_winds, force, null)
	targets.field_controller = fields
	for i in range(2):
		var trace := Line2D.new()
		trace.width = 3
		trace.default_color = Color(0.65, 0.78, 0.85, 0.5) if i == 0 else Color(0.55, 1.0, 0.82, 0.75)
		world.add_child(trace)
		traces.append(trace)
	status_label = _label("", Vector2(230, 840), Vector2(1450, 38), 24)
	explanation_label = _label("", Vector2(230, 885), Vector2(1450, 55), 21)
	run_button = _button("동시에 놓기", Vector2(230, 955), Vector2(325, 55), start_comparison)
	practice_button = _button("", Vector2(575, 955), Vector2(650, 55), func(): practice_requested.emit(kind))
	_button("테스트룸 · Esc", Vector2(1245, 955), Vector2(375, 55), func(): closed.emit())
	reset_comparison(kind)
	UI.primary(run_button)
	run_button.grab_focus()


func _panel(pos: Vector2, dimensions: Vector2, _color: Color) -> Control:
	if dimensions == Vector2(1920, 1080):
		var backdrop := (Scenes.FRAME.instantiate() as Control)
		backdrop.position = pos; backdrop.size = dimensions
		ui.add_child(backdrop)
		return backdrop
	return UI.surface(ui, pos, dimensions)


func _label(text: String, pos: Vector2, dimensions: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = dimensions
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UI.ACCENT if font_size >= 28 else UI.TEXT)
	ui.add_child(label)
	return label


func _button(text: String, pos: Vector2, dimensions: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.position = pos
	button.size = dimensions
	button.text = text
	button.pressed.connect(callback)
	ui.add_child(button)
	buttons.append(button)
	return button


func reset_comparison(next_kind: int) -> void:
	if next_kind not in [Data.SLOW_FIELD_INDEX, Data.ANTIGRAVITY_FIELD_INDEX]:
		return
	kind = next_kind
	running = false
	finished = false
	warmup_ticks = 0
	elapsed = 0.0
	comparison_cost = 0.0
	fields.clear()
	for state in states:
		world.remove_child(state.body)
		state.body.queue_free()
	states.clear()
	metrics.clear()
	for i in range(2):
		var body := Builder._create_target_body(world, i, 1, STARTS[i], texture, Callable())
		body.get_node("DeveloperCenter").set_enabled(developer_mode)
		# Only the two test bodies belong to the comparison; scenery never collides.
		body.collision_layer = 0
		body.collision_mask = 0
		body.freeze = true
		body.rotation = 0.3
		states.append(TargetState.new(body, 1, 100))
		traces[i].clear_points()
		traces[i].add_point(STARTS[i])
		metrics.append({"speed": INITIAL_VELOCITY.length(), "spin": INITIAL_SPIN, "fall": 0.0})
	treated_label.text = "감속장 적용" if kind == 6 else "반중력장 적용"
	practice_button.text = "설치 연습" if kind == 6 else "설치 연습"
	explanation_label.text = "원 안에서만 작용 · 이동·회전 감속" if kind == 6 else "원 안에서만 작용 · 중력 25%"
	_update_labels()
	run_button.grab_focus()


func start_comparison() -> void:
	if running or warmup_ticks > 0:
		return
	if finished:
		reset_comparison(kind)
	# Let newly created rigid bodies enter the physics space before release.
	warmup_ticks = 2
	run_button.disabled = true


func _physics_process(delta: float) -> void:
	if warmup_ticks > 0:
		warmup_ticks -= 1
		if warmup_ticks == 0:
			fields.deploy(kind, STARTS[1] + Vector2(0, 100), 100.0)
			for state in states:
				state.body.freeze = false
				state.body.linear_velocity = INITIAL_VELOCITY
				state.body.angular_velocity = INITIAL_SPIN
			running = true
			targets.update_gravity_response(delta)
		return
	if not running:
		return
	elapsed = minf(DURATION, elapsed + delta)
	for i in range(states.size()):
		var body := states[i].body
		metrics[i] = {"speed": body.linear_velocity.length(), "spin": absf(body.angular_velocity), "fall": body.global_position.y - STARTS[i].y}
		traces[i].add_point(body.global_position)
	if elapsed >= DURATION - 0.00001:
		running = false
		finished = true
		for state in states:
			state.set_frozen(true)
	else:
		targets.update_gravity_response(delta)
		fields.apply_slow(delta)
		fields.advance(delta)
	for state in states:
		var strength := fields.get_strength(kind, state.body.global_position) if running else 0.0
		TargetAura.sync(state.body, Color.TRANSPARENT, TargetAura.field_tint(kind, strength), elapsed)
	_update_labels()
	if finished:
		run_button.grab_focus()


func _update_labels() -> void:
	run_button.disabled = running or warmup_ticks > 0
	run_button.text = "다시 비교" if finished else "비교 시작"
	for i in range(metrics.size()):
		var m := metrics[i]
		stats_labels[i].text = "이동 속도 %.0f px/s · 회전 %.2f rad/s\n낙하 거리 %.0f px" % [m["speed"], m["spin"], maxf(0, m["fall"])]
		if i == 1 and (running or finished):
			stats_labels[i].text += " · " + ("원 안" if fields.get_strength(kind, states[i].body.global_position) > 0 else "원 밖 · 효과 종료")
	var state := "비교 완료" if finished else ("비교 중" if running else "준비 · Enter로 동시에 시작")
	status_label.text = "%s · %.1f / %.1f초 · R 초기화 · 7/8 장비" % [state, elapsed, DURATION]


func handle_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_ESCAPE:
			closed.emit()
		KEY_R:
			reset_comparison(kind)
			run_button.grab_focus()
		KEY_7:
			reset_comparison(6)
		KEY_8:
			reset_comparison(7)
		KEY_UP, KEY_DOWN, KEY_TAB:
			var direction := -1 if event.keycode == KEY_UP or event.shift_pressed else 1
			var index := buttons.find(get_viewport().gui_get_focus_owner())
			for offset in range(1, buttons.size() + 1):
				var next: Button = buttons[wrapi(index + direction * offset, 0, buttons.size())]
				if not next.disabled:
					next.grab_focus()
					break
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			var focused := get_viewport().gui_get_focus_owner()
			if focused is Button and buttons.has(focused) and not focused.disabled:
				focused.pressed.emit()
