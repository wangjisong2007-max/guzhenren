extends Control
class_name BattleManager

@onready var enemy_name_label = $EnemyPanel/EnemyNameLabel
@onready var enemy_yuan_bar = $EnemyPanel/EnemyYuanBar
@onready var battle_log = $BattleLogPanel/BattleLog
@onready var player_status_label = $PlayerStatusLabel
@onready var attack_btn = $ActionPanel/AttackBtn

var player: CharacterData
var player_gu: Array = []
var current_gu_index: int = 0
var is_defending: bool = false
var enemy: CharacterData
var enemy_burn_duration: int = 0
var enemy_burn_damage: int = 3
var battle_cleared: bool = false
var enemy_killer_move_cooldown: int = 0

# Multi-wave support
var is_multi_wave: bool = false
var waves: Array = []
var current_wave: int = 0
var wave_rewards: Array = []

# Custom enemy override
var custom_enemy_name: String = ""
var custom_enemy_hp: float = 0
var custom_enemy_atk: float = 0
var custom_enemy_def: float = 0
var custom_enemy_ai_type: String = ""

func _ready():
	player = Global.player_data
	if player == null:
		player = CharacterData.new()
		player.char_name = "方源"
		player.max_lifespan = 80
		player.current_lifespan = 80
		player.max_yuan = 100
		player.current_yuan = 100
		player.max_health = player.calculate_max_health()
		player.current_health = player.max_health

	player_gu = []
	for gu in Global.player_gu_list:
		if gu.is_equipped and not gu.is_hibernating:
			player_gu.append(gu)
	player_gu.sort_custom(func(a, b): return a.slot_index < b.slot_index)
	if player_gu.size() == 0:
		player_gu = Global.player_gu_list
	player.equipped_gu = player_gu

	# Check for multi-wave data
	if Global.custom_enemy_data.has("name") and not Global.custom_enemy_data.is_empty():
		custom_enemy_name = Global.custom_enemy_data.get("name", "")
		custom_enemy_hp = Global.custom_enemy_data.get("hp", 0)
		custom_enemy_atk = Global.custom_enemy_data.get("atk", 0)
		custom_enemy_def = Global.custom_enemy_data.get("def", 0)
		custom_enemy_ai_type = Global.custom_enemy_data.get("ai_type", "")
		Global.custom_enemy_data.clear()

	_connect_buttons()
	_apply_affinity_passive()
	_apply_companion_passive()
	_setup_enemy()
	_refresh_ui()

func _connect_buttons():
	attack_btn.pressed.connect(_on_attack_pressed)
	$ActionPanel/GuSkillBtn.pressed.connect(_on_killer_move_pressed)
	$ActionPanel/SwitchGuBtn.pressed.connect(_on_switch_gu_pressed)
	$ActionPanel/DefendBtn.pressed.connect(_on_defend_pressed)
	$ActionPanel/EscapeBtn.pressed.connect(_on_escape_pressed)
	if $ActionPanel.has_node("ItemBtn"):
		$ActionPanel/ItemBtn.pressed.connect(_on_item_pressed)

func _apply_affinity_passive():
	if player.affinity == "":
		return
	match player.affinity:
		"力道":
			_add_log("【力道天赋：普攻伤害+30%】")
		"奴道":
			_add_log("【奴道天赋：每回合驱使兽群撕咬敌方造成3~8点伤害】")
		"血道":
			_add_log("【血道天赋：伤害的20%转化为气血恢复】")
		"魂道":
			_add_log("【魂道天赋：敌方伤害-15%】")
		"智道":
			_add_log("【智道天赋：逃遁成功率+25%】")
		"炎道":
			_add_log("【炎道天赋：攻击附带灼烧（敌方每回合-3气血，持续2回合）】")
		"剑道":
			_add_log("【剑道天赋：暴击率15%，暴击伤害2倍】")

