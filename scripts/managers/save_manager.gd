extends Node
class_name SaveManager

const SAVE_PATH = "user://save_game_%d.json"

func save_game(slot: int) -> bool:
	var data = {
		"player_data": _serialize_player(),
		"player_gu_list": _serialize_gu_list(),
		"inventory": _serialize_inventory(),
		"yuan_stone": Global.yuan_stone,
		"world_day": Global.world_day,
		"faction_reputation": Global.faction_reputation,
		"main_story_flags": Global.main_story_flags,
		"unlocked_regions": Global.unlocked_regions,
		"current_region": Global.current_region,
		"bone_mountain_cleared": Global.bone_mountain_cleared,
		"battle_items": _serialize_battle_items(),
		"quick_slots": _serialize_quick_slots(),
		"has_spring_autumn_cicada": Global.has_spring_autumn_cicada,
		"rebirth_count": Global.rebirth_count,
		"retained_affinity_level": Global.retained_affinity_level,
		"retained_killer_moves": Global.retained_killer_moves,
		"unlocked_killer_moves": Global.unlocked_killer_moves,
		"met_npcs": Global.met_npcs,
		"rensu_zhuan_pages": Global.rensu_zhuan_pages,
		"ai_state": _serialize_ai_state(),
		"ai_memory": AIMemory.serialize(),
		"faction_data": Global.faction_mgr.serialize() if Global.faction_mgr else {},
		"immortal_frag_data": Global.immortal_frag_mgr.serialize() if Global.immortal_frag_mgr else {},
		"tribulation_data": Global.tribulation_mgr.serialize() if Global.tribulation_mgr else {},
		"diplomacy_data": Global.diplomacy_mgr.serialize() if Global.diplomacy_mgr else {},
		"grotto_data": Global.grotto_mgr.serialize() if Global.grotto_mgr else {},
		"bounty_data": Global.bounty_mgr.serialize() if Global.bounty_mgr else {},
		"diplomacy_relations": Global.diplomacy_relations,
		"active_alliances": Global.active_alliances,
		"active_wars": Global.active_wars,
		"grotto_initialized": Global.grotto_initialized,
		"grotto_area_mu": Global.grotto_area_mu,
		"grotto_spirit_energy": Global.grotto_spirit_energy,
		"bounty_active": Global.bounty_active,
		"bounty_level": Global.bounty_level,
		"forced_missions": Global.forced_missions,
		"save_time": Time.get_datetime_string_from_system(),
	}
	var file = FileAccess.open(SAVE_PATH % slot, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
		return true
	return false

func load_game(slot: int) -> bool:
	if not FileAccess.file_exists(SAVE_PATH % slot):
		return false
	var file = FileAccess.open(SAVE_PATH % slot, FileAccess.READ)
	var json = JSON.new()
	var error = json.parse(file.get_as_text())
	file.close()
	if error == OK:
		var data = json.get_data()
		_deserialize_to_global(data)
		return true
	return false

func get_save_summary(slot: int) -> String:
	if not FileAccess.file_exists(SAVE_PATH % slot):
		return "空"
	var file = FileAccess.open(SAVE_PATH % slot, FileAccess.READ)
	var json = JSON.new()
	var error = json.parse(file.get_as_text())
	file.close()
	if error == OK:
		var data = json.get_data()
		var time_str = data.get("save_time", "未知")
		var day = data.get("world_day", 0)
		return "第%d天 | %s" % [day, time_str]
	return "存档损坏"

func _serialize_ai_state() -> Dictionary:
	var ai_state = {
		"dialogue_history": {},
		"encounter_log": Global.encounter_log.duplicate(true),
	}
	for npc_id in ["白凝冰", "黑楼兰", "铁若男"]:
		if Global.dialogue_history_store.has(npc_id):
			var history = Global.dialogue_history_store[npc_id]
			# Limit saved history to last 15 entries + first 3 per NPC
			if history.size() > 50:
				var trimmed = history.slice(0, 3)
				trimmed.append_array(history.slice(history.size() - 15, history.size()))
				ai_state["dialogue_history"][npc_id] = trimmed
			else:
				ai_state["dialogue_history"][npc_id] = history
	return ai_state

func _serialize_player() -> Dictionary:
	var p = Global.player_data
	if p == null:
		return {}
	return {
		"char_name": p.char_name,
		"rank": p.rank,
		"rank_stage": p.rank_stage,
		"aptitude": p.aptitude,
		"max_yuan": p.max_yuan,
		"current_yuan": p.current_yuan,
		"max_lifespan": p.max_lifespan,
		"current_lifespan": p.current_lifespan,
		"max_health": p.max_health,
		"current_health": p.current_health,
		"current_shield": p.current_shield,
		"shield_remaining_turns": p.shield_remaining_turns,
		"breakthrough_progress": p.breakthrough_progress,
		"breakthrough_cost": p.breakthrough_cost,
		"breakthrough_risk": p.breakthrough_risk,
		"momentum": p.momentum,
		"affinity": p.affinity,
		"affinity_level": p.affinity_level,
		"affinity_exp": p.affinity_exp,
		"affinity_exp_to_next": p.affinity_exp_to_next,
		"special_body": p.special_body,
		"special_body_side_effect": p.special_body_side_effect,
		"films_pushed": p.films_pushed,
		"total_films_needed": p.total_films_needed,
	}

func _serialize_gu_list() -> Array:
	var result = []
	for gu in Global.player_gu_list:
		result.append({
			"gu_name": gu.gu_name,
			"rank": gu.rank,
			"skill_name": gu.skill_name,
			"skill_desc": gu.skill_desc,
			"yuan_cost": gu.yuan_cost,
			"base_damage": gu.base_damage,
			"loyalty": gu.loyalty,
			"hunger_days_max": gu.hunger_days_max,
			"hunger_days_current": gu.hunger_days_current,
			"food_type": gu.food_type,
			"is_hibernating": gu.is_hibernating,
			"is_equipped": gu.is_equipped,
			"slot_index": gu.slot_index,
			"is_destiny_gu": gu.is_destiny_gu,
			"destiny_bonus": gu.destiny_bonus,
		})
	return result

func _serialize_inventory() -> Array:
	var result = []
	for item in Global.inventory:
		result.append({
			"item_name": item.item_name,
			"item_type": item.item_type,
			"quantity": item.quantity,
			"sell_price": item.sell_price,
			"description": item.description,
		})
	return result

func _serialize_battle_items() -> Array:
	var result = []
	for item in Global.battle_items:
		result.append({
			"item_name": item.item_name,
			"effect_type": item.effect_type,
			"effect_value": item.effect_value,
			"item_desc": item.item_desc,
		})
	return result

func _serialize_quick_slots() -> Array:
	var result = []
	for item in Global.quick_slots:
		if item != null:
			result.append({
				"item_name": item.item_name,
				"effect_type": item.effect_type,
				"effect_value": item.effect_value,
				"item_desc": item.item_desc,
			})
		else:
			result.append(null)
	return result

func _deserialize_to_global(data: Dictionary):
	var p = CharacterData.new()
	if data.has("player_data") and data["player_data"].size() > 0:
		var pd = data["player_data"]
		p.char_name = pd.get("char_name", "方源")
		p.rank = pd.get("rank", 1)
		p.rank_stage = pd.get("rank_stage", 0)
		p.aptitude = pd.get("aptitude", 3)
		p.max_yuan = pd.get("max_yuan", 100.0)
		p.current_yuan = pd.get("current_yuan", 100.0)
		p.max_lifespan = pd.get("max_lifespan", 80.0)
		p.current_lifespan = pd.get("current_lifespan", 80.0)
		p.max_health = pd.get("max_health", 100.0)
		p.current_health = pd.get("current_health", p.max_health)
		p.current_shield = pd.get("current_shield", 0.0)
		p.shield_remaining_turns = pd.get("shield_remaining_turns", 0)
		p.breakthrough_progress = pd.get("breakthrough_progress", 0.0)
		p.breakthrough_cost = pd.get("breakthrough_cost", 50)
		p.breakthrough_risk = pd.get("breakthrough_risk", 0.3)
		p.momentum = pd.get("momentum", 0.0)
		p.affinity = pd.get("affinity", "")
		p.affinity_level = pd.get("affinity_level", 0)
		p.affinity_exp = pd.get("affinity_exp", 0.0)
		p.affinity_exp_to_next = pd.get("affinity_exp_to_next", 100.0)
		p.special_body = pd.get("special_body", "")
		p.special_body_side_effect = pd.get("special_body_side_effect", "")
		p.films_pushed = pd.get("films_pushed", 0)
		p.total_films_needed = pd.get("total_films_needed", 3)
	Global.player_data = p

	Global.player_gu_list = []
	if data.has("player_gu_list"):
		for gd in data["player_gu_list"]:
			var gu = GuData.new()
			gu.gu_name = gd.get("gu_name", "")
			gu.rank = gd.get("rank", 1)
			gu.skill_name = gd.get("skill_name", "")
			gu.skill_desc = gd.get("skill_desc", "")
			gu.yuan_cost = gd.get("yuan_cost", 10.0)
			gu.base_damage = gd.get("base_damage", 15.0)
			gu.loyalty = gd.get("loyalty", 100.0)
			gu.hunger_days_max = gd.get("hunger_days_max", 7)
			gu.hunger_days_current = gd.get("hunger_days_current", 0)
			gu.food_type = gd.get("food_type", "")
			gu.is_hibernating = gd.get("is_hibernating", false)
			gu.is_equipped = gd.get("is_equipped", false)
			gu.slot_index = gd.get("slot_index", -1)
			gu.is_destiny_gu = gd.get("is_destiny_gu", false)
			gu.destiny_bonus = gd.get("destiny_bonus", 1.2)
			Global.player_gu_list.append(gu)

	Global.inventory = []
	if data.has("inventory"):
		for idata in data["inventory"]:
			var item = ItemData.new()
			item.item_name = idata.get("item_name", "")
			item.item_type = idata.get("item_type", "")
			item.quantity = idata.get("quantity", 1)
			item.sell_price = idata.get("sell_price", 0)
			item.description = idata.get("description", "")
			Global.inventory.append(item)

	Global.battle_items = []
	if data.has("battle_items"):
		for bd in data["battle_items"]:
			var item = BattleItemData.new()
			item.item_name = bd.get("item_name", "")
			item.effect_type = bd.get("effect_type", "")
			item.effect_value = bd.get("effect_value", 0.0)
			item.item_desc = bd.get("item_desc", "")
			Global.battle_items.append(item)

	Global.quick_slots = [null, null, null]
	if data.has("quick_slots"):
		for i in range(min(data["quick_slots"].size(), 3)):
			var qd = data["quick_slots"][i]
			if qd != null:
				var item = BattleItemData.new()
				item.item_name = qd.get("item_name", "")
				item.effect_type = qd.get("effect_type", "")
				item.effect_value = qd.get("effect_value", 0.0)
				item.item_desc = qd.get("item_desc", "")
				Global.quick_slots[i] = item

	Global.yuan_stone = data.get("yuan_stone", 0)
	Global.world_day = data.get("world_day", 1)
	Global.world_day_text = "第%d天" % Global.world_day
	Global.faction_reputation = data.get("faction_reputation", {"古月山寨": 0, "百家寨": 0, "铁家": 0, "商队": 10, "长生天": 0, "散修": 0})
	Global.main_story_flags = data.get("main_story_flags", {})
	Global.unlocked_regions = data.get("unlocked_regions", ["南疆"])
	Global.current_region = data.get("current_region", "南疆")
	Global.bone_mountain_cleared = data.get("bone_mountain_cleared", false)
	Global.has_spring_autumn_cicada = data.get("has_spring_autumn_cicada", false)
	Global.rebirth_count = data.get("rebirth_count", 0)
	Global.retained_affinity_level = data.get("retained_affinity_level", 0)
	Global.retained_killer_moves = data.get("retained_killer_moves", [])
	Global.unlocked_killer_moves = data.get("unlocked_killer_moves", [])
	Global.met_npcs = data.get("met_npcs", [])
	Global.rensu_zhuan_pages = data.get("rensu_zhuan_pages", [])

	if data.has("ai_state"):
		_restore_ai_state(data["ai_state"])
	if data.has("ai_memory"):
		AIMemory.deserialize(data["ai_memory"])
	if data.has("faction_data") and Global.faction_mgr:
		Global.faction_mgr.deserialize(data["faction_data"])
	if data.has("immortal_frag_data") and Global.immortal_frag_mgr:
		Global.immortal_frag_mgr.deserialize(data["immortal_frag_data"])
	if data.has("tribulation_data") and Global.tribulation_mgr:
		Global.tribulation_mgr.deserialize(data["tribulation_data"])
	if data.has("diplomacy_data") and Global.diplomacy_mgr:
		Global.diplomacy_mgr.deserialize(data["diplomacy_data"])
	if data.has("grotto_data") and Global.grotto_mgr:
		Global.grotto_mgr.deserialize(data["grotto_data"])
	if data.has("bounty_data") and Global.bounty_mgr:
		Global.bounty_mgr.deserialize(data["bounty_data"])
	Global.diplomacy_relations = data.get("diplomacy_relations", {})
	Global.active_alliances = data.get("active_alliances", [])
	Global.active_wars = data.get("active_wars", [])
	Global.grotto_initialized = data.get("grotto_initialized", false)
	Global.grotto_area_mu = data.get("grotto_area_mu", 10)
	Global.grotto_spirit_energy = data.get("grotto_spirit_energy", 0)
	Global.bounty_active = data.get("bounty_active", false)
	Global.bounty_level = data.get("bounty_level", 0)
	Global.forced_missions = data.get("forced_missions", [])


func _restore_ai_state(ai_state: Dictionary):
	if ai_state.has("dialogue_history"):
		for npc_id in ai_state["dialogue_history"]:
			Global.dialogue_history_store[npc_id] = ai_state["dialogue_history"][npc_id]
	if ai_state.has("encounter_log"):
		Global.encounter_log = ai_state["encounter_log"]