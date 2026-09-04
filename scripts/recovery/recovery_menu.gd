extends CanvasLayer

signal start_stage_requested(stage_index: int)
signal mode_requested(mode: int)
signal pause_requested(paused: bool)
signal quit_requested

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")

const MODE_TITLE := RecoveryData.MODE_TITLE
const MODE_STAGE_SELECT := RecoveryData.MODE_STAGE_SELECT
const MODE_PLAYING := RecoveryData.MODE_PLAYING
const MODE_RESULT := RecoveryData.MODE_RESULT

var menu_root: Control
var title_panel: PanelContainer
var stage_panel: PanelContainer
var pause_panel: PanelContainer
var result_panel: PanelContainer
var title_buttons: Array[Button] = []
var stage_buttons: Array[Button] = []
var pause_buttons: Array[Button] = []
var title_status_label: Label
var title_continue_button: Button
var stage_hint_label: Label
var stage_detail_label: Label
var stage_start_button: Button
var stage_recent_button: Button
var result_title_label: Label
var result_score_label: Label
var result_detail_label: Label

var selected_menu_stage := 0
var selected_title_button := 0
var selected_pause_button := 0
var has_played_stage := false
var last_played_stage := 0
var active_stage := 0
var stage_attempt_counts: Array = []
var stage_best_scores: Array = []
var stage_best_ranks: Array = []
var stage_perfect_marks: Array = []


func setup(screen_size: Vector2) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	menu_root = Control.new()
	menu_root.name = "MenuRoot"
	menu_root.size = screen_size
	add_child(menu_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.015, 0.025, 0.04, 0.72)
	dim.size = screen_size
	menu_root.add_child(dim)

	_build_title_panel()
	_build_stage_panel()
	_build_pause_panel()
	_build_result_panel()


func apply_mode(mode: int, state: Dictionary) -> void:
	_update_record_state(state)
	menu_root.visible = mode != MODE_PLAYING
	title_panel.visible = mode == MODE_TITLE
	stage_panel.visible = mode == MODE_STAGE_SELECT
	pause_panel.visible = false
	result_panel.visible = mode == MODE_RESULT
	if mode == MODE_TITLE:
		_refresh_title_menu()
		_focus_title_button(selected_title_button, 1)
	elif mode == MODE_STAGE_SELECT:
		_refresh_stage_buttons()
		_select_menu_stage(selected_menu_stage, true)
		stage_hint_label.text = "↑/↓ 선택, Enter 시작, C 최근 임무, Esc 타이틀"


func apply_pause(paused: bool, state: Dictionary) -> void:
	_update_record_state(state)
	menu_root.visible = paused
	pause_panel.visible = paused
	title_panel.visible = false
	stage_panel.visible = false
	result_panel.visible = false
	if paused:
		_focus_pause_button(selected_pause_button, 1)


func show_result(state: Dictionary) -> void:
	_update_record_state(state)
	var cargo_damage := float(state.get("cargo_damage", 0.0))
	var success := bool(state.get("stage_success", false))
	if success:
		result_title_label.text = "임무 완료"
		result_score_label.text = "평가 %d단계 / 점수 %d%s" % [
			int(state.get("result_rank", 0)),
			int(state.get("result_score", 0)),
			" / P" if bool(state.get("result_perfect", false)) else "",
		]
		result_detail_label.text = "완료 단계: 진입 / 회수 / 이탈\nUFO 선체: %.0f%%\n회수 화물 손상률: %.1f%%\n이탈 보존율: %.0f%%\n\n3단계 평가는 유하게 계산됩니다.\nP는 모든 회수대상을 피해 없이 수거하고 이탈 보존율이 99%% 이상일 때만 기록됩니다." % [
			float(state.get("ufo_hull", 0.0)),
			cargo_damage,
			float(state.get("escape_cargo_integrity", 0.0)),
		]
	else:
		result_title_label.text = "임무 실패"
		result_score_label.text = "평가 0단계 / 점수 0"
		result_detail_label.text = "실패 단계: %s\n실패 원인:\n%s\n\nUFO 선체: %.0f%%\n회수 진행: %d/%d\n회수 화물 손상률: %.1f%%" % [
			state.get("phase_name", ""),
			state.get("failure_reason", ""),
			float(state.get("ufo_hull", 0.0)),
			int(state.get("recovered_count", 0)),
			int(state.get("target_count", 0)),
			cargo_damage,
		]


