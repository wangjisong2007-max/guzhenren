extends Node
class_name DiplomacyManager

const DIPLOMACY_EVENTS = {
	"neighbor_challenge": {
		"name": "邻宗挑战",
		"type": "challenge",
		"rep_threshold": 0,
		"weight": 20,
		"min_rank": 3,
		"desc_template": "%s派来精英弟子前来挑战！若不应对，宗内士气将大受打击。",
		"choices": {
			"fight": {"text": "亲自迎战", "effect": "battle"},
			"avoid": {"text": "避战（-10关系，-5声望）", "effect": "avoid"},
		}
	},
	"aid_request": {
		"name": "援助请求",
		"type": "aid",
		"rep_threshold": 20,
		"weight": 15,
		"min_rank": 2,
		"desc_template": "%s遭遇魔道袭击，请求援助！若出兵相助，可大幅提升关系。",
		"choices": {
			"help": {"text": "出兵相助（-3天行动时间，+20关系）", "effect": "help"},
			"refuse": {"text": "婉拒（-5关系）", "effect": "refuse"},
		}
	},
	"trade_request": {
		"name": "交易商队",
		"type": "trade",
		"rep_threshold": 10,
		"weight": 25,
		"min_rank": 2,
		"desc_template": "%s的商队前来交易，他们在寻找可靠的合作伙伴。",
		"choices": {
			"accept": {"text": "开放贸易（+元石收入，+15关系）", "effect": "accept_trade"},
			"reject": {"text": "婉拒商队（-5关系）", "effect": "reject"},
		}
	},
	"alliance_offer": {
		"name": "结盟邀约",
		"type": "alliance",
		"rep_threshold": 50,
		"weight": 8,
		"min_rank": 5,
		"desc_template": "%s派来使者，提议结成同盟！盟约之下，互相开放驿站、降低折扣。",
		"choices": {
			"accept": {"text": "歃血为盟", "effect": "form_alliance"},
			"reject": {"text": "婉拒（-15关系）", "effect": "reject"},
		}
	},
	"war_threat": {
		"name": "宣战通牒",
		"type": "war_declaration",
		"rep_threshold": -30,
		"weight": 10,
		"min_rank": 4,
		"desc_template": "%s送来战书，扬言要踏平你的洞府！若不应战，宗内弟子将人心涣散。",
		"choices": {
			"fight": {"text": "迎战（进入敌对状态）", "effect": "accept_war"},
			"negotiate": {"text": "遣使求和（-500元石，关系恢复至-10）", "effect": "negotiate"},
		}
	},
}

const MAJOR_FACTIONS = ["古月山寨", "百家寨", "铁家", "商队", "长生天", "散修", "沙民", "西漠商路", "天庭"]

const FACTION_WAR_ENEMIES = {
	"古月山寨": [
		{"name": "古月赤练", "rank": 4, "hp": 200, "atk": 50, "def": 30, "ai_type": "bandit", "loot_yuan": 200},
		{"name": "古月山寨·护法长老", "rank": 5, "hp": 350, "atk": 80, "def": 50, "ai_type": "pursuer", "loot_yuan": 500},
	],
	"百家寨": [
		{"name": "百家精英弟子", "rank": 4, "hp": 180, "atk": 45, "def": 35, "ai_type": "patrol_righteous", "loot_yuan": 200},
		{"name": "百家寨·护法队长", "rank": 5, "hp": 300, "atk": 70, "def": 45, "ai_type": "patrol_righteous", "loot_yuan": 450},
	],
	"铁家": [
		{"name": "铁家精锐", "rank": 4, "hp": 220, "atk": 55, "def": 40, "ai_type": "pursuer", "loot_yuan": 250},
		{"name": "铁家·统领", "rank": 5, "hp": 400, "atk": 90, "def": 60, "ai_type": "qihai_elder", "loot_yuan": 600},
	],
	"长生天": [
		{"name": "长生天·血侍", "rank": 5, "hp": 300, "atk": 85, "def": 35, "ai_type": "assassin", "loot_yuan": 400},
		{"name": "长生天·大长老", "rank": 6, "hp": 600, "atk": 130, "def": 70, "ai_type": "immortal_puppet", "loot_yuan": 1000},
	],
	"天庭": [
		{"name": "天庭执法弟子", "rank": 6, "hp": 800, "atk": 120, "def": 80, "ai_type": "patrol_righteous", "loot_yuan": 600},
		{"name": "天庭·执法统领", "rank": 7, "hp": 1500, "atk": 200, "def": 120, "ai_type": "qihai_elder", "loot_yuan": 1500},
	],
}

