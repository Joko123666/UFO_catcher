extends CanvasLayer

# One course instance belongs to one world. The root keeps only the last
# completed checkpoint so replacing a world never retains stale body references.
signal checkpoint_changed(index: int)
signal mission_requested
signal retry_requested

const Lessons := preload("res://scripts/recovery/recovery_training_lessons.gd")
const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
const READ_SECONDS := 2.0
const CONFIRM_SECONDS := 1.0
const EARLY_CAPTURE_NOTICE_SECONDS := 3.0
const Diagram:=preload("res://scripts/recovery/recovery_training_diagram.gd")
const GoalGuide:=preload("res://scripts/recovery/recovery_training_goal_guide.gd")
var pilot_ref: WeakRef
var index:=0
var waiting:=true
var read_seconds:=0.0
var done:=false
var failed:=false
var confirming:=false
var retry_action := "현재 실습 다시"
var confirm_seconds:=0.0
var last_confirmation:=""
var pressed: Dictionary={}
var baseline: Dictionary={}
var contact_body_id:=0
var contact_beam:=-1
var contact_seconds:=0.0
var contact_angle:=0.0
var contact_y:=0.0
var early_capture_notice := 0.0
var panel: PanelContainer
var title_label: Label
var key_label: Label
var effect_label: Label
var goal_label: Label
var feedback_label: Label
var equipment_label: Label
var fuel_label: Label
var continue_button: Button
var picture: TextureRect
var progress: ProgressBar
var diagram: Control
var goal_guide: Control

func pilot() -> Node:
	return pilot_ref.get_ref() if pilot_ref!=null else null

func lesson_id() -> String:
	return "done" if done else str(Lessons.LESSONS[index].id)

func setup(owner_node: Node, checkpoint: int) -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	pilot_ref=weakref(owner_node);index=clampi(checkpoint,0,Lessons.LESSONS.size()-1)
	build_panel()
	enter_lesson()

func build_panel() -> void:
	goal_guide=GoalGuide.new();goal_guide.size=Vector2(1440,1080);add_child(goal_guide)
	panel=Scenes.PANEL.instantiate();panel.position=Vector2(1448,8);panel.size=Vector2(464,1064);panel.theme=UI.theme();add_child(panel)
	var box:=VBoxContainer.new();box.add_theme_constant_override("separation",18);panel.add_child(box)
	box.add_child(label("비행 훈련",30,UI.ACCENT))
	progress=ProgressBar.new();progress.custom_minimum_size.y=8;progress.max_value=Lessons.LESSONS.size();progress.show_percentage=false;box.add_child(progress)
	title_label=label("",28,UI.TEXT);box.add_child(title_label)
	picture=TextureRect.new();picture.custom_minimum_size=Vector2(0,180);picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;box.add_child(picture)
	diagram=Diagram.new();picture.add_child(diagram);diagram.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	key_label=label("",28,UI.WARNING);key_label.custom_minimum_size.y=80;box.add_child(key_label)
	effect_label=label("",23,UI.TEXT);effect_label.custom_minimum_size.y=90;box.add_child(effect_label)
	goal_label=label("",22,UI.ACCENT);goal_label.custom_minimum_size.y=90;box.add_child(goal_label)
	feedback_label=label("",21,UI.WARNING);feedback_label.custom_minimum_size.y=65;box.add_child(feedback_label)
	var spacer:=Control.new();spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL;box.add_child(spacer)
	equipment_label=label("",20,UI.TEXT);box.add_child(equipment_label)
	fuel_label=label("",19,UI.MUTED);box.add_child(fuel_label)
	continue_button=Button.new();continue_button.custom_minimum_size.y=60;UI.primary(continue_button);box.add_child(continue_button)
	continue_button.pressed.connect(acknowledge)
	box.add_child(label("Esc 일시정지 · R 실습 재개",18,UI.MUTED))

func label(text: String, size: int, color: Color) -> Label:
	var result:=Label.new();result.text=text;result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_font_size_override("font_size",size);result.add_theme_color_override("font_color",color)
	return result

