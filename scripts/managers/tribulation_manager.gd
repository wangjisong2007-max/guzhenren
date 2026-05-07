extends Node
class_name TribulationManager

# 升仙劫管理器 — 六转突破三阶段考验

enum Phase { PREPARATION, THUNDER_TRIBULATION, HEART_DEMON, BODY_REMOLD, COMPLETE, FAILED }

var current_phase: int = Phase.PREPARATION
var thunder_wave: int = 0
var max_thunder_waves: int = 3
var heart_demon_choices: Array = []
var heart_demon_correct: Array = []
var heart_demon_index: int = 0
var lifespan_lost: float = 0.0
var sacrificed_gu: Array = []
var player: CharacterData

const TRIBULATION_REQUIREMENTS = {
	"rank": 5,
	"rank_stage": 9,
	"ascension_items": ["天地二气引", "护魂丹", "仙窍开辟石"],
}

func _ready():
	player = Global.player_data

func can_attempt_tribulation() -> bool:
	if not player:
		return false
	if player.rank != 5 or player.rank_stage < 9:
		return false
	for item_name in TRIBULATION_REQUIREMENTS["ascension_items"]:
		if not _has_item(item_name):
			return false
	return true

func start_tribulation() -> Dictionary:
	if not can_attempt_tribulation():
		return {"success": false, "message": "条件不足：需要五转巅峰 + 升仙三宝（天地二气引、护魂丹、仙窍开辟石）"}

	# 消耗升仙三宝
	for item_name in TRIBULATION_REQUIREMENTS["ascension_items"]:
		Global.remove_item(item_name)

	current_phase = Phase.THUNDER_TRIBULATION
	thunder_wave = 0
	lifespan_lost = 0.0
	sacrificed_gu.clear()

	return {"success": true, "message": "天劫即将降临！第一波仙雷正在凝聚……"}

func get_thunder_wave_info() -> Dictionary:
	var waves = [
		{"name": "第一波：青霄仙雷", "damage": 40, "desc": "青光雷柱自九天劈落，蕴含天地仙元之力。"},
		{"name": "第二波：紫电仙雷", "damage": 60, "desc": "紫色电光交织如网，比第一波凶猛得多！"},
		{"name": "第三波：混元仙雷", "damage": 90, "desc": "混沌色的雷霆携带劫灭之威——这是最后一波！"},
	]
	if thunder_wave < waves.size():
		return waves[thunder_wave]
	return waves[waves.size() - 1]

func resolve_thunder_choice(choice: String) -> Dictionary:
	# choice: "yuan" / "health" / "sacrifice"
	var wave_info = get_thunder_wave_info()
	var result = {"success": true, "message": "", "phase_complete": false}

	match choice:
		"yuan":
			var cost = wave_info["damage"] * 0.8
			if player.current_yuan >= cost:
				player.current_yuan -= cost
				result["message"] = "你以真元硬撼仙雷，消耗%.0f真元！" % cost
			else:
				var shortfall = cost - player.current_yuan
				player.current_yuan = 0
				player.take_damage(shortfall * 0.5)
				result["message"] = "真元不足，仙雷余威伤及肉身！消耗全部真元并损失%.0f气血。" % (shortfall * 0.5)
		"health":
			var dmg = wave_info["damage"] * 0.5
			player.take_damage(dmg)
			result["message"] = "你以肉身硬接仙雷，损失%.0f气血！" % dmg
			if player.is_knocked_out():
				result["success"] = false
				result["message"] += "\n肉身崩溃……你昏死过去。"
				current_phase = Phase.FAILED
				return result
		"sacrifice":
			var mortal_gu = _get_sacrificable_gu()
			if mortal_gu.size() > 0:
				var gu = mortal_gu[randi() % mortal_gu.size()]
				Global.player_gu_list.erase(gu)
				sacrificed_gu.append(gu.gu_name)
				result["message"] = "你以%s为代价挡住仙雷——蛊虫化作飞灰，但为你争取了生机。" % gu.gu_name
			else:
				# no mortal gu to sacrifice
				player.take_damage(wave_info["damage"] * 0.7)
				result["message"] = "没有凡蛊可献祭！你只能硬抗——损失%.0f气血。" % (wave_info["damage"] * 0.7)
				if player.is_knocked_out():
					result["success"] = false
					result["message"] += "\n肉身崩溃……你昏死过去。"
					current_phase = Phase.FAILED
					return result

	thunder_wave += 1
	if thunder_wave >= max_thunder_waves:
		result["phase_complete"] = true
		current_phase = Phase.HEART_DEMON
		_generate_heart_demon_questions()
		result["message"] += "\n三道仙雷全部渡过！但更大的考验即将来临——心魔劫开始了！"
	else:
		result["message"] += "\n下一波仙雷正在酝酿……"

	return result

