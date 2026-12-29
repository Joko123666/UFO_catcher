extends CanvasLayer

signal start_stage_requested(stage_index: int)
signal training_requested
signal restart_requested
signal settlement_retry_requested
signal upgrades_requested
signal mode_requested(mode: int)
signal pause_requested(paused: bool)
signal help_requested
signal quit_requested
signal developer_mode_requested(enabled: bool)

const Economy := preload("res://scripts/recovery/recovery_economy.gd")
const Liveries := preload("res://scripts/recovery/recovery_liveries.gd")
const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")
const RecoveryViewState := preload("res://scripts/recovery/recovery_view_state.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
const Backdrop := preload("res://scripts/recovery/recovery_console_backdrop.gd")

const RecoveryRules := preload("res://scripts/recovery/recovery_rules.gd")

const MODE_TITLE := RecoveryData.MODE_TITLE
const MODE_STAGE_SELECT := RecoveryData.MODE_STAGE_SELECT
const MODE_PLAYING := RecoveryData.MODE_PLAYING
const MODE_RESULT := RecoveryData.MODE_RESULT

var title_backdrop: Control
var cockpit_frame: Control
var result_full_details := ""
var stage_extra_details := ""
var result_summary_label: Label
var menu_root: Control
var title_panel: PanelContainer
var stage_list_scroll: ScrollContainer
var stage_panel: PanelContainer
var pause_panel: PanelContainer
var result_panel: PanelContainer
var title_buttons: Array[Button] = []
var stage_buttons: Array[Button] = []
var pause_buttons: Array[Button] = []
var title_status_label: Label
var title_continue_button: Button
var developer_mode_button: Button
var developer_mode := false
var stage_hint_label: Label
var stage_detail_label: Label
var stage_start_button: Button
var stage_upgrade_button: Button
var test_room_button: Button
var pause_return_button: Button
var result_upgrade_button: Button
var result_title_label: Label
var result_score_label: Label
var result_detail_label: Label
var result_select_button: Button
var result_primary_button: Button
var result_retry_button: Button
var result_practice_button: Button
var result_is_practice := false
var result_lesson_failed := false
var result_practice_incomplete := false
var result_recovery_practice := false
var result_sandbox := false
var stage_detail_scroll: ScrollContainer
var result_detail_scroll: ScrollContainer
var record_save_failed := false
var record_save_conflict := false
var result_next_stage := -1
var result_settlement_failed := false
var result_settlement_retry_allowed := false
var navigation_buttons: Array[Button] = []
var upgrades: RefCounted

var selected_menu_stage := 0
var selected_title_button := 0
var selected_pause_button := 0
var has_played_stage := false
var last_played_stage := 0
var active_practice_mode := false
var active_stage := 0
var stage_attempt_counts: Array[int] = []
var stage_best_scores: Array[int] = []
var stage_best_ranks: Array[int] = []
var stage_perfect_marks: Array[bool] = []
var commissions: Array[bool] = []


func setup(screen_size: Vector2) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	menu_root = Control.new()
	menu_root.name = "MenuRoot"
	menu_root.size = screen_size
	add_child(menu_root)

	var backdrop := Backdrop.new()
	backdrop.size = screen_size
	menu_root.add_child(backdrop)
	title_backdrop = backdrop
	cockpit_frame = (Scenes.FRAME.instantiate() as Control)
	cockpit_frame.size = screen_size
	menu_root.add_child(cockpit_frame)

	_build_title_panel()
	_build_stage_panel()
	_build_pause_panel()
	_build_result_panel()
	menu_root.theme = _menu_theme()


func apply_mode(mode: int, state: RecoveryViewState) -> void:
	_update_record_state(state)
	title_backdrop.visible = mode == MODE_TITLE
	cockpit_frame.visible = mode != MODE_TITLE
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
		stage_hint_label.text = "↑↓ 임무 · Tab 버튼 · Enter 실행 · G 회수 도감 · H 도움말 · Esc 뒤로"
		if record_save_failed:
			stage_hint_label.text = "저장 파일 변경됨 · 게임 다시 실행" if record_save_conflict else "저장 실패 · 저장 상태 확인"
	elif mode == MODE_RESULT:
		result_primary_button.grab_focus()


func apply_pause(paused: bool, state: RecoveryViewState) -> void:
	_update_record_state(state)
	title_backdrop.hide()
	cockpit_frame.show()
	menu_root.visible = paused
	pause_panel.visible = paused
	title_panel.visible = false
	stage_panel.visible = false
	result_panel.visible = false
	if paused:
		pause_return_button.text = "테스트룸" if state.practice_mode else "임무 선택"
		pause_buttons[1].text = "다시 연습" if state.practice_mode else "다시 시작"
		_focus_pause_button(selected_pause_button, 1)


func show_result(state: RecoveryViewState) -> void:
	_update_record_state(state)
	result_detail_scroll.scroll_vertical = 0
	var full_report := ""
	var cargo_damage := state.cargo_damage
	var success := state.stage_success
	result_is_practice = state.practice_mode
	result_recovery_practice = state.recovery_practice
	result_sandbox = state.sandbox_mode
	result_lesson_failed = result_is_practice and not result_recovery_practice and not result_sandbox and not success
	result_upgrade_button.visible = not result_is_practice
	result_practice_incomplete = not state.tutorial_missing.is_empty()
	result_practice_button.visible = state.tutorial_result and result_practice_incomplete and not result_is_practice
	result_retry_button.visible = success and result_is_practice
	var settlement_failed: bool = state.settlement.get("status", "") == "save_failed"
	result_settlement_failed = settlement_failed
	result_settlement_retry_allowed = state.settlement_retry_allowed
	result_next_stage = active_stage + 1 if success and not settlement_failed else -1
	if settlement_failed and not result_settlement_retry_allowed:
		result_next_stage = RecoveryData.STAGE_CONFIGS.size()
	result_primary_button.text = "임무 선택" if result_next_stage >= RecoveryData.STAGE_CONFIGS.size() else ("다음 임무" if result_next_stage >= 0 else "다시 도전")
	if result_settlement_retry_allowed:
		result_primary_button.text = "정산 재시도"
	result_title_label.add_theme_color_override("font_color", UI.ACCENT if success else UI.DANGER)
	if success:
		result_title_label.text = "구조 임무 완료" if active_stage==RecoveryData.STAGE_CONFIGS.size()-1 and not result_is_practice else "임무 완료"
		result_score_label.text = "평가 %d단계 / 점수 %d%s" % [
			state.result_rank,
			state.result_score,
			" / 완벽 회수 P" if state.result_perfect else "",
		]
		full_report = "완료 단계: 진입 / 회수 / 이탈\nUFO 선체: %.0f%%\n회수 화물 손상률: %s\n이탈 보존율: %.2f%%\n\nP 조건: 전 대상 무피해 회수 · 이탈 보존율 99%% 이상" % [
			state.ufo_hull / state.max_hull * 100,
			RecoveryRules.damage_percent_text(cargo_damage),
			floorf(state.escape_cargo_integrity * 100.0) / 100.0,
		]
	else:
		result_title_label.text = "임무 실패"
		result_score_label.text = "평가 0단계 / 점수 0"
		full_report = "실패 단계: %s\n실패 원인:\n%s\n\nUFO 선체: %.0f%%\n회수 진행: %d/%d\n회수 화물 손상률: %s" % [
			state.phase_name,
			state.failure_reason,
			state.ufo_hull / state.max_hull * 100,
			state.recovered_count,
			state.target_count,
			RecoveryRules.damage_percent_text(cargo_damage),
		]

		full_report += "\n\n다음 시도: " + _failure_tip(state.failure_reason)
	if not state.result_perfect:
		full_report += "\n\nP 미획득 이유\n• " + "\n• ".join(state.perfect_reasons)
	if state.tutorial_result:
		var learning := "학습 완료 · 5/5" if state.tutorial_missing.is_empty() else "남은 실습: " + " · ".join(state.tutorial_missing)
		full_report = learning + "\n\n" + full_report
	if not result_is_practice:
		full_report += "\n\n정산 +%d 우주달러 · 보유 %d 우주달러\nU로 정비" % [state.money_reward, state.wallet_balance]
		if state.settlement.has("quotation"):
			full_report += "\n회수품 %d · 초회 보너스 %d" % [state.settlement.get("salvage_amount", 0), state.settlement.get("first_clear_bonus", 0)]
			full_report += "\n회수품 견적 %d · 이탈 보존 %.1f%%" % [state.settlement.quotation, state.settlement.retention * 100.0]
			for item in state.settlement.items:
				full_report += "\n대상 %d · 상태 %.1f%% · 정산 기여 %.1f" % [item.index + 1, item.condition * 100.0, item.value]
		if settlement_failed: full_report += "\n저장 실패 · 기록과 보상이 반영되지 않았습니다"
	if result_is_practice:
		result_title_label.text = "실습 완료" if not result_practice_incomplete else "연습 종료"
		if result_lesson_failed:
			result_title_label.text = "연습 실패"
		result_score_label.text = "연습 · 임무 기록과 P 평가에 반영되지 않습니다"
		full_report = "학습 완료 · 5/5" if not result_practice_incomplete else "남은 실습: " + " · ".join(state.tutorial_missing)
		if not success:
			full_report += "\n" + state.failure_reason
		full_report += "\n\n연습에서는 진입·이탈 없이 바로 조작할 수 있습니다.\nR로 같은 조건을 다시 연습할 수 있습니다."
		result_retry_button.visible = not result_lesson_failed
		result_retry_button.text = "다시 연습"
		result_primary_button.text = "테스트룸"
		if result_lesson_failed:
			result_primary_button.text = "다시 연습"
	else:
		result_retry_button.text = "다시 시작"
	if result_recovery_practice:
		result_title_label.text = "회수 연습 완료" if success else "회수 연습 종료"
		result_score_label.text = "연습 · 임무 기록과 P 평가에 반영되지 않습니다"
		full_report = "회수 진행: %d/%d\n화물 손상률: %s\n\n진입·이탈 없이 회수 조작을 연습했습니다.\nR로 같은 임무의 회수부터 다시 시작합니다." % [state.recovered_count, state.target_count, RecoveryRules.damage_percent_text(cargo_damage)]
		if not success:
			full_report += "\n\n" + state.failure_reason
		result_primary_button.text = "테스트룸"
	if result_sandbox:
		result_title_label.text = "연습 완료" if success else "연습 종료"
		result_primary_button.text = "테스트룸"
		full_report = full_report.replace("같은 임무의 회수부터", "같은 구성으로")


	result_select_button.visible = result_lesson_failed or (not result_is_practice and not (success and result_next_stage >= RecoveryData.STAGE_CONFIGS.size()))
	result_select_button.text = "테스트룸" if result_is_practice else "임무 선택"
	result_full_details = full_report
	result_summary_label.text = ""
	if result_is_practice:
		result_score_label.text = "연습 · 기록 제외"
		# Lesson continuation can finish without recapturing already credited
		# cargo. Its learning summary below is authoritative, not a new cargo tally.
		if result_recovery_practice or result_sandbox:
			result_summary_label.text = "회수 %d/%d · 손상 %s" % [state.recovered_count, state.target_count, RecoveryRules.damage_percent_text(cargo_damage)]
	else:
		result_summary_label.text = "정산 +%d · 보유 %d 우주달러" % [state.money_reward, state.wallet_balance]
		if state.settlement.get("first_clear_bonus", 0) > 0:
			result_summary_label.text += " · 초회 +%d" % state.settlement.first_clear_bonus
		if state.settlement.get("commission", 0) > 0:
			result_summary_label.text += " · 특송 +%d" % state.settlement.commission
		if settlement_failed:
			result_summary_label.text = "저장 파일 변경됨 · 게임 다시 실행" if state.record_save_conflict else "정산 저장 실패"
		var names: Array[String] = []
		for beam in state.unlock_beams: names.append(RecoveryData.BEAMS[int(beam)].short)
		if state.settlement.has("unlocked_livery"):
			names.append("도색 %s   U 정비 → Q 도색" % Liveries.OPTIONS[state.settlement.unlocked_livery].title)
		if not names.is_empty():
			result_summary_label.text += "\n해금 · " + " / ".join(names)
		result_score_label.text = "%d점 · 평가 %d%s" % [state.result_score if success else 0, state.result_rank if success else 0, " · P" if state.result_perfect else ""]
	result_detail_label.text = "회수 %d/%d · 화물 손상 %s\n선체 %.0f%% · 이탈 보존 %.2f%%" % [state.recovered_count, state.target_count, RecoveryRules.damage_percent_text(cargo_damage), state.ufo_hull / state.max_hull * 100, floorf(state.escape_cargo_integrity * 100) / 100]
	if success and not settlement_failed and state.settlement.has("commission_goal") and not state.settlement.has("commission"):
		result_detail_label.text += "\n특송 미달 · " + str(state.settlement.commission_goal)
	if result_is_practice:
		result_detail_label.text = "선체 %.0f%%" % (state.ufo_hull / state.max_hull * 100)
	if not success:
		result_detail_label.text = state.failure_reason.get_slice("\n", 0) + "\n\n" + _failure_tip(state.failure_reason)
	if state.tutorial_result:
		result_detail_label.text += "\n\n" + ("학습 완료 · 5/5" if not result_practice_incomplete else "남은 실습: " + " · ".join(state.tutorial_missing))


func handle_key(event: InputEventKey, mode: int, paused: bool) -> bool:
	if mode == MODE_TITLE and event.keycode == KEY_F2:
		developer_mode_requested.emit(not developer_mode); return true
	if event.keycode == KEY_U and not paused and mode in [MODE_TITLE, MODE_STAGE_SELECT, MODE_RESULT]:
		if mode != MODE_RESULT or not result_is_practice:
			upgrades_requested.emit()
		return true
	if mode == MODE_PLAYING and not paused:
		if event.keycode == KEY_ESCAPE:
			pause_requested.emit(true)
			return true
		return false
	if event.keycode == KEY_ESCAPE:
		if paused:
			pause_requested.emit(false)
		elif mode != MODE_TITLE:
			mode_requested.emit(MODE_TITLE if mode == MODE_STAGE_SELECT else (RecoveryData.MODE_TEST_MENU if result_is_practice else MODE_STAGE_SELECT))
		return true
	if event.keycode == KEY_R and (paused or mode == MODE_RESULT):
		if mode == MODE_RESULT and result_settlement_failed:
			if result_settlement_retry_allowed:
				settlement_retry_requested.emit()
		else:
			restart_requested.emit()
		return true
	if event.keycode == KEY_C and has_played_stage and not paused and mode in [MODE_TITLE, MODE_STAGE_SELECT]:
		start_stage_requested.emit(last_played_stage)
		return true
	if event.keycode == KEY_T and mode == MODE_TITLE:
		training_requested.emit()
		return true
	if mode in [MODE_STAGE_SELECT, MODE_RESULT] and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		var scroll := stage_detail_scroll if mode == MODE_STAGE_SELECT else result_detail_scroll
		scroll.scroll_vertical += -220 if event.keycode == KEY_PAGEUP else 220
		return true
	var buttons: Array[Button] = []
	for button in navigation_buttons:
		if button.is_visible_in_tree() and not button.disabled:
			buttons.append(button)
	var focused := get_viewport().gui_get_focus_owner()
	if mode == MODE_STAGE_SELECT:
		if event.keycode in [KEY_UP, KEY_DOWN]:
			_select_menu_stage(wrapi(selected_menu_stage + (-1 if event.keycode == KEY_UP else 1), 0, stage_buttons.size()), true)
			return true
		if event.keycode == KEY_TAB:
			var actions: Array[Button] = []
			for button in buttons:
				if button not in stage_buttons:
					actions.append(button)
			var action_index := actions.find(focused)
			var next := action_index + (-1 if event.shift_pressed else 1)
			if focused in stage_buttons:
				next = actions.size() - 1 if event.shift_pressed else 0
			if next < 0 or next >= actions.size():
				stage_buttons[selected_menu_stage].grab_focus()
			elif not actions.is_empty():
				actions[next].grab_focus()
			return true
	var index := buttons.find(focused)
	if event.keycode in [KEY_UP, KEY_DOWN, KEY_TAB]:
		var direction := -1 if event.keycode == KEY_UP or (event.keycode == KEY_TAB and event.shift_pressed) else 1
		if not buttons.is_empty():
			buttons[wrapi(index + direction, 0, buttons.size())].grab_focus()
		return true
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if focused is Button and buttons.has(focused):
			focused.pressed.emit()
		return true
	return false


func _build_title_panel() -> void:
	title_panel = _make_menu_panel(Vector2(220, 100), Vector2(1480, 880))
	menu_root.add_child(title_panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 50)
	title_panel.add_child(columns)
	var hero := VBoxContainer.new()
	hero.custom_minimum_size.x = 670
	hero.add_theme_constant_override("separation", 18)
	columns.add_child(hero)
	hero.add_child(_make_menu_label("UFO CATCHER", 64, UI.TEXT))
	hero.add_child(_make_menu_label("지구의 물건을, 우주선으로.", 32, UI.TEXT))
	var portrait := TextureRect.new()
	portrait.texture = load(RecoveryData.ALIEN_TEXTURE_PATH)
	portrait.custom_minimum_size = Vector2(0, 360)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.add_child(portrait)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 16)
	columns.add_child(title_box)
	title_status_label = _make_menu_label("", 22, UI.MUTED)
	title_status_label.custom_minimum_size.y = 90
	title_box.add_child(title_status_label)
	var continue_button := _make_button("최근 임무 · C", 64)
	continue_button.name = "ContinueButton"
	continue_button.pressed.connect(func(): start_stage_requested.emit(last_played_stage))
	title_box.add_child(continue_button)
	title_continue_button = continue_button
	title_buttons.append(continue_button)
	var start_button := _make_button("임무 선택", 64)
	start_button.pressed.connect(func(): mode_requested.emit(MODE_STAGE_SELECT))
	title_box.add_child(start_button)
	title_buttons.append(start_button)
	var quick_start_button := _make_button("조작 배우기 · T", 64)
	quick_start_button.pressed.connect(func(): training_requested.emit())
	title_box.add_child(quick_start_button)
	title_buttons.append(quick_start_button)
	UI.primary(quick_start_button)
	title_box.add_child(_make_menu_label("↑↓ 선택 · Enter 실행 · 키보드", 22, UI.MUTED))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	title_box.add_child(spacer)
	spacer.custom_minimum_size.y = 78
	developer_mode_button = _make_button("개발자모드 OFF · F2",54)
	developer_mode_button.name = "DeveloperModeButton"
	spacer.add_child(developer_mode_button)
	developer_mode_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	developer_mode_button.offset_top = -64; developer_mode_button.offset_bottom = -10
	developer_mode_button.pressed.connect(func(): developer_mode_requested.emit(not developer_mode))
	title_buttons.append(developer_mode_button)
	var quit_button := _make_button("종료", 54)
	quit_button.pressed.connect(func(): quit_requested.emit())
	title_box.add_child(quit_button)
	title_buttons.append(quit_button)


