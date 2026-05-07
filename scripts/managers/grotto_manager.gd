extends Node
class_name GrottoManager

const FACILITY_DEFS = {
	"spirit_field": {
		"name": "灵田",
		"desc": "种植灵植，每日产出食料与灵草。",
		"base_cost_yuan": 1000,
		"base_cost_spirit": 50,
		"max_level": 5,
	},
	"gu_cave": {
		"name": "蛊窟",
		"desc": "放入同种凡蛊，有概率自行合炼进阶。",
		"base_cost_yuan": 2000,
		"base_cost_spirit": 80,
		"max_level": 4,
	},
	"spirit_array": {
		"name": "聚灵阵",
		"desc": "汇聚天地灵气，提升真元恢复速度。",
		"base_cost_yuan": 3000,
		"base_cost_spirit": 120,
		"max_level": 3,
	},
	"time_chamber": {
		"name": "时光小屋",
		"desc": "消耗仙元，加速洞天内部时间，让蛊虫快速成长。",
		"base_cost_yuan": 5000,
		"base_cost_spirit": 200,
		"max_level": 3,
	},
}

const MINI_EVENT_POOL = [
	{"id": "spirit_spring", "name": "灵气喷涌", "desc": "洞天内灵气突然浓郁数倍，泉水喷涌而出！", "effect": {"spirit_energy": 50}, "weight": 15},
	{"id": "gu_swarm", "name": "野生蛊群入侵", "desc": "一群野生蛊虫通过空间裂缝涌入洞天，四处破坏！", "effect": {"food": -10}, "weight": 10, "battle_possible": true},
	{"id": "herb_bloom", "name": "灵芝开花", "desc": "洞天深处的灵芝突然绽放，散发出沁人心脾的药香。", "effect": {"rare_herb": 3}, "weight": 8},
	{"id": "earthquake", "name": "地脉震动", "desc": "洞天剧烈震动！部分边缘区域崩塌。", "effect": {"spirit_energy": -30, "area": -1}, "weight": 5},
	{"id": "traveler", "name": "散修来访", "desc": "一位路过的散修察觉到了你的洞天入口，前来拜访。", "effect": {}, "weight": 12, "narrative": true},
	{"id": "dao_insight", "name": "天道感悟", "desc": "你凝视洞天苍穹，忽然心有所悟，似乎触碰到了天道的边缘。", "effect": {"cultivation_boost": true}, "weight": 3},
]

var grotto_initialized: bool = false
var spirit_energy: int = 0
var area_mu: int = 10
var facilities: Dictionary = {}
var upgrade_queue: Dictionary = {}
var daily_production_log: Array = []
var mini_event_today: Dictionary = {}
var spirit_field_plants: Array = []

func init_grotto():
	grotto_initialized = true
	spirit_energy = 100
	area_mu = 10
	facilities = {"spirit_field": 1, "gu_cave": 0, "spirit_array": 0, "time_chamber": 0}
	upgrade_queue.clear()
	daily_production_log.clear()
	spirit_field_plants.clear()
	mini_event_today.clear()

func daily_tick():
	if not grotto_initialized:
		return
	for fac_id in upgrade_queue:
		if upgrade_queue[fac_id] > 0:
			upgrade_queue[fac_id] -= 1
			if upgrade_queue[fac_id] <= 0:
				upgrade_queue.erase(fac_id)
				facilities[fac_id] = facilities.get(fac_id, 0) + 1
	spirit_energy += 5
	var production = {"food": 0, "spirit_stone": 0, "yuan_recovery": 0, "gu_combined": 0, "rare_herb": 0}
	var sf_level = facilities.get("spirit_field", 0)
	if sf_level >= 1:
		production["food"] = sf_level * 10 + area_mu
		var food_item = ItemData.new()
		food_item.item_name = "灵植食料"
		food_item.item_type = "consumable"
		food_item.quantity = production["food"]
		food_item.sell_price = 1
		food_item.description = "洞天灵田产出的食料。"
		Global.add_item(food_item)
		if sf_level >= 3:
			production["rare_herb"] = sf_level - 2
			var herb = ItemData.new()
			herb.item_name = "稀有灵草"
			herb.item_type = "material"
			herb.quantity = production["rare_herb"]
			herb.sell_price = 30
			herb.description = "洞天中自然生长的稀有药草。"
			Global.add_item(herb)
	var gc_level = facilities.get("gu_cave", 0)
	if gc_level >= 1:
		var combine_chance = 0.10 + gc_level * 0.05
		if randf() < combine_chance:
			production["gu_combined"] = 1
			_process_gu_cave()
	var sa_level = facilities.get("spirit_array", 0)
	if sa_level >= 1:
		production["yuan_recovery"] = int((0.15 + sa_level * 0.10) * 100)
		if Global.player_data:
			var recover = int(Global.player_data.max_yuan * (0.15 + sa_level * 0.10))
			Global.player_data.restore_yuan(recover)
	var tc_level = facilities.get("time_chamber", 0)
	if tc_level >= 1:
		_process_time_chamber(tc_level)
	daily_production_log.append({"day": Global.world_day, "production": production})
	if daily_production_log.size() > 7:
		daily_production_log.pop_front()
	spirit_field_plants_tick()
	if randf() < 0.25:
		_roll_mini_event()

