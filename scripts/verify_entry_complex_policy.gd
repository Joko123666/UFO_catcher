extends "res://scripts/verify_human_policy_complex.gd"

const SignalPolicy := preload("res://scripts/verify_entry_minigame_policy.gd")
var signal_policy := SignalPolicy.new()

func decide(s: Dictionary) -> Dictionary:
	if s.phase==0:
		signal_policy.profile=profile
		signal_policy.held=held.duplicate()
		return signal_policy.decide(s)
	return super.decide(s)

func applied(command: Dictionary) -> void:
	if int(command.get("evidence_phase",-1))==0:
		signal_policy.applied(command)
	else:
		super.applied(command)
