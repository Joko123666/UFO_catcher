extends RefCounted

const Data := preload("res://scripts/recovery/recovery_data.gd")
const Economy := preload("res://scripts/recovery/recovery_economy.gd")
const Catalog := preload("res://scripts/recovery/recovery_upgrade_catalog.gd")
const Progression := preload("res://scripts/recovery/recovery_equipment_progression.gd")
const Targets := preload("res://scripts/recovery/recovery_upgrade_targets.gd")
const Liveries := preload("res://scripts/recovery/recovery_liveries.gd")
var livery := Liveries.STANDARD
var livery_payments := {}
const MAX_LEVEL := Catalog.MAX_LEVEL
var levels: Dictionary = {}
var claimed_stages: Array[String] = []
var wallet_balance := 0
var invested := 0
var earned_total := 0
var legacy_levels: Dictionary = {}
var legacy_invested := 0
var receipts: Array[Dictionary] = []
var legacy_keys := false
var legacy_beams: Array[int] = []
var retained_caps: Dictionary = {}

static func purchases_after_clear(stage: int) -> Array:
	# Historical fixed-count experiments only. Current play uses stage_targets.
	return Data.STAGE_CONFIGS[stage].growth.recommended.duplicate() if stage >= 0 and stage < Data.STAGE_CONFIGS.size() else []

static func stage_targets(stage: int) -> Dictionary:
	return Targets.for_stage(stage, Data.STAGE_CONFIGS)

static func purchase_targets(stage: int, include_reserve := false) -> Dictionary:
	return Targets.for_stage(stage, Data.STAGE_CONFIGS, include_reserve)

static func reserve_targets(stage: int) -> Dictionary:
	var result := purchase_targets(stage,true)
	var transport := stage_targets(stage)
	for id in result.keys():
		if int(result[id])<=int(transport.get(id,0)): result.erase(id)
	return result

func target_deficits(stage: int) -> Dictionary:
	var result := {}
	var targets := stage_targets(stage)
	for id in targets:
		var remaining := int(targets[id]) - level(id)
		if remaining > 0: result[id] = remaining
	return result

static func catalog_for_stage(stage: int) -> Array[Dictionary]:
	# Compatibility for historical schedule comparisons; menus use maintenance_catalog.
	var all := catalog()
	var result: Array[Dictionary] = []
	for id in purchases_after_clear(maxi(0, stage - 1)):
		for item in all:
			if item.id == id:
				var marked: Dictionary = item.duplicate()
				marked["recommended"] = true
				result.append(marked)
	for item in all:
		if not result.any(func(existing): return existing.id == item.id): result.append(item)
	return result

static func catalog() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for index in range(8):
		var name: String = Data.BEAMS[index].name
		var effect_description := "효과 강화 · 최고속도 유지"
		if index == 6: effect_description = "흔들림이 남을 때 범위·제동 강화"
		elif index == 7: effect_description = "기본 반중력으로 부족할 때 범위·유지 강화"
		items.append({"id":"beam_%d_effect" % index,"title":name+" · 효과","description":effect_description,"max":MAX_LEVEL})
		items.append({"id":"beam_%d_efficiency" % index,"title":name+" · 연비","description":"설치를 자주 쓸 때 연료 절감" if index >= 6 else "해당 장비 소모 감소","max":MAX_LEVEL})
	for item in [
		{"id":"ship_fuel","title":"우주선 · 연료통","description":"임무 최대연료 증가"},
		{"id":"ship_hull","title":"우주선 · 최대내구도","description":"손상 여유 증가"},
		{"id":"ship_efficiency","title":"우주선 · 전체 연비","description":"전체 소모 감소"},
		{"id":"ship_speed","title":"우주선 · 항로 이동","description":"진입·이탈 중 이동 속도"}]:
		item["max"] = MAX_LEVEL
		items.append(item)
	return items

static func is_field_upgrade(id: String) -> bool:
	return id.begins_with("beam_6_") or id.begins_with("beam_7_")

static func legacy_catalog() -> Array[Dictionary]:
	var items := catalog()
	for item in items: item["max"] = 3
	items.append({"id":"early_antigravity","max":1})
	return items

func available_beams() -> Array:
	var available := Progression.beams(claimed_stages, legacy_beams)
	if legacy_keys: available.sort()
	return available

func can_start_stage(stage: int) -> bool:
	if stage < 0 or stage >= Data.STAGE_CONFIGS.size(): return false
	if legacy_keys: return true
	var config: Dictionary = Data.STAGE_CONFIGS[stage]
	if not config.get("required_beams", []).all(func(beam):return available_beams().has(beam)): return false
	return stage == 0 or claimed_stages.has(config.id) or claimed_stages.has(Data.STAGE_CONFIGS[stage-1].id)