func _get_sacrificable_gu() -> Array:
	var mortal = []
	for gu in Global.player_gu_list:
		if not gu.is_destiny_gu and not gu.gu_name.begins_with("仙蛊"):
			mortal.append(gu)
	return mortal

# ============================================================
# 心魔劫
# ============================================================

func _generate_heart_demon_questions():
	heart_demon_choices.clear()
	heart_demon_correct.clear()
	heart_demon_index = 0

	# 心魔劫题目 — 每道题考验核心理念
	# 正确选项基于"不信命/反抗宿命"的方源核心哲学
	var questions = [
		{
			"text": "心魔化作一道苍老的声音：'孩子，命运早已注定，何必挣扎？接受它，你将不再痛苦。'",
			"options": [
				{"text": "接受命运的安排", "correct": false, "desc": "顺从命运的诱惑如蜜糖般甜美……"},
				{"text": "我命由我不由天！", "correct": true, "desc": "不信命的力量在心中燃烧！"},
				{"text": "沉默不语", "correct": false, "desc": "沉默便是默认……"},
			],
		},
		{
			"text": "心魔幻化出你一生最恨的仇敌，狞笑道：'杀了我，你便能获得自由。但若你动手，与我又有什么区别？'",
			"options": [
				{"text": "毫不留情地斩杀", "correct": true, "desc": "快意恩仇并非堕落，而是坚守本心。"},
				{"text": "放下仇恨，以德报怨", "correct": false, "desc": "心魔在你放下仇恨时疯狂滋长……"},
				{"text": "犹豫不决", "correct": false, "desc": "犹豫给了心魔可趁之机。"},
			],
		},
		{
			"text": "心魔展现出一幅仙庭盛景：'加入天庭，你将获得无尽的资源与地位。背叛他们，你将举世皆敌。'",
			"options": [
				{"text": "加入天庭，接受招安", "correct": false, "desc": "你感到一道追踪印记烙在了魂魄之上。"},
				{"text": "天庭又如何？我自逍遥！", "correct": true, "desc": "逍遥自在，不跪天地——这才是蛊仙之道！"},
				{"text": "假装接受，虚与委蛇", "correct": false, "desc": "心魔最擅长的就是利用你的犹豫。"},
			],
		},
	]

	# 随机选2题
	questions.shuffle()
	for i in range(min(2, questions.size())):
		heart_demon_choices.append(questions[i])

func get_heart_demon_question() -> Dictionary:
	if heart_demon_index >= heart_demon_choices.size():
		return {}
	return heart_demon_choices[heart_demon_index]

func answer_heart_demon(choice_index: int) -> Dictionary:
	if heart_demon_index >= heart_demon_choices.size():
		return {"phase_complete": true, "message": ""}

	var question = heart_demon_choices[heart_demon_index]
	var choice = question["options"][choice_index]
	var result = {"correct": choice["correct"], "message": choice["desc"], "phase_complete": false}

	if not choice["correct"]:
		var loss = randi_range(5, 15)
		player.max_lifespan -= loss
		player.current_lifespan = min(player.current_lifespan, player.max_lifespan)
		lifespan_lost += loss
		result["message"] += "\n心魔乘虚而入！永久损失%d年寿元。" % loss

	heart_demon_index += 1
	if heart_demon_index >= heart_demon_choices.size():
		result["phase_complete"] = true
		current_phase = Phase.BODY_REMOLD
		if lifespan_lost > 0:
			result["message"] += "\n心魔劫结束。你虽守住本心，却付出了寿元的代价。肉身重塑即将开始……"
		else:
			result["message"] += "\n心魔劫结束。你以坚不可摧的意志击碎了所有心魔！肉身重塑即将开始……"

	return result

# ============================================================
# 肉身重塑
# ============================================================