func _process(_delta: float) -> void:
	if is_queued_for_deletion(): return
	var p:=pilot()
	if p==null: return
	panel.visible=p.ui_mode==p.MODE_PLAYING and not p.paused
	goal_guide.visible=panel.visible
	goal_guide.enabled=panel.visible and not done and lesson_id() in ["first_load","lift","capture"]
	goal_guide.approaching = lesson_id()=="first_load" and p.recover_hold<=0 and not confirming
	goal_guide.zone=p.capture_controller.get_recovery_zone_rect();goal_guide.queue_redraw()
	if not panel.visible: return
	diagram.active=not waiting;diagram.queue_redraw()
	equipment_label.text="%s · 출력 %s"%[p.RecoveryData.BEAMS[p.selected_beam].short,p.RecoveryData.BEAM_POWER_LABELS[p.beam_power_index]]
	var cargo_status: String="이탈 보존 %.0f%%"%p.escape_cargo_integrity if p.stage_phase==p.PHASE_ESCAPE else "회수 %d / 2"%p.recovered_count
	if lesson_id()=="first_load": cargo_status="연습 적재 %d / 1"%p.recovered_count
	fuel_label.text="연료 %.0f / %.0f · 선체 %.0f%%\n%s"%[p.fuel,p.resource_state.fuel_capacity,p.ufo_hull,cargo_status]
	continue_button.visible=waiting or done or failed
	continue_button.disabled=waiting and read_seconds<READ_SECONDS
	continue_button.text="임무 선택 · Enter" if done else (retry_action + " · Enter" if failed else ("실습 시작 · Enter" if read_seconds>=READ_SECONDS else "안내 확인 중…"))
	if not waiting and not confirming and not done and not failed:
		var release: String=p.input_router.get_release_hint()
		feedback_label.text=release if not release.is_empty() else live_feedback()

func live_feedback() -> String:
	var p:=pilot()
	var id:=lesson_id()
	if early_capture_notice > 0.0:
		return "상자를 연습 위치로 돌렸습니다. 적재는 회수 실습에서 진행합니다."
	if id in ["entry_dodge","exit"]:
		return "주황 장애물이 기체에 닿기 전에 빈 공간으로 피하세요."
	if id=="first_load":
		if p.recover_hold > 0: return p.capture_controller.capture_hint
		if p.selected_beam != 1: return "1 · 위로광선 선택"
		return "Space 유지 · 파란 칸에서 놓기" if p.beam_executor.get_aim_preview().get("index",-1)==0 else "F · 상자에 다시 조준"
	if id in ["turn_cw","turn_ccw","lift","capture","observe"] and p.stage_phase==p.PHASE_RECOVERY:
		var aim: Dictionary=p.beam_executor.get_aim_preview()
		if aim.get("index",-1)!=p.selected_target: return "빗나감 · F로 다시 조준하세요."
		if id=="observe": return "V를 유지해 ◇ 무게중심을 확인하세요."
		if id=="capture":
			return p.capture_controller.capture_hint if not p.capture_controller.capture_hint.is_empty() else "1 + Space로 회수구까지 계속 올리세요."
		var wanted:=3 if id=="turn_cw" else (2 if id=="turn_ccw" else 1)
		if p.selected_beam!=wanted: return "%d번 장비를 선택하세요."%wanted
		return "Space 유지 · 물건의 반응을 확인하세요."
	if id=="power": return "출력 %s · 높을수록 연료 소모 증가"%p.RecoveryData.BEAM_POWER_LABELS[p.beam_power_index]
	return "표시된 키로 직접 조작해 보세요."

func enter_lesson() -> void:
	var p:=pilot()
	var lesson: Dictionary=Lessons.LESSONS[index]
	if p.stage_phase!=int(lesson.phase): p._set_stage_phase(int(lesson.phase))
	if lesson.has("practice_beam"): p.beam_loadout.select_available_beam(int(lesson.practice_beam))
	p.tutorial_flow.waiting=false
	p._set_targets_frozen(true);p._hide_beam_lines();p.observation_controller.stop();p.input_router.require_controls_release()
	waiting=true;confirming=false;read_seconds=0;pressed.clear();baseline={};contact_body_id=0;contact_beam=-1;contact_seconds=0
	early_capture_notice = 0.0
	title_label.text="%d / %d · %s"%[index+1,Lessons.LESSONS.size(),lesson.title]
	key_label.text=lesson.keys;effect_label.text=lesson.effect;goal_label.text=lesson.goal
	picture.texture=load("res://assets/ui/flight/"+str(lesson.picture)+".svg")
	diagram.lesson=str(lesson.id)
	diagram.visible=str(lesson.id) not in ["entry_steer","entry_dodge","escape_steer","exit"]
	picture.self_modulate.a=0.0 if diagram.visible else 1.0
	progress.value=index
	feedback_label.text=last_confirmation if not last_confirmation.is_empty() else (str(Lessons.LESSONS[index-1].title)+" 확인" if index>0 else "본편 기록·보상에 영향을 주지 않습니다.")
	feedback_label.add_theme_color_override("font_color",UI.ACCENT if index>0 else UI.MUTED)