func handle_key(event: InputEventKey, mode: int, paused: bool) -> bool:
	if paused:
		if event.keycode == KEY_ESCAPE:
			pause_requested.emit(false)
		elif event.keycode == KEY_UP:
			_focus_pause_button(selected_pause_button - 1, -1)
		elif event.keycode == KEY_DOWN:
			_focus_pause_button(selected_pause_button + 1, 1)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_activate_pause_button()
		return true

	if mode == MODE_PLAYING:
		if event.keycode == KEY_ESCAPE:
			pause_requested.emit(true)
			return true
		return false

	if mode == MODE_TITLE:
		if event.keycode == KEY_UP:
			_focus_title_button(selected_title_button - 1, -1)
		elif event.keycode == KEY_DOWN:
			_focus_title_button(selected_title_button + 1, 1)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			_activate_title_button()
		elif event.keycode == KEY_C and has_played_stage:
			start_stage_requested.emit(last_played_stage)
		elif event.keycode == KEY_T:
			start_stage_requested.emit(0)
		return true

	if mode == MODE_STAGE_SELECT:
		if event.keycode == KEY_ESCAPE:
			mode_requested.emit(MODE_TITLE)
		elif event.keycode == KEY_UP:
			_select_menu_stage(selected_menu_stage - 1, true)
		elif event.keycode == KEY_DOWN:
			_select_menu_stage(selected_menu_stage + 1, true)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			start_stage_requested.emit(selected_menu_stage)
		elif event.keycode == KEY_C and has_played_stage:
			start_stage_requested.emit(last_played_stage)
		return true

	if mode == MODE_RESULT:
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			start_stage_requested.emit(active_stage)
		elif event.keycode == KEY_ESCAPE:
			mode_requested.emit(MODE_STAGE_SELECT)
		return true

	return false


func _build_title_panel() -> void:
	title_panel = _make_menu_panel(Vector2(360.0, 155.0), Vector2(720.0, 720.0))
	menu_root.add_child(title_panel)
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 14)
	title_panel.add_child(title_box)
	title_box.add_child(_make_menu_label("UFO CATCHER", 54, Color(0.6, 1.0, 0.95)))
	title_box.add_child(_make_menu_label("몰래 회수해서 이탈하는 2D 캐주얼 물리 게임", 22, Color.WHITE))
	title_box.add_child(_make_menu_label("빔으로 물체의 무게와 회전을 읽어 회수구까지 유도하세요.", 18, Color(0.82, 0.9, 0.95)))
	title_status_label = _make_menu_label("", 17, Color(0.7, 0.92, 1.0))
	title_status_label.custom_minimum_size = Vector2(0.0, 58.0)
	title_box.add_child(title_status_label)

	var continue_button := _make_button("이어서 하기", 48.0)
	continue_button.name = "ContinueButton"
	continue_button.pressed.connect(func(): start_stage_requested.emit(last_played_stage))
	title_box.add_child(continue_button)
	title_continue_button = continue_button
	title_buttons.append(continue_button)
	var start_button := _make_button("스테이지 선택", 48.0)
	start_button.pressed.connect(func(): mode_requested.emit(MODE_STAGE_SELECT))
	title_box.add_child(start_button)
	title_buttons.append(start_button)
	var quick_start_button := _make_button("튜토리얼 바로 시작", 48.0)
	quick_start_button.pressed.connect(func(): start_stage_requested.emit(0))
	title_box.add_child(quick_start_button)
	title_buttons.append(quick_start_button)

	var controls_label := _make_menu_label(
		"조작\n메뉴: ↑/↓ 선택, Enter/Space 실행, C 이어하기, T 튜토리얼\n진입/이탈: A/D 항로 보정, Space 빠른 강하/안정화\n회수: A/D 발사각, Q/E 광선 변경, W/S 출력, 1~7 광선 선택, Tab 대상 변경\n공통: R 재시작, Esc 이전 메뉴",
		16,
		Color(0.82, 0.9, 0.95)
	)
	controls_label.custom_minimum_size = Vector2(0.0, 150.0)
	title_box.add_child(controls_label)
	var quit_button := _make_button("종료", 48.0)
	quit_button.pressed.connect(func(): quit_requested.emit())
	title_box.add_child(quit_button)
	title_buttons.append(quit_button)