func _build_stage_panel() -> void:
	stage_panel = _make_menu_panel(Vector2(220.0, 60.0), Vector2(1480.0, 960.0))
	menu_root.add_child(stage_panel)
	var stage_box := VBoxContainer.new()
	stage_box.add_theme_constant_override("separation", 12)
	stage_panel.add_child(stage_box)
	stage_box.add_child(_make_menu_label("임무", 38, UI.ACCENT))
	stage_hint_label = _make_menu_label("", 18, Color(0.82, 0.9, 0.95))
	stage_box.add_child(stage_hint_label)
	var stage_main := HBoxContainer.new()
	stage_main.add_theme_constant_override("separation", 28)
	stage_main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_box.add_child(stage_main)
	var stage_scroll := ScrollContainer.new()
	stage_list_scroll = stage_scroll
	stage_scroll.custom_minimum_size.x = 560
	stage_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stage_scroll.follow_focus = true
	stage_main.add_child(stage_scroll)
	var stage_list := VBoxContainer.new()
	stage_list.custom_minimum_size = Vector2(560.0, 0.0)
	stage_list.add_theme_constant_override("separation", 10)
	stage_scroll.add_child(stage_list)
	stage_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(RecoveryData.STAGE_CONFIGS.size()):
		var button := Scenes.MISSION_CARD.instantiate() as Button
		navigation_buttons.append(button)
		button.pressed.connect(func(index := i): _select_menu_stage(index, false))
		button.focus_entered.connect(func(index := i): _select_menu_stage(index, false))
		stage_list.add_child(button)
		stage_buttons.append(button)

	var detail_box := VBoxContainer.new()
	detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_box.add_theme_constant_override("separation", 12)
	stage_main.add_child(detail_box)
	stage_detail_label = _make_menu_label("", 18, Color(0.86, 0.94, 0.98))
	var detail_scroll := ScrollContainer.new()
	stage_detail_scroll = detail_scroll
	detail_scroll.custom_minimum_size = Vector2(0.0, 340.0)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_box.add_child(detail_scroll)
	stage_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(stage_detail_label)
	stage_start_button = _make_button("시작", 54.0)
	stage_start_button.pressed.connect(func(): start_stage_requested.emit(selected_menu_stage))
	detail_box.add_child(stage_start_button)
	UI.primary(stage_start_button)
	var upgrade_button := _make_button("정비 · U", 48.0)
	upgrade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_button.pressed.connect(func(): upgrades_requested.emit())
	detail_box.add_child(upgrade_button)
	stage_upgrade_button = upgrade_button
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 24)
	stage_box.add_child(footer)
	var back_button := _make_button("타이틀", 48.0)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.pressed.connect(func(): mode_requested.emit(MODE_TITLE))
	footer.add_child(back_button)
	test_room_button = _make_button("테스트룸", 48)
	test_room_button.pressed.connect(func(): mode_requested.emit(RecoveryData.MODE_TEST_MENU))
	test_room_button.add_theme_color_override("font_color", UI.MUTED)
	test_room_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(test_room_button)