const SEND_ENVOY_COST: int = 500
const SEND_ENVOY_REP_GAIN: int = 15
const SEND_ENVOY_COOLDOWN_DAYS: int = 3
const WAR_VICTORY_NEEDED: int = 3
const MAX_ALLIANCES: int = 3

var diplomacy_relations: Dictionary = {}
var active_alliances: Array = []
var active_wars: Array = []
var trade_cooldowns: Dictionary = {}
var envoy_cooldown_remaining: int = 0
var pending_diplomacy_event: Dictionary = {}
var war_victory_count: Dictionary = {}
var war_days_elapsed: Dictionary = {}
var event_cooldown_days: int = 0

func init_diplomacy():
	diplomacy_relations.clear()
	for faction in MAJOR_FACTIONS:
		var rep = Global.faction_reputation.get(faction, 0)
		diplomacy_relations[faction] = rep
	active_alliances.clear()
	active_wars.clear()
	trade_cooldowns.clear()
	envoy_cooldown_remaining = 0
	pending_diplomacy_event.clear()
	war_victory_count.clear()
	war_days_elapsed.clear()
	event_cooldown_days = 3

func daily_tick():
	if not Global.player_data:
		return
	var rank = Global.player_data.rank
	if envoy_cooldown_remaining > 0:
		envoy_cooldown_remaining -= 1
	for faction in trade_cooldowns:
		if trade_cooldowns[faction] > 0:
			trade_cooldowns[faction] -= 1
	_process_war_daily()
	if event_cooldown_days > 0:
		event_cooldown_days -= 1
		return
	event_cooldown_days = 3
	if randf() < 0.30:
		_generate_diplomacy_event()

func get_relation(faction_id: String) -> int:
	return diplomacy_relations.get(faction_id, 0)

func change_relation(faction_id: String, delta: int):
	if not diplomacy_relations.has(faction_id):
		diplomacy_relations[faction_id] = 0
	diplomacy_relations[faction_id] = clamp(diplomacy_relations[faction_id] + delta, -100, 100)
	Global.change_reputation(faction_id, delta)

func send_envoy(faction_id: String) -> Dictionary:
	if envoy_cooldown_remaining > 0:
		return {"success": false, "message": "使者尚未归返，还需等待%d天。" % envoy_cooldown_remaining}
	if Global.yuan_stone < SEND_ENVOY_COST:
		return {"success": false, "message": "元石不足，派遣使者需要%d元石。" % SEND_ENVOY_COST}
	Global.yuan_stone -= SEND_ENVOY_COST
	envoy_cooldown_remaining = SEND_ENVOY_COOLDOWN_DAYS
	change_relation(faction_id, SEND_ENVOY_REP_GAIN)
	AIMemory.add_event_memory("faction", "派遣使者前往%s，关系提升至%d。" % [faction_id, get_relation(faction_id)], 3.0)
	return {"success": true, "message": "使者已出发前往%s！关系+%d。" % [faction_id, SEND_ENVOY_REP_GAIN], "rep_change": SEND_ENVOY_REP_GAIN}

func form_alliance(faction_id: String) -> Dictionary:
	if faction_id in active_alliances:
		return {"success": false, "message": "已与%s结盟。" % faction_id}
	if active_alliances.size() >= MAX_ALLIANCES:
		return {"success": false, "message": "同盟数量已达上限（%d个）。" % MAX_ALLIANCES}
	if get_relation(faction_id) < 60:
		return {"success": false, "message": "关系不足，需要60以上才可结盟（当前：%d）。" % get_relation(faction_id)}
	active_alliances.append(faction_id)
	change_relation(faction_id, 10)
	AIMemory.add_event_memory("faction", "与%s结成同盟！" % faction_id, 7.0)
	return {"success": true, "message": "与%s歃血为盟！盟友地盘可免费休息，商店折扣增大。" % faction_id}

