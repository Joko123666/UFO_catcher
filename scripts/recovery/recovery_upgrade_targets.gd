extends RefCounted

# Transport targets and optional handling/fuel headroom, keyed by mission IDs.
# Both describe installed ranks, never purchase allowances or entry gates.
const TRANSPORT := {
	"tutorial": {},
	"ranch": {"beam_1_effect":1},
	"horizontal_intro": {"beam_4_effect":1, "beam_5_effect":1},
	"horizontal_wind": {"beam_4_effect":2, "beam_1_effect":2},
	"screen_lift_intro": {"beam_0_effect":1},
	"screen_lift_practice": {"beam_0_effect":2},
	"observatory": {"beam_0_effect":3},
	"anti_intro": {"beam_0_effect":4}
}
# The previous full profile is retained as explicitly optional headroom.
const CHANGES := {
	"tutorial": {},
	"ranch": {"beam_1_effect":1, "beam_1_efficiency":1, "ship_fuel":1},
	"resort": {"beam_3_effect":1},
	"horizontal_intro": {"beam_4_effect":1, "beam_5_effect":1, "ship_efficiency":1},
	"horizontal_wind": {"beam_4_effect":2, "beam_5_effect":2, "beam_1_effect":2},
	"transport_combo": {"beam_1_efficiency":2, "beam_2_effect":1},
	"screen_lift_intro": {"beam_0_effect":1, "beam_0_efficiency":1},
	"screen_lift_practice": {"beam_0_effect":2, "beam_0_efficiency":2, "beam_4_efficiency":1, "beam_5_efficiency":1},
	"observatory": {"beam_0_effect":3},
	"slow_intro": {"beam_0_efficiency":3, "ship_efficiency":2},
	"relay": {},
	"anti_intro": {"beam_0_effect":4, "ship_fuel":2},
	"anti_practice": {"beam_0_efficiency":4},
	"anti_combo": {"ship_efficiency":3},
	"anti_advanced": {"beam_0_effect":5, "beam_4_efficiency":2, "beam_5_efficiency":2}
}

static func for_stage(stage: int, stages: Array, include_reserve := false) -> Dictionary:
	var result := {}
	if stage < 0 or stage >= stages.size(): return result
	var changes := CHANGES if include_reserve else TRANSPORT
	# Latest lesson first; missed earlier targets remain visible for catch-up.
	for index in range(stage, -1, -1):
		for id in changes.get(stages[index].id, {}):
			if not result.has(id): result[id] = changes[stages[index].id][id]
	return result
