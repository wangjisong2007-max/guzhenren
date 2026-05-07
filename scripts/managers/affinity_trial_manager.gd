extends Control
class_name AffinityTrialManager

@onready var enemy_name_label = $EnemyPanel/EnemyNameLabel
@onready var enemy_yuan_bar = $EnemyPanel/EnemyYuanBar
@onready var battle_log = $BattleLogPanel/BattleLog
@onready var player_status_label = $PlayerStatusLabel
@onready var trial_progress = $TrialProgress
@onready var attack_btn = $ActionPanel/AttackBtn

var trials = {
	"力道": {
		"name": "力道试炼·山门",
		"enemies": [
			{"name": "石魔像", "hp": 50, "yuan": 40, "skill": "重拳", "damage": 14, "drop": "力量印记"},
			{"name": "石魔像", "hp": 55, "yuan": 45, "skill": "重拳", "damage": 16, "drop": "力量印记"},
			{"name": "巨石守卫", "hp": 100, "yuan": 80, "skill": "山崩一击", "damage": 28, "drop": "力量蛊碎片"},
		],
		"reward_gu": "力量蛊碎片",
		"desc": "以力证道，拳开山门。"
	},
	"血道": {
		"name": "血道试炼·血池",
		"enemies": [
			{"name": "血蝠", "hp": 40, "yuan": 50, "skill": "吸血", "damage": 12, "drop": "血晶碎片"},
			{"name": "血魔", "hp": 60, "yuan": 70, "skill": "血箭", "damage": 18, "drop": "血晶碎片"},
			{"name": "血池之主", "hp": 120, "yuan": 100, "skill": "血潮涌动", "damage": 30, "drop": "血晶蛊"},
		],
		"reward_gu": "血晶蛊",
		"desc": "鲜血即力量，杀戮即修行。"
	},
	"剑道": {
		"name": "剑道试炼·剑冢",
		"enemies": [
			{"name": "剑奴", "hp": 45, "yuan": 40, "skill": "剑气斩", "damage": 13, "drop": "剑意碎片"},
			{"name": "剑奴", "hp": 50, "yuan": 45, "skill": "剑气斩", "damage": 15, "drop": "剑意碎片"},
			{"name": "剑灵", "hp": 90, "yuan": 90, "skill": "万剑归宗", "damage": 26, "drop": "剑心蛊"},
		],
		"reward_gu": "剑心蛊",
		"desc": "断剑重铸，剑心通明。"
	},
	"智道": {
		"name": "智道试炼·棋局",
		"enemies": [
			{"name": "棋兵·卒", "hp": 35, "yuan": 30, "skill": "冲锋", "damage": 10, "drop": "星算碎片"},
			{"name": "棋兵·马", "hp": 50, "yuan": 50, "skill": "跳袭", "damage": 16, "drop": "星算碎片"},
			{"name": "棋局守护者", "hp": 85, "yuan": 100, "skill": "天地为局", "damage": 24, "drop": "星算蛊"},
		],
		"reward_gu": "星算蛊",
		"desc": "一步千算，落子无悔。"
	},
	"炎道": {
		"name": "炎道试炼·火狱",
		"enemies": [
			{"name": "火元素", "hp": 40, "yuan": 50, "skill": "火球", "damage": 13, "drop": "炎晶碎片"},
			{"name": "火元素", "hp": 45, "yuan": 55, "skill": "烈焰喷涌", "damage": 15, "drop": "炎晶碎片"},
			{"name": "狱火之灵", "hp": 100, "yuan": 90, "skill": "焚天灭地", "damage": 27, "drop": "炎晶蛊"},
		],
		"reward_gu": "炎晶蛊",
		"desc": "焚尽万物，烈焰永生。"
	},
	"default": {
		"name": "无属试炼·混沌",
		"enemies": [
			{"name": "混沌兽", "hp": 45, "yuan": 40, "skill": "混沌冲击", "damage": 12, "drop": "混沌碎片"},
			{"name": "混沌兽", "hp": 55, "yuan": 50, "skill": "混沌冲击", "damage": 16, "drop": "混沌碎片"},
		],
		"reward_gu": "元石精华",
		"desc": "无流无派，以力破巧。"
	}
}