func accepts_controls() -> bool:
	return not (waiting or confirming or done or failed)

func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo: return false
	if event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		acknowledge();return true
	if not accepts_controls():
		# Help is handled by the scene before this handler. Leave pause and retry available.
		return event.keycode != KEY_ESCAPE and not event.is_action_pressed(&"reset_stage")
	pressed[event.keycode]=true
	return false

func acknowledge() -> void:
	var p:=pilot()
	if p==null: return
	if done: mission_requested.emit();return
	if failed: retry_requested.emit();return
	if confirming: return
	if not waiting or read_seconds<READ_SECONDS: return
	waiting=false;pressed.clear();baseline=sample()
	feedback_label.add_theme_color_override("font_color",UI.WARNING)
	p._set_targets_frozen(p.stage_phase!=p.PHASE_RECOVERY)
	p.input_router.require_controls_release()
	if p.stage_phase == p.PHASE_RECOVERY:
		p.input_router.discard_pending_recovery_presses()
	continue_button.release_focus()

func before_tick(delta: float) -> bool:
	early_capture_notice = maxf(0.0, early_capture_notice - delta)
	if confirming:
		confirm_seconds+=delta
		if confirm_seconds>=CONFIRM_SECONDS: advance()
		return true
	if waiting:
		read_seconds=minf(READ_SECONDS,read_seconds+delta)
		if is_equal_approx(read_seconds,READ_SECONDS): read_seconds=READ_SECONDS
	return not accepts_controls()


func accept_capture(body: RigidBody2D, target_index: int) -> bool:
	if lesson_id() in ["first_load", "capture"] and not waiting and not confirming and not failed:
		return true
	var p := pilot()
	body.global_position = p.custom_stage.target_spawns[target_index]
	body.rotation = float(p.custom_stage.target_angles[target_index])
	body.linear_velocity = Vector2.ZERO
	body.angular_velocity = 0.0
	body.sleeping = false
	early_capture_notice = EARLY_CAPTURE_NOTICE_SECONDS
	p.beam_executor.invalidate_target(target_index)
	p.input_router.require_primary_release()
	return false

func sample() -> Dictionary:
	var p:=pilot()
	var state=p.target_controller.get_selected_state()
	return {"phase":p.stage_phase,"angle":p.beam_angle,"power":p.beam_power_index,"selected":p.selected_target,
		"flight_position":p.stage_flow.flight.position,"beam":p.selected_beam,
		"observed":state!=null and state.observed,"hit":p.beam_executor.get_aim_preview().get("index",-1)}

func after_tick(delta: float) -> void:
	if not accepts_controls(): return
	var p:=pilot()
	var now:=sample()
	var hit: int=p.beam_executor.last_hit_index
	var beam: int=p.beam_executor.last_hit_beam
	var state=p.target_states[hit] if hit>=0 and hit<p.target_states.size() else null
	if state!=null and state.is_body_valid() and p.input_router.is_primary_action_pressed():
		var body: RigidBody2D=state.body
		if contact_body_id!=body.get_instance_id() or contact_beam!=beam:
			contact_body_id=body.get_instance_id();contact_beam=beam;contact_seconds=0;contact_angle=body.rotation;contact_y=body.position.y
		contact_seconds+=delta
	else:
		contact_body_id=0;contact_beam=-1;contact_seconds=0
	var complete:=false
	match lesson_id():
		"first_load": complete=p.recovered_count==1
		"entry_steer": complete=Vector2(now.flight_position).distance_to(baseline.flight_position)>=54.0
		"entry_dodge": complete=p.stage_phase==p.PHASE_RECOVERY
		"aim": complete=absf(now.angle-float(baseline.angle))>=5 and not is_zero_approx(p.input_router.get_steer_axis())
		"target": complete=pressed.has(KEY_TAB) and now.selected!=baseline.selected
		"snap": complete=pressed.has(KEY_F) and int(now.hit)==int(now.selected)
		"observe": complete=now.observed and p.input_router.is_observation_pressed()
		"select_cw": complete=now.beam==3 and (pressed.has(KEY_3) or pressed.has(KEY_Q) or pressed.has(KEY_E))
		"select_ccw": complete=now.beam==2 and (pressed.has(KEY_2) or pressed.has(KEY_Q) or pressed.has(KEY_E))
		"turn_cw","turn_ccw":
			if state!=null and contact_seconds>=0.1:
				var turn:=wrapf(state.body.rotation-contact_angle,-PI,PI)
				complete=(beam==3 and lesson_id()=="turn_cw" and turn>=deg_to_rad(4)) or (beam==2 and lesson_id()=="turn_ccw" and turn<=deg_to_rad(-4))
		"power": complete=now.power!=baseline.power and (pressed.has(KEY_W) or pressed.has(KEY_S))
		"precision": complete=p.input_router.is_precision_aim_pressed() and absf(now.angle-float(baseline.angle))>=2 and not is_zero_approx(p.input_router.get_steer_axis())
		"lift": complete=state!=null and beam==1 and contact_seconds>=0.2 and contact_y-state.body.position.y>=25
		"capture": complete=p.recovered_count>=2
		"escape_steer": complete=Vector2(now.flight_position).distance_to(baseline.flight_position)>=54.0
	if complete: confirm_action()

