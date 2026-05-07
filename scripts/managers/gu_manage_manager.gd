extends Control
class_name GuManageManager

var selected_combine_slot1: int = -1
var selected_combine_slot2: int = -1
var selected_item_index: int = -1

func _ready():
	$BackBtn.pressed.connect(func(): SceneManager.go_back())
	$CombinePanel/CombineBtn.pressed.connect(_on_combine)
	Global.gu_died.connect(_on_gu_died)
	Global.gu_escaped.connect(_on_gu_escaped)
	$DestinyPanel/DestinyBtn.pressed.connect(_on_destiny_awaken)

	$BattleItemConfig/QuickSlotsPanel/QSlot1.pressed.connect(func(): _on_qslot_pressed(0))
	$BattleItemConfig/QuickSlotsPanel/QSlot2.pressed.connect(func(): _on_qslot_pressed(1))
	$BattleItemConfig/QuickSlotsPanel/QSlot3.pressed.connect(func(): _on_qslot_pressed(2))

	if Global.player_data and Global.player_data.rank >= 6:
		if not has_node("GrottoBtn"):
			var grotto_btn = Button.new()
			grotto_btn.name = "GrottoBtn"
			grotto_btn.text = "洞天福地"
			grotto_btn.pressed.connect(func(): SceneManager.open_grotto())
			add_child(grotto_btn)
			grotto_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			grotto_btn.position = Vector2(800, 10)

	_refresh_ui()

func _refresh_ui():
	var owned_list = $LeftPanel/OwnedGuList
	for child in owned_list.get_children():
		child.queue_free()

	for i in range(Global.player_gu_list.size()):
		var gu = Global.player_gu_list[i]
		var hbox = HBoxContainer.new()

		var icon = ColorRect.new()
		icon.custom_minimum_size = Vector2(16, 16)
		match gu.get_hunger_state():
			"饱足": icon.color = Color.GREEN
			"饥饿": icon.color = Color.YELLOW
			"虚弱": icon.color = Color.ORANGE
			"濒死": icon.color = Color.RED

		var label = Label.new()
		var hiber = "（沉眠）" if gu.is_hibernating else ""
		var dest = "【本命】" if gu.is_destiny_gu else ""
		var eq = "[已装备]" if gu.is_equipped else ""
		label.text = "%s%s%s %d转 %s(%d/%d天)" % [dest, eq, gu.gu_name, gu.rank, gu.get_hunger_state(), gu.hunger_days_current, gu.hunger_days_max]

		var feed_btn = Button.new()
		feed_btn.text = "喂养"
		feed_btn.disabled = gu.is_hibernating or gu.get_hunger_state() == "饱足"
		feed_btn.pressed.connect(_on_feed_gu.bind(i))

		var equip_btn = Button.new()
		equip_btn.text = "卸下" if gu.is_equipped else "装填"
		equip_btn.disabled = gu.is_hibernating
		equip_btn.pressed.connect(_on_toggle_equip.bind(i))

		var hibernate_btn = Button.new()
		hibernate_btn.text = "唤醒" if gu.is_hibernating else "沉眠"
		hibernate_btn.pressed.connect(_on_toggle_hibernate.bind(i))

		var select_btn = Button.new()
		select_btn.text = "选择合炼"
		select_btn.pressed.connect(_on_select_combine.bind(i))

		hbox.add_child(icon)
		hbox.add_child(label)
		hbox.add_child(feed_btn)
		hbox.add_child(equip_btn)
		hbox.add_child(hibernate_btn)
		hbox.add_child(select_btn)
		owned_list.add_child(hbox)

	_refresh_equip_slots()
	_refresh_food_inventory()
	_refresh_combine_panel()
	_refresh_destiny_panel()
	_refresh_battle_item_config()

func _refresh_equip_slots():
	var slots = [$RightPanel/Slot1, $RightPanel/Slot2, $RightPanel/Slot3,
	             $RightPanel/Slot4, $RightPanel/Slot5]
	for i in range(slots.size()):
		var slot = slots[i]
		for conn in slot.get_node("RemoveBtn").pressed.get_connections():
			slot.get_node("RemoveBtn").pressed.disconnect(conn.callable)

		var gu_in_slot = null
		for gu in Global.player_gu_list:
			if gu.slot_index == i and gu.is_equipped:
				gu_in_slot = gu
				break
		if gu_in_slot:
			slot.get_node("GuNameLabel").text = "%s %d转" % [gu_in_slot.gu_name, gu_in_slot.rank]
			slot.get_node("RemoveBtn").visible = true
			slot.get_node("RemoveBtn").pressed.connect(_on_unequip_slot.bind(i))
		else:
			slot.get_node("GuNameLabel").text = "— 空 —"
			slot.get_node("RemoveBtn").visible = false

