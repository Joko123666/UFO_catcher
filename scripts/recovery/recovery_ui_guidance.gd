extends RefCounted

# Presentation only: physical conditions and tutorial progress remain unchanged.
static func resolve(state) -> Dictionary:
	if state.fuel <= state.minimum_fuel_line and state.phase == 1:
		return {"text": "연료 잔량 주의 · 출력을 낮추세요", "kind": "warning"}
	if state.ufo_hull <= state.max_hull * 0.2:
		return {"text": "선체 위험 · 충돌을 피하세요", "kind": "warning"}
	if state.target_max_health > 0 and state.target_health > 0 and state.target_health <= state.target_max_health * 0.2:
		return {"text": "대상 손상 위험 · 속도를 줄이세요", "kind": "warning"}
	if not state.input_release_hint.is_empty():
		return {"text": state.input_release_hint.replace("를 놓은 뒤 다시 조작하세요", " 놓고 다시 누르세요"), "kind": "release"}
	if state.phase != 1:
		if state.tutorial_hint.contains("Enter"):
			return {"text": tutorial(state.tutorial_hint), "kind": "tutorial"}
		if state.flight.get("impact", false):
			return {"text": "장애물 충돌", "kind": "warning"}
		return {"text": "W/A/S/D · 장애물 피하기", "kind": "normal"}
	if state.aim_preview.get("blocked", false) or state.observation_ray.get("blocked", false):
		return {"text": "차단판을 우회하세요", "kind": "blocked"}
	if state.observation_ray.has("prop_label"):
		return {"text": "충격에 파손 · 높이 주의" if state.observation_ray.fragile else "충격에 견디는 소품", "kind": "observation"}
	if state.field_mode and not state.cargo_guide.is_empty():
		return {"text": state.cargo_guide.text, "kind": "field"}
	if state.field_mode and state.field_preview.get("lift_slot", 0) > 0:
		return {"text": "감속 중 · %d → Space 상승" % state.field_preview.lift_slot, "kind": "field"}
	if state.field_mode and not str(state.field_preview.get("reason", "")).is_empty():
		return {"text": str(state.field_preview.reason), "kind": "blocked"}
	# A recent F notification must not mask the live "release and wait" state
	# while cargo is already stabilizing inside the intake.
	if (state.stable_progress > 0 or (state.intake_index >= 0 and not state.field_mode and not state.observation_active)) and not state.capture_hint.is_empty():
		return {"text": state.capture_hint, "kind": "capture"}
	if state.recovery_practice and state.target_count == 0 and not state.field_mode:
		return {"text": "A/D로 소품 조준" if state.observation_active else "A/D 조준 · Space 발사", "kind": "practice"}
	if state.aim_preview.has("prop_label"):
		return {"text": "소품 이동 · F 목표 재조준", "kind": "prop"}
	if not state.action_feedback.is_empty():
		return {"text": state.action_feedback, "kind": "feedback"}
	if not state.tutorial_hint.is_empty() :
		return {"text": tutorial(state.tutorial_hint), "kind": "tutorial"}
	if state.arrival_notice and not state.cargo_guide.is_empty() and state.stage.get("selective_slowdown",false):
		return {"text": state.cargo_guide.text, "kind":"capture"}
	if state.arrival_notice: return {"text":"도착 · F 조준 → Space 광선", "kind":"normal"}
	if state.observation_active:
		var observed: Dictionary = state.observation_target
		return {"text": "대상에 맞추세요" if observed.is_empty() else ("관찰 완료 · V를 놓으세요" if observed.get("known", false) else "관찰 중 %.0f%%" % (float(observed.get("progress", 0)) * 100)), "kind": "observation"}
	if state.field_mode:
		if state.stage.get("selective_slowdown", false) and int(state.field_preview.get("kind", -1)) == 6 and state.field_preview.get("target_armed", false):
			return {"text": state.capture_hint, "kind": "capture"}
		var reason: String = state.field_preview.get("reason", "")
		return {"text": reason if not reason.is_empty() else (state.field_feedback if not state.field_feedback.is_empty() else ("Space 한 번 · 이동·회전 제동" if int(state.field_preview.get("kind", 6)) == 6 else "Space 한 번 · 준비 중 낙하 완화")), "kind": "field"}
	return {"text": state.capture_hint, "kind": "capture"}

static func tutorial(text: String) -> String:
	return "Enter · 시작" if text.begins_with("Enter") else text
