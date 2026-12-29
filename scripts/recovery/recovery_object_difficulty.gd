extends RefCounted

const Mass := preload("res://scripts/recovery/recovery_mass_profile.gd")

# A provisional comparison for a single item in an open field. Stage hazards,
# starting angle, wind and the pilot's upgrades remain separate difficulty axes.
static func profile(data: Dictionary, selected_mass := 0.0) -> Dictionary:
	var mass := selected_mass if selected_mass > 0.0 else float(data.mass)
	var center := Vector2.ZERO
	if data.has("mass_parts"):
		center = Mass.calculate(data.mass_parts).center
	elif data.shape == "polygon":
		center = Mass.calculate_polygon(PackedVector2Array(data.points),mass).center
	var size: Vector2 = data.size
	var offset := center/(size*.5)
	var direction := "balanced"
	var center_label := "중심 균형"
	var center_cost := 0.0
	if maxf(absf(offset.x),absf(offset.y)) >= .18:
		if absf(offset.x) > absf(offset.y):
			direction = "right" if offset.x > 0 else "left"
			center_label = "우측 중심" if offset.x > 0 else "좌측 중심"
			center_cost = .5
		else:
			direction = "lower" if offset.y > 0 else "upper"
			center_label = "하단 중심" if offset.y > 0 else "상단 중심"
			center_cost = -.2 if offset.y >= .35 else (0.0 if offset.y > 0 else .75)
	# Health alone is misleading: impact damage is multiplied by fragility.
	var impact_budget := float(data.health)/float(data.fragility)
	var durability := "취약" if impact_budget <= 75 else ("보통" if impact_budget <= 135 else "튼튼")
	var damage_cost := .85 if impact_budget <= 75 else (.35 if impact_budget <= 100 else 0.0)
	var span := maxf(size.x,size.y)
	var shape_cost := .7 if span > 120 else (.35 if span > 100 else 0.0)
	if data.get("mass_parts",[]).size() >= 4: shape_cost += .35
	# Rounding the three tips of the sign does not change its handling lesson.
	if data.shape == "circle" or data.get("id", "") == "road_sign" or (data.shape == "polygon" and data.points.size() == 3): shape_cost += .35
	var score := 1.0+clampf((mass-1.5)*.5,0.0,2.0)+shape_cost+center_cost+damage_cost
	return {"mass":mass,"center":center,"center_kind":direction,"center_label":center_label,
		"impact_budget":impact_budget,"durability":durability,"difficulty":clampi(roundi(score),1,5)}

static func practice_text(data: Dictionary, mass: float) -> String:
	var p := profile(data,mass)
	return "질량 %.2f · 내구 %.0f\n%s · %s · 난도 %d" % [mass,data.health,p.durability,p.center_label,p.difficulty]