func _apply_companion_passive():
	if not Global.active_companion:
		return
	var comp = Global.active_companion
	match comp.get("passive_bonus", ""):
		"ice_shield":
			_add_log("【白凝冰·北冥冰魄：战斗开始时获得冰甲护盾（30点，3回合）】")
			player.add_shield(30, 3)
		"strength_boost":
			_add_log("【黑楼兰·大力真武：普攻伤害+15%】")

func _setup_enemy():
	if is_multi_wave and waves.size() > 0:
		_start_next_wave()
		return

	enemy = CharacterData.new()
	if custom_enemy_name != "":
		enemy.char_name = custom_enemy_name
		enemy.max_health = custom_enemy_hp
		enemy.current_health = custom_enemy_hp
		enemy.max_yuan = 100
		enemy.current_yuan = 100
	else:
		enemy.char_name = Global.current_enemy
		match Global.current_enemy:
			"电狼":
				enemy.max_health = 35; enemy.max_yuan = 30
			"雪狼":
				enemy.max_health = 40; enemy.max_yuan = 35
			"石甲虫":
				enemy.max_health = 55; enemy.max_yuan = 20
			"劫修", "北原劫修":
				enemy.max_health = 45; enemy.max_yuan = 50
			"正道追兵":
				enemy.max_health = 55; enemy.max_yuan = 55
			"魔道灭口者":
				enemy.max_health = 50; enemy.max_yuan = 60
			"沙虫":
				enemy.max_health = 45; enemy.max_yuan = 30
			"沙匪":
				enemy.max_health = 50; enemy.max_yuan = 45
			"仙蛊傀儡":
				enemy.max_health = 200; enemy.max_yuan = 100
			"古修残念":
				enemy.max_health = 150; enemy.max_yuan = 120
			"正道巡查使":
				enemy.max_health = 120; enemy.max_yuan = 80
			"气海老祖留影":
				enemy.max_health = 180; enemy.max_yuan = 150
			"海兽":
				enemy.max_health = 150; enemy.max_yuan = 100
			"深海妖藤":
				enemy.max_health = 120; enemy.max_yuan = 80
			_:
				enemy.max_health = 30; enemy.max_yuan = 30

		enemy.current_health = enemy.max_health
		enemy.current_yuan = enemy.max_yuan
		enemy.max_lifespan = enemy.max_health
		enemy.current_lifespan = enemy.max_health

	enemy_burn_duration = 0
	enemy_killer_move_cooldown = 0

	enemy_name_label.text = enemy.char_name
	_add_log("遭遇%s！战斗开始！" % enemy.char_name)

	# Quick-kill check: rank >= 3 vs weak enemies
	if player.rank >= 3 and enemy.max_health < player.max_health * 0.15:
		_add_log("你修为远胜%s——速杀之！" % enemy.char_name)
		_on_quick_kill()
		return

	# AI battle flavor
	if Global.ai_battle_flavor_enabled and AIService and AIService.is_ai_available():
		LLMClient.chat_with_monster(enemy.char_name, 1.0, func(text, _ok):
			if text != "":
				_add_log(text))

func _on_quick_kill():
	battle_cleared = true
	var yuan_drop = randi_range(3, 8)
	Global.yuan_stone += yuan_drop
	_add_log("速杀 %s！获得元石 ×%d。" % [enemy.char_name, yuan_drop])
	player.gain_affinity_exp(2.0)
	_disable_all_buttons()
	_refresh_ui()
	await get_tree().create_timer(1.5).timeout
	_exit_battle()