func key_slot(beam: int) -> int:
	return Progression.slot(beam, legacy_keys)

func rank_cap(id: String) -> int:
	var available := available_beams()
	if id.begins_with("beam_") and not available.has(int(id.split("_")[1])): return 0
	return maxi(Progression.cap(id, claimed_stages, available), int(retained_caps.get(id,0)))

func maintenance_catalog(stage: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var targets := stage_targets(stage)
	var reserve := reserve_targets(stage)
	var ordered: Array = targets.keys()
	for id in reserve:
		if not ordered.has(id): ordered.append(id)
	# Fields are situational, never an obligation to spend after an unlock.
	if stage > 9 and stage < Data.STAGE_CONFIGS.size(): ordered.append("beam_6_effect")
	if stage > 11 and stage < Data.STAGE_CONFIGS.size(): ordered.append("beam_7_effect")
	var all := catalog()
	for item in all:
		if not ordered.has(item.id): ordered.append(item.id)
	for id in ordered:
		var item: Dictionary = all.filter(func(entry):return entry.id == id)[0].duplicate()
		if rank_cap(item.id) <= 0: continue
		item["target_rank"] = int(targets.get(id,0))
		item["reserve_rank"] = int(reserve.get(id,0))
		item["recommended"] = level(id) < item.target_rank and purchase_cost(id) > 0
		item["optional"] = (is_field_upgrade(id) or item.reserve_rank>level(id)) and purchase_cost(id) > 0
		result.append(item)
	return result

func transport_plan(stage: int) -> Dictionary:
	# Count only attainable transport ranks. A reset can leave several ranks
	# missing on a single beam, each with its own price.
	var needed: Array[String] = []
	var cost := 0
	var targets := stage_targets(stage)
	for id in targets:
		var goal := mini(targets[id], rank_cap(id))
		if level(id) >= goal: continue
		needed.append(id)
		for rank in range(level(id), goal):
			cost += Catalog.price(id, rank)
	return {"needed":needed, "cost":cost}

func level(id: String) -> int:
	return int(levels.get(id, 0))

func balance() -> int:
	return wallet_balance

func installed_levels() -> int:
	var total := 0
	for value in levels.values(): total += int(value)
	return total

func purchase_block_reason(id: String) -> String:
	if not Catalog.PRICES.has(id): return "구매할 수 없는 항목"
	if level(id) >= MAX_LEVEL: return "최대 단계"
	var cap := rank_cap(id)
	if cap == 0: return "장비 미해금"
	if level(id) >= cap: return "훈련 완료 후 다음 단계"
	return ""

func purchase_cost(id: String) -> int:
	return Catalog.price(id, level(id)) if purchase_block_reason(id).is_empty() else 0

func credit(amount: int) -> bool:
	if amount < 0 or earned_total > Economy.MAX_MONEY - amount: return false
	wallet_balance += amount; earned_total += amount
	return true

func record_clear(id: String) -> void:
	if not claimed_stages.has(id): claimed_stages.append(id)

func claim_stage(id: String) -> int:
	if claimed_stages.has(id): return 0
	var amount := Economy.salvage_quotation(id) + Economy.first_clear_bonus(id)
	if amount <= 0 or not credit(amount): return 0
	record_clear(id)
	return amount

func purchase(id: String) -> bool:
	var cost := purchase_cost(id)
	if cost <= 0 or wallet_balance < cost: return false
	wallet_balance -= cost; invested += cost
	levels[id] = level(id) + 1
	receipts.append({"id":id,"rank":level(id),"paid":cost})
	return true

func livery_unlocked(id: String) -> bool:
	if not Liveries.OPTIONS.has(id): return false
	var mission: int = Liveries.OPTIONS[id].mission
	return mission == 0 or livery_payments.has(id) or claimed_stages.has(Data.STAGE_CONFIGS[mission - 1].id)


func new_livery_for_clear(stage_id: String) -> String:
	for id in Liveries.OPTIONS:
		var mission: int = Liveries.OPTIONS[id].mission
		if mission > 0 and Data.STAGE_CONFIGS[mission-1].id == stage_id and not livery_unlocked(id):
			return id
	return ""

func change_livery(id: String, return_paint := false) -> bool:
	if not livery_unlocked(id): return false
	if return_paint:
		if not livery_payments.has(id): return false
		wallet_balance += int(livery_payments[id])
		livery_payments.erase(id)
		if livery == id: livery = Liveries.STANDARD
		return true
	if id == livery: return false
	if id != Liveries.STANDARD and not livery_payments.has(id):
		var price: int = Liveries.OPTIONS[id].cost
		if price > wallet_balance: return false
		wallet_balance -= price
		livery_payments[id] = price
	livery = id
	return true


func refund() -> void:
	wallet_balance += invested
	invested = 0; legacy_invested = 0
	levels.clear(); legacy_levels.clear(); receipts.clear()

func snapshot() -> Dictionary:
	return {"levels":levels.duplicate(),"claimed":claimed_stages.duplicate(),"balance":wallet_balance,"invested":invested,"earned":earned_total,
		"livery":livery,"livery_payments":livery_payments.duplicate(),
		"legacy_levels":legacy_levels.duplicate(),"legacy_invested":legacy_invested,"receipts":receipts.duplicate(true),"legacy_keys":legacy_keys,"legacy_beams":legacy_beams.duplicate(),"retained_caps":retained_caps.duplicate()}

func restore(state: Dictionary) -> void:
	livery = state.get("livery", Liveries.STANDARD)
	livery_payments = state.get("livery_payments", {}).duplicate()
	levels = state.levels.duplicate(); claimed_stages.assign(state.claimed)
	wallet_balance = int(state.balance); invested = int(state.invested); earned_total = int(state.earned)
	legacy_invested = int(state.get("legacy_invested", invested))
	legacy_levels = state.get("legacy_levels", {}).duplicate()
	receipts.assign(state.get("receipts", []))
	legacy_keys = bool(state.get("legacy_keys",false)); legacy_beams.assign(state.get("legacy_beams",[]))
	retained_caps = state.get("retained_caps",{}).duplicate()

func units(id: String) -> float:
	return Catalog.units(level(id))

func effect(index: int) -> float:
	return 1.0 + 0.12 * units("beam_%d_effect" % index)

func beam_fuel(index: int) -> float:
	return 1.0 - 0.08 * units("beam_%d_efficiency" % index)

func global_fuel() -> float:
	return 1.0 - 0.05 * units("ship_efficiency")

func fuel_capacity(base: float) -> float:
	return base * (1.0 + 0.15 * units("ship_fuel"))

func max_hull() -> float:
	return Data.UFO_MAX_HULL + 20.0 * units("ship_hull")

func ship_speed() -> float:
	return 1.0 + 0.08 * units("ship_speed")

func field_config(index: int) -> Dictionary:
	var config: Dictionary = Data.FIELDS[index].duplicate()
	var rank := units("beam_%d_effect" % index)
	config.radius += rank * 10.0; config.duration += rank * 0.5; config.cost *= beam_fuel(index)
	config["slow_multiplier"] = 1.0 + 0.15 * rank
	config["gravity_scale"] = Data.FIELD_GRAVITY_SCALE * pow(0.85, rank)
	return config

func read_config(config: ConfigFile) -> bool:
	var version: Variant = config.get_value("upgrades","version",1)
	if not version is int: return false
	if version in [1,2]:
		var saved: Variant = config.get_value("upgrades","levels",{})
		if not saved is Dictionary: return false
		for id in saved:
			if not saved[id] is int or saved[id] < 0 or saved[id] > (1 if id == "early_antigravity" else 3): return false
		if not _read_legacy_config(config): return false
		livery = Liveries.STANDARD
		livery_payments.clear()
		legacy_invested = invested; receipts.clear(); legacy_keys = true
		legacy_beams.assign([0,1,2,3,4,5,6])
		if level("early_antigravity") > 0 or claimed_stages.any(func(id):return id in ["ranch","resort","observatory","relay"]):
			legacy_beams.append(7)
		var mapping := [0,2,4,5]
		for id in levels:
			if id != "early_antigravity": levels[id] = mapping[int(levels[id])]
		legacy_levels = levels.duplicate()
		_retain_previous_caps()
		return true
	if version not in [3,4,5]: return false
	var preserved: Variant = config.get_value("upgrades","retained_caps",{})
	if version>=4 and not config.has_section_key("upgrades","retained_caps"): return false
	if not preserved is Dictionary: return false
	for id in preserved:
		if not Catalog.PRICES.has(id) or not preserved[id] is int or preserved[id]<0 or preserved[id]>MAX_LEVEL: return false
	var saved: Variant = config.get_value("upgrades","levels",null)
	var claimed: Variant = config.get_value("upgrades","claimed",null)
	var paid_receipts: Variant = config.get_value("upgrades","receipts",null)
	var inherited_levels: Variant = config.get_value("upgrades","legacy_levels",null)
	var inherited: Variant = config.get_value("upgrades","legacy_invested",null)
	var keys: Variant = config.get_value("upgrades","legacy_keys",null)
	var beams: Variant = config.get_value("upgrades","legacy_beams",null)
	var money: Variant = config.get_value("upgrades","balance",null)
	var paid: Variant = config.get_value("upgrades","invested",null)
	var earned: Variant = config.get_value("upgrades","earned",null)
	if not inherited_levels is Dictionary or not saved is Dictionary or not claimed is Array or not paid_receipts is Array or not beams is Array or not keys is bool: return false
	if not inherited is int or not money is int or not paid is int or not earned is int: return false
	if money < 0 or paid < 0 or inherited < 0 or earned < 0 or earned > Economy.MAX_MONEY or money > earned or paid > earned - money: return false
	var finish: Variant = config.get_value("upgrades","livery",null) if version == 5 else Liveries.STANDARD
	var paints: Variant = config.get_value("upgrades","livery_payments",null) if version == 5 else {}
	if not Liveries.valid_selection(finish, paints, earned - money - paid): return false
	for id in saved:
		if (not Catalog.PRICES.has(id) and id != "early_antigravity") or not saved[id] is int or saved[id] < 0 or saved[id] > (1 if id == "early_antigravity" else MAX_LEVEL): return false
	var seen := {}
	for id in claimed:
		if not id is String or id.is_empty() or seen.has(id): return false
		seen[id] = true
	seen.clear()
	for beam in beams:
		if not beam is int or beam < 0 or beam >= 8 or seen.has(beam): return false
		seen[beam] = true
	var expected_levels: Dictionary = inherited_levels.duplicate()
	for id in expected_levels:
		if (not Catalog.PRICES.has(id) and id != "early_antigravity") or not expected_levels[id] is int or expected_levels[id] < 0 or expected_levels[id] > (1 if id=="early_antigravity" else MAX_LEVEL): return false
	if not keys and (not beams.is_empty() or inherited > 0 or not expected_levels.is_empty()): return false
	var receipt_sum := 0
	for receipt in paid_receipts:
		if not receipt is Dictionary or not Catalog.PRICES.has(receipt.get("id","")) or not receipt.get("rank") is int or not receipt.get("paid") is int: return false
		if receipt.rank < 1 or receipt.rank > MAX_LEVEL or receipt.paid <= 0: return false
		if int(receipt.rank) != int(expected_levels.get(receipt.id,0))+1: return false
		expected_levels[receipt.id]=int(receipt.rank)
		receipt_sum += int(receipt.paid)
	if inherited + receipt_sum != paid or expected_levels != saved: return false
	livery = finish
	livery_payments = paints.duplicate()
	levels = saved.duplicate(); claimed_stages.assign(claimed); receipts.assign(paid_receipts)
	legacy_levels = inherited_levels.duplicate()
	legacy_invested = inherited; legacy_keys = keys; legacy_beams.assign(beams)
	wallet_balance = money; invested = paid; earned_total = earned
	retained_caps = preserved.duplicate()
	if version==3: _retain_previous_caps()
	return true

func _retain_previous_caps() -> void:
	# Old training completion remains a permanent purchase entitlement.
	var available := available_beams()
	for id in Catalog.PRICES:
		var cap := Progression.previous_cap(id, claimed_stages, available)
		if cap>0: retained_caps[id]=maxi(int(retained_caps.get(id,0)),cap)

func _read_legacy_config(config: ConfigFile) -> bool:
	var version: Variant = config.get_value("upgrades", "version", 1)
	var saved_levels: Variant = config.get_value("upgrades", "levels", {})
	var claimed: Variant = config.get_value("upgrades", "claimed", [])
	if not version is int or version not in [1, 2] or not saved_levels is Dictionary or not claimed is Array: return false
	var caps := {}
	for item in legacy_catalog(): caps[item.id] = item.max
	for id in saved_levels:
		if not caps.has(id) or not saved_levels[id] is int or saved_levels[id] < 0 or saved_levels[id] > caps[id]: return false
	var seen := {}
	for id in claimed:
		if not id is String or id.is_empty() or seen.has(id): return false
		seen[id] = true
	if version == 1:
		# Old record-only saves also had first-clear entitlements. Recover them
		# once here; v2 wallets never derive money from stored best scores.
		for section in config.get_sections():
			if section.begins_with("stage/"):
				var score: Variant = config.get_value(section, "score", -1)
				var id := section.trim_prefix("stage/")
				if score is int and score >= 0 and not id.is_empty() and not seen.has(id):
					claimed = claimed.duplicate(); claimed.append(id); seen[id] = true
		var old_spent := 0
		for value in saved_levels.values(): old_spent += int(value)
		if old_spent > claimed.size() * 2: return false
		levels = saved_levels.duplicate(); claimed_stages.assign(claimed)
		wallet_balance = (claimed.size() * 2 - old_spent) * Economy.LEGACY_POINT_VALUE
		# Preserve the replacement value of existing upgrades on a full refund.
		invested = 0
		var installed := 0
		for item in legacy_catalog():
			for rank in range(level(item.id)):
				invested += Economy.upgrade_cost(rank, installed); installed += 1
		earned_total = wallet_balance + invested
	else:
		var money: Variant = config.get_value("upgrades", "balance", null)
		var paid: Variant = config.get_value("upgrades", "invested", null)
		var earned: Variant = config.get_value("upgrades", "earned", null)
		if not money is int or not paid is int or not earned is int: return false
		if money < 0 or paid < 0 or earned < 0 or earned > Economy.MAX_MONEY or money + paid != earned: return false
		var total_levels := 0
		for value in saved_levels.values(): total_levels += int(value)
		if (total_levels == 0 and paid != 0) or paid < total_levels * Economy.BASE_UPGRADE_COST: return false
		levels = saved_levels.duplicate(); claimed_stages.assign(claimed)
		wallet_balance = money; invested = paid; earned_total = earned
	return true


func write_config(config: ConfigFile) -> bool:
	# Only opt in to the extended ledger on a first purchase. Keep that
	# format after individual returns so future saves never downgrade it.
	var version: Variant = config.get_value("upgrades", "version", 0)
	if not version is int or version < 0 or version > 5:
		return false
	var use_paint: bool = not livery_payments.is_empty() or version == 5
	config.set_value("upgrades","version",5 if use_paint else 4)
	if use_paint:
		config.set_value("upgrades","livery",livery)
		config.set_value("upgrades","livery_payments",livery_payments.duplicate())
	var state := snapshot()
	for key in ["levels","claimed","balance","invested","earned","legacy_levels","legacy_invested","receipts","legacy_keys","legacy_beams","retained_caps"]:
		config.set_value("upgrades",key,state[key])
	return true

func describe(item: Dictionary, base_fuel := 170.0) -> String:
	var id: String = item.id
	var rank := level(id)
	var next := mini(rank + 1, MAX_LEVEL)
	var current := Catalog.units(rank)
	var upcoming := Catalog.units(next)
	var text: String = "%s\nLv%d / %d · 구매 상한 Lv%d\n\n%s" % [item.title,rank,MAX_LEVEL,rank_cap(id),item.description]
	if id.begins_with("beam_"):
		var index := int(id.split("_")[1])
		if id.ends_with("efficiency"):
			text += "\n소모 감소 %.0f%% → %.0f%%" % [current*8,upcoming*8]
		elif index < 6:
			text += "\n효과 ×%.2f → ×%.2f" % [1+.12*current,1+.12*upcoming]
		else:
			var field := field_config(index)
			text += "\n반경 %.0f → %.0fpx\n유지 %.2f → %.2f초" % [field.radius,Data.FIELDS[index].radius+10*upcoming,field.duration,Data.FIELDS[index].duration+.5*upcoming]
			if index == 6: text += "\n제동 ×%.2f → ×%.2f" % [1+.15*current,1+.15*upcoming]
			else: text += "\n잔여 중력 %.1f%% → %.1f%%" % [Data.FIELD_GRAVITY_SCALE*pow(.85,current)*100,Data.FIELD_GRAVITY_SCALE*pow(.85,upcoming)*100]
		text += "\n현재 연료 %.2f%s" % [float(Data.BEAMS[index].fuel)*beam_fuel(index)*global_fuel()," / 설치" if index >= 6 else " / 초"]
	elif id == "ship_fuel": text += "\n최대 연료 %.1f → %.1f" % [fuel_capacity(base_fuel),base_fuel*(1+.15*upcoming)]
	elif id == "ship_hull": text += "\n최대 내구도 %.0f → %.0f" % [max_hull(),Data.UFO_MAX_HULL+20*upcoming]
	elif id == "ship_efficiency": text += "\n전체 소모 감소 %.1f%% → %.1f%%" % [current*5,upcoming*5]
	elif id == "ship_speed": text += "\n진입·이탈 이동 속도 ×%.2f → ×%.2f" % [ship_speed(),1+.08*upcoming]
	if not purchase_block_reason(id).is_empty(): text += "\n\n"+purchase_block_reason(id)
	return text
