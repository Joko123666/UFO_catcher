extends RefCounted

const FlightAvoidance := preload("res://scripts/verify_flight_avoidance.gd")

# Pure policy: it has no SceneTree, scene, controller or physics references.
const VERSION := "human_constraints_v2_handling_stage_rebuild"
const PROFILES := {
	"familiar": {"s": [0.22, 0.35], "c": [0.20, 0.40], "h": [0.40, 0.80], "q": 0.10, "tap": 0.10, "grid": 6.0, "angle_grid": 3.0},
	"learning": {"s": [0.35, 0.55], "c": [0.45, 0.90], "h": [0.80, 1.50], "q": 0.15, "tap": 0.12, "grid": 12.0, "angle_grid": 6.0},
	"deliberate": {"s": [0.55, 0.85], "c": [0.80, 1.30], "h": [1.20, 2.00], "q": 0.20, "tap": 0.15, "grid": 20.0, "angle_grid": 10.0}
}
var profile: Dictionary
var history: Array = []
var focus := -1
var seen_phase := -1
var seen_lesson := ""
var observed: Dictionary = {}
var require_observation := false
var require_field := false
var field_done := false
var held: Dictionary = {}


func request(kind: String, why: String, extra: Dictionary = {}) -> Dictionary:
	var result := {"kind": kind, "why": why, "choice": false, "read": false, "duration": 0.0}
	result.merge(extra, true)
	return result


func feed(snapshot: Dictionary) -> void:
	history.append(snapshot.duplicate(true))
	while history.size() > 24:
		history.pop_front()


func estimate(body: Dictionary, now: float) -> Vector2:
	for i in range(history.size() - 1, -1, -1):
		var previous: Dictionary = history[i]
		if now - float(previous.time) < 0.20:
			continue
		for old in previous.objects:
			if old.id == body.id:
				return ((Vector2(body.position) - Vector2(old.position)) / (now - float(previous.time))).limit_length(500)
	return Vector2.ZERO


func applied(command: Dictionary) -> void:
	if command.kind == "focus":
		focus = command.target
	elif command.kind == "read_observation":
		observed[command.target] = command.data.duplicate(true)


func aim_request(_snapshot: Dictionary, aim_error: float) -> Dictionary:
	if absf(aim_error) > 4.0:
		return request("aim", "aim at quantized position with coarse past-motion extrapolation", {"direction": -signf(aim_error), "duration": clampf(absf(aim_error) / 30.0, profile.tap, 1.2)})
	return {}


