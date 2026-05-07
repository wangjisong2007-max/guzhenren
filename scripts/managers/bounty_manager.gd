extends Node
class_name BountyManager

const BOUNTY_HUNTER_POOL = [
	{
		"name": "铁血追命·厉胜",
		"rank": 7,
		"min_bounty": 1,
		"stats": {"hp": 1500, "atk": 130, "def": 80},
		"ai_type": "pursuer",
		"battle_text": "天庭悬赏在此！束手就擒！",
		"rewards": {"yuan": 500, "items": [{"name": "厉胜佩刀", "type": "material", "qty": 1, "price": 200, "desc": "铁血追命的佩刀，可换取元石。"}]},
	},
	{
		"name": "寒冰剑·冷月仙子",
		"rank": 7,
		"min_bounty": 1,
		"stats": {"hp": 1200, "atk": 150, "def": 70},
		"ai_type": "snow_wolf",
		"battle_text": "拿命来领赏！",
		"rewards": {"yuan": 600, "items": [{"name": "寒月冰晶", "type": "material", "qty": 1, "price": 250, "desc": "冷月仙子的剑气凝结之物。"}]},
	},
	{
		"name": "雷霆判官·雷震子",
		"rank": 7,
		"min_bounty": 1,
		"stats": {"hp": 1800, "atk": 110, "def": 100},
		"ai_type": "immortal_puppet",
		"battle_text": "判汝逆天之罪！",
		"rewards": {"yuan": 550, "items": [{"name": "雷劫碎片", "type": "material", "qty": 1, "price": 220, "desc": "雷霆判官遗留的雷道碎片。"}]},
	},
	{
		"name": "天罗地网·万法尊者",
		"rank": 8,
		"min_bounty": 3,
		"stats": {"hp": 3000, "atk": 200, "def": 130},
		"ai_type": "qihai_elder",
		"battle_text": "能逃过本座追杀的都是死人！",
		"rewards": {"yuan": 1200, "items": [{"name": "万法心得", "type": "material", "qty": 1, "price": 600, "desc": "万法尊者的修炼心得。"}]},
	},
	{
		"name": "无影追魂·暗影",
		"rank": 8,
		"min_bounty": 3,
		"stats": {"hp": 2500, "atk": 250, "def": 80},
		"ai_type": "assassin",
		"battle_text": "...（无声无息地出现在你身后）",
		"rewards": {"yuan": 1500, "items": [{"name": "影杀令牌", "type": "material", "qty": 1, "price": 800, "desc": "无影杀手的身份令牌。"}]},
	},
	{
		"name": "镇魔真君·天罚子",
		"rank": 8,
		"min_bounty": 4,
		"stats": {"hp": 4000, "atk": 220, "def": 150},
		"ai_type": "immortal_puppet",
		"battle_text": "天庭令下，逆贼皆诛！",
		"rewards": {"yuan": 2000, "items": [{"name": "镇魔大印残片", "type": "material", "qty": 1, "price": 1000, "desc": "镇魔真君的仙器残片。"}]},
	},
]

const BOUNTY_LEVEL_THRESHOLDS = {
	1: {"fame_required": 50, "hunter_spawn_chance": 0.05},
	2: {"fame_required": 100, "hunter_spawn_chance": 0.10},
	3: {"fame_required": 200, "hunter_spawn_chance": 0.15},
	4: {"fame_required": 400, "hunter_spawn_chance": 0.20},
	5: {"fame_required": 800, "hunter_spawn_chance": 0.30},
}

const MODAO_SHELTER_SHOP_ITEMS = [
	{"id": "forbidden_blood_gu", "name": "禁术·血道蛊", "cost": 3000, "type": "gu", "desc": "血道禁忌蛊虫，力量强大但有反噬风险。"},
	{"id": "soul_devour_recipe", "name": "噬魂蛊残方", "cost": 5000, "type": "recipe", "desc": "记载了魂道禁术的残方。"},
	{"id": "corpse_refine_recipe", "name": "炼尸术残方", "cost": 4000, "type": "recipe", "desc": "古代炼尸术的残方。"},
]

var bounty_active: bool = false
var bounty_level: int = 0
var hunters_encountered_today: Array = []
var zhengdao_shop_blacklisted: bool = false
var modao_shelter_active: bool = false
var last_hunter_encounter_day: int = 0

func init_bounty():
	bounty_active = true
	_calc_bounty_level()
	last_hunter_encounter_day = Global.world_day

func _calc_bounty_level():
	if not Global.player_data:
		return
	var fame = Global.faction_data.get("reputation", 0)
	var new_level = 0
	for level in BOUNTY_LEVEL_THRESHOLDS:
		if fame >= BOUNTY_LEVEL_THRESHOLDS[level]["fame_required"]:
			new_level = level
	bounty_level = new_level
	if bounty_level >= 3:
		zhengdao_shop_blacklisted = true

func daily_tick():
	if not bounty_active:
		return
	_calc_bounty_level()
	hunters_encountered_today.clear()

func should_spawn_hunter() -> bool:
	if not bounty_active:
		return false
	if Global.current_region in ["南疆", "北原", "西漠"]:
		return false
	if hunters_encountered_today.size() >= 2:
		return false
	if Global.world_day - last_hunter_encounter_day < 3:
		return false
	var threshold = BOUNTY_LEVEL_THRESHOLDS.get(bounty_level, {"hunter_spawn_chance": 0.0})
	var chance = threshold.get("hunter_spawn_chance", 0.0)
	return randf() < chance

func get_hunter_for_spawn() -> Dictionary:
	var eligible = []
	for hunter in BOUNTY_HUNTER_POOL:
		if hunter["min_bounty"] <= bounty_level:
			if hunter["name"] not in hunters_encountered_today:
				eligible.append(hunter)
	if eligible.is_empty():
		eligible = BOUNTY_HUNTER_POOL
	var hunter = eligible[randi() % eligible.size()].duplicate(true)
	hunters_encountered_today.append(hunter["name"])
	last_hunter_encounter_day = Global.world_day
	return hunter

func get_hunter_rewards(hunter_data: Dictionary) -> Dictionary:
	var rewards = hunter_data.get("rewards", {}).duplicate(true)
	rewards["yuan"] = rewards.get("yuan", 500) * (1 + bounty_level * 0.5)
	return rewards

func check_zhengdao_shop_access() -> bool:
	return not zhengdao_shop_blacklisted

func activate_modao_shelter() -> bool:
	if Global.active_alliances.is_empty():
		return false
	for ally in Global.active_alliances:
		var ftype = Global.get_faction_type(ally)
		if ftype == "魔道":
			modao_shelter_active = true
			return true
	return false

func get_modao_shop_items() -> Array:
	if not modao_shelter_active:
		return []
	return MODAO_SHELTER_SHOP_ITEMS

func serialize() -> Dictionary:
	return {
		"bounty_active": bounty_active,
		"bounty_level": bounty_level,
		"zhengdao_shop_blacklisted": zhengdao_shop_blacklisted,
		"modao_shelter_active": modao_shelter_active,
		"last_hunter_encounter_day": last_hunter_encounter_day,
	}

func deserialize(data: Dictionary):
	if data.is_empty():
		return
	bounty_active = data.get("bounty_active", false)
	bounty_level = data.get("bounty_level", 0)
	zhengdao_shop_blacklisted = data.get("zhengdao_shop_blacklisted", false)
	modao_shelter_active = data.get("modao_shelter_active", false)
	last_hunter_encounter_day = data.get("last_hunter_encounter_day", 0)
