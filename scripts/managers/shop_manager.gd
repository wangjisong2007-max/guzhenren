extends Control
class_name ShopManager

@onready var yuan_label = $YuanStoneLabel
@onready var txn_log = $TransactionLog
@onready var leave_btn = $LeaveBtn

var shop_items = [
	{"name": "月光蛊", "price": 30, "type": "gu", "desc": "散发月光的照明蛊虫，可精炼为月芒蛊。月华微光可作弱攻击。"},
	{"name": "酒虫", "price": 500, "type": "gu", "desc": "精炼真元的稀有蛊虫，市价极高。"},
	{"name": "白豕蛊", "price": 400, "type": "gu", "desc": "猛力冲撞的力量蛊虫，天蓬蛊进化链起点（白豕→白玉→天蓬）。"},
	{"name": "铜皮蛊", "price": 80, "type": "gu", "desc": "二转防御蛊虫。"},
	{"name": "青丝蛊", "price": 30, "type": "gu", "desc": "一转基础防御蛊虫。"},
	{"name": "月兰花瓣", "price": 3, "type": "consumable", "desc": "月光蛊食料。"},
	{"name": "青竹酒", "price": 5, "type": "consumable", "desc": "酒虫食料。"},
	{"name": "野猪肉", "price": 4, "type": "consumable", "desc": "白豕蛊食料。"},
	{"name": "回元丹", "price": 10, "type": "battle_item", "effect": "restore_yuan", "value": 30, "desc": "恢复30真元"},
	{"name": "回春散", "price": 12, "type": "battle_item", "effect": "heal_hp", "value": 25, "desc": "恢复25气血"},
	{"name": "爆破蛊", "price": 15, "type": "battle_item", "effect": "damage_enemy", "value": 25, "desc": "对敌人造成25伤害"},
]

var gamble_stones = [
	{"name": "普通元石切片", "cost": 10, "rare_chance": 0.1, "pool": ["月光蛊", "青丝蛊"]},
	{"name": "中等元石切片", "cost": 30, "rare_chance": 0.2, "pool": ["酒虫", "铜皮蛊"]},
	{"name": "极品元石切片", "cost": 60, "rare_chance": 0.3, "pool": ["天蓬蛊", "白豕蛊"]},
]

func _ready():
	leave_btn.pressed.connect(_on_leave_pressed)
	$GambleBtn.pressed.connect(_on_gamble_toggle)
	$GamblePanel/CloseGambleBtn.pressed.connect(_on_gamble_toggle)
	_refresh_ui()
	_add_log("贾富：欢迎来到商队，随便看看。")

func _refresh_ui():
	yuan_label.text = "元石：%d" % Global.yuan_stone
	_refresh_shop_items()
	_refresh_inventory()

func _refresh_shop_items():
	var container = $ShopItemContainer
	for child in container.get_children():
		child.queue_free()

	for i in range(shop_items.size()):
		var item = shop_items[i]
		var hbox = HBoxContainer.new()
		var name_label = Label.new()
		name_label.text = item["name"]
		var price_label = Label.new()
		price_label.text = "%d元石" % item["price"]
		var btn = Button.new()
		btn.text = "购买"
		btn.disabled = Global.yuan_stone < item["price"]
		btn.pressed.connect(_on_buy_pressed.bind(i))
		hbox.add_child(name_label)
		hbox.add_child(price_label)
		hbox.add_child(btn)
		container.add_child(hbox)

func _on_buy_pressed(index: int):
	var item = shop_items[index]
	if Global.yuan_stone < item["price"]:
		_add_log("元石不足！")
		return

	var discount = Global.get_faction_discount("商队")
	if Global.faction_reputation.get("古月山寨", 0) >= 60:
		discount += 0.1
	var actual_price = int(item["price"] * (1.0 - discount))
	if Global.is_item_locked("商队", item["type"]) and Global.is_item_locked("古月山寨", item["type"]):
		_add_log("势力对你极度不满，无法购买此类物品！")
		return
	Global.yuan_stone -= actual_price

	if item["type"] == "gu":
		var gu = GuData.new()
		gu.gu_name = item["name"]
		gu.skill_name = _get_gu_skill(item["name"])
		gu.skill_desc = item["desc"]
		gu.yuan_cost = 15 if item["name"] == "白豕蛊" else (5 if item["name"] == "月光蛊" else 5)
		gu.base_damage = _get_gu_damage(item["name"])
		gu.hunger_days_max = 7
		gu.hunger_days_current = 0
		match item["name"]:
			"月光蛊": gu.food_type = "月兰花瓣"
			"酒虫":
				gu.food_type = "青竹酒"
				gu.rank = 1
			"白豕蛊": gu.food_type = "野猪肉"
			"铜皮蛊":
				gu.food_type = "月兰花瓣"
				gu.rank = 2
				gu.is_defense_gu = true
				gu.shield_amount = 25
				gu.shield_duration = 2
			"青丝蛊":
				gu.food_type = "月兰花瓣"
				gu.is_defense_gu = true
				gu.shield_amount = 15
				gu.shield_duration = 2
		Global.player_gu_list.append(gu)
	elif item["type"] == "battle_item":
		var battle_item = BattleItemData.new()
		battle_item.item_name = item["name"]
		battle_item.effect_type = item["effect"]
		battle_item.effect_value = item["value"]
		battle_item.item_desc = item["desc"]
		Global.add_battle_item(battle_item)
		for i in range(Global.quick_slots.size()):
			if Global.quick_slots[i] == null:
				Global.quick_slots[i] = battle_item
				break
	else:
		var mat = ItemData.new()
		mat.item_name = item["name"]
		mat.item_type = item["type"]
		mat.quantity = 1
		mat.description = item["desc"]
		Global.add_item(mat)

	if discount > 0:
		_add_log("购买了 %s，花费 %d 元石（原价%d，折扣%.0f%%）。" % [item["name"], actual_price, item["price"], discount * 100])
	else:
		_add_log("购买了 %s，花费 %d 元石。" % [item["name"], actual_price])
	_refresh_ui()