func decide(s: Dictionary) -> Dictionary:
	if s.phase != seen_phase:
		seen_phase = s.phase
		return request("release", "new phase: release the previous controls", {"read": true})
	if not str(s.release_hint).is_empty():
		return request("release", "visible release instruction", {"read": true})
	if str(s.tutorial).contains("Enter"):
		return request("enter", "read the briefing before continuing", {"read": true, "reading": 2.0})
	if s.phase != 1:
		return dodge_request(s.get("flight", {}))
	if str(s.tutorial) != seen_lesson:
		seen_lesson = str(s.tutorial)
		return request("release", "read the changed lesson and release previous controls", {"read": true})
	if s.objects.is_empty():
		return request("release", "no visible object")
	var body: Dictionary = {}
	for candidate in s.objects:
		if candidate.id == focus:
			body = candidate
	if body.is_empty():
		return request("focus", "attend to the next visible object", {"target": s.objects[0].id, "choice": true, "read": true})
	var pos: Vector2 = body.position
	var velocity := estimate(body, s.time)
	var latency: float = (profile.s[0] + profile.s[1]) * 0.5
	var prediction := pos + (velocity * latency).limit_length(100)
	var goal: Vector2 = s.goal
	if bool(held.get("beam_fire", false)) and not s.observing:
		if s.beam in [4, 5] and (absf(goal.x - prediction.x) < 95 or (s.beam == 4 and prediction.x < goal.x) or (s.beam == 5 and prediction.x > goal.x)):
			return request("release", "stop lateral force before overshooting the visible intake")
		if s.beam in [0, 1] and prediction.y < goal.y + 60:
			return request("release", "stop lift before passing intake height")
	var aim_at := prediction
	if observed.has(focus) and s.observation.get("id", -1) == focus:
		aim_at += Vector2(s.observation.center) - pos
	var desired_angle := rad_to_deg(Vector2.DOWN.angle_to(aim_at - Vector2(s.pivot)))
	var aim_error := clampf(desired_angle, -72, 72) - float(s.angle)
	# An already learned Shift+A/D burst may end at its planned time.
	var aiming := aim_request(s, aim_error)
	if not aiming.is_empty(): return aiming
	if (require_observation and not observed.has(focus)) or (str(s.tutorial).begins_with("1/5") and s.observation.get("id", -1) != focus):
		if s.observation.get("id", -1) == focus:
			return request("read_observation", "read revealed mass and center", {"target": focus, "data": s.observation, "read": true})
		if not s.observing:
			return request("observe", "inspect unfamiliar weight distribution", {"choice": true})
		return request("wait", "wait for visible scan result")
	if s.observing or bool(held.get("beam_observe", false)):
		return request("observe_end", "finished reading the scan")
	if not s.fields.is_empty():
		field_done = true
	var tutorial: String = s.tutorial
	var wants_field := (require_field and not field_done) or tutorial.begins_with("4/5")
	var near := pos.distance_to(goal) < 125
	if wants_field:
		if s.beam != 6:
			return request("beam", "choose a slowdown field for the assigned field task", {"beam": 6, "choice": true})
		var distance_error := clampf(pos.distance_to(s.pivot), 120, 980) - float(s.field_distance)
		if absf(distance_error) > 35:
			return request("distance", "adjust visible installation distance", {"direction": signf(distance_error), "duration": clampf(absf(distance_error) / 100, profile.tap, 1.2)})
		for field in s.fields:
			if field.kind == 6 and pos.distance_to(field.center) < field.radius * 0.85:
				return request("release", "wait for the visible slowdown field to brake the target")
		if s.field_valid:
			return request("install", "place the field at the visible target", {"duration": profile.tap})
		return request("wait", "installation guide says unavailable")
	if near and velocity.length() < 110:
		return request("release", "let automatic intake stabilize the object")
	var desired_beam := 0 if s.equipment.has(0) else 1
	var dx := goal.x - prediction.x
	if prediction.y < 570 and absf(dx) > 95 and s.equipment.has(4):
		desired_beam = 5 if dx > 0 else 4
	if desired_beam == 1:
		var desired_tilt := clampf(dx / 450, -0.55, 0.55) if pos.y < 680 else 0.0
		var error := wrapf(desired_tilt - float(body.angle), -PI, PI)
		if absf(error) > 0.4:
			desired_beam = 3 if error > 0 else 2
	if tutorial.begins_with("3/5"):
		desired_beam = 5 if dx > 0 else 4
	if s.beam != desired_beam:
		if bool(held.get("beam_fire", false)):
			return request("release", "release the old force before changing equipment")
		return request("beam", "choose lifting, lateral transport or attitude correction", {"beam": desired_beam, "choice": true})
	if desired_beam in [2, 3]:
		return request("pulse", "short planned rotation, then observe the result", {"duration": maxf(profile.tap, 0.35)})
	if not bool(held.get("beam_fire", false)):
		return request("fire", "apply the selected transport force")
	if prediction.y < goal.y - 25:
		return request("release", "stop rising after passing intake height")
	return request("wait", "continue the current transport")


func dodge_request(flight: Dictionary) -> Dictionary:
	var displacement := FlightAvoidance.horizontal_move(flight)
	if is_zero_approx(displacement):
		return request("wait", "watch the visible free space and approaching obstacles")
	return request("route", "steer around the visible obstacle", {
		"direction": signf(displacement),
		"duration": maxf(float(profile.tap), absf(displacement) / 395.0),
		"choice": true,
	})
