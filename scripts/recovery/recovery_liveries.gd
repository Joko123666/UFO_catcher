extends RefCounted

# Cosmetic purchases only. IDs and actual payments survive price changes.
const STANDARD := "standard"
const OPTIONS := {
	"standard": {"title":"표준 은색", "mission":0, "cost":0, "paint":Color.WHITE, "light":Color("49edff")},
	"sunset": {"title":"노을", "mission":7, "cost":450, "paint":Color("ff9951"), "light":Color("ffdc68")},
	"nebula": {"title":"성운", "mission":10, "cost":850, "paint":Color("a08bff"), "light":Color("ff8ffa")},
	"aurora": {"title":"극광", "mission":12, "cost":1250, "paint":Color("4ad4af"), "light":Color("b4ff68")},
	"return": {"title":"지구 귀환", "mission":15, "cost":1700, "paint":Color("ff5269"), "light":Color("ffbc42")},
}


static func valid_selection(selected: Variant, paid: Variant, available: int) -> bool:
	if not selected is String or not paid is Dictionary: return false
	if selected != STANDARD and not paid.has(selected): return false
	for id in paid:
		if not id is String or not OPTIONS.has(id) or id == STANDARD: return false
		if not paid[id] is int or paid[id] <= 0 or paid[id] > available: return false
		available -= paid[id]
	return available == 0