func _build_pause_panel() -> void:
	pause_panel = _make_menu_panel(Vector2(610.0, 280.0), Vector2(700.0, 520.0))
	menu_root.add_child(pause_panel)
	var pause_box := VBoxContainer.new()
	pause_box.add_theme_constant_override("separation", 14)
	pause_panel.add_child(pause_box)
	pause_box.add_child(_make_menu_label("일시정지", 38, UI.ACCENT))
	pause_box.add_child(_make_menu_label("↑↓ 선택 · Enter 실행 · H 도움말 · Esc 계속", 17, Color(0.82, 0.9, 0.95)))
	var resume_button := _make_button("계속", 52.0)
	resume_button.pressed.connect(func(): pause_requested.emit(false))
	pause_box.add_child(resume_button)
	UI.primary(resume_button)
	pause_buttons.append(resume_button)
	var restart_button := _make_button("다시 시작", 52.0)
	restart_button.pressed.connect(func(): restart_requested.emit())
	pause_box.add_child(restart_button)
	pause_buttons.append(restart_button)
	var stage_select_button := _make_button("임무 선택", 52.0)
	pause_return_button = stage_select_button
	stage_select_button.pressed.connect(func():
		mode_requested.emit(RecoveryData.MODE_TEST_MENU if active_practice_mode else MODE_STAGE_SELECT)
	)
	pause_box.add_child(stage_select_button)
	pause_buttons.append(stage_select_button)


