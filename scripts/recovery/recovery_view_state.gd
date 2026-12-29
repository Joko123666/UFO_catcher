extends RefCounted

# Shared presentation snapshot consumed by the HUD and menu layers. Keeping the
# fields explicit makes missing or renamed view data fail during script parsing.

var fuel := 0.0
var developer_mode := false
var fuel_capacity := 100.0
var ufo_hull := 0.0
var max_hull := 100.0
var beam_fuel_cost := 0.0
var screen_lift_cost := 0.0
var local_lift_cost := 0.0
var wallet_balance := 0
var money_reward := 0
var settlement: Dictionary = {}
var target_health := 0.0
var target_max_health := 100.0

var selected_beam := 0
var beam_power_index := 0
var beam_power_force := 1.0
var beam_power_fuel := 1.0
var beam_angle := 0.0
var precision_aim := false
var input_release_hint := ""
var aim_preview: Dictionary = {}
var observation_active := false
var observation_ray: Dictionary = {}
var beam_firing := false
var beam_fx_time := 0.0
var observation_target: Dictionary = {}
var minimum_fuel_line := 0.0

var selected_target := -1
var selected_target_type_index := -1
var target_type_indices: Array[int] = []
var target_recovered: Array[bool] = []
var target_data: Dictionary = {}
var target_count := 0
var recovered_count := 0

var stage: Dictionary = {}
var wind_force := Vector2.ZERO
var phase := 0
var phase_name := ""
var deployment_anchor := Vector2.ZERO
var deployment_label := ""
var arrival_notice := false
var beam_key_slots: Array = [1,2,3,4,5,0,6,7]
var unlock_beams: Array = []
var available_beams: Array = []
var available_beam_names := ""
var corridor_center := 0.0
var flight: Dictionary = {}
var escape_cargo_integrity := 100.0

var last_damage_message := ""
var stage_finished := false
var stage_message := ""
var recover_hold := 0.0

var has_played_stage := false
var last_played_stage := 0
var active_stage := 0
var stage_attempt_counts: Array[int] = []
var stage_best_scores: Array[int] = []
var stage_best_ranks: Array[int] = []
var stage_perfect_marks: Array[bool] = []
var commissions: Array[bool] = []

var stage_success := false
var result_rank := 0
var result_score := 0
var result_perfect := false
var cargo_damage := 0.0
var failure_reason := ""
var perfect_reasons: Array[String] = []
var tutorial_missing: Array[String] = []
var tutorial_result := false
var practice_mode := false
var recovery_practice := false
var sandbox_mode := false

var capture_hint := "회수구 안으로 유도하세요"
var capture_detail := ""
var intake_index := -1
var intake_status := ""
var cargo_guide: Dictionary = {}
var transfer_support: Dictionary = {}
var stable_progress := 0.0
var tutorial_hint := ""

var record_save_failed := false
var settlement_retry_allowed := false
var record_save_conflict := false

var field_mode := false
var field_distance := 650.0
var field_preview: Dictionary = {}
var field_feedback := ""
var action_feedback := ""
var active_fields: Array[Dictionary] = []
var affected_fields: Array[Dictionary] = []