func _on_attack_pressed():
	if player_gu.size() == 0:
		_add_log("没有装备蛊虫，无法攻击！")
		return

	var gu = player_gu[current_gu_index]
	if not player.consume_yuan(gu.yuan_cost):
		_add_log("真元不足，无法催动 %s！" % gu.gu_name)
		return

	if gu.base_damage == 0:
		player.restore_yuan(15)
		_add_log("%s催动 %s，%s！恢复了 15 点真元。" % [player.char_name, gu.gu_name, gu.skill_name])
	else:
		var penalty = gu.get_damage_penalty()
		var actual_damage = gu.base_damage * penalty
		if penalty < 1.0:
			_add_log("[%s 因%s，伤害降低至%.0f%%]" % [gu.gu_name, gu.get_hunger_state(), penalty * 100])

		var final_damage = actual_damage * player.get_affinity_bonus()

		if player.affinity == "力道":
			final_damage *= 1.3
		if Global.active_companion and Global.active_companion.get("passive_bonus", "") == "strength_boost":
			final_damage *= 1.15
		if player.affinity == "剑道" and randf() < 0.15 + player.affinity_level * 0.03:
			final_damage *= 2.0
			_add_log("【剑心通明！暴击！】")
		if player.affinity == "血道" and final_damage > 0:
			var heal = final_damage * 0.2
			player.restore_health(heal)
			_add_log("【血煞噬体！恢复了%.0f气血】" % heal)
		if gu.is_destiny_gu:
			final_damage *= gu.destiny_bonus
			_add_log("【本命蛊共鸣！伤害×%.1f】" % gu.destiny_bonus)
		if custom_enemy_def > 0:
			final_damage = max(1, final_damage - custom_enemy_def * 0.1)

		enemy.take_damage(final_damage)
		player.momentum += 10
		_add_log("%s催动 %s，%s 斩出！造成 %.0f 点伤害。" % [player.char_name, gu.gu_name, gu.skill_name, final_damage])

		player.gain_affinity_exp(5.0)

		if player.affinity == "炎道":
			enemy_burn_duration = 2
			_add_log("【炎道：%s被灼烧！持续2回合】" % enemy.char_name)

	if enemy.is_knocked_out():
		_on_victory()
	else:
		_enemy_turn()
	_refresh_ui()

func _on_killer_move_pressed():
	if player.momentum < 100:
		_add_log("夺势值不足，无法释放杀招！")
		return
	var affinity = player.affinity
	if affinity == "" or not Global.killer_moves.has(affinity):
		_add_log("你没有流派倾向，无法领悟杀招。")
		return
	if not player.consume_yuan(30):
		_add_log("真元不足，无法释放杀招！")
		return

	var move = Global.killer_moves[affinity]
	player.momentum = 0
	var dmg = move["damage"] * player.get_affinity_bonus()
	if affinity == "剑道" and randf() < 0.3:
		dmg *= 2
		_add_log("【剑心极致！暴击！】")
	if Global.active_companion and Global.active_companion.get("passive_bonus", "") == "strength_boost":
		dmg *= 1.15
	if custom_enemy_def > 0:
		dmg = max(1, dmg - custom_enemy_def * 0.2)

	enemy.take_damage(dmg)
	_add_log("【杀招】%s！造成%.0f点伤害！" % [move["name"], dmg])
	if affinity == "血道":
		var heal = player.max_health * 0.5
		player.restore_health(heal)
		_add_log("血漂流倒灌，恢复了50%气血。")
	if affinity == "炎道":
		enemy_burn_duration = 5
		_add_log("【追命火：%s被烈焰包裹，灼烧5回合！】" % enemy.char_name)

	player.gain_affinity_exp(30.0)

	if enemy.is_knocked_out():
		_on_victory()
	else:
		_enemy_turn()
	_refresh_ui()

func _on_defend_pressed():
	is_defending = true
	_add_log("%s摆出防御姿态，本回合受到伤害减半。" % player.char_name)
	_enemy_turn()
	_refresh_ui()

func _on_switch_gu_pressed():
	if player_gu.size() == 0:
		return
	current_gu_index = (current_gu_index + 1) % player_gu.size()
	var gu = player_gu[current_gu_index]
	_add_log("%s将蛊虫切换为 %s。" % [player.char_name, gu.gu_name])
	_refresh_ui()

func _on_escape_pressed():
	var base_chance = 0.3
	if player.affinity == "智道":
		base_chance += 0.25
	if base_chance > 0.9:
		base_chance = 0.9

	if randf() < base_chance:
		_add_log("你成功逃脱了！")
		Global.player_data = player
		await get_tree().create_timer(1.0).timeout
		SceneManager.go_back()
	else:
		_add_log("逃脱失败！")
		_enemy_turn()
	_refresh_ui()

