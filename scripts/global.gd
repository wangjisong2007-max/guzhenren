extends Node

var player_data: CharacterData
var player_gu_list: Array = []
var explore_steps: int = -1
var inventory: Array = []
var yuan_stone: int = 0
var current_enemy: String = "电狼"
var faction_reputation: Dictionary = {
	"古月山寨": 0,
	"百家寨": 0,
	"铁家": 0,
	"商队": 10,
	"长生天": 0,
	"散修": 0,
	"沙民": 0,
	"西漠商路": 10,
	"天庭": 0,
}

var world_day: int = 1
var world_day_text: String = "第一天"
var bone_mountain_cleared: bool = false

var battle_items: Array = []
var quick_slots: Array = [null, null, null]

# Region system
var unlocked_regions: Array = ["南疆"]
var current_region: String = "南疆"

# Main story flags
# AI settings
var ai_enabled: bool = true
var ai_encounters_enabled: bool = true
var ai_battle_flavor_enabled: bool = true
var ai_speed_mode: String = "standard"  # fast, standard, creative
var ai_affinity_inject: bool = true
var ai_port: int = 8080

var main_story_flags: Dictionary = {
	"bone_mountain_cleared": false,
	"wangting_unlocked": false,
	"met_black_loulan": false,
	"blood_lake_cleared": false,
	"iron_blood_arrived": false,
	"wangting_cleared": false,
	"heiloulan_trial_passed": false,
	"heiloulan_recruited": false,
	"west_desert_unlocked": false,
	"qianyuanshu_wished": false,
	"heavenly_watcher_seen": false,
	"feng_jiuge_met": false,
	"heaven_marked": false,
	"opposing_heaven": false,
	"ascended_to_immortal": false,
}

# 势力建设系统
var faction_data: Dictionary = {}
var faction_built: bool = false


# 势力管理器
var faction_mgr = null

# 仙蛊残方管理器
var immortal_frag_mgr = null

# 升仙劫管理器
var tribulation_mgr = null

# Step 30: Diplomacy Manager
var diplomacy_mgr = null

# Step 30: Grotto Manager
var grotto_mgr = null

# Step 30: Bounty Manager
var bounty_mgr = null

# 中洲/东海解锁
var central_unlocked: bool = false
var east_unlocked: bool = false

# 战斗奖励标记（用于传递battle_reward等）
var pending_battle_reward: String = ""

# Step 30: Diplomacy state
var diplomacy_relations: Dictionary = {}
var active_alliances: Array = []
var active_wars: Array = []

# Step 30: Grotto Heaven state
var grotto_initialized: bool = false
var grotto_area_mu: int = 10
var grotto_spirit_energy: int = 0

# Step 30: Bounty state
var bounty_active: bool = false
var bounty_level: int = 0
var forced_missions: Array = []

# Step 30: Custom enemy data for battle_manager
var custom_enemy_data: Dictionary = {}
var diplomacy_battle_pending: bool = false

# Killer moves — 原著招式名
var killer_moves = {
	"力道": {"name": "四臂地王", "damage": 80, "cost": 100, "desc": "力道杀招，双臂化为四臂，力量暴增", "source": "原著"},
	"奴道": {"name": "万兽奔腾", "damage": 60, "cost": 100, "desc": "奴道杀招，号令兽群冲击", "source": "原创"},
	"血道": {"name": "血漂流", "damage": 70, "cost": 100, "desc": "血道仙级杀招，以自身鲜血为引", "source": "原著"},
	"魂道": {"name": "魂灭", "damage": 65, "cost": 100, "desc": "魂道杀招，直接攻击魂魄", "source": "原创"},
	"智道": {"name": "万星飞萤", "damage": 55, "cost": 100, "desc": "智道杀招，星念侵蚀", "source": "原著·东方长凡"},
	"炎道": {"name": "追命火", "damage": 75, "cost": 100, "desc": "火道仙级杀招，追根溯源燃烧", "source": "原著·残阳老君"},
	"剑道": {"name": "一剑破万法", "damage": 90, "cost": 100, "desc": "剑心通明，伤害巨量", "source": "原创"},
	"变化道": {"name": "见面似相识", "damage": 50, "cost": 100, "desc": "变化道伪装杀招", "source": "原著·盗天魔尊"},
	"宇道": {"name": "空间撕裂", "damage": 70, "cost": 100, "desc": "宇道杀招，撕裂空间", "source": "原创"},
	"宙道": {"name": "时间凝滞", "damage": 60, "cost": 100, "desc": "宙道杀招，迟缓敌方", "source": "原创"},
	"炼道": {"name": "炼炉", "damage": 55, "cost": 100, "desc": "炼道杀招，燃烧敌方蛊虫", "source": "原著·琅琊派"},
	"奴力合流": {"name": "万我", "damage": 85, "cost": 100, "desc": "奴力合流杀招，汇集万众之力", "source": "原著·方源"},
}

