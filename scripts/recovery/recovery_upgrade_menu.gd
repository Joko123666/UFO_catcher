extends CanvasLayer

const UI := preload("res://scripts/recovery/recovery_ui_style.gd")
const Scenes := preload("res://scripts/recovery/recovery_ui_scenes.gd")
const Visuals := preload("res://scripts/recovery/recovery_upgrade_visuals.gd")
const Preview := preload("res://scripts/recovery/recovery_upgrade_preview.gd")
const Upgrades := preload("res://scripts/recovery/recovery_upgrades.gd")
const Data := preload("res://scripts/recovery/recovery_data.gd")
const Liveries := preload("res://scripts/recovery/recovery_liveries.gd")
const PAINT_TAB := 3
signal closed
signal purchase_requested(id: String)
signal refund_requested
signal livery_requested(id: String, return_paint: bool)

var ui: Control
var list: ItemList
var detail: Label
var wallet_label: Label
var heading: Label
var mission_index := 0
var transport: Dictionary = {}
var purchase_button: Button
var back_button: Button
var refund_button: Button
var status: Label
var title_label: Label
var rank_label: Label
var description: Label
var preview: Control
var category_buttons: Array[Button] = []
var category := 0
var upgrades: RefCounted
var base_fuel := 170.0
var save_blocked := false
var items: Array[Dictionary] = []
var catalog: Array[Dictionary] = []
var remembered: Dictionary = {}

func label(text: String, font_size := 24, color := UI.TEXT) -> Label:
	var node := Label.new(); node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

func setup(model: RefCounted, theme: Theme, fuel: float, blocked: bool, stage := 0) -> void:
	layer = 30
	upgrades = model; base_fuel = fuel; save_blocked = blocked
	mission_index = stage
	catalog = upgrades.maintenance_catalog(stage)
	ui = Scenes.SCREEN.instantiate(); ui.theme = theme; add_child(ui)
	var panel := Scenes.PANEL.instantiate() as PanelContainer
	panel.position = Vector2(220,70); panel.size = Vector2(1480,940); ui.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,26)
	panel.add_child(margin)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation",10); margin.add_child(box)
	var header := HBoxContainer.new(); box.add_child(header)
	heading = label("정비",38,UI.ACCENT); heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL; header.add_child(heading)
	wallet_label = label("",28,UI.ACCENT); header.add_child(wallet_label)
	box.add_child(label("Q/E 분류 · ↑↓ 선택 · ← 목록 / 구매 → · Tab 이동 · Enter 실행 · H 도움말 · Esc 뒤로",22,UI.MUTED))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation",24); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; box.add_child(row)
	var left := VBoxContainer.new(); left.custom_minimum_size.x = 548; left.add_theme_constant_override("separation",12); row.add_child(left)
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation",8); left.add_child(tabs)
	for name in ["강화","광선","기체","도색"]:
		var button := Button.new(); button.text = name; button.toggle_mode = true
		button.custom_minimum_size.y = 48; button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var index := category_buttons.size()
		button.pressed.connect(func(): set_category(index))
		tabs.add_child(button); category_buttons.append(button)
	list = ItemList.new(); list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(42,42); list.add_theme_constant_override("line_separation",8)
	list.add_theme_font_size_override("font_size",24); left.add_child(list)
	list.item_selected.connect(func(_index: int): refresh())
	var right := VBoxContainer.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right.add_theme_constant_override("separation",8); row.add_child(right)
	title_label = label("",30); right.add_child(title_label)
	preview = Preview.new(); preview.custom_minimum_size.y = 270; preview.mouse_filter = Control.MOUSE_FILTER_IGNORE; right.add_child(preview)
	rank_label = label("",23,UI.MUTED); right.add_child(rank_label)
	description = label("",23,UI.MUTED); description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; right.add_child(description)
	detail = label("",24); detail.size_flags_vertical = Control.SIZE_EXPAND_FILL; right.add_child(detail)
	status = label("",23,UI.WARNING); status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; status.custom_minimum_size.y = 32; right.add_child(status)
	purchase_button = Button.new(); purchase_button.custom_minimum_size.y = 60; right.add_child(purchase_button); UI.primary(purchase_button)
	purchase_button.pressed.connect(func():
		if items.is_empty() or purchase_button.disabled: return
		if category == PAINT_TAB: livery_requested.emit(items[selected()].id, false)
		else: purchase_requested.emit(items[selected()].id)
	)
	var footer := HBoxContainer.new(); footer.add_theme_constant_override("separation",12); right.add_child(footer)
	refund_button = Button.new(); refund_button.custom_minimum_size.y = 52
	refund_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; footer.add_child(refund_button)
	refund_button.pressed.connect(func():
		if refund_button.disabled: return
		if category == PAINT_TAB: livery_requested.emit(items[selected()].id, true)
		else: refund_requested.emit()
	)
	back_button = Button.new(); back_button.text = "임무 선택"; back_button.custom_minimum_size.y = 52
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; footer.add_child(back_button); back_button.pressed.connect(func(): closed.emit())
	var focus_style := StyleBoxFlat.new()
	focus_style.bg_color = Color.TRANSPARENT; focus_style.border_color = UI.WARNING
	focus_style.set_border_width_all(3); focus_style.set_corner_radius_all(8)
	for control in [list,purchase_button,back_button,refund_button]+category_buttons:
		control.add_theme_stylebox_override("focus",focus_style)
	set_category(0, true)

