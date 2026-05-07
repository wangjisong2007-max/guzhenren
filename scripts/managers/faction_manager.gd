extends Node
class_name FactionManager

# 建筑定义
const BUILDINGS = {
	"修炼室": {
		"name": "修炼室",
		"effect": "yuan_regen_boost",
		"effect_value": 0.1,
		"desc": "修炼时真元恢复+10%",
		"cost": {"元石": 200, "石料": 50},
		"build_days": 3,
	},
	"蛊虫养殖场": {
		"name": "蛊虫养殖场",
		"effect": "daily_gu_feed",
		"effect_value": 1,
		"desc": "每日自动产出随机一转蛊虫食料",
		"cost": {"元石": 300, "沙晶": 10},
		"build_days": 5,
	},
	"藏蛊阁": {
		"name": "藏蛊阁",
		"effect": "gu_slot_bonus",
		"effect_value": 2,
		"desc": "增加蛊虫槽位+2（全局）",
		"cost": {"元石": 500, "古月秘卷": 1},
		"build_days": 7,
	},
	"迎客堂": {
		"name": "迎客堂",
		"effect": "daily_recruit_chance",
		"effect_value": 0.15,
		"desc": "每日有概率吸引散修加入",
		"cost": {"元石": 400, "粮食": 100},
		"build_days": 4,
	},
	"防御法阵": {
		"name": "防御法阵",
		"effect": "beast_wave_protection",
		"effect_value": 0.5,
		"desc": "减少兽潮事件损失50%",
		"cost": {"元石": 600, "黑风暴尘": 5},
		"build_days": 6,
	},
}

# 势力事件类型
const FACTION_EVENTS = [
	{
		"name": "成员请求",
		"desc_template": "{member}说急需{resource}来突破瓶颈，是否资助？",
		"effect": "member_request",
	},
	{
		"name": "外敌觊觎",
		"desc_template": "附近势力眼红{name}的发展，派人上门挑衅！",
		"effect": "enemy_threat",
	},
	{
		"name": "成员突破",
		"desc_template": "{member}在修炼中感悟天道，境界突破！",
		"effect": "member_breakthrough",
	},
	{
		"name": "贸易商队",
		"desc_template": "一支商队途经{name}，想高价收购{resource}。",
		"effect": "trade_caravan",
	},
	{
		"name": "外交危机",
		"desc_template": "{member}报告，与邻宗关系恶化，若不调解可能引发冲突。",
		"effect": "diplomacy_crisis",
	},
	{
		"name": "战备令",
		"desc_template": "{name}进入战备状态，资源产出临时减半，持续至战事结束。",
		"effect": "war_preparation",
	},
]

var faction_events: Array = []
var event_cooldown: int = 0
var event_interval: int = 5

# 势力数据初始化
func init_faction(faction_name: String, region: String) -> bool:
	if Global.faction_built:
		return false
	Global.faction_data = {
		"name": faction_name,
		"base_region": region,
		"members": [],
		"reputation": 0,
		"resources": {"元石": 0, "粮食": 0, "建筑材料": 0},
		"buildings": [],
		"buildings_in_progress": {},
		"income_per_day": 0,
	}
	Global.faction_built = true
	event_cooldown = event_interval
	return true

func get_faction() -> Dictionary:
	return Global.faction_data

func can_build(building_id: String) -> bool:
	if not Global.faction_built:
		return false
	if not BUILDINGS.has(building_id):
		return false
	if building_id in Global.faction_data["buildings"]:
		return false
	if building_id in Global.faction_data["buildings_in_progress"]:
		return false
	var cost = BUILDINGS[building_id]["cost"]
	for resource in cost:
		if not has_resource(resource, cost[resource]):
			return false
	return true

func start_build(building_id: String) -> bool:
	if not can_build(building_id):
		return false
	var cost = BUILDINGS[building_id]["cost"]
	for resource in cost:
		consume_resource(resource, cost[resource])
	Global.faction_data["buildings_in_progress"][building_id] = {
		"remaining_days": BUILDINGS[building_id]["build_days"],
		"total_days": BUILDINGS[building_id]["build_days"],
	}
	return true

func tick_buildings():
	if not Global.faction_built:
		return
	var completed = []
	for building_id in Global.faction_data["buildings_in_progress"]:
		var info = Global.faction_data["buildings_in_progress"][building_id]
		info["remaining_days"] -= 1
		if info["remaining_days"] <= 0:
			completed.append(building_id)
	for building_id in completed:
		Global.faction_data["buildings_in_progress"].erase(building_id)
		Global.faction_data["buildings"].append(building_id)
		_apply_building_effect(building_id)

func get_build_progress(building_id: String) -> String:
	if not Global.faction_built:
		return ""
	if building_id in Global.faction_data["buildings"]:
		return "已建成"
	if building_id in Global.faction_data["buildings_in_progress"]:
		var info = Global.faction_data["buildings_in_progress"][building_id]
		return "建造中 %d/%d天" % [info["total_days"] - info["remaining_days"] + 1, info["total_days"]]
	return "未建造"

func _apply_building_effect(building_id: String):
	var bld = BUILDINGS[building_id]
	match bld["effect"]:
		"gu_slot_bonus":
			# 藏蛊阁：全局蛊虫槽位+2（存储在势力数据中，加载存档时生效）
			if not Global.faction_data.has("gu_slot_bonus"):
				Global.faction_data["gu_slot_bonus"] = 0
			Global.faction_data["gu_slot_bonus"] += bld["effect_value"]
		"daily_gu_feed":
			pass  # Handled in daily_tick
		_: pass