func resolve_body_remold(choice: String) -> Dictionary:
	# choice: "sacrifice_all" / "hibernate_all"
	var result = {"success": true, "message": "", "breakthrough_success": true}

	var affected_gu = []
	match choice:
		"sacrifice_all":
			var to_remove = []
			for gu in Global.player_gu_list:
				if not gu.is_destiny_gu:
					to_remove.append(gu)
					affected_gu.append(gu.gu_name)
			for gu in to_remove:
				Global.player_gu_list.erase(gu)
			result["message"] = "你将%d只凡蛊献祭——它们的精华融入空窍，助你开辟洞天。\n" % affected_gu.size()
			for name in affected_gu:
				result["message"] += "%s化作养料……\n" % name
		"hibernate_all":
			for gu in Global.player_gu_list:
				if not gu.is_destiny_gu:
					gu.is_hibernating = true
					affected_gu.append(gu.gu_name)
			result["message"] = "你让%d只凡蛊陷入沉眠——它们将在你的洞天中沉睡，等待你苏醒之日。\n" % affected_gu.size()
			for name in affected_gu:
				result["message"] += "%s进入沉眠……\n" % name

	# 执行突破
	result["message"] += "\n空窍剧烈震颤——天地二气在窍中交汇！\n"
	result["message"] += "仙窍开辟！洞天胚胎成形！\n"

	# 应用突破结果
	_perform_breakthrough()

	current_phase = Phase.COMPLETE
	return result

func _perform_breakthrough():
	player.rank = 6
	player.rank_stage = 0
	player.max_lifespan += 500
	player.current_lifespan += 500
	player.max_yuan *= 2
	player.current_yuan = player.max_yuan
	player.max_health = player.calculate_max_health()
	player.current_health = player.max_health
	player.breakthrough_progress = 0.0
	player.breakthrough_cost = 500  # 六转突破七转的基础消耗
	player.total_films_needed = CharacterData.RANK_FILM_LAYERS.get(6, 15)

	# 记录六转突破
	Global.main_story_flags["ascended_to_immortal"] = true
	AIMemory.add_event_memory("world", "成功渡过升仙劫，晋升六转蛊仙！", 8.0)

	# Step 30: 初始化洞天福地
	Global.grotto_initialized = true
	Global.grotto_spirit_energy = 100
	Global.grotto_area_mu = 10
	if Global.grotto_mgr:
		Global.grotto_mgr.init_grotto()

func get_tribulation_summary() -> String:
	var text = "=== 升仙劫概要 ===\n"
	match current_phase:
		Phase.PREPARATION:
			text += "状态：准备中\n"
			text += "条件：五转巅峰 + 升仙三宝\n"
		Phase.THUNDER_TRIBULATION:
			text += "阶段：天劫降临（第%d/%d波）\n" % [thunder_wave + 1, max_thunder_waves]
		Phase.HEART_DEMON:
			text += "阶段：心魔劫（第%d/%d问）\n" % [heart_demon_index + 1, heart_demon_choices.size()]
		Phase.BODY_REMOLD:
			text += "阶段：肉身重塑\n"
		Phase.COMPLETE:
			text += "结果：成功！\n"
			text += "晋升六转蛊仙！\n"
			text += "寿元+500年\n"
			if lifespan_lost > 0:
				text += "心魔劫损失寿元：%.0f年\n" % lifespan_lost
			if sacrificed_gu.size() > 0:
				text += "献祭的蛊虫：%s\n" % ", ".join(sacrificed_gu)
		Phase.FAILED:
			text += "结果：失败……\n"
			if Global.has_spring_autumn_cicada:
				text += "但春秋蝉的光芒笼罩了你——重生时机将至。\n"
	return text

# ============================================================
# 辅助
# ============================================================

func _has_item(item_name: String) -> bool:
	for item in Global.inventory:
		if item.item_name == item_name:
			return item.quantity >= 1
	return false

func Global.remove_item(item_name: String):
	for item in Global.inventory:
		if item.item_name == item_name:
			item.quantity -= 1
			if item.quantity <= 0:
				Global.inventory.erase(item)
			return

func serialize() -> Dictionary:
	return {
		"current_phase": current_phase,
		"thunder_wave": thunder_wave,
		"heart_demon_index": heart_demon_index,
		"lifespan_lost": lifespan_lost,
		"sacrificed_gu": sacrificed_gu,
	}

func deserialize(data: Dictionary):
	if data.has("current_phase"):
		current_phase = data["current_phase"]
	if data.has("thunder_wave"):
		thunder_wave = data["thunder_wave"]
	if data.has("heart_demon_index"):
		heart_demon_index = data["heart_demon_index"]
	if data.has("lifespan_lost"):
		lifespan_lost = data["lifespan_lost"]
	if data.has("sacrificed_gu"):
		sacrificed_gu = data["sacrificed_gu"]