func selected() -> int:
	var indices := list.get_selected_items()
	return int(indices[0]) if not indices.is_empty() else 0

func set_category(index: int, initial := false) -> void:
	if not items.is_empty(): remembered[category] = items[selected()].id
	category = wrapi(index,0,category_buttons.size())
	items.clear(); list.clear()
	if category == PAINT_TAB:
		for id in Liveries.OPTIONS:
			items.append({"id":id})
			list.add_item(Liveries.OPTIONS[id].title, Visuals.icon(id))
		if not remembered.has(category): remembered[category] = upgrades.livery
	else:
		for item in catalog:
			if category == 1 and not item.id.begins_with("beam_"): continue
			if category == 2 and not item.id.begins_with("ship_"): continue
			items.append(item); list.add_item(item.title,Visuals.icon(item.id))
	var selection := 0
	for i in range(items.size()):
		if items[i].id == remembered.get(category,""): selection = i; break
		if initial and items[i].get("recommended",false) and not Upgrades.is_field_upgrade(items[i].id) and upgrades.purchase_cost(items[i].id)>0:
			selection = i; break
	for i in range(category_buttons.size()): category_buttons[i].set_pressed_no_signal(i == category)
	list.select(selection); list.ensure_current_is_visible(); refresh(); list.grab_focus()

func comparison(id: String, next: RefCounted) -> String:
	if id == "ship_fuel": return "최대 연료  %.1f → %.1f" % [upgrades.fuel_capacity(base_fuel),next.fuel_capacity(base_fuel)]
	if id == "ship_hull": return "최대 내구도  %.0f → %.0f" % [upgrades.max_hull(),next.max_hull()]
	if id == "ship_efficiency": return "전체 소모 감소  %.1f%% → %.1f%%" % [(1-upgrades.global_fuel())*100,(1-next.global_fuel())*100]
	if id == "ship_speed": return "진입·이탈 이동 속도  ×%.2f → ×%.2f" % [upgrades.ship_speed(),next.ship_speed()]
	var beam := int(id.split("_")[1])
	var cost_before: float = Data.BEAMS[beam].fuel*upgrades.beam_fuel(beam)*upgrades.global_fuel()
	var cost_after: float = Data.BEAMS[beam].fuel*next.beam_fuel(beam)*next.global_fuel()
	var fuel := "연료/설치" if beam >= 6 else "연료/초 · 표준 출력"
	var cost_line := "%s  %.2f → %.2f" % [fuel,cost_before,cost_after]
	if id.ends_with("efficiency"): return "장비 소모 감소  %.0f%% → %.0f%%\n%s" % [(1-upgrades.beam_fuel(beam))*100,(1-next.beam_fuel(beam))*100,cost_line]
	if beam < 6: return "효과  ×%.2f → ×%.2f\n%s" % [upgrades.effect(beam),next.effect(beam),cost_line]
	var a: Dictionary = upgrades.field_config(beam); var b: Dictionary = next.field_config(beam)
	var strength := "제동  ×%.2f → ×%.2f" % [a.slow_multiplier,b.slow_multiplier] if beam == 6 else "잔여 중력  %.1f%% → %.1f%%" % [a.gravity_scale*100,b.gravity_scale*100]
	return "반경  %.0f → %.0fpx\n유지  %.2f → %.2f초\n%s\n%s" % [a.radius,b.radius,a.duration,b.duration,strength,cost_line]