func _refresh_battle_item_config():
	var container = $BattleItemConfig/ItemContainer
	for child in container.get_children():
		child.queue_free()

	selected_item_index = -1

	for i in range(Global.battle_items.size()):
		var item = Global.battle_items[i]
		var btn = Button.new()
		var slot_info = ""
		for s in range(3):
			if Global.quick_slots[s] == item:
				slot_info = " [已装备于快捷栏%d]" % (s + 1)
				break
		btn.text = "%s（%s）%s" % [item.item_name, item.item_desc, slot_info]
		btn.pressed.connect(_on_select_item.bind(i))
		container.add_child(btn)

	if Global.battle_items.size() == 0:
		var label = Label.new()
		label.text = "（无战斗物品）"
		container.add_child(label)

	_refresh_qslot_buttons()

func _refresh_qslot_buttons():
	for i in range(3):
		var btn = $BattleItemConfig/QuickSlotsPanel.get_node("QSlot%d" % (i + 1))
		if Global.quick_slots[i] != null:
			btn.text = "快捷栏%d: %s" % [(i + 1), Global.quick_slots[i].item_name]
		else:
			btn.text = "快捷栏%d（空）" % (i + 1)

func _on_select_item(index: int):
	selected_item_index = index
	var item = Global.battle_items[index]
	$BattleItemConfig/ItemConfigLog.text = "已选择 %s，点击快捷栏装备。" % item.item_name

func _on_qslot_pressed(slot: int):
	if selected_item_index < 0 or selected_item_index >= Global.battle_items.size():
		$BattleItemConfig/ItemConfigLog.text = "请先在左侧选择物品。"
		return

	var item = Global.battle_items[selected_item_index]
	Global.quick_slots[slot] = item
	$BattleItemConfig/ItemConfigLog.text = "%s 已装备到快捷栏%d。" % [item.item_name, slot + 1]
	_refresh_qslot_buttons()

func _on_toggle_equip(gu_index: int):
	var gu = Global.player_gu_list[gu_index]
	if gu.is_equipped:
		gu.is_equipped = false
		gu.slot_index = -1
		_refresh_ui()
		return

	if gu.is_hibernating:
		$CautionLabel.text = "沉眠中的蛊虫无法装备！"
		return

	for i in range(5):
		var occupied = false
		for other in Global.player_gu_list:
			if other.slot_index == i and other.is_equipped:
				occupied = true
				break
		if not occupied:
			gu.is_equipped = true
			gu.slot_index = i
			$CautionLabel.text = "%s 已装备到槽位%d。" % [gu.gu_name, i + 1]
			_refresh_ui()
			return
	$CautionLabel.text = "战斗槽位已满（最多5只），请先卸下。"

func _on_unequip_slot(slot: int):
	for gu in Global.player_gu_list:
		if gu.slot_index == slot and gu.is_equipped:
			gu.is_equipped = false
			gu.slot_index = -1
			break
	_refresh_ui()

func _on_feed_gu(gu_index: int):
	var gu = Global.player_gu_list[gu_index]
	var food_found = false
	for item in Global.inventory:
		if item.item_type == "consumable" and item.item_name == gu.food_type:
			Global.remove_item(item.item_name, 1)
			gu.feed()
			food_found = true
			$CautionLabel.text = ""
			break
	if not food_found:
		$CautionLabel.text = "没有 %s！请从商队购买或在探索中收集。" % gu.food_type
	_refresh_ui()

func _on_toggle_hibernate(gu_index: int):
	var gu = Global.player_gu_list[gu_index]
	if gu.is_destiny_gu:
		$CautionLabel.text = "本命蛊与蛊师性命相连，不可随意沉眠！"
		return
	gu.is_hibernating = !gu.is_hibernating
	if gu.is_hibernating and gu.is_equipped:
		gu.is_equipped = false
		gu.slot_index = -1
		$CautionLabel.text = "%s 已沉眠，自动卸下装备。" % gu.gu_name
	_refresh_ui()

func _on_select_combine(gu_index: int):
	if selected_combine_slot1 < 0:
		selected_combine_slot1 = gu_index
		$CombinePanel/CombineResult.text = "已选择蛊虫1：%s，请选择蛊虫2。" % Global.player_gu_list[gu_index].gu_name
	elif selected_combine_slot2 < 0:
		if gu_index == selected_combine_slot1:
			$CombinePanel/CombineResult.text = "不能选择同一只蛊虫。"
			return
		selected_combine_slot2 = gu_index
		$CombinePanel/CombineResult.text = "已选择蛊虫2：%s，可以合炼了。" % Global.player_gu_list[gu_index].gu_name
	else:
		selected_combine_slot1 = gu_index
		selected_combine_slot2 = -1
		$CombinePanel/CombineResult.text = "已选择蛊虫1：%s，请选择蛊虫2。" % Global.player_gu_list[gu_index].gu_name