# Spring Autumn Cicada rebirth
var has_spring_autumn_cicada: bool = false
var rebirth_count: int = 0
var retained_affinity_level: int = 0
var retained_killer_moves: Array = []
var unlocked_killer_moves: Array = []

# NPC database
var npc_database: Dictionary = {
	"铁血冷": {
		"npc_name": "铁血冷",
		"npc_title": "铁家神捕",
		"faction": "铁家",
		"relationship": 0,
		"description": "铁家五转神捕，面带青铜面具，刚正不阿。为追查血湖血祸来到青茅山。",
	},
	"铁若男": {
		"npc_name": "铁若男",
		"npc_title": "铁家女捕",
		"faction": "铁家",
		"relationship": 0,
		"description": "铁血冷之女，英气勃发，随父追查贾金生命案与血湖真相。",
	},
	"古月一代": {
		"npc_name": "古月一代",
		"npc_title": "古月先祖",
		"faction": "散修",
		"relationship": -100,
		"description": "古月一族初代族长，五转巅峰强者。为求长生将后代炼成血湖，以人兽葬生蛊维持半死不活近千年。",
	},
	"黑楼兰": {
		"npc_name": "黑楼兰",
		"npc_title": "北原王庭之主",
		"faction": "散修",
		"relationship": 0,
		"description": "北原王庭之主，女扮男装，大力真武体。力大无穷，胸有大志，意图统一北原各部。",
	},
}
var met_npcs: Array = []

# Faction shop discounts
var faction_shop_discounts: Dictionary = {
	"商队": {
		-100: {"discount": 0.0, "locked_items": ["蛊虫", "战斗物品"]},
		-20: {"discount": 0.0, "locked_items": []},
		0: {"discount": 0.0, "locked_items": []},
		30: {"discount": 0.1, "locked_items": []},
		60: {"discount": 0.2, "locked_items": []},
	},
	"古月山寨": {
		-100: {"discount": 0.0, "locked_items": ["蛊虫", "战斗物品"]},
		-20: {"discount": 0.0, "locked_items": []},
		0: {"discount": 0.0, "locked_items": []},
		30: {"discount": 0.05, "locked_items": []},
		60: {"discount": 0.1, "locked_items": []},
	},
}

# Companion system
var companions: Array = []
var active_companion: CompanionData = null
var companion_affection: Dictionary = {}

# World events
var world_events: Array = []
var last_event_day: int = 0
var event_cooldown: int = 5

# 重复战斗保护
var enemy_kill_count: Dictionary = {}

# 人祖传残页收集
var rensu_zhuan_pages: Array = []

# AI encounter log
var encounter_log: Array = []

# AI dialogue history persistence
var dialogue_history_store: Dictionary = {}

const ALL_PAGES = [
	"希望蛊", "力量蛊与智慧蛊", "古月阴荒与成败山",
	"宿命蛊与万般网", "爱情蛊", "自己蛊与态度蛊",
	"思想蛊", "独立之翼", "逆流河与坚持"
]

