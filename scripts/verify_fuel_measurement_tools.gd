extends SceneTree

const Meter := preload("res://scripts/verify_unlimited_fuel_state.gd")
const Ordinary := preload("res://scripts/verify_unlock_human_policy.gd")
const ZeroUpgrade := preload("res://scripts/verify_zero_upgrade_fuel_policy.gd")
var failures := 0
var checks: Array = []
var output := "res://build/zero_upgrade_fuel_20261018/tool_checks"

func check(ok: bool, label: String) -> void:
	checks.append({"passed":ok,"check":label})
	if not ok: failures += 1; push_error(label)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	call_deferred("run")

func run() -> void:
	var meter := Meter.new(); root.add_child(meter)
	meter.reset_for_stage(120,100,1)
	meter.phase_provider = func():return 0
	check(meter.spend_fuel(70) and meter.fuel == 120 and meter.used == 70 and meter.replenished == 70,"Crossing half-tank preserves the entire debit and replenishes without exhaustion")
	meter.phase_provider = func():return 1
	meter.spend_fuel(65)
	meter.phase_provider = func():return 2
	meter.spend_fuel(7)
	check(meter.by_phase == {"entry":70.0,"recovery":65.0,"escape":7.0},"Separate real debits remain assigned to all three phases across refills")
	check(meter.initial_fuel+meter.replenished-meter.fuel == meter.used and meter.used == 142,"Supply conservation holds across repeated refills")
	var before := meter.used; var gauge := meter.fuel
	meter.spend_fuel(-50)
	check(meter.used == before and meter.fuel == gauge,"Negative requests cannot create measured fuel use")
	meter.reset_for_stage(20,160,.5)
	check(meter.used == 0 and meter.replenished == 0 and meter.refills == 0,"New stages discard previous measurements and replenishment totals")
	check(meter.spend_fuel(100) and meter.used == 50 and meter.fuel == 20 and meter.replenished == 50,"Oversized requests are fully paid through production accounting rather than clipped at the gauge")
	meter.damage_hull(20)
	check(meter.ufo_hull == 140,"Unlimited fuel does not prevent normal hull damage")
	var ordinary := Ordinary.new(); var zero := ZeroUpgrade.new()
	check(ordinary.desired_transport_power(1.2) == 0 and ordinary.desired_transport_power(3.2) == 1,"Existing human policy retains its original output rule")
	check(zero.desired_transport_power(1.2) == 1 and zero.desired_transport_power(2.99) == 1 and zero.desired_transport_power(3) == 2,"Baseline rule chooses standard/high only from observed mass")
	meter.free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	FileAccess.open(output+"/tool_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	print("FUEL_MEASUREMENT_TOOLS: ","PASS" if failures==0 else "FAIL"," checks=",checks.size())
	quit(0 if failures==0 else 1)