func _on_gamble_toggle():
	$GamblePanel.visible = !$GamblePanel.visible
	if $GamblePanel.visible:
		_refresh_gamble_list()

func _refresh_gamble_list():
	var container = $GamblePanel/GambleList
	for child in container.get_children():
		child.queue_free()

	for i in range(gamble_stones.size()):
		var stone = gamble_stones[i]
		var hbox = HBoxContainer.new()
		var name_label = Label.new()
		name_label.text = "%s（%d元石，%.0f%%出蛊率）" % [stone["name"], stone["cost"], stone["rare_chance"] * 100]
		var btn = Button.new()
		btn.text = "切石"
		btn.disabled = Global.yuan_stone < stone["cost"]
		btn.pressed.connect(_on_gamble_stone.bind(i))
		hbox.add_child(name_label)
		hbox.add_child(btn)
		container.add_child(hbox)

func _on_gamble_stone(index: int):
	var stone = gamble_stones[index]
	if Global.yuan_stone < stone["cost"]:
		_add_log("元石不足！")
		return
	Global.yuan_stone -= stone["cost"]

	if randf() < stone["rare_chance"]:
		var gu_name = stone["pool"][randi() % stone["pool"].size()]
		var gu = GuData.new()
		gu.gu_name = gu_name
		gu.skill_name = _get_gu_skill(gu_name)
		gu.skill_desc = _get_gamble_gu_desc(gu_name)
		gu.yuan_cost = 12
		gu.base_damage = _get_gu_damage(gu_name)
		gu.hunger_days_max = 7
		gu.hunger_days_current = 0
		gu.food_type = "月兰花瓣"
		if gu_name == "天蓬蛊":
			gu.is_defense_gu = true
			gu.shield_amount = 40
			gu.shield_duration = 3
			gu.rank = 3
		elif gu_name == "铜皮蛊":
			gu.is_defense_gu = true
			gu.shield_amount = 25
			gu.shield_duration = 2
			gu.rank = 2
		elif gu_name == "青丝蛊":
			gu.is_defense_gu = true
			gu.shield_amount = 15
			gu.shield_duration = 2
		Global.player_gu_list.append(gu)
		_add_log("石头裂开，一只%s出现在你面前！" % gu_name)
	else:
		_add_log("石头里只有碎石……一无所获。")
	_refresh_ui()
	_refresh_gamble_list()

func _refresh_inventory():
	var container = $InventoryContainer
	for child in container.get_children():
		child.queue_free()

	for item in Global.inventory:
		var hbox = HBoxContainer.new()
		var name_label = Label.new()
		name_label.text = item.item_name
		var qty_label = Label.new()
		qty_label.text = "×%d" % item.quantity
		var sell_btn = Button.new()
		sell_btn.text = "出售(%d元石)" % item.sell_price
		sell_btn.pressed.connect(_on_sell_pressed.bind(item))
		hbox.add_child(name_label)
		hbox.add_child(qty_label)
		hbox.add_child(sell_btn)
		container.add_child(hbox)

func _on_sell_pressed(item: ItemData):
	Global.yuan_stone += item.sell_price
	_add_log("出售 %s，获得 %d 元石。" % [item.item_name, item.sell_price])
	Global.remove_item(item.item_name, 1)
	_refresh_ui()

func _get_gu_skill(gu_name: String) -> String:
	match gu_name:
		"月光蛊": return "月光"
		"酒虫": return "精炼"
		"白豕蛊": return "冲撞"
		"铜皮蛊": return "铜皮"
		"青丝蛊": return "青丝蓑衣"
		"天蓬蛊": return "天蓬虚甲"
	return "未知"

func _get_gamble_gu_desc(gu_name: String) -> String:
	match gu_name:
		"天蓬蛊": return "三转防御蛊虫——浑身浮现白晶虚甲，对月刃类攻击有特殊抗性。由白玉蛊合炼而成。"
		"白豕蛊": return "猛力冲撞的力量蛊虫，天蓬蛊进化链起点。"
		"月光蛊": return "散发月光的照明蛊虫，可精炼为月芒蛊。"
		"铜皮蛊": return "二转防御蛊虫，皮肤硬如铜铁。"
		"青丝蛊": return "一转基础防御蛊虫。"
		_: return "从元石中切出的蛊虫"

func _get_gu_damage(gu_name: String) -> float:
	match gu_name:
		"月光蛊": return 10
		"白豕蛊": return 30
		"铜皮蛊", "青丝蛊", "天蓬蛊": return 0
	return 0

func _add_log(text: String):
	txn_log.append_text(text + "\n")

func _on_leave_pressed():
	SceneManager.go_back()