func _build_stage_panel() -> void:
	stage_panel = _make_menu_panel(Vector2(170.0, 105.0), Vector2(1100.0, 850.0))
	menu_root.add_child(stage_panel)
	var stage_box := VBoxContainer.new()
	stage_box.add_theme_constant_override("separation", 12)
	stage_panel.add_child(stage_box)
	stage_box.add_child(_make_menu_label("STAGE SELECT", 42, Color(0.6, 1.0, 0.95)))
	stage_hint_label = _make_menu_label("", 18, Color(0.82, 0.9, 0.95))
	stage_box.add_child(stage_hint_label)
	var stage_main := HBoxContainer.new()
	stage_main.add_theme_constant_override("separation", 18)
	stage_box.add_child(stage_main)
	var stage_list := VBoxContainer.new()
	stage_list.custom_minimum_size = Vector2(520.0, 0.0)
	stage_list.add_theme_constant_override("separation", 10)
	stage_main.add_child(stage_list)
	for i in range(RecoveryData.STAGE_CONFIGS.size()):
		var button := Button.new()
		button.custom_minimum_size = Vector2(0.0, 106.0)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.pressed.connect(func(index := i): _select_menu_stage(index, false))
		button.focus_entered.connect(func(index := i): _select_menu_stage(index, false))
		button.mouse_entered.connect(func(index := i): _select_menu_stage(index, false))
		stage_list.add_child(button)
		stage_buttons.append(button)

	var detail_box := VBoxContainer.new()
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_constant_override("separation", 12)
	stage_main.add_child(detail_box)
	stage_detail_label = _make_menu_label("", 18, Color(0.86, 0.94, 0.98))
	stage_detail_label.custom_minimum_size = Vector2(0.0, 470.0)
	detail_box.add_child(stage_detail_label)
	stage_start_button = _make_button("선택한 스테이지 시작", 54.0)
	stage_start_button.pressed.connect(func(): start_stage_requested.emit(selected_menu_stage))
	detail_box.add_child(stage_start_button)
	stage_recent_button = _make_button("최근 스테이지 다시 시작", 48.0)
	stage_recent_button.pressed.connect(func(): start_stage_requested.emit(last_played_stage))
	detail_box.add_child(stage_recent_button)
	var back_button := _make_button("타이틀로 돌아가기", 48.0)
	back_button.pressed.connect(func(): mode_requested.emit(MODE_TITLE))
	detail_box.add_child(back_button)


func _build_pause_panel() -> void:
	pause_panel = _make_menu_panel(Vector2(510.0, 235.0), Vector2(420.0, 545.0))
	menu_root.add_child(pause_panel)
	var pause_box := VBoxContainer.new()
	pause_box.add_theme_constant_override("separation", 14)
	pause_panel.add_child(pause_box)
	pause_box.add_child(_make_menu_label("PAUSED", 44, Color(0.6, 1.0, 0.95)))
	pause_box.add_child(_make_menu_label("↑/↓ 선택  Enter/Space 실행  Esc 재개  R 재시작", 17, Color(0.82, 0.9, 0.95)))
	var resume_button := _make_button("계속하기", 52.0)
	resume_button.pressed.connect(func(): pause_requested.emit(false))
	pause_box.add_child(resume_button)
	pause_buttons.append(resume_button)
	var restart_button := _make_button("현재 스테이지 다시 시작", 52.0)
	restart_button.pressed.connect(func(): start_stage_requested.emit(active_stage))
	pause_box.add_child(restart_button)
	pause_buttons.append(restart_button)
	var stage_select_button := _make_button("스테이지 선택으로", 52.0)
	stage_select_button.pressed.connect(func():
		pause_requested.emit(false)
		mode_requested.emit(MODE_STAGE_SELECT)
	)
	pause_box.add_child(stage_select_button)
	pause_buttons.append(stage_select_button)
	var title_button := _make_button("타이틀로", 52.0)
	title_button.pressed.connect(func():
		pause_requested.emit(false)
		mode_requested.emit(MODE_TITLE)
	)
	pause_box.add_child(title_button)
	pause_buttons.append(title_button)