func _build_result_panel() -> void:
	result_panel = _make_menu_panel(Vector2(520.0, 90.0), Vector2(880.0, 900.0))
	menu_root.add_child(result_panel)
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 15)
	result_panel.add_child(result_box)
	result_title_label = _make_menu_label("", 44, Color(0.6, 1.0, 0.95))
	result_box.add_child(result_title_label)
	result_score_label = _make_menu_label("", 28, Color.WHITE)
	result_box.add_child(result_score_label)
	result_summary_label = _make_menu_label("", 26, UI.ACCENT)
	result_box.add_child(result_summary_label)
	result_detail_label = _make_menu_label("", 18, Color(0.86, 0.94, 0.98))
	result_detail_scroll = ScrollContainer.new()
	result_detail_scroll.custom_minimum_size = Vector2(0.0, 190.0)
	result_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result_box.add_child(result_detail_scroll)
	result_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_detail_scroll.add_child(result_detail_label)
	result_primary_button = _make_button("다시 도전", 60.0)
	result_primary_button.pressed.connect(func():
		if result_settlement_retry_allowed:
			settlement_retry_requested.emit()
		elif result_lesson_failed:
			restart_requested.emit()
		elif result_is_practice:
			mode_requested.emit(RecoveryData.MODE_TEST_MENU)
		elif result_next_stage >= RecoveryData.STAGE_CONFIGS.size():
			mode_requested.emit(MODE_STAGE_SELECT)
		else:
			start_stage_requested.emit(active_stage if result_next_stage < 0 else result_next_stage)
	)
	result_box.add_child(result_primary_button)
	UI.primary(result_primary_button)
	result_practice_button = _make_button("테스트룸", 52.0)
	result_practice_button.pressed.connect(func(): mode_requested.emit(RecoveryData.MODE_TEST_MENU))
	result_box.add_child(result_practice_button)
	var retry_button := _make_button("다시 시작", 52.0)
	retry_button.pressed.connect(func(): restart_requested.emit())
	result_box.add_child(retry_button)
	result_retry_button = retry_button
	result_upgrade_button = _make_button("정비 · U", 52)
	result_upgrade_button.pressed.connect(func(): upgrades_requested.emit())
	result_box.add_child(result_upgrade_button)
	var select_button := _make_button("임무 선택", 52.0)
	result_select_button = select_button
	select_button.pressed.connect(func(): mode_requested.emit(RecoveryData.MODE_TEST_MENU if result_is_practice else MODE_STAGE_SELECT))
	result_box.add_child(select_button)
	result_box.add_child(_make_menu_label("H 상세 · R 다시 시작 · Esc 뒤로", 20, UI.MUTED))