func can_upgrade(facility_id: String) -> bool:
	if not facilities.has(facility_id):
		return false
	var current_level = facilities[facility_id]
	var defn = FACILITY_DEFS.get(facility_id, {})
	var max_level = defn.get("max_level", 1)
	if current_level >= max_level:
		return false
	if upgrade_queue.has(facility_id):
		return false
	var cost_yuan = int(defn.get("base_cost_yuan", 1000) * pow(current_level + 1, 1.5))
	var cost_spirit = int(defn.get("base_cost_spirit", 50) * pow(current_level + 1, 1.2))
	return Global.yuan_stone >= cost_yuan and spirit_energy >= cost_spirit

func start_upgrade(facility_id: String) -> Dictionary:
	if not can_upgrade(facility_id):
		return {"success": false, "message": "无法升级此设施。"}
	var current_level = facilities[facility_id]
	var defn = FACILITY_DEFS[facility_id]
	var cost_yuan = int(defn["base_cost_yuan"] * pow(current_level + 1, 1.5))
	var cost_spirit = int(defn["base_cost_spirit"] * pow(current_level + 1, 1.2))
	var build_days = (current_level + 1) * 2
	Global.yuan_stone -= cost_yuan
	spirit_energy -= cost_spirit
	upgrade_queue[facility_id] = build_days
	return {"success": true, "message": "%s升级开始，还需%d天。" % [defn["name"], build_days]}

func expand_grotto() -> Dictionary:
	var expand_cost_yuan = 1000
	var expand_cost_spirit = 50
	if Global.yuan_stone < expand_cost_yuan or spirit_energy < expand_cost_spirit:
		return {"success": false, "message": "资源不足，扩展洞天需要%d元石和%d灵气。" % [expand_cost_yuan, expand_cost_spirit]}
	Global.yuan_stone -= expand_cost_yuan
	spirit_energy -= expand_cost_spirit
	area_mu += 2
	return {"success": true, "message": "洞天扩展成功！面积增至%d亩。" % area_mu}

func _process_gu_cave():
	if Global.player_gu_list.size() < 2:
		return
	var idx1 = randi() % Global.player_gu_list.size()
	var idx2 = randi() % Global.player_gu_list.size()
	if idx1 == idx2:
		return
	var gu1 = Global.player_gu_list[idx1]
	var gu2 = Global.player_gu_list[idx2]
	if gu1.gu_name == gu2.gu_name and gu1.rank < 5:
		gu1.rank += 1
		Global.player_gu_list.remove_at(idx2)
		AIMemory.add_event_memory("grotto", "蛊窟中%s自行合炼进阶！" % gu1.gu_name, 4.0)

func _process_time_chamber(level: int):
	var accel = 1.0 + level * 0.5
	for gu in Global.player_gu_list:
		if gu.hunger_days_current < gu.hunger_days_max:
			gu.hunger_days_current = min(gu.hunger_days_current + int(accel - 1.0), gu.hunger_days_max)

func spirit_field_plants_tick():
	for plant in spirit_field_plants:
		plant["days_grown"] += 1

func plant_spirit_field(seed_id: String) -> bool:
	var sf_level = facilities.get("spirit_field", 0)
	var max_plants = sf_level * 2
	if spirit_field_plants.size() >= max_plants:
		return false
	spirit_field_plants.append({"seed_id": seed_id, "days_grown": 0, "harvest_days": 7})
	return true