const PAGE_HINTS = {
	"希望蛊": "传闻在南疆青茅山附近的古碑上……",
	"力量蛊与智慧蛊": "据说枯树下的残页记载着人祖的抉择。",
	"古月阴荒与成败山": "古老山洞的壁画描绘着成败对峙的山峦。",
	"宿命蛊与万般网": "传言在北原太丘边缘有关于宿命的雕刻。",
	"爱情蛊": "有人说在血湖的秘卷夹层中见过爱情蛊的故事。",
	"自己蛊与态度蛊": "北原落魄谷附近流传着关于自我的古老歌谣。",
	"思想蛊": "传闻南疆迷雾山谷深处有思想蛊的石刻。",
	"独立之翼": "据说王庭福地的传承中藏着独立之翼的传说。",
	"逆流河与坚持": "集齐前八页者或可参悟最后一页的真意。",
}

func add_page(page_name: String):
	if page_name not in rensu_zhuan_pages:
		rensu_zhuan_pages.append(page_name)

func get_next_page_hint() -> String:
	for page in ALL_PAGES:
		if page not in rensu_zhuan_pages:
			return PAGE_HINTS.get(page, "继续探索五域大地，寻找人祖传残页。")
	return "已收集全部九页！完整领悟《人祖传》。"

func get_collection_bonus() -> Dictionary:
	var collected = rensu_zhuan_pages.size()
	var bonus = {}
	if collected >= 3:
		bonus["yuan_regen"] = 1.2
	if collected >= 6:
		bonus["breakthrough_success"] = 0.1
	if collected >= 9:
		bonus["all_damage"] = 1.15
		bonus["desc"] = "完整领悟《人祖传》，不信命的力量在你心中觉醒。"
	return bonus

func log_encounter(description: String, choice: String, result: String):
	encounter_log.push_front({
		"day": world_day,
		"desc": description,
		"choice": choice,
		"result": result
	})
	if encounter_log.size() > 20:
		encounter_log.pop_back()

func clear_encounter_log():
	encounter_log.clear()

func get_average_reputation() -> int:
	var total = 0
	for rep in faction_reputation.values():
		total += rep
	return total / faction_reputation.size()

signal gu_died(gu_name: String)
signal gu_escaped(gu_name: String)

func prepare_rebirth():
	retained_affinity_level = player_data.affinity_level if player_data else 0
	retained_killer_moves = unlocked_killer_moves.duplicate() if unlocked_killer_moves else []

func apply_rebirth_bonus(player: CharacterData):
	player.affinity_level = retained_affinity_level

func meet_npc(npc_id: String):
	if npc_id not in met_npcs:
		met_npcs.append(npc_id)
		if npc_id in npc_database:
			npc_database[npc_id].first_met = true

func unlock_region(region_name: String):
	if region_name not in unlocked_regions:
		unlocked_regions.append(region_name)

func add_battle_item(item: BattleItemData):
	battle_items.append(item)

func remove_battle_item(item_name: String) -> bool:
	for item in battle_items:
		if item.item_name == item_name:
			battle_items.erase(item)
			return true
	return false

func has_material(item_name: String, qty: int) -> bool:
	for item in inventory:
		if item.item_name == item_name and item.quantity >= qty:
			return true
	return false

func count_material(item_name: String) -> int:
	for item in inventory:
		if item.item_name == item_name:
			return item.quantity
	return 0

func get_faction_discount(faction: String) -> float:
	var rep = faction_reputation.get(faction, 0)
	if not faction_shop_discounts.has(faction):
		return 0.0
	var thresholds = [60, 30, 0, -20, -100]
	for threshold in thresholds:
		if rep >= threshold:
			return faction_shop_discounts[faction][threshold]["discount"]
	return 0.0

func is_item_locked(faction: String, item_type: String) -> bool:
	var rep = faction_reputation.get(faction, 0)
	if not faction_shop_discounts.has(faction):
		return false
	var thresholds = [60, 30, 0, -20, -100]
	for threshold in thresholds:
		if rep >= threshold:
			return item_type in faction_shop_discounts[faction][threshold]["locked_items"]
	return false

func get_faction_type(faction: String) -> String:
	match faction:
		"古月山寨", "百家寨", "铁家", "商队":
			return "正道"
		"散修":
			return "中立"
		"长生天":
			return "魔道"
	return "中立"