func _update_record_state(state: RecoveryViewState) -> void:
	set_developer_mode(state.developer_mode)
	has_played_stage = state.has_played_stage
	last_played_stage = state.last_played_stage
	active_stage = state.active_stage
	active_practice_mode = state.practice_mode
	stage_attempt_counts = state.stage_attempt_counts
	stage_best_scores = state.stage_best_scores
	stage_best_ranks = state.stage_best_ranks
	stage_perfect_marks = state.stage_perfect_marks
	commissions = state.commissions
	record_save_failed = state.record_save_failed
	record_save_conflict = state.record_save_conflict

func set_developer_mode(value: bool) -> void:
	developer_mode = value
	if is_instance_valid(developer_mode_button):
		developer_mode_button.text = "개발자모드 %s · F2" % ("ON" if value else "OFF")


func _refresh_title_menu() -> void:
	title_status_label.text = "최근 임무: %s" % RecoveryData.STAGE_CONFIGS[last_played_stage]["title"] if has_played_stage else ""
	if record_save_conflict:
		title_status_label.text += "\n저장 파일 변경됨 · 게임을 다시 실행하세요"
	elif record_save_failed:
		title_status_label.text += "\n기록 저장 실패 · 이번 실행의 기록만 유지됩니다"
	title_continue_button.disabled = not has_played_stage
	title_continue_button.visible = has_played_stage
	title_status_label.visible = has_played_stage or record_save_failed
	selected_title_button = 0 if has_played_stage else 2
	for button in [title_continue_button, title_buttons[2]]:
		button.remove_theme_stylebox_override("normal")
		button.remove_theme_color_override("font_color")
	UI.primary(title_continue_button if has_played_stage else title_buttons[2])