func declare_war(faction_id: String) -> Dictionary:
	if faction_id in active_wars:
		return {"success": false, "message": "已与%s处于交战状态。" % faction_id}
	if faction_id in active_alliances:
		active_alliances.erase(faction_id)
	active_wars.append(faction_id)
	change_relation(faction_id, -50)
	war_victory_count[faction_id] = 0
	war_days_elapsed[faction_id] = 0
	AIMemory.add_event_memory("faction", "对%s宣战！" % faction_id, 8.0)
	return {"success": true, "message": "对%s宣战！其地盘战斗频率加倍，胜利后获得大量战利品。" % faction_id}

func simulate_war_encounter(faction_id: String) -> Dictionary:
	var enemies = FACTION_WAR_ENEMIES.get(faction_id, FACTION_WAR_ENEMIES.get("古月山寨", []))
	if enemies.is_empty():
		return {"enemy_name": "劫修", "stats": {"hp": 100, "atk": 30, "def": 15}, "rewards": {"yuan": 100}}
	var template = enemies[randi() % enemies.size()]
	var result = {
		"enemy_name": template["name"],
		"stats": {"hp": template["hp"], "atk": template["atk"], "def": template["def"]},
		"ai_type": template.get("ai_type", "default"),
		"rewards": {"yuan": template["loot_yuan"], "war_victory_for": faction_id}
	}
	return result

func resolve_war_victory(faction_id: String) -> Dictionary:
	war_victory_count[faction_id] = war_victory_count.get(faction_id, 0) + 1
	var count = war_victory_count[faction_id]
	var loot_yuan = randi_range(200, 800)
	Global.yuan_stone += loot_yuan
	change_relation(faction_id, 10)
	var result = {"loot_yuan": loot_yuan, "victories": count, "message": "击败%s！当前战绩：%d/%d胜。" % [faction_id, count, WAR_VICTORY_NEEDED]}
	if count >= WAR_VICTORY_NEEDED:
		active_wars.erase(faction_id)
		war_days_elapsed.erase(faction_id)
		var bonus = randi_range(500, 1500)
		Global.yuan_stone += bonus
		change_relation(faction_id, 30)
		result["war_won"] = true
		result["message"] = "对%s的战争取得胜利！获得额外战利品%d元石。关系恢复至%d。" % [faction_id, bonus, get_relation(faction_id)]
		AIMemory.add_event_memory("faction", "赢得对%s的战争！" % faction_id, 8.0)
	return result

func resolve_diplomacy_event(choice: String):
	if pending_diplomacy_event.is_empty():
		return
	var event_data = pending_diplomacy_event
	var faction_id = event_data.get("faction_id", "")
	var event_type = event_data.get("type", "")
	match event_type:
		"challenge":
			if choice == "fight":
				change_relation(faction_id, 5)
				var war_data = simulate_war_encounter(faction_id)
				Global.custom_enemy_data = {
					"name": war_data["enemy_name"],
					"hp": war_data["stats"]["hp"],
					"atk": war_data["stats"]["atk"],
					"def": war_data["stats"]["def"],
					"ai_type": war_data.get("ai_type", "default"),
				}
				Global.current_enemy = war_data["enemy_name"]
				Global.pending_battle_reward = JSON.stringify(war_data.get("rewards", {}))
				Global.diplomacy_battle_pending = true
			else:
				change_relation(faction_id, -10)
				if Global.faction_data.has("reputation"):
					Global.faction_data["reputation"] = max(0, Global.faction_data.get("reputation", 0) - 5)
		"aid":
			if choice == "help":
				change_relation(faction_id, 20)
				Global.advance_time(3)
			else:
				change_relation(faction_id, -5)
		"trade":
			if choice == "accept_trade":
				change_relation(faction_id, 15)
				var trade_income = randi_range(100, 400)
				Global.yuan_stone += trade_income
				trade_cooldowns[faction_id] = 5
			else:
				change_relation(faction_id, -5)
		"alliance":
			if choice == "form_alliance":
				form_alliance(faction_id)
			else:
				change_relation(faction_id, -15)
		"war_declaration":
			if choice == "accept_war":
				declare_war(faction_id)
			else:
				if Global.yuan_stone >= 500:
					Global.yuan_stone -= 500
					change_relation(faction_id, 20)
				else:
					change_relation(faction_id, -20)
	pending_diplomacy_event.clear()