func confirm_action() -> void:
	var p:=pilot()
	confirming=true;confirm_seconds=0.0
	var detail:=str(Lessons.LESSONS[index].title)
	if lesson_id() in ["turn_cw","turn_ccw"] and contact_body_id!=0:
		var state=p.target_states[p.beam_executor.last_hit_index]
		detail="%s %.1f°"%["시계" if lesson_id()=="turn_cw" else "반시계",absf(rad_to_deg(wrapf(state.body.rotation-contact_angle,-PI,PI)))]
	elif lesson_id()=="first_load": detail="첫 상자 적재 완료"
	elif lesson_id()=="lift": detail="상자 상승 확인"
	elif lesson_id()=="target": detail="정보 대상 %d · 조준은 그대로"%(p.selected_target+1)
	elif lesson_id()=="capture": detail="상자 2개 적재"
	elif lesson_id()=="power": detail="출력 %s → %s"%[p.RecoveryData.BEAM_POWER_LABELS[int(baseline.power)],p.RecoveryData.BEAM_POWER_LABELS[p.beam_power_index]]
	last_confirmation="확인 · "+detail
	feedback_label.text=last_confirmation
	feedback_label.add_theme_color_override("font_color",UI.ACCENT)
	checkpoint_changed.emit(index+1)
	p._set_targets_frozen(true);p._hide_beam_lines();p.observation_controller.stop();p.input_router.require_controls_release()

func advance() -> void:
	if lesson_id()=="first_load":
		# Start the two-box sortie with its own fuel, targets and checkpoint.
		# confirm_action already committed the next lesson before any restart.
		pilot()._start_training_course()
		return
	index+=1;checkpoint_changed.emit(index)
	if index>=Lessons.LESSONS.size(): finish();return
	enter_lesson()

func finish() -> void:
	done=true;waiting=false;confirming=false;progress.value=Lessons.LESSONS.size()
	continue_button.visible=true;continue_button.disabled=false;continue_button.text="임무 선택 · Enter";continue_button.grab_focus()
	title_label.text="훈련 완료";key_label.text="Enter · 임무 선택"
	effect_label.text="진입 → 회수 → 이탈을 완료했습니다."
	goal_label.text="Enter → 1스테이지 선택 → 시작"
	feedback_label.text="새 장비는 임무 진행에 따라 해금됩니다."
	checkpoint_changed.emit(Lessons.LESSONS.size())

func show_failure(message: String) -> void:
	var p := pilot()
	# A completed intake remains a credited action even if the ship fails on that tick.
	if (lesson_id() == "capture" and p.recovered_count >= 2) or (lesson_id()=="first_load" and p.recovered_count==1):
		checkpoint_changed.emit(index + 1)
	var resume_index: int = p.training_checkpoint
	if resume_index > index:
		retry_action = "다음 실습 이어가기"
		progress.value = resume_index
	failed=true;waiting=false;confirming=false
	continue_button.visible=true;continue_button.disabled=false;continue_button.text=retry_action + " · Enter";continue_button.grab_focus()
	title_label.text=retry_action;key_label.text="R · 또는 Enter"
	effect_label.text="완료한 단계는 유지됩니다."
	if resume_index > index:
		goal_label.text = str(Lessons.LESSONS[resume_index].title)
	feedback_label.text=message
