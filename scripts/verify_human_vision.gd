extends RefCounted

const Guidance := preload("res://scripts/recovery/recovery_ui_guidance.gd")

# The ONLY scene-to-policy boundary. No mass, velocity, inertia or hidden timers.
# Coordinates are proxies for the rendered shapes/guides, not pixel recognition.
static func capture(scene: Node, time: float, profile: Dictionary) -> Dictionary:
	var v = scene.view_state
	var grid: float = profile.grid
	var screen := Rect2(0, 0, 1440, 1000)
	var objects: Array = []
	if v.phase == 1:
		for i in range(scene.target_states.size()):
			var body = scene.target_states[i].body
			if not is_instance_valid(body) or not body.is_visible_in_tree() or not screen.has_point(body.global_position):
				continue
			var visible_angle: float = body.rotation
			# Plain circle has no visible orientation; these symmetric silhouettes
			# only reveal an axis, not which end the local-up beam considers forward.
			if scene.RecoveryData.RECOVERY_OBJECTS[scene.target_states[i].type_index].shape == "circle": visible_angle = 0.0
			elif scene.target_states[i].type_index in [5, 6, 10]: visible_angle = wrapf(visible_angle, -PI / 2, PI / 2)
			objects.append({"id": i, "position": body.global_position.snapped(Vector2.ONE * grid), "angle": snappedf(wrapf(visible_angle, -PI, PI), deg_to_rad(profile.angle_grid))})
	var observation: Dictionary = {}
	if v.observation_target.get("known", false):
		var shown: Dictionary = v.observation_target
		observation = {"id": int(shown.index), "mass": snappedf(shown.mass, 0.01), "center": Vector2(shown.mass_center).snapped(Vector2.ONE * grid)}
	var fields: Array = []
	for field in v.active_fields:
		fields.append({"kind": int(field.kind), "center": Vector2(field.center).snapped(Vector2.ONE * grid), "radius": snappedf(field.radius, grid), "remaining": snappedf(field.remaining, 0.1)})
	var flight: Dictionary = {}
	if not v.flight.is_empty():
		var shown: Dictionary = v.flight
		var rects: Array[Rect2] = []
		for rect: Rect2 in shown.obstacles:
			rects.append(Rect2(rect.position.snapped(Vector2.ONE * grid), rect.size.snapped(Vector2.ONE * grid)))
		flight = {"position": Vector2(shown.position).snapped(Vector2.ONE * grid), "obstacles": rects, "escaping": v.phase == 2}
	var barriers: Array=[]
	if v.phase==1:
		for obstacle in v.stage.get("obstacles",[]):
			var rect:=Rect2(obstacle.pos-obstacle.size*.5,obstacle.size)
			if screen.intersects(rect):
				barriers.append({"position":rect.position.snapped(Vector2.ONE*grid),"size":rect.size.snapped(Vector2.ONE*grid),"blocks_beam":bool(obstacle.get("blocks_beam",false))})
	var zone: Rect2 = scene.capture_controller.get_recovery_zone_rect()
	return {"time": time, "phase": int(v.phase), "objects": objects, "barriers": barriers, "flight":flight,
		"ufo_x": snappedf(scene.ufo.position.x, grid), "corridor": snappedf(v.corridor_center, grid), "next_corridor": snappedf(v.corridor_center, grid),
		"goal": zone.get_center().snapped(Vector2.ONE * grid),
		"pivot": scene.beam_emitter_pivot.global_position.snapped(Vector2.ONE * grid),
		"beam": int(v.selected_beam), "power": int(v.beam_power_index), "angle": snappedf(v.beam_angle, 0.1),
		"equipment": v.available_beams.duplicate(), "release_hint": str(v.input_release_hint), "tutorial": str(v.tutorial_hint),
		"status_text": str(Guidance.resolve(v).text) if v.stage.get("selective_slowdown", false) or v.stage.get("field_planning",false) else "",
		"capture_hint": str(v.capture_hint), "stable": snappedf(v.stable_progress, 0.01),
		"hit": int(v.aim_preview.get("index", -1)), "observing": bool(v.observation_active), "observation": observation,
		"selected_target": int(v.selected_target), "blocked": bool(v.aim_preview.get("blocked", false)),
		"field_distance": snappedf(v.field_distance, 1), "field_valid": bool(v.field_preview.get("valid", false)), "fields": fields,
		"fuel": snappedf(v.fuel, 0.1)}