func _find_transport() -> void:
	var options: Array = transport.needed
	if options.is_empty(): return
	var affordable := options.filter(func(id): return upgrades.purchase_cost(id) <= upgrades.balance())
	if not affordable.is_empty(): options = affordable
	var current := options.find(items[selected()].id) if category == 0 else -1
	var destination: String = options[(current+1) % options.size()]
	if category != 0: set_category(0)
	for i in items.size():
		if items[i].id == destination:
			list.select(i)
			list.ensure_current_is_visible()
			list.grab_focus()
			refresh()
			return

func _budget_warning(id: String, price: int) -> String:
	if price <= 0: return ""
	var remaining: int = upgrades.balance() - price
	if remaining < 0:
		for payment in upgrades.livery_payments.values():
			remaining += int(payment)
		return "잔액 부족 · 도색 반환으로 충당 가능" if remaining >= 0 else "잔액 부족"
	if transport.needed.has(id) or remaining >= transport.cost: return ""
	return "구매 후 운반 강화 비용 %d 부족" % (transport.cost - remaining)

func _refresh_liveries(message: String) -> void:
	for i in items.size():
		var key: String = items[i].id
		var finish: Dictionary = Liveries.OPTIONS[key]
		var suffix := "착용" if key == upgrades.livery else "보유"
		if not upgrades.livery_unlocked(key): suffix = "임무 %d 완료" % finish.mission
		elif key != Liveries.STANDARD and not upgrades.livery_payments.has(key): suffix = "%d" % finish.cost
		list.set_item_text(i, "%s    %s" % [finish.title,suffix])
		list.set_item_custom_fg_color(i, UI.ACCENT if key == upgrades.livery else (UI.TEXT if upgrades.livery_unlocked(key) else UI.MUTED))
	var id: String = items[selected()].id
	var selected_paint: Dictionary = Liveries.OPTIONS[id]
	var paid: int = upgrades.livery_payments.get(id,0)
	var price: int = 0 if paid > 0 else selected_paint.cost
	var unlocked: bool = upgrades.livery_unlocked(id)
	var equipped: bool = id == upgrades.livery
	title_label.text = selected_paint.title
	preview.configure(upgrades,id)
	rank_label.text = "선체 색상 · 추진광"
	description.text = "성능 변화 없음 · 도색별 전액 반환"
	detail.text = "구매 후 잔액  %d 우주달러" % (upgrades.balance()-price) if unlocked and price>0 and upgrades.balance()>=price else ""
	purchase_button.text = "구매 및 적용 · %d 우주달러" % price if price else "적용"
	if equipped: purchase_button.text = "적용 중"
	elif not unlocked: purchase_button.text = "임무 %d 완료 후 구매" % selected_paint.mission
	purchase_button.disabled = save_blocked or not unlocked or equipped or upgrades.balance() < price
	refund_button.text = "도색 반환 · +%d" % paid if paid > 0 else "도색 반환"
	refund_button.disabled = save_blocked or paid <= 0
	status.text = message
	if save_blocked: status.text = "저장 상태 확인 필요"
	elif message.is_empty() and unlocked:
		status.text = "반환 시 표준 은색 적용" if paid > 0 and equipped else _budget_warning(id, price)