var current_wave: int = 0
var trial_key: String = ""
var trial_data: Dictionary = {}
var player: CharacterData
var player_gu: Array = []
var current_gu_index: int = 0
var is_defending: bool = false
var enemy: CharacterData
var enemy_burn_duration: int = 0
var enemy_burn_damage: int = 3
var trial_cleared: bool = false
var waves: Array = []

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

	trial_key = player.affinity if player.affinity != "" and trials.has(player.affinity) else "default"
	trial_data = trials[trial_key]
	waves = trial_data["enemies"]

	_connect_buttons()
	_apply_affinity_passive()
	_add_log("【%s】" % trial_data["name"])
	_add_log(trial_data["desc"])
	_start_next_wave()

func _connect_buttons():
	attack_btn.pressed.connect(_on_attack_pressed)
	$ActionPanel/GuSkillBtn.pressed.connect(_on_killer_move_pressed)
	$ActionPanel/SwitchGuBtn.pressed.connect(_on_switch_gu_pressed)
	$ActionPanel/DefendBtn.pressed.connect(_on_defend_pressed)
	$ActionPanel/EscapeBtn.pressed.connect(_on_escape_pressed)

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

func _start_next_wave():
	if current_wave >= waves.size():
		_on_trial_clear()
		return

	var wave = waves[current_wave]
	enemy = CharacterData.new()
	enemy.char_name = wave["name"]
	enemy.max_health = wave["hp"]; enemy.current_health = wave["hp"]
	enemy.max_lifespan = wave["hp"]; enemy.current_lifespan = wave["hp"]
	enemy.max_yuan = wave["yuan"]; enemy.current_yuan = wave["yuan"]
	enemy_burn_duration = 0

	trial_progress.text = "第%d战/共%d战" % [current_wave + 1, waves.size()]
	enemy_name_label.text = enemy.char_name
	_add_log("%s——%s出现！" % [trial_data["name"], enemy.char_name])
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

	if affinity == "剑道" and randf() < 0.15 + player.affinity_level * 0.03:
		dmg *= 2
		_add_log("【剑心极致！暴击！】")

	enemy.take_damage(dmg)
	_add_log("【杀招】%s！造成%.0f点伤害！" % [move["name"], dmg])

	player.gain_affinity_exp(30.0)

	if affinity == "血道":
		var heal = player.max_health * 0.5
		player.restore_health(heal)
		_add_log("血漂流倒灌，恢复了50%气血。")
	if affinity == "炎道":
		enemy_burn_duration = 5
		_add_log("【追命火：%s被烈焰包裹，灼烧5回合！】" % enemy.char_name)

	if enemy.is_knocked_out():
		_add_log("%s被击败！" % enemy.char_name)
		_wave_reward(waves[current_wave]["drop"])
		current_wave += 1
		await get_tree().create_timer(1.5).timeout
		_start_next_wave()
	else:
		_enemy_turn()
	_refresh_ui()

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

		enemy.take_damage(final_damage)
		player.momentum += 10
		_add_log("%s催动 %s，%s 斩出！造成 %.0f 点伤害。" % [player.char_name, gu.gu_name, gu.skill_name, final_damage])

		player.gain_affinity_exp(5.0)

		if player.affinity == "炎道":
			enemy_burn_duration = 2
			_add_log("【炎道：%s被灼烧！持续2回合】" % enemy.char_name)

	if enemy.is_knocked_out():
		_add_log("%s被击败！" % enemy.char_name)
		_wave_reward(waves[current_wave]["drop"])
		current_wave += 1
		await get_tree().create_timer(1.5).timeout
		_start_next_wave()
	else:
		_enemy_turn()
	_refresh_ui()

func _on_defend_pressed():
	is_defending = true
	_add_log("%s摆出防御姿态，本回合受到伤害减半。" % player.char_name)
	_enemy_turn()

func _on_switch_gu_pressed():
	if player_gu.size() == 0:
		return
	current_gu_index = (current_gu_index + 1) % player_gu.size()
	var gu = player_gu[current_gu_index]
	_add_log("%s将蛊虫切换为 %s。" % [player.char_name, gu.gu_name])
	_refresh_ui()

func _on_escape_pressed():
	_add_log("试炼中无法逃遁！唯有直面挑战。")
	_enemy_turn()
	_refresh_ui()

