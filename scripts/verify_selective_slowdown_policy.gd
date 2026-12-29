extends "res://scripts/verify_human_policy_v3.gd"

# Read the visible selective-slowdown HUD instruction; do not receive exact
# linear/angular velocity, field-strength timers, or hidden capture conditions.
# Pure, predeclared strategy for the new visible complex silhouettes. Same
# quantized historical vision, serial scheduler and rules 1.0 as v3. No scene
# references, exact physics state, predefined mass or per-frame F input.
const COMPLEX_VERSION := "human_constraints_selective_slowdown_v3"
const SignalPolicy := preload("res://scripts/verify_entry_minigame_policy.gd")
var signal_policy := SignalPolicy.new()
var anti_used: Dictionary = {}
var slow_used: Dictionary = {}


func applied(command: Dictionary) -> void:
	if int(command.get("evidence_phase", -1)) == 0:
		signal_policy.applied(command)
		return
	super.applied(command)
	if command.kind == "install" and command.has("complex_field"):
		if command.complex_field == 7: anti_used[focus] = true
		else: slow_used[focus] = true


func field_request(s: Dictionary, kind: int) -> Dictionary:
	if bool(held.get("beam_fire", false)):
		return request("release", "release before installing a support field")
	if s.beam != kind:
		return request("beam", "choose a temporary support field", {"beam": kind, "choice": true})
	if s.field_valid:
		return request("install", "install once at the visibly aimed target", {"duration": profile.tap, "complex_field": kind})
	return request("wait", "wait for a valid visible field guide")


func decide(s: Dictionary) -> Dictionary:
	if s.phase == 0:
		signal_policy.profile = profile
		signal_policy.held = held.duplicate()
		return signal_policy.decide(s)
	var ordinary := super.decide(s)
	# Finish normal reading, target selection, aiming and route decisions first.
	if s.phase != 1 or not observed.has(focus) or s.observing:
		return ordinary
	if ordinary.kind in ["focus", "observe", "observe_end", "read_observation", "snap", "target_next", "enter", "route"]:
		return ordinary
	if ordinary.get("read", false): return ordinary
	var body: Dictionary = {}
	for candidate in s.objects:
		if candidate.id == focus: body = candidate
	if body.is_empty(): return ordinary
	var pos: Vector2 = body.position
	var goal: Vector2 = s.goal
	# A learned horizontal presentation of the visibly asymmetric silhouettes.
	# Reassess each short rotation using a fresh delayed, quantized snapshot.
	var tilt := wrapf(float(body.angle), -PI / 2, PI / 2)
	var align := absf(tilt) > deg_to_rad(15) and pos.y < 580
	if align:
		if not anti_used.has(focus): return field_request(s, 7)
		var rotation_beam := 2 if tilt > 0 else 3
		if s.beam != rotation_beam:
			if bool(held.get("beam_fire", false)):
				return request("release", "release transport before correcting visible tilt")
			return request("beam", "choose rotation from the visible tilt", {"beam": rotation_beam, "choice": true})
		return request("pulse", "short learned rotation burst, then reassess visible tilt", {"duration": maxf(profile.tap, 0.35)})
	if pos.distance_to(goal) < 300 and not slow_used.has(focus) and str(s.get("status_text", "")).contains("흔들림 · 7"):
		return field_request(s, 6)
	# Output strength depends only on the completed V reading, never hidden mass.
	var wanted_power := 2 if float(observed[focus].mass) > 4.0 else 1
	if s.beam in [0, 1, 4, 5] and int(s.power) != wanted_power:
		if bool(held.get("beam_fire", false)):
			return request("release", "release before changing output strength")
		return request("power", "choose output from the revealed weight", {"direction": signi(wanted_power - int(s.power)), "choice": true})
	return ordinary