func _on_item_pressed():
	if Global.quick_slots[0] == null:
		_add_log("快捷栏中没有装备物品。")
		return
	var item = Global.quick_slots[0]
	match item.item_name:
		"月兰花瓣":
			player.restore_yuan(15)
			_add_log("使用月兰花瓣，恢复了15真元。")
		"回血丹":
			player.restore_health(25)
			_add_log("使用回血丹，恢复了25气血。")
		"护盾符":
			player.add_shield(20, 2)
			_add_log("使用护盾符，获得20点护盾（2回合）。")
		"雷符":
			var dmg = 30 + player.rank * 5
			enemy.take_damage(dmg)
			_add_log("使用雷符！对%s造成%.0f伤害。" % [enemy.char_name, dmg])
		_:
			_add_log("使用了%s。" % item.item_name)
	Global.remove_battle_item(item.item_name)
	_refresh_ui()

	if enemy.is_knocked_out():
		_on_victory()
	else:
		_enemy_turn()
	_refresh_ui()

func _enemy_turn():
	if enemy.is_knocked_out():
		return

	# Shield decay
	player.tick_shield()

	# Burn
	if enemy_burn_duration > 0:
		enemy.take_damage(enemy_burn_damage)
		enemy_burn_duration -= 1
		_add_log("【灼烧】%s受到%d点火焰伤害！（剩余%d回合）" % [enemy.char_name, enemy_burn_damage, enemy_burn_duration])
		if enemy.is_knocked_out():
			_add_log("%s被灼烧致死！" % enemy.char_name)
			_on_victory()
			_refresh_ui()
			return

	# Nu-dao passive
	if player.affinity == "奴道":
		var beast_dmg = randi_range(3, 8)
		enemy.take_damage(beast_dmg)
		_add_log("【奴道天赋：兽群撕咬%s造成%d点伤害】" % [enemy.char_name, beast_dmg])
		if enemy.is_knocked_out():
			_add_log("%s被兽群撕咬致死！" % enemy.char_name)
			_on_victory()
			_refresh_ui()
			return

	# Enemy killer move
	if enemy_killer_move_cooldown <= 0 and enemy.max_health >= 100 and randf() < 0.25:
		_enemy_killer_move()
		enemy_killer_move_cooldown = randi_range(3, 5)
	else:
		enemy_killer_move_cooldown -= 1
		_normal_enemy_attack()

	if player.is_knocked_out():
		_add_log("%s气血耗尽，昏死过去……" % player.char_name)
		_disable_all_buttons()
		_refresh_ui()
		Global.player_data = player
		await get_tree().create_timer(2.0).timeout
		SceneManager.go_back()
		return

	if player.is_lifespan_depleted():
		_add_log("%s寿元耗尽……" % player.char_name)
		_disable_all_buttons()
		_refresh_ui()
		Global.player_data = player
		await get_tree().create_timer(1.5).timeout
		SceneManager.switch_to_root(SceneManager.SCENE_DEATH)
		return

	_refresh_ui()

func _enemy_killer_move():
	var move_name = "全力一击"
	var raw_damage = 20.0
	match enemy.char_name:
		"凤九歌":
			move_name = "命运歌·序章"
			raw_damage = 35.0
		"残阳老君":
			move_name = "追命火"
			raw_damage = 45.0
		"威灵仰":
			move_name = "威压天地"
			raw_damage = 55.0
		"仙蛊傀儡":
			move_name = "仙元爆"
			raw_damage = 40.0
		"古修残念":
			move_name = "残念冲击"
			raw_damage = 30.0
		"气海老祖留影":
			move_name = "气海翻腾"
			raw_damage = 35.0

	if custom_enemy_atk > 0:
		raw_damage = custom_enemy_atk * 1.3

	if player.affinity == "魂道":
		raw_damage *= 0.85

	player.take_damage(raw_damage)
	_add_log("%s释放【%s】！造成 %.0f 点伤害。" % [enemy.char_name, move_name, raw_damage])

