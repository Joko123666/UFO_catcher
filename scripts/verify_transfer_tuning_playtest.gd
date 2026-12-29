extends "res://scripts/verify_deployment_human_playtest.gd"

func scenarios() -> Array:
	return [{"id":"T0", "stage":0}, {"id":"M2_right", "stage":2, "deployment_site":1}, {"id":"M3", "stage":3}]
