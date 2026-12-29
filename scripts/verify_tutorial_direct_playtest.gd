extends "res://scripts/verify_unlock_human_playtest.gd"

const DirectPolicy:=preload("res://scripts/verify_tutorial_direct_policy.gd")
var capture_requested:=false

func policy_label() -> String:
	return "tutorial_direct_transport_v1"

func scenarios() -> Array:
	return [{"id":"M1","stage":0,"observe":false}]

func prepare_scenario(scenario: Dictionary) -> bool:
	if not super.prepare_scenario(scenario): return false
	policy=DirectPolicy.new();policy.profile=profile.duplicate(true)
	capture_requested=false
	return true

func evaluate_tick() -> void:
	super.evaluate_tick()
	# Output-only screenshot; does not supply feedback or alter input timing.
	if not capture_requested and scene.stage_phase==1 and scene.capture_controller.stable_hold>0.25 and DisplayServer.get_name()!="headless":
		capture_requested=true;call_deferred("capture_intake")

func capture_intake() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output+"/direct_intake.png")