func refresh(message := "") -> void:
	var purchase_focused := purchase_button.has_focus()
	var refund_focused := refund_button.has_focus()
	wallet_label.text = "%d 우주달러" % upgrades.balance()
	transport = upgrades.transport_plan(mission_index)
	heading.text = "정비"
	if transport.cost > 0:
		heading.text += "    임무 %d 운반 권장 %d   ·   F 찾기" % [mission_index+1,transport.cost]
	if category == PAINT_TAB:
		_refresh_liveries(message)
		if (purchase_focused and purchase_button.disabled) or (refund_focused and refund_button.disabled): list.grab_focus()
		return
	refund_button.text = "강화 초기화 · 전액 반환"
	for index in range(items.size()):
		var item: Dictionary = items[index]
		var prefix := ""
		if upgrades.level(item.id) < int(item.get("target_rank",0)) and upgrades.purchase_cost(item.id)>0: prefix = "운반 · "
		elif upgrades.level(item.id) < int(item.get("reserve_rank",0)) and upgrades.purchase_cost(item.id)>0: prefix = "여유 · "
		elif item.get("optional",false) and upgrades.purchase_cost(item.id)>0: prefix = "선택 · "
		list.set_item_text(index,"%s%s    %d/%d" % [prefix,item.title,upgrades.level(item.id),item.max])
		list.set_item_custom_fg_color(index,UI.MUTED if upgrades.purchase_cost(item.id)==0 else UI.TEXT)
	var item: Dictionary = items[selected()]
	var price: int = upgrades.purchase_cost(item.id)
	var next := Upgrades.new(); next.restore(upgrades.snapshot())
	if price > 0: next.levels[item.id] = upgrades.level(item.id)+1
	title_label.text = item.title
	rank_label.text = "단계 %d/%d · 구매 상한 %d" % [upgrades.level(item.id),item.max,upgrades.rank_cap(item.id)]
	if int(item.get("target_rank",0)) > 0: rank_label.text += " · 운반 권장 %d" % item.target_rank
	if int(item.get("reserve_rank",0)) > 0: rank_label.text += " · 여유 선택 %d" % item.reserve_rank
	description.text = item.description
	detail.text = comparison(item.id,next)
	preview.configure(upgrades,item.id)
	purchase_button.text = upgrades.purchase_block_reason(item.id) if price == 0 else "구매 · %d 우주달러" % price
	purchase_button.disabled = save_blocked or price == 0 or upgrades.balance() < price
	refund_button.disabled = save_blocked or upgrades.invested <= 0
	status.text = "저장 상태 확인 필요" if save_blocked else message
	if status.text.is_empty(): status.text = _budget_warning(item.id,price)
	if status.text.is_empty():
		status.text = "다음 임무부터 적용"
		if upgrades.level(item.id)<int(item.get("reserve_rank",0)) and upgrades.level(item.id)>=int(item.get("target_rank",0)): status.text = "여유 강화 · 선택 구매"
		elif item.get("target_rank",0)>0 and upgrades.level(item.id)>=int(item.target_rank): status.text = "운반 권장 충족 · 추가 강화는 선택"
	if (purchase_focused and purchase_button.disabled) or (refund_focused and refund_button.disabled): list.grab_focus()

func handle_key(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE: closed.emit(); return true
	if event.keycode == KEY_F:
		if not event.echo: _find_transport()
		return true
	if event.keycode in [KEY_Q,KEY_E]:
		set_category(category+(-1 if event.keycode == KEY_Q else 1)); return true
	if event.keycode == KEY_TAB:
		var order: Array = [list,purchase_button,back_button,refund_button]+category_buttons
		order = order.filter(func(control):return control.is_visible_in_tree() and not (control is BaseButton and control.disabled))
		var current := order.find(get_viewport().gui_get_focus_owner())
		order[wrapi(current+(-1 if event.shift_pressed else 1),0,order.size())].grab_focus()
		return true
	if event.keycode == KEY_LEFT:
		list.grab_focus(); return true
	# Handle single rows alongside page navigation. In 4.8 the native list
	# can miss a short press released before the next frame.
	if list.has_focus() and event.keycode in [KEY_UP,KEY_DOWN]:
		var row := clampi(selected() + (-1 if event.keycode == KEY_UP else 1),0,items.size()-1)
		if row != selected():
			list.select(row)
			list.ensure_current_is_visible()
			refresh()
		return true
	if list.has_focus() and event.keycode in [KEY_HOME,KEY_END,KEY_PAGEUP,KEY_PAGEDOWN]:
		var row_height := maxf(1.0,list.get_item_rect(1).position.y-list.get_item_rect(0).position.y)
		var page := maxi(1,int(list.size.y/row_height))
		var index := 0 if event.keycode == KEY_HOME else items.size()-1
		if event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]: index = clampi(selected()+(-page if event.keycode == KEY_PAGEUP else page),0,items.size()-1)
		list.select(index); list.ensure_current_is_visible(); refresh(); return true
	if list.has_focus() and event.keycode in [KEY_RIGHT,KEY_ENTER,KEY_KP_ENTER]:
		if not purchase_button.disabled: purchase_button.grab_focus()
		return true
	return false