func _build_result_panel() -> void:
	result_panel = _make_menu_panel(Vector2(435.0, 205.0), Vector2(570.0, 635.0))
	menu_root.add_child(result_panel)
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 15)
	result_panel.add_child(result_box)
	result_title_label = _make_menu_label("", 44, Color(0.6, 1.0, 0.95))
	result_box.add_child(result_title_label)
	result_score_label = _make_menu_label("", 28, Color.WHITE)
	result_box.add_child(result_score_label)
	result_detail_label = _make_menu_label("", 18, Color(0.86, 0.94, 0.98))
	result_detail_label.custom_minimum_size = Vector2(0.0, 260.0)
	result_box.add_child(result_detail_label)
	var retry_button := _make_button("다시 도전", 52.0)
	retry_button.pressed.connect(func(): start_stage_requested.emit(active_stage))
	result_box.add_child(retry_button)
	var select_button := _make_button("스테이지 선택", 52.0)
	select_button.pressed.connect(func(): mode_requested.emit(MODE_STAGE_SELECT))
	result_box.add_child(select_button)


func _update_record_state(state: Dictionary) -> void:
	has_played_stage = bool(state.get("has_played_stage", has_played_stage))
	last_played_stage = int(state.get("last_played_stage", last_played_stage))
	active_stage = int(state.get("active_stage", active_stage))
	stage_attempt_counts = state.get("stage_attempt_counts", stage_attempt_counts)
	stage_best_scores = state.get("stage_best_scores", stage_best_scores)
	stage_best_ranks = state.get("stage_best_ranks", stage_best_ranks)
	stage_perfect_marks = state.get("stage_perfect_marks", stage_perfect_marks)


func _refresh_title_menu() -> void:
	var total_attempts := 0
	var best_score := -1
	for i in range(stage_attempt_counts.size()):
		total_attempts += int(stage_attempt_counts[i])
		if i < stage_best_scores.size():
			best_score = maxi(best_score, int(stage_best_scores[i]))
	var recent_text := "최근 임무 없음"
	if has_played_stage and last_played_stage >= 0 and last_played_stage < RecoveryData.STAGE_CONFIGS.size():
		recent_text = "최근 임무: %s" % RecoveryData.STAGE_CONFIGS[last_played_stage]["title"]
	var best_text := "최고 점수 없음" if best_score < 0 else "최고 점수 %d" % best_score
	title_status_label.text = "%s\n플레이 기록 %d회 / %s" % [recent_text, total_attempts, best_text]
	title_continue_button.disabled = not has_played_stage
	if not has_played_stage and selected_title_button == 0:
		selected_title_button = 1


func _refresh_stage_buttons() -> void:
	for i in range(stage_buttons.size()):
		var stage: Dictionary = RecoveryData.STAGE_CONFIGS[i]
		var stage_number := "튜토리얼" if i == 0 else "스테이지 %d" % i
		var perfect_mark := "  P" if i < stage_perfect_marks.size() and bool(stage_perfect_marks[i]) else ""
		var score_text := "기록 없음"
		if i < stage_best_scores.size() and int(stage_best_scores[i]) >= 0:
			score_text = "최고 %d점 / 평가 %d" % [int(stage_best_scores[i]), int(stage_best_ranks[i])]
		stage_buttons[i].text = "%s%s\n%s\n%s\n%s" % [stage_number, perfect_mark, stage["title"], stage["summary"], score_text]