func _normal_enemy_attack():
	var raw_damage = 8.0 + enemy.max_health * 0.05
	if custom_enemy_atk > 0:
		raw_damage = custom_enemy_atk

	if player.affinity == "魂道":
		raw_damage *= 0.85

	if is_defending:
		raw_damage = floor(raw_damage / 2)
		_add_log("防御姿态抵消了一半伤害！")
		is_defending = false

	enemy.consume_yuan(5)
	player.take_damage(raw_damage)
	_add_log("%s发起攻击！造成 %.0f 点伤害。" % [enemy.char_name, raw_damage])

func _on_victory():
	battle_cleared = true
	_add_log("%s被击败！" % enemy.char_name)

	if is_multi_wave:
		_add_log("第%d波敌人被击败！" % (current_wave + 1))
		current_wave += 1
		if current_wave < waves.size():
			await get_tree().create_timer(1.5).timeout
			_start_next_wave()
			_refresh_ui()
			return
		else:
			_on_all_waves_clear()
			return

	_give_battle_rewards()
	_disable_all_buttons()
	_refresh_ui()
	await get_tree().create_timer(1.5).timeout
	_exit_battle()

func _on_all_waves_clear():
	_add_log("所有波次敌人已被击溃！")
	for reward in wave_rewards:
		match reward.get("type", ""):
			"yuan":
				Global.yuan_stone += reward["amount"]
				_add_log("获得元石 ×%d。" % reward["amount"])
			"permanent_buff":
				_add_log("获得永久增益：%s" % reward.get("desc", ""))
			"recipe":
				var item = ItemData.new()
				item.item_name = reward.get("name", "残方")
				item.item_type = "recipe"
				item.quantity = 1
				item.sell_price = reward.get("sell_price", 500)
				item.description = reward.get("desc", "")
				Global.add_item(item)
				_add_log("获得【%s】" % reward.get("name", "残方"))

	# heavenly court event
	if Global.main_story_flags.has("heavenly_court_triggered"):
		HeavenlyCourtEvent.process_outcome("resist")

	_disable_all_buttons()
	_refresh_ui()
	Global.player_data = player
	await get_tree().create_timer(2.0).timeout
	SceneManager.go_back()

func _start_next_wave():
	var wave = waves[current_wave]
	enemy = CharacterData.new()
	enemy.char_name = wave.get("enemy_name", "未知敌人")
	var stats = wave.get("stats", {})
	enemy.max_health = stats.get("hp", 100)
	enemy.current_health = enemy.max_health
	enemy.max_yuan = stats.get("yuan", 100)
	enemy.current_yuan = enemy.max_yuan
	enemy.max_lifespan = enemy.max_health
	enemy.current_lifespan = enemy.max_health
	enemy_burn_duration = 0
	enemy_killer_move_cooldown = 0

	enemy_name_label.text = enemy.char_name
	_add_log("第%d波——%s出现！" % [current_wave + 1, enemy.char_name])

	var pre_text = wave.get("pre_battle_text", "")
	if pre_text != "":
		_add_log(pre_text)

	# AI flavor
	if Global.ai_battle_flavor_enabled and AIService and AIService.is_ai_available():
		LLMClient.chat_with_monster(enemy.char_name, 1.0, func(text, _ok):
			if text != "":
				_add_log(text))