func _refresh_stage_buttons() -> void:
	for i in range(stage_buttons.size()):
		var stage: Dictionary = RecoveryData.STAGE_CONFIGS[i]
		var perfect_mark := "  P" if i < stage_perfect_marks.size() and bool(stage_perfect_marks[i]) else ""
		var score_text := "기록 없음"
		if i < stage_best_scores.size() and int(stage_best_scores[i]) >= 0:
			score_text = "최고 %d점 / 평가 %d" % [int(stage_best_scores[i]), int(stage_best_ranks[i])]
		stage_buttons[i].text = "%s%s\n대상 %d · %s" % [stage["title"], perfect_mark, stage["target_types"].size(), score_text]


func _select_menu_stage(stage_index: int, grab_focus: bool) -> void:
	selected_menu_stage = clampi(stage_index, 0, RecoveryData.STAGE_CONFIGS.size() - 1)
	for i in range(stage_buttons.size()):
		stage_buttons[i].button_pressed = i == selected_menu_stage
	if grab_focus and selected_menu_stage < stage_buttons.size():
		stage_buttons[selected_menu_stage].grab_focus()
	_update_stage_detail()
	_scroll_stage_focus()


func _scroll_stage_focus() -> void:
	await get_tree().process_frame
	if is_instance_valid(stage_list_scroll) and stage_panel.visible:
		stage_list_scroll.ensure_control_visible(stage_buttons[selected_menu_stage])