func _select_menu_stage(stage_index: int, grab_focus: bool) -> void:
	selected_menu_stage = clampi(stage_index, 0, RecoveryData.STAGE_CONFIGS.size() - 1)
	for i in range(stage_buttons.size()):
		stage_buttons[i].button_pressed = i == selected_menu_stage
	if grab_focus and selected_menu_stage < stage_buttons.size():
		stage_buttons[selected_menu_stage].grab_focus()
	_update_stage_detail()


func _update_stage_detail() -> void:
	var stage: Dictionary = RecoveryData.STAGE_CONFIGS[selected_menu_stage]
	var target_names: Array[String] = []
	for type_index in stage["target_types"]:
		var index := int(type_index)
		if index >= 0 and index < RecoveryData.RECOVERY_OBJECTS.size():
			target_names.append(str(RecoveryData.RECOVERY_OBJECTS[index]["name"]))
	var beam_names: Array[String] = []
	for beam_index in stage["available_beams"]:
		var index := int(beam_index)
		if index >= 0 and index < RecoveryData.BEAMS.size():
			beam_names.append(str(RecoveryData.BEAMS[index]["short"]))
	var hazard_count := int(stage["rocks"].size()) + int(stage["spikes"].size()) + int(stage["winds"].size())
	var difficulty := clampi(selected_menu_stage + hazard_count / 2 + stage["target_types"].size() - 1, 1, 5)
	var record_text := "기록 없음"
	if selected_menu_stage < stage_best_scores.size() and int(stage_best_scores[selected_menu_stage]) >= 0:
		record_text = "최고 점수 %d / 평가 %d / 도전 %d회%s" % [
			int(stage_best_scores[selected_menu_stage]),
			int(stage_best_ranks[selected_menu_stage]),
			int(stage_attempt_counts[selected_menu_stage]),
			" / P" if bool(stage_perfect_marks[selected_menu_stage]) else "",
		]
	stage_detail_label.text = "%s\n\n%s\n\n%s\n\n대상: %s\n장비: %s\n장애물 수: %d / 난이도 %d\n초기 연료: %.0f%%\n\n기록: %s\n\n진행 구조\n1. 진입: 관측 구역을 피해 강하\n2. 회수: 광선으로 모든 대상 적재\n3. 이탈: 화물을 보존하며 목표 고도로 상승" % [
		stage["title"], stage["summary"], stage["mission"], ", ".join(target_names), ", ".join(beam_names),
		hazard_count, difficulty, float(stage["fuel"]), record_text,
	]
	stage_start_button.text = "%s 시작" % stage["title"]
	stage_recent_button.disabled = not has_played_stage


func _focus_pause_button(index: int, direction := 1) -> void:
	selected_pause_button = _focus_button(pause_buttons, index, direction)


func _activate_pause_button() -> void:
	_activate_button(pause_buttons, selected_pause_button)


func _focus_title_button(index: int, direction := 1) -> void:
	selected_title_button = _focus_button(title_buttons, index, direction)


func _activate_title_button() -> void:
	_activate_button(title_buttons, selected_title_button)


func _focus_button(buttons: Array[Button], index: int, direction: int) -> int:
	if buttons.is_empty():
		return 0
	var selected := wrapi(index, 0, buttons.size())
	if buttons[selected].disabled:
		var step_direction := 1 if direction >= 0 else -1
		for i in range(buttons.size()):
			var candidate := wrapi(selected + step_direction * (i + 1), 0, buttons.size())
			if not buttons[candidate].disabled:
				selected = candidate
				break
	buttons[selected].grab_focus()
	return selected


func _activate_button(buttons: Array[Button], selected: int) -> void:
	if buttons.is_empty() or selected < 0 or selected >= buttons.size() or buttons[selected].disabled:
		return
	buttons[selected].pressed.emit()


func _make_button(text: String, height: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, height)
	return button


func _make_menu_panel(pos: Vector2, panel_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.size = panel_size
	panel.custom_minimum_size = panel_size
	panel.add_theme_constant_override("margin_left", 24)
	panel.add_theme_constant_override("margin_right", 24)
	panel.add_theme_constant_override("margin_top", 22)
	panel.add_theme_constant_override("margin_bottom", 22)
	return panel


func _make_menu_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
