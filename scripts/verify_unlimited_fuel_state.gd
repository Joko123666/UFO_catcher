extends "res://scripts/recovery/recovery_resource_state.gd"

# Measurement-only supply. All real debit requests still pass through the
# production resource method; replenishment is separately accounted for.
var phase_provider: Callable
var used := 0.0
var replenished := 0.0
var refills := 0
var initial_fuel := 0.0
var by_phase: Dictionary = {}

func reset_for_stage(amount: float, hull := MAX_HULL, multiplier := 1.0) -> void:
	super.reset_for_stage(amount,hull,multiplier)
	initial_fuel = fuel; used = 0; replenished = 0; refills = 0
	by_phase = {"entry":0.0,"recovery":0.0,"escape":0.0}

func refill(amount: float) -> void:
	fuel += amount; replenished += amount; refills += 1

func spend_fuel(amount: float) -> bool:
	var cost := maxf(0.0,amount)*fuel_multiplier
	# Reserve always exceeds the game's per-tick debit and field admission costs.
	# The prefill also handles an arbitrarily large functional-test debit.
	if fuel <= cost: refill(cost+maxf(fuel_capacity,1.0)-fuel)
	var before := fuel
	super.spend_fuel(amount)
	var debit := before-fuel
	used += debit
	var phase := int(phase_provider.call()) if phase_provider.is_valid() else 1
	var key: String = ["entry","recovery","escape"][clampi(phase,0,2)]
	by_phase[key] = float(by_phase.get(key,0.0))+debit
	if fuel < fuel_capacity*.5: refill(fuel_capacity-fuel)
	return true
