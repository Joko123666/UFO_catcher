extends Node

const RecoveryData := preload("res://scripts/recovery/recovery_data.gd")

const MAX_HULL := RecoveryData.UFO_MAX_HULL
const DEFAULT_DAMAGE_MESSAGE := "내구도 소모: 충돌속도 95 초과 시 감소 / 가시 x2.5 / 바람 초당 0.8"

var fuel_capacity := float(RecoveryData.STAGE_CONFIGS[0]["fuel"])
var fuel := fuel_capacity
var ufo_hull := MAX_HULL
var max_hull := MAX_HULL
var fuel_multiplier := 1.0
var last_damage_message := DEFAULT_DAMAGE_MESSAGE


func reset_for_stage(initial_fuel: float, next_max_hull := MAX_HULL, next_fuel_multiplier := 1.0) -> void:
	fuel_capacity = maxf(0.0, initial_fuel)
	fuel = fuel_capacity
	max_hull = next_max_hull
	ufo_hull = max_hull
	fuel_multiplier = next_fuel_multiplier
	last_damage_message = DEFAULT_DAMAGE_MESSAGE


func spend_fuel(amount: float) -> bool:
	if fuel <= 0.0:
		return false
	fuel = maxf(0.0, fuel - maxf(0.0, amount) * fuel_multiplier)
	return fuel > 0.0


func damage_hull(amount: float) -> bool:
	if amount <= 0.0:
		return false
	ufo_hull = maxf(0.0, ufo_hull - amount)
	last_damage_message = "선체 손상: UFO 동체 충돌 %.1f 감소 / 선체 %.0f%%" % [amount, ufo_hull / max_hull * 100]
	return true


func set_damage_message(message: String) -> void:
	last_damage_message = message