func _update_stage_detail() -> void:
	var stage: Dictionary = RecoveryData.STAGE_CONFIGS[selected_menu_stage]
	var target_names: Array[String] = []
	for type_index in stage["target_types"]:
		var index := int(type_index)
		if index >= 0 and index < RecoveryData.RECOVERY_OBJECTS.size():
			target_names.append(str(RecoveryData.RECOVERY_OBJECTS[index]["name"]))
	var beam_names: Array[String] = []
	var available: Array = upgrades.available_beams() if upgrades != null else [1,2,3]
	for beam_index in available:
		var index := int(beam_index)
		if index >= 0 and index < RecoveryData.BEAMS.size():
			beam_names.append(str(RecoveryData.BEAMS[index]["short"]))
	var hazard_count := int(stage["rocks"].size()) + int(stage["spikes"].size()) + int(stage["winds"].size()) + int(stage.get("obstacles", []).size())
	var difficulty := int(stage.get("obstacle_level", 0))
	var record_text := "기록 없음"
	if selected_menu_stage < stage_best_scores.size() and int(stage_best_scores[selected_menu_stage]) >= 0:
		record_text = "최고 점수 %d / 평가 %d / 도전 %d회%s" % [
			int(stage_best_scores[selected_menu_stage]),
			int(stage_best_ranks[selected_menu_stage]),
			int(stage_attempt_counts[selected_menu_stage]),
			" / P" if bool(stage_perfect_marks[selected_menu_stage]) else "",
		]
	stage_detail_label.text = "%s\n\n%s\n\n%s\n\n대상: %s\n장비: %s\n환경 요소 %d · 장애물 단계 %d\n최대 연료 (강화 반영): %.0f\n\n기록: %s\n\n진행 구조\n1. 진입: W/A/S/D로 장애물 피하기\n2. 회수: 광선으로 모든 대상 적재\n3. 이탈: W/A/S/D로 장애물 피하며 귀환" % [
		stage["title"], stage["summary"], stage["mission"], ", ".join(target_names), ", ".join(beam_names),
		hazard_count, difficulty, upgrades.fuel_capacity(float(stage["fuel"])) if upgrades != null else float(stage["fuel"]), record_text,
	]
	stage_extra_details = stage_detail_label.text
	var repeated: bool=upgrades!=null and upgrades.claimed_stages.has(stage.id)
	for old_id in preload("res://scripts/recovery/recovery_campaign.gd").BONUS_ALIASES.get(stage.id,[]):
		if upgrades!=null and upgrades.claimed_stages.has(old_id):repeated=true
	stage_detail_label.text = "대상: %s\n\n장비 %d종\n\n%s\n연료 %.0f · 견적 %d 우주달러" % [", ".join(target_names), beam_names.size(), stage.get("hazard_hint", stage["summary"]), upgrades.fuel_capacity(float(stage["fuel"])) if upgrades != null else float(stage["fuel"]), Economy.salvage_quotation(stage.id,repeated)]
	if upgrades != null and upgrades.claimed_stages.has(stage.id):
		var delivered := selected_menu_stage < commissions.size() and commissions[selected_menu_stage]
		stage_detail_label.text += "\n특송 완료" if delivered else "\n선택 특송 · %s · 1회 +%d" % [Economy.commission_name(stage.id), Economy.COMMISSION_BONUS]
	elif upgrades != null and not repeated:
		stage_detail_label.text += " · 초회 +%d" % Economy.first_clear_bonus(stage.id)
	stage_detail_scroll.scroll_vertical = 0
	stage_start_button.disabled = upgrades != null and not upgrades.can_start_stage(selected_menu_stage)
	stage_start_button.text = "이전 임무 완료 후" if stage_start_button.disabled else "시작"
	if stage_start_button.disabled:
		stage_detail_label.text += "\n이전 임무 완료 후 출발"
	var unlocks: Dictionary = preload("res://scripts/recovery/recovery_equipment_progression.gd").unlocks()
	if unlocks.has(stage.id):
		var names: Array[String] = []
		for beam in unlocks[stage.id]: names.append(RecoveryData.BEAMS[int(beam)].short)
		stage_detail_label.text += "\n완료 후 해금 · " + " / ".join(names)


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
	navigation_buttons.append(button)
	button.custom_minimum_size = Vector2(0.0, height)
	return button


func _make_menu_panel(pos: Vector2, panel_size: Vector2) -> PanelContainer:
	var panel := (Scenes.PANEL.instantiate() as PanelContainer)
	panel.position = pos
	panel.size = panel_size
	panel.custom_minimum_size = panel_size
	var style := UI.panel_style(28)
	panel.add_theme_stylebox_override("panel", style)
	panel.add_theme_constant_override("margin_right", 24)
	panel.add_theme_constant_override("margin_top", 22)
	panel.add_theme_constant_override("margin_bottom", 22)
	return panel


func _make_menu_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", maxi(font_size, 22))
	label.add_theme_color_override("font_color", color)
	return label


func _failure_tip(reason: String) -> String:
	if "연료" in reason:
		return "낮은 출력으로 연료를 아끼고 이탈 잔량을 남기세요."
	if "이탈" in reason:
		return "장애물이 닿기 전에 빈 공간으로 피하세요."
	return "충돌 전에 감속장으로 속도를 줄이세요."


func _menu_theme() -> Theme:
	return UI.theme()