func harvest_spirit_field(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= spirit_field_plants.size():
		return {"success": false, "message": "无效的种植槽位。"}
	var plant = spirit_field_plants[slot_index]
	if plant["days_grown"] < plant["harvest_days"]:
		return {"success": false, "message": "还未成熟，还需%d天。" % (plant["harvest_days"] - plant["days_grown"])}
	spirit_field_plants.remove_at(slot_index)
	var item = ItemData.new()
	item.item_name = plant["seed_id"]
	item.item_type = "material"
	item.quantity = randi_range(2, 5)
	item.sell_price = 15
	item.description = "洞天灵田收获的灵植。"
	Global.add_item(item)
	return {"success": true, "message": "收获了%s ×%d！" % [item.item_name, item.quantity]}

func _roll_mini_event():
	var total_weight = 0
	for evt in MINI_EVENT_POOL:
		total_weight += evt["weight"]
	var roll = randi() % total_weight
	var cumulative = 0
	for evt in MINI_EVENT_POOL:
		cumulative += evt["weight"]
		if roll < cumulative:
			mini_event_today = evt
			_apply_mini_event(evt)
			return

func _apply_mini_event(evt: Dictionary):
	var effect = evt.get("effect", {})
	if effect.has("spirit_energy"):
		spirit_energy = max(0, spirit_energy + effect["spirit_energy"])
	if effect.has("area"):
		area_mu = max(1, area_mu + effect["area"])
	if effect.has("food"):
		if effect["food"] < 0:
			_add_grotto_log("食料损失！")
	if effect.has("rare_herb"):
		var herb = ItemData.new()
		herb.item_name = "稀有灵草"
		herb.item_type = "material"
		herb.quantity = effect["rare_herb"]
		herb.sell_price = 30
		herb.description = "洞天事件获得的稀有药草。"
		Global.add_item(herb)
	if effect.has("cultivation_boost"):
		if Global.player_data:
			Global.player_data.gain_affinity_exp(20.0)
	if evt.has("narrative") and evt["narrative"]:
		AIMemory.add_event_memory("grotto", evt["desc"], 3.0)

func _add_grotto_log(text: String):
	return

func get_facility_info(facility_id: String) -> Dictionary:
	var level = facilities.get(facility_id, 0)
	var defn = FACILITY_DEFS.get(facility_id, {})
	var upgrading = upgrade_queue.has(facility_id)
	var days_remaining = upgrade_queue.get(facility_id, 0)
	var next_level = level + 1
	var next_cost_yuan = int(defn.get("base_cost_yuan", 1000) * pow(next_level, 1.5))
	var next_cost_spirit = int(defn.get("base_cost_spirit", 50) * pow(next_level, 1.2))
	return {
		"name": defn.get("name", ""),
		"desc": defn.get("desc", ""),
		"level": level,
		"max_level": defn.get("max_level", 1),
		"upgrading": upgrading,
		"upgrade_days_remaining": days_remaining,
		"next_cost_yuan": next_cost_yuan,
		"next_cost_spirit": next_cost_spirit,
	}

func get_summary() -> Dictionary:
	return {
		"spirit_energy": spirit_energy,
		"area_mu": area_mu,
		"facilities": facilities,
		"upgrade_queue": upgrade_queue,
		"plants": spirit_field_plants.size(),
		"mini_event": mini_event_today.get("name", ""),
	}

func get_production_log() -> Array:
	return daily_production_log

func serialize() -> Dictionary:
	return {
		"grotto_initialized": grotto_initialized,
		"spirit_energy": spirit_energy,
		"area_mu": area_mu,
		"facilities": facilities,
		"upgrade_queue": upgrade_queue,
		"spirit_field_plants": spirit_field_plants,
	}

func deserialize(data: Dictionary):
	if data.is_empty():
		return
	grotto_initialized = data.get("grotto_initialized", false)
	spirit_energy = data.get("spirit_energy", 0)
	area_mu = data.get("area_mu", 10)
	facilities = data.get("facilities", {})
	upgrade_queue = data.get("upgrade_queue", {})
	spirit_field_plants = data.get("spirit_field_plants", [])
	daily_production_log.clear()
	mini_event_today.clear()
