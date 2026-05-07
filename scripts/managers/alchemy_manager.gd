extends Control
class_name AlchemyManager

var recipes = [
	{"name": "回元丹", "materials": {"月兰花瓣": 2}, "yuan_cost": 5, "effect": "restore_yuan", "value": 30},
	{"name": "爆破蛊", "materials": {"白骨碎片": 1}, "yuan_cost": 10, "effect": "damage_enemy", "value": 25},
	{"name": "白骨投枪", "materials": {"白骨碎片": 3}, "yuan_cost": 15, "effect": "damage_enemy", "value": 35},
	{"name": "回春散", "materials": {"月兰花瓣": 3}, "yuan_cost": 8, "effect": "heal_hp", "value": 25},
	{"name": "骨枪蛊(二转)", "materials": {"白骨碎片": 5, "火人蛊残骸": 1}, "yuan_cost": 30, "type": "gu"},
	{"name": "人兽葬生蛊", "materials": {"古月秘卷碎片": 1, "白骨碎片": 3, "野猪肉": 2}, "yuan_cost": 50, "type": "breakthrough"},
]

var selected_recipe: int = -1

func _ready():
	$BackBtn.pressed.connect(func(): SceneManager.go_back())
	$CraftBtn.pressed.connect(_on_craft)
	_refresh_ui()

func _refresh_ui():
	var list = $RecipeList
	for child in list.get_children():
		child.queue_free()

	for i in range(recipes.size()):
		var recipe = recipes[i]
		var hbox = HBoxContainer.new()
		var label = Label.new()
		var mats = ""
		for mat in recipe["materials"]:
			mats += "%s×%d " % [mat, recipe["materials"][mat]]
		label.text = "%s：%s+ 元石×%d" % [recipe["name"], mats, recipe["yuan_cost"]]
		var select_btn = Button.new()
		select_btn.text = "选择"
		select_btn.pressed.connect(_on_select_recipe.bind(i))
		hbox.add_child(label)
		hbox.add_child(select_btn)
		list.add_child(hbox)

	_update_material_check()
	_refresh_battle_items()

func _on_select_recipe(index: int):
	selected_recipe = index
	_update_material_check()

func _update_material_check():
	if selected_recipe < 0:
		$MaterialCheck.text = "请先选择一个配方。"
		return

	var recipe = recipes[selected_recipe]
	var lines = []
	var can_craft = true
	for mat in recipe["materials"]:
		var need = recipe["materials"][mat]
		var have = Global.count_material(mat)
		lines.append("%s：%d/%d" % [mat, have, need])
		if have < need:
			can_craft = false
	lines.append("元石：%d/%d" % [Global.yuan_stone, recipe["yuan_cost"]])
	if Global.yuan_stone < recipe["yuan_cost"]:
		can_craft = false
	$MaterialCheck.text = " | ".join(lines)
	$CraftBtn.disabled = not can_craft

func _on_craft():
	if selected_recipe < 0:
		return

	var recipe = recipes[selected_recipe]
	for mat in recipe["materials"]:
		var need = recipe["materials"][mat]
		if not Global.has_material(mat, need):
			$CraftLog.append_text("材料不足！需要 %s×%d\n" % [mat, need])
			return
		Global.remove_item(mat, need)

	Global.yuan_stone -= recipe["yuan_cost"]

	if recipe.get("type") == "gu":
		var gu = GuData.new()
		gu.gu_name = "骨枪蛊"
		gu.rank = 2
		gu.skill_name = "骨枪投掷"
		gu.skill_desc = "以白骨炼制的攻击蛊虫"
		gu.yuan_cost = 12
		gu.base_damage = 28
		gu.hunger_days_max = 7
		gu.hunger_days_current = 0
		gu.food_type = "月兰花瓣"
		Global.player_gu_list.append(gu)
		$CraftLog.append_text("炼制成功！获得 %s！\n" % gu.gu_name)
	elif recipe.get("type") == "breakthrough":
		var item = ItemData.new()
		item.item_name = recipe["name"]
		item.item_type = "breakthrough"
		item.quantity = 1
		item.sell_price = 80
		item.description = "古代魔道教主所创禁术——吞服后可助二转蛊师强行突破至三转，跳过光膜。但资质将永久下降。"
		Global.add_item(item)
		$CraftLog.append_text("炼制成功！获得 %s！\n" % item.item_name)
		$CraftLog.append_text("此蛊可助二转蛊师强行突破至三转，但资质会受损……\n")
	else:
		var item = BattleItemData.new()
		item.item_name = recipe["name"]
		item.effect_type = recipe["effect"]
		item.effect_value = recipe["value"]
		item.item_desc = "炼制而成的消耗品"
		Global.add_battle_item(item)

		for i in range(Global.quick_slots.size()):
			if Global.quick_slots[i] == null:
				Global.quick_slots[i] = item
				break

		$CraftLog.append_text("炼制成功！获得 %s！\n" % item.item_name)
	_refresh_ui()

func _refresh_battle_items():
	var container = $BattleItemList
	for child in container.get_children():
		child.queue_free()

	for i in range(Global.battle_items.size()):
		var item = Global.battle_items[i]
		var hbox = HBoxContainer.new()
		var label = Label.new()
		label.text = "%s (%s+%.0f)" % [item.item_name, item.effect_type, item.effect_value]
		var qs_label = Label.new()
		var in_slot = -1
		for s in range(Global.quick_slots.size()):
			if Global.quick_slots[s] == item:
				in_slot = s
				break
		if in_slot >= 0:
			qs_label.text = "快捷栏%d" % (in_slot + 1)
		else:
			qs_label.text = "未装备"

		var equip_btn = Button.new()
		equip_btn.text = "装填到快捷栏"
		equip_btn.pressed.connect(_on_equip_battle_item.bind(i))

		hbox.add_child(label)
		hbox.add_child(qs_label)
		hbox.add_child(equip_btn)
		container.add_child(hbox)

func _on_equip_battle_item(index: int):
	var item = Global.battle_items[index]
	for i in range(Global.quick_slots.size()):
		if Global.quick_slots[i] == null:
			Global.quick_slots[i] = item
			$CraftLog.append_text("%s 已装填到快捷栏%d。\n" % [item.item_name, i + 1])
			_refresh_ui()
			return
	$CraftLog.append_text("快捷栏已满！请先清空一个栏位。\n")
