extends SceneTree

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Model := preload("res://scripts/recovery/recovery_upgrades.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")
const Catalog := preload("res://scripts/recovery/recovery_upgrade_catalog.gd")

func _initialize() -> void:
	var output := "res://build/stage_target_balance_review_20261023/catalog.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
	var stages: Array = []
	var progression := Model.new()
	for i in range(Data.STAGE_CONFIGS.size()):
		var config: Dictionary = Data.STAGE_CONFIGS[i]
		var caps := {}
		for id in Model.stage_targets(i): caps[id] = progression.rank_cap(id)
		stages.append({"stage":i+1,"id":config.id,"title":config.title,"base_fuel":config.fuel,"targets":Model.stage_targets(i),"rank_caps":caps,
			"objects":config.target_types.map(func(index):return Data.RECOVERY_OBJECTS[index].name),"masses":config.target_masses,
			"repeat_rate":Economy.repeat_rate(config.id),"repeat_max":Economy.salvage_quotation(config.id,true),
			"first_max":Economy.salvage_quotation(config.id)+Economy.first_clear_bonus(config.id),"bonus":Economy.first_clear_bonus(config.id)})
		progression.record_clear(config.id)
	var ledgers: Array = []
	for condition in [1.0,0.85,0.5]:
		for retention in [1.0,0.75]:
			var model := Model.new(); var rows: Array = []
			for i in range(Data.STAGE_CONFIGS.size()):
				for id in Model.stage_targets(i):
					while model.level(id)<int(Model.stage_targets(i)[id]) and model.purchase_cost(id)>0 and model.balance()>=model.purchase_cost(id): model.purchase(id)
				var before := model.balance()
				var missing := model.target_deficits(i)
				var config: Dictionary = Data.STAGE_CONFIGS[i]
				var reward := Economy.settlement(config.id,true,1,[true],[condition*100],[100.0],retention*100,true)
				model.credit(reward.amount); model.record_clear(config.id)
				rows.append({"stage":i+1,"balance_before":before,"balance_after":model.balance(),"invested":model.invested,"deficits":missing,"reward":reward.amount})
			ledgers.append({"condition":condition,"retention":retention,"rows":rows})
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file==null: push_error("Cannot write review catalog"); quit(1); return
	file.store_string(JSON.stringify({"stages":stages,"prices":Catalog.PRICES,"units":Catalog.EFFECT_UNITS,"ledgers":ledgers,"fields":Data.FIELDS},"\t"))
	print("STAGE_TARGET_BALANCE_CATALOG: PASS"); quit(0)