func _generate_diplomacy_event():
	if not Global.player_data:
		return
	var rank = Global.player_data.rank
	var eligible = []
	for evt_id in DIPLOMACY_EVENTS:
		var evt = DIPLOMACY_EVENTS[evt_id]
		if rank < evt.get("min_rank", 0):
			continue
		eligible.append(evt_id)
	if eligible.is_empty():
		return
	var selected_id = eligible[randi() % eligible.size()]
	var evt = DIPLOMACY_EVENTS[selected_id]
	var best_faction = ""
	var best_rep = -999
	var worst_faction = ""
	var worst_rep = 999
	for faction in MAJOR_FACTIONS:
		if faction == "天庭" and selected_id in ["alliance_offer"]:
			continue
		var rel = get_relation(faction)
		if rel > best_rep:
			best_rep = rel
			best_faction = faction
		if rel < worst_rep:
			worst_rep = rel
			worst_faction = faction
	var faction_id = ""
	match selected_id:
		"neighbor_challenge", "war_threat":
			faction_id = worst_faction if worst_rep < evt.get("rep_threshold", 0) else best_faction
		"aid_request", "trade_request", "alliance_offer":
			faction_id = best_faction if best_rep >= evt.get("rep_threshold", 0) else ""
		_:
			faction_id = MAJOR_FACTIONS[randi() % MAJOR_FACTIONS.size()]
	if faction_id == "" or faction_id in active_wars:
		return
	if faction_id == "天庭" and selected_id in ["alliance_offer"]:
		return
	pending_diplomacy_event = {
		"type": selected_id,
		"faction_id": faction_id,
		"name": evt["name"],
		"desc": evt["desc_template"] % faction_id,
		"choices": evt["choices"],
	}
	AIMemory.add_event_memory("faction", "%s：%s" % [faction_id, evt["name"]], 5.0)

func _process_war_daily():
	for faction_id in active_wars:
		war_days_elapsed[faction_id] = war_days_elapsed.get(faction_id, 0) + 1
		if randf() < 0.15:
			var loss = int(Global.yuan_stone * 0.05)
			Global.yuan_stone = max(0, Global.yuan_stone - loss)
			AIMemory.add_event_memory("faction", "%s发起偷袭，损失%d元石！" % [faction_id, loss], 4.0)
		if war_days_elapsed[faction_id] >= 30:
			active_wars.erase(faction_id)
			change_relation(faction_id, 20)
			war_days_elapsed.erase(faction_id)
			war_victory_count.erase(faction_id)
			AIMemory.add_event_memory("faction", "与%s的战争陷入僵局，自动议和。" % faction_id, 5.0)

func has_pending_event() -> bool:
	return not pending_diplomacy_event.is_empty()

func get_pending_event() -> Dictionary:
	return pending_diplomacy_event

func serialize() -> Dictionary:
	return {
		"diplomacy_relations": diplomacy_relations,
		"active_alliances": active_alliances,
		"active_wars": active_wars,
		"trade_cooldowns": trade_cooldowns,
		"envoy_cooldown_remaining": envoy_cooldown_remaining,
		"war_victory_count": war_victory_count,
		"war_days_elapsed": war_days_elapsed,
		"event_cooldown_days": event_cooldown_days,
	}

func deserialize(data: Dictionary):
	if data.is_empty():
		return
	diplomacy_relations = data.get("diplomacy_relations", {})
	active_alliances = data.get("active_alliances", [])
	active_wars = data.get("active_wars", [])
	trade_cooldowns = data.get("trade_cooldowns", {})
	envoy_cooldown_remaining = data.get("envoy_cooldown_remaining", 0)
	war_victory_count = data.get("war_victory_count", {})
	war_days_elapsed = data.get("war_days_elapsed", {})
	event_cooldown_days = data.get("event_cooldown_days", 3)