func _give_battle_rewards():
	var yuan_drop = randi_range(5, 15)
	Global.yuan_stone += yuan_drop
	_add_log("获得元石 ×%d。" % yuan_drop)

	# Record kill count for repeat battle protection
	var key = enemy.char_name
	Global.enemy_kill_count[key] = Global.enemy_kill_count.get(key, 0) + 1

	# Companion affection on victory after battles
	if Global.active_companion:
		var aff_key = Global.active_companion.comp_name
		Global.companion_affection[aff_key] = Global.companion_affection.get(aff_key, 0) + 1

	# Pending battle reward from diplomacy/bounty
	if Global.pending_battle_reward != "":
		var json = JSON.new()
		if json.parse(Global.pending_battle_reward) == OK:
			var reward_data = json.get_data()
			if reward_data is Dictionary:
				if reward_data.has("yuan"):
					Global.yuan_stone += int(reward_data["yuan"])
					_add_log("战利品：元石 ×%d。" % int(reward_data["yuan"]))
				if reward_data.has("items"):
					for item_data in reward_data["items"]:
						var item = ItemData.new()
						item.item_name = item_data.get("name", "战利品")
						item.item_type = item_data.get("type", "material")
						item.quantity = item_data.get("qty", 1)
						item.sell_price = item_data.get("price", 10)
						item.description = item_data.get("desc", "")
						Global.add_item(item)
						_add_log("战利品：%s ×%d。" % [item.item_name, item.quantity])
				if reward_data.has("war_victory_for") and Global.diplomacy_mgr:
					Global.diplomacy_mgr.resolve_war_victory(reward_data["war_victory_for"])
		Global.pending_battle_reward = ""

	# Battle reward passed from explore
	if Global.pending_battle_reward == "immortal_fragment" and player.rank >= 5 and Global.immortal_frag_mgr:
		var frag_id = Global.immortal_frag_mgr.get_random_missing_fragment()
		if frag_id != "":
			Global.immortal_frag_mgr.add_fragment(frag_id)
			var recipe = ImmortalFragmentSystem.FRAGMENT_RECIPES[frag_id]
			_add_log("获得仙蛊残方碎片：【%s】（%s）！" % [recipe["name"], recipe["type"]])
		Global.pending_battle_reward = ""

	# AI battle flavor
	if Global.ai_battle_flavor_enabled and AIService and AIService.is_ai_available():
		LLMClient.generate_battle_flavor("victory", enemy.char_name, {}, func(text):
			if text != "":
				_add_log(text))

	# Memory
	AIMemory.add_battle_memory("world", "enemy_defeated")

func _exit_battle():
	Global.player_data = player
	SceneManager.go_back()

func _add_log(text: String):
	battle_log.append_text(text + "\n")

func _refresh_ui():
	if enemy != null:
		enemy_name_label.text = enemy.char_name
		enemy_yuan_bar.max_value = enemy.max_yuan
		enemy_yuan_bar.value = enemy.current_yuan
	player_status_label.text = "气血:%d/%d  真元:%d/%d  夺势:%d" % [
		player.current_health, player.max_health,
		player.current_yuan, player.max_yuan,
		player.momentum
	]

	var gu_buttons = [$PlayerGuPanel/GuBtn1, $PlayerGuPanel/GuBtn2,
	                  $PlayerGuPanel/GuBtn3, $PlayerGuPanel/GuBtn4,
	                  $PlayerGuPanel/GuBtn5]

	for i in range(gu_buttons.size()):
		if i < player_gu.size():
			gu_buttons[i].text = player_gu[i].gu_name
			gu_buttons[i].visible = true
			if i == current_gu_index:
				gu_buttons[i].modulate = Color.WHITE
			else:
				gu_buttons[i].modulate = Color(0.5, 0.5, 0.5)
		else:
			gu_buttons[i].visible = false

func _disable_all_buttons():
	attack_btn.disabled = true
	if $ActionPanel.has_node("GuSkillBtn"):
		$ActionPanel/GuSkillBtn.disabled = true
	if $ActionPanel.has_node("DefendBtn"):
		$ActionPanel/DefendBtn.disabled = true
	if $ActionPanel.has_node("SwitchGuBtn"):
		$ActionPanel/SwitchGuBtn.disabled = true
	if $ActionPanel.has_node("ItemBtn"):
		$ActionPanel/ItemBtn.disabled = true
	if $ActionPanel.has_node("EscapeBtn"):
		$ActionPanel/EscapeBtn.disabled = true