func _on_combine():
	if selected_combine_slot1 < 0 or selected_combine_slot2 < 0:
		$CombinePanel/CombineResult.text = "请选择两只蛊虫。"
		return
	if Global.yuan_stone < 30:
		$CombinePanel/CombineResult.text = "元石不足！合炼需要30元石。"
		return

	var gu1 = Global.player_gu_list[selected_combine_slot1]
	var gu2 = Global.player_gu_list[selected_combine_slot2]

	if gu1.is_destiny_gu or gu2.is_destiny_gu:
		$CombinePanel/CombineResult.text = "本命蛊不可作为合炼材料！"
		return

	var rank_diff = abs(gu1.rank - gu2.rank)
	var success_rate = clamp(0.7 - rank_diff * 0.1, 0.1, 0.9)

	Global.yuan_stone -= 30

	if randf() < success_rate:
		var new_rank = min(max(gu1.rank, gu2.rank) + 1, 5)
		var new_gu = GuData.new()
		new_gu.gu_name = "合炼蛊(%d转)" % new_rank
		new_gu.rank = new_rank
		new_gu.skill_name = "合炼之力"
		new_gu.skill_desc = "由%s与%s合炼而成" % [gu1.gu_name, gu2.gu_name]
		new_gu.yuan_cost = 10 + new_rank * 5
		new_gu.base_damage = 15 + new_rank * 10
		new_gu.hunger_days_max = 7
		new_gu.hunger_days_current = 0
		new_gu.food_type = "月兰花瓣"
		Global.player_gu_list.append(new_gu)
		$CombinePanel/CombineResult.text = "合炼成功！获得 %s！" % new_gu.gu_name
	else:
		var lost = Global.player_gu_list[selected_combine_slot1]
		Global.player_gu_list.remove_at(selected_combine_slot1)
		if Global.player_data:
			Global.player_data.consume_lifespan(1)
			$CombinePanel/CombineResult.text = "合炼失败！损失了 %s，反噬消耗1年寿元。" % lost.gu_name
		else:
			$CombinePanel/CombineResult.text = "合炼失败！损失了 %s……" % lost.gu_name

	selected_combine_slot1 = -1
	selected_combine_slot2 = -1
	_refresh_ui()

func _refresh_food_inventory():
	var container = $FoodContainer
	for child in container.get_children():
		child.queue_free()

	var has_food = false
	for item in Global.inventory:
		if item.item_type == "consumable":
			has_food = true
			var label = Label.new()
			label.text = "%s ×%d" % [item.item_name, item.quantity]
			container.add_child(label)

	if not has_food:
		var label = Label.new()
		label.text = "（无食料库存）"
		container.add_child(label)

func _refresh_combine_panel():
	$CombinePanel/CombineCost.text = "花费：30元石（当前：%d）" % Global.yuan_stone

func _refresh_destiny_panel():
	var has_destiny = false
	for gu in Global.player_gu_list:
		if gu.is_destiny_gu:
			has_destiny = true
			var bonus_text = "伤害×%.1f" % gu.destiny_bonus
			$DestinyPanel/DestinyLabel.text = "本命蛊：%s (%d转) %s | 永不死亡，随境界成长，重生时保留" % [gu.gu_name, gu.rank, bonus_text]
			break
	if not has_destiny:
		$DestinyPanel/DestinyLabel.text = "本命蛊：未觉醒"
	$DestinyPanel/DestinyBtn.visible = not has_destiny

func _on_destiny_awaken():
	var player = Global.player_data
	if player == null:
		$CautionLabel.text = "角色数据异常，无法觉醒本命蛊。"
		return
	if player.rank == 1 and player.rank_stage == 3:
		# destiny gu awakening handled below
	elif player.rank >= 2:
		# destiny gu awakening handled below
	else:
		$CautionLabel.text = "需要达到一转巅峰（初阶→中阶→高阶→巅峰）才能觉醒本命蛊。"
		return

	for gu in Global.player_gu_list:
		if gu.gu_name == "春秋蝉" and gu.is_destiny_gu:
			$CautionLabel.text = "春秋蝉已是你的本命仙蛊，与你的灵魂绑定。"
			return

	var equipped_gu = []
	for gu in Global.player_gu_list:
		if gu.is_equipped and not gu.is_destiny_gu:
			equipped_gu.append(gu)
	if equipped_gu.size() == 0:
		$CautionLabel.text = "请先在右侧装备至少一只蛊虫。"
		return

	var best_gu = equipped_gu[0]
	for gu in equipped_gu:
		if gu.rank > best_gu.rank:
			best_gu = gu

	best_gu.is_destiny_gu = true
	best_gu.destiny_bonus = 1.15 + best_gu.rank * 0.05
	$CautionLabel.text = "%s 觉醒为本命蛊！与你的性命绑定——此蛊不会因饥饿死亡，随你境界成长而变强，重生时也会随你一同归来。" % best_gu.gu_name
	_refresh_ui()

func _on_gu_died(gu_name: String):
	$CautionLabel.text = "%s 因饥饿过度而死亡……" % gu_name
	_refresh_ui()

func _on_gu_escaped(gu_name: String):
	$CautionLabel.text = "%s 濒死难耐，叛逃离开了……" % gu_name
	_refresh_ui()