func recruit_companion(comp: CompanionData):
	if not has_companion(comp.comp_name):
		companions.append(comp)
		comp.relationship = 20

func has_companion(name: String) -> bool:
	for c in companions:
		if c.comp_name == name:
			return true
	return false

func check_world_event():
	if world_day - last_event_day < event_cooldown:
		return null
	var roll = randf()
	if roll < 0.25:
		last_event_day = world_day
		return _generate_world_event()
	return null

func _generate_world_event():
	var events = [
		{
			"name": "兽潮来袭",
			"desc": "大批电狼从青茅山深处涌出，古月山寨告急！",
			"effect": "explore_battle_rate_up",
			"duration": 3,
		},
		{
			"name": "商队大促",
			"desc": "贾家商队为庆祝丰收，所有商品八折优惠！",
			"effect": "shop_discount",
			"duration": 2,
		},
		{
			"name": "天降灵雨",
			"desc": "一场蕴含天地灵气的甘霖洒落南疆。",
			"effect": "yuan_regen_up",
			"duration": 3,
		},
		{
			"name": "魔道猖獗",
			"desc": "长生天蛊师四处劫掠，外出探索更加危险。",
			"effect": "harder_enemies",
			"duration": 5,
		},
		{
			"name": "沙暴预警",
			"desc": "西漠黑风暴即将来临，探索步数减半但稀有材料概率翻倍。",
			"effect": "sandstorm",
			"duration": 2,
		},
		{
			"name": "绿洲集市",
			"desc": "西漠各大绿洲的商队齐聚，售卖特有蛊虫。",
			"effect": "oasis_market",
			"duration": 1,
		},
	]
	var event = events[randi() % events.size()]
	event["remaining_days"] = event["duration"]
	world_events.append(event)
	return event

func is_at_war_with(faction_id: String) -> bool:
	return faction_id in active_wars

func is_allied_with(faction_id: String) -> bool:
	return faction_id in active_alliances

func get_diplomacy_relation(faction_id: String) -> int:
	return diplomacy_relations.get(faction_id, 0)

func advance_time(days: int):
	world_day += days
	world_day_text = "第%d天" % world_day
	AIMemory.decay_all_memories()
	# 势力系统每日结算
	if faction_mgr:
		faction_mgr.daily_tick()
	# Step 30: Diplomacy daily tick
	if diplomacy_mgr:
		diplomacy_mgr.daily_tick()
	# Step 30: Grotto daily tick
	if grotto_mgr and player_data and player_data.rank >= 6 and grotto_initialized:
		grotto_mgr.daily_tick()
	# Step 30: Bounty daily tick
	if bounty_mgr and bounty_active:
		bounty_mgr.daily_tick()
	for event in world_events:
		event["remaining_days"] -= days
	world_events = world_events.filter(func(e): return e["remaining_days"] > 0)
	for gu in player_gu_list:
		var result = gu.pass_day()
		match result:
			"dead":
				if gu.is_destiny_gu:
					gu.is_hibernating = true
					gu.hunger_days_current = gu.hunger_days_max - 1
				else:
					player_gu_list.erase(gu)
					emit_signal("gu_died", gu.gu_name)
			"escape":
				if gu.is_destiny_gu:
					gu.is_hibernating = true
				else:
					player_gu_list.erase(gu)
					emit_signal("gu_escaped", gu.gu_name)

func change_reputation(faction: String, amount: int):
	if faction in faction_reputation:
		faction_reputation[faction] = clamp(faction_reputation[faction] + amount, -100, 100)

func add_item(item: ItemData):
	for existing in inventory:
		if existing.item_name == item.item_name and existing.item_type == "material":
			existing.quantity += item.quantity
			return
	inventory.append(item)

func remove_item(item_name: String, qty: int) -> bool:
	for item in inventory:
		if item.item_name == item_name:
			if item.quantity >= qty:
				item.quantity -= qty
				if item.quantity <= 0:
					inventory.erase(item)
				return true
	return false
