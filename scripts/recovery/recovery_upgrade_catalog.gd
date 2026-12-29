extends RefCounted

const MAX_LEVEL := 5
const EFFECT_UNITS := [0.0, 0.5, 1.0, 1.5, 2.0, 3.0]
const PRICES := {"beam_1_effect": [80, 140, 230, 350, 520], "beam_1_efficiency": [70, 120, 200, 300, 440], "beam_2_effect": [60, 100, 170, 260, 380], "beam_2_efficiency": [60, 100, 170, 260, 380], "beam_3_effect": [60, 100, 170, 260, 380], "beam_3_efficiency": [60, 100, 170, 260, 380], "beam_4_effect": [100, 170, 280, 430, 630], "beam_4_efficiency": [90, 150, 250, 380, 560], "beam_5_effect": [100, 170, 280, 430, 630], "beam_5_efficiency": [90, 150, 250, 380, 560], "beam_0_effect": [130, 220, 360, 550, 800], "beam_0_efficiency": [110, 190, 310, 470, 680], "beam_6_effect": [160, 270, 440, 670, 980], "beam_6_efficiency": [130, 220, 360, 550, 800], "beam_7_effect": [190, 320, 520, 790, 1160], "beam_7_efficiency": [150, 250, 410, 630, 920], "ship_fuel": [100, 170, 280, 430, 630], "ship_hull": [100, 170, 280, 430, 630], "ship_efficiency": [120, 200, 330, 500, 740], "ship_speed": [100, 170, 280, 430, 630]}

static func units(rank: int) -> float:
	return float(EFFECT_UNITS[clampi(rank, 0, MAX_LEVEL)])

static func price(id: String, current_rank: int) -> int:
	if not PRICES.has(id) or current_rank < 0 or current_rank >= MAX_LEVEL: return 0
	return int(PRICES[id][current_rank])

static func recommendations() -> Array:
	return preload("res://scripts/recovery/recovery_campaign.gd").recommendations()