func _enemy_turn():
	if enemy.is_knocked_out():
		return

	if enemy_burn_duration > 0:
		enemy.take_damage(enemy_burn_damage)
		enemy_burn_duration -= 1
		_add_log("【灼烧】%s受到%d点火焰伤害！（剩余%d回合）" % [enemy.char_name, enemy_burn_damage, enemy_burn_duration])
		if enemy.is_knocked_out():
			_add_log("%s被灼烧致死！" % enemy.char_name)
			_wave_reward(waves[current_wave]["drop"])
			current_wave += 1
			await get_tree().create_timer(1.5).timeout
			_start_next_wave()
			_refresh_ui()
			return

	if player.affinity == "奴道":
		var beast_dmg = randi_range(3, 8)
		enemy.take_damage(beast_dmg)
		_add_log("【奴道天赋：兽群撕咬%s造成%d点伤害】" % [enemy.char_name, beast_dmg])
		if enemy.is_knocked_out():
			_add_log("%s被兽群撕咬致死！" % enemy.char_name)
			_wave_reward(waves[current_wave]["drop"])
			current_wave += 1
			await get_tree().create_timer(1.5).timeout
			_start_next_wave()
			_refresh_ui()
			return

	var wave = waves[current_wave]
	var raw_damage = wave["damage"]

	if player.affinity == "魂道":
		raw_damage *= 0.85

	if is_defending:
		raw_damage = floor(raw_damage / 2)
		_add_log("防御姿态抵消了一半伤害！")
		is_defending = false

	enemy.consume_yuan(5)
	player.take_damage(raw_damage)
	_add_log("%s使用%s！造成 %.0f 点伤害。" % [enemy.char_name, wave["skill"], raw_damage])

	if player.is_knocked_out():
		_add_log("%s气血耗尽，昏死过去……" % player.char_name)
		_add_log("试炼失败……")
		_disable_all_buttons()
		_refresh_ui()
		await get_tree().create_timer(2.0).timeout
		SceneManager.go_back()
		return

	if player.is_lifespan_depleted():
		_add_log("%s寿元耗尽……" % player.char_name)
		_disable_all_buttons()
		_refresh_ui()
		await get_tree().create_timer(1.5).timeout
		SceneManager.switch_to_root(SceneManager.SCENE_DEATH)
		return

	_refresh_ui()

func _on_trial_clear():
	trial_cleared = true
	_add_log("%s通关！" % trial_data["name"])
	_add_log("试炼之灵认可了你的流派造诣……")

	var reward = trial_data["reward_gu"]
	var gu = GuData.new()
	gu.gu_name = reward
	gu.skill_name = "流派共鸣"
	gu.skill_desc = "%s专属蛊虫——凝聚%s精华而成。" % [player.affinity if player.affinity else "无", player.affinity if player.affinity else "混沌"]
	gu.yuan_cost = 12
	gu.base_damage = 20 + player.affinity_level * 3
	gu.hunger_days_max = 10
	gu.hunger_days_current = 0
	gu.food_type = "元石"
	gu.is_destiny_gu = false
	Global.player_gu_list.append(gu)
	_add_log("获得【%s】！" % reward)

	# 大量流派熟练度
	var leveled = player.gain_affinity_exp(80.0)
	if leveled:
		_add_log("【%s流派晋升%s！】" % [player.affinity, player.get_affinity_level_name()])

	var yuan_drop = randi_range(15, 30)
	Global.yuan_stone += yuan_drop
	_add_log("获得元石 ×%d。" % yuan_drop)

	Global.main_story_flags["trial_%s_cleared" % trial_key] = true
	Global.player_data = player
	_disable_all_buttons()
	_refresh_ui()
	await get_tree().create_timer(2.0).timeout
	SceneManager.go_back()

func _wave_reward(item_name: String):
	var item = ItemData.new()
	item.item_name = item_name
	item.item_type = "material"
	item.quantity = 1
	item.sell_price = 5
	item.description = "试炼材料"
	Global.add_item(item)
	_add_log("获得 %s！" % item_name)

func _add_log(text: String):
	battle_log.append_text(text + "\n")

func _refresh_ui():
	if enemy != null:
		enemy_name_label.text = enemy.char_name
		enemy_yuan_bar.max_value = enemy.max_yuan
		enemy_yuan_bar.value = enemy.current_yuan
	player_status_label.text = "气血:%d/%d  真元:%d/%d  流派:%s Lv.%d" % [
		player.current_health, player.max_health,
		player.current_yuan, player.max_yuan,
		player.get_affinity_level_name(),
		player.affinity_level + 1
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
	$ActionPanel/GuSkillBtn.disabled = true
	$ActionPanel/DefendBtn.disabled = true
	$ActionPanel/SwitchGuBtn.disabled = true
	$ActionPanel/EscapeBtn.disabled = true