func daily_tick():
	if not Global.faction_built:
		return
	tick_buildings()

	# 迎客堂：每日有概率招募散修
	if "迎客堂" in Global.faction_data["buildings"]:
		if randf() < BUILDINGS["迎客堂"]["effect_value"]:
			var candidates = ["沙民散修", "流浪蛊师", "独行猎人", "绿洲药师"]
			var picked = candidates[randi() % candidates.size()]
			Global.faction_data["members"].append(picked)

	# 蛊虫养殖场：每日产出食料
	if "蛊虫养殖场" in Global.faction_data["buildings"]:
		var feed = ItemData.new()
		feed.item_name = "蛊虫食料"
		feed.item_type = "consumable"
		feed.quantity = 1
		feed.description = "势力养殖场产出"
		Global.add_item(feed)

	# 触发势力事件
	event_cooldown -= 1
	if event_cooldown <= 0:
		event_cooldown = event_interval
		_generate_faction_event()
	_check_auto_diplomacy_move()

func _generate_faction_event() -> Dictionary:
	if not Global.faction_built:
		return {}
	var event_template = FACTION_EVENTS[randi() % FACTION_EVENTS.size()]
	var members = Global.faction_data["members"]
	var member_name = members[randi() % members.size()] if members.size() > 0 else "一位成员"
	var resources = ["元石", "沙晶", "黑风暴尘", "千愿叶"]
	var event = {
		"name": event_template["name"],
		"effect": event_template["effect"],
		"desc": event_template["desc_template"].replace("{member}", member_name).replace("{name}", Global.faction_data["name"]).replace("{resource}", resources[randi() % resources.size()]),
		"member": member_name,
	}
	faction_events.append(event)
		AIMemory.add_event_memory("faction", event["name"] + "：" + event["desc"], 3.0)
	return event

func resolve_event(event_index: int, choice: String):
	if event_index < 0 or event_index >= faction_events.size():
		return
	var event = faction_events[event_index]
	faction_events.remove_at(event_index)
	var effect = event["effect"]
	match effect:
		"member_request":
			if choice == "help":
				Global.faction_data["reputation"] += 10
				Global.change_reputation("散修", 5)
			else:
				Global.faction_data["reputation"] -= 5
		"enemy_threat":
			if choice == "fight":
				Global.faction_data["reputation"] += 5
			else:
				# 有防御法阵减少损失
				var loss = 50
				if "防御法阵" in Global.faction_data["buildings"]:
					loss = int(loss * 0.5)
				Global.yuan_stone = max(0, Global.yuan_stone - loss)
		"member_breakthrough":
			Global.faction_data["reputation"] += 15
		"trade_caravan":
			if choice == "accept":
				var gain = randi_range(30, 80)
				Global.yuan_stone += gain
		"diplomacy_crisis":
			if choice == "negotiate":
				Global.change_reputation("散修", 5)
			else:
				pass
		"war_preparation":
			pass

func has_resource(resource_name: String, amount: int) -> bool:
	if resource_name == "元石":
		return Global.yuan_stone >= amount
	if resource_name == "沙晶":
		return Global.count_material("沙晶") >= amount
	if resource_name == "黑风暴尘":
		return Global.count_material("黑风暴尘") >= amount
	if resource_name == "千愿叶":
		return Global.count_material("千愿叶") >= amount
	if resource_name == "石料":
		return Global.count_material("石料") >= amount
	if resource_name == "粮食":
		return Global.count_material("粮食") >= amount
	if resource_name == "古月秘卷":
		return Global.count_material("古月秘卷") >= amount
	return false

func consume_resource(resource_name: String, amount: int):
	if resource_name == "元石":
		Global.yuan_stone = max(0, Global.yuan_stone - amount)
	else:
		Global.remove_item(resource_name, amount)

func Global.count_material(item_name: String) -> int:
	var count = 0
	for item in Global.inventory:
		if item.item_name == item_name:
			count += item.quantity
	return count

func get_buildings_summary() -> String:
	if not Global.faction_built:
		return "尚未创建势力"
	var text = "%s [%s] — 声望 %d\n" % [Global.faction_data["name"], Global.faction_data["base_region"], Global.faction_data["reputation"]]
	text += "成员: %d 人\n" % Global.faction_data["members"].size()
	text += "已建: "
	if Global.faction_data["buildings"].size() == 0:
		text += "无"
	else:
		for bid in Global.faction_data["buildings"]:
			text += BUILDINGS[bid]["name"] + " "
	text += "\n在建: "
	var in_progress = Global.faction_data["buildings_in_progress"].keys()
	if in_progress.size() == 0:
		text += "无"
	else:
		for bid in in_progress:
			text += get_build_progress(bid) + " "
	return text

func _check_auto_diplomacy_move():
	if randf() > 0.10:
		return
	if Global.diplomacy_mgr and Global.diplomacy_mgr.has_pending_event():
		return
	if Global.diplomacy_mgr:
		Global.diplomacy_mgr._generate_diplomacy_event()

func serialize() -> Dictionary:
	return {
		"faction_data": Global.faction_data,
		"faction_built": Global.faction_built,
		"event_cooldown": event_cooldown,
	}

func deserialize(data: Dictionary):
	if data.has("faction_data"):
		Global.faction_data = data["faction_data"]
	if data.has("faction_built"):
		Global.faction_built = data["faction_built"]
	if data.has("event_cooldown"):
		event_cooldown = data["event_cooldown"]
