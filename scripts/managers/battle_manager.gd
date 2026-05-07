extends Control
class_name BattleManager

# === 节点引用 ===
@onready var enemy_name_label = $EnemyPanel/EnemyNameLabel
@onready var enemy_yuan_bar = $EnemyPanel/EnemyYuanBar
@onready var enemy_gu_container = $EnemyPanel/EnemyGuContainer
@onready var battle_log = $BattleLogPanel/BattleLog
@onready var momentum_bar = $MomentumBar
@onready var player_status_label = $PlayerStatusLabel
@onready var item_quick_panel = $ItemQuickPanel

@onready var gu_btn1 = $PlayerGuPanel/GuBtn1
@onready var gu_btn2 = $PlayerGuPanel/GuBtn2
@onready var gu_btn3 = $PlayerGuPanel/GuBtn3
@onready var gu_btn4 = $PlayerGuPanel/GuBtn4
@onready var gu_btn5 = $PlayerGuPanel/GuBtn5

@onready var attack_btn = $ActionPanel/AttackBtn
@onready var gu_skill_btn = $ActionPanel/GuSkillBtn
@onready var defend_btn = $ActionPanel/DefendBtn
@onready var switch_gu_btn = $ActionPanel/SwitchGuBtn
@onready var item_btn = $ActionPanel/ItemBtn
@onready var escape_btn = $ActionPanel/EscapeBtn

@onready var quick_btn1 = $ItemQuickPanel/QuickBtn1
@onready var quick_btn2 = $ItemQuickPanel/QuickBtn2
@onready var quick_btn3 = $ItemQuickPanel/QuickBtn3

# === 敌人图鉴 ===
const ENEMY_TYPES: Dictionary = {
	"电狼": {
		"name": "电狼", "region": "南疆", "max_hp": 50,
		"base_damage": 10, "ai_type": "电狼", "yuan_reward": 3,
		"loot": [{"name": "兽皮", "chance": 0.6, "qty": 1}, {"name": "狼牙", "chance": 0.3, "qty": 1}]
	},
	"劫修": {
		"name": "劫修", "region": "南疆", "max_hp": 60,
		"base_damage": 12, "ai_type": "劫修", "yuan_reward": 5,
		"flee_threshold": 0.3,
		"loot": [{"name": "元石碎片", "chance": 0.5, "qty": 2}, {"name": "凡蛊残壳", "chance": 0.3, "qty": 1}]
	},
	"正道追兵": {
		"name": "正道追兵", "region": "南疆", "max_hp": 70,
		"base_damage": 14, "ai_type": "正道追兵", "yuan_reward": 6,
		"loot": [{"name": "正道令牌", "chance": 0.4, "qty": 1}, {"name": "元石", "chance": 0.5, "qty": 3}]
	},
	"魔道灭口者": {
		"name": "魔道灭口者", "region": "南疆", "max_hp": 55,
		"base_damage": 16, "ai_type": "魔道灭口者", "yuan_reward": 6,
		"crit_chance": 0.3,
		"loot": [{"name": "魔道信物", "chance": 0.4, "qty": 1}, {"name": "暗杀蛊残片", "chance": 0.3, "qty": 1}]
	},
	"石甲虫": {
		"name": "石甲虫", "region": "南疆", "max_hp": 40,
		"base_damage": 8, "ai_type": "石甲虫", "yuan_reward": 2,
		"loot": [{"name": "石甲碎片", "chance": 0.7, "qty": 1}, {"name": "虫壳", "chance": 0.4, "qty": 1}]
	},
	"雪狼": {
		"name": "雪狼", "region": "北原", "max_hp": 65,
		"base_damage": 14, "ai_type": "雪狼", "yuan_reward": 5,
		"freeze_chance": 0.2,
		"loot": [{"name": "雪狼皮", "chance": 0.6, "qty": 1}, {"name": "冰晶碎片", "chance": 0.3, "qty": 1}]
	},
	"北原劫修": {
		"name": "北原劫修", "region": "北原", "max_hp": 65,
		"base_damage": 13, "ai_type": "北原劫修", "yuan_reward": 5,
		"loot": [{"name": "劫掠物资", "chance": 0.5, "qty": 1}, {"name": "元石碎片", "chance": 0.5, "qty": 2}]
	},
	"沙虫": {
		"name": "沙虫", "region": "西漠", "max_hp": 100,
		"base_damage": 15, "ai_type": "沙虫", "yuan_reward": 8,
		"burrow_threshold": 0.5,
		"loot": [{"name": "沙虫壳", "chance": 0.6, "qty": 1}, {"name": "沙晶", "chance": 0.4, "qty": 1}]
	},
	"沙匪": {
		"name": "沙匪", "region": "西漠", "max_hp": 55,
		"base_damage": 15, "ai_type": "沙匪", "yuan_reward": 7,
		"first_strike": true, "flee_threshold": 0.4,
		"loot": [{"name": "沙匪赃物", "chance": 0.6, "qty": 1}, {"name": "元石", "chance": 0.5, "qty": 3}]
	},
	"沙漠幽魂": {
		"name": "沙漠幽魂", "region": "西漠", "max_hp": 45,
		"base_damage": 18, "ai_type": "沙漠幽魂", "yuan_reward": 10,
		"physical_resist": 0.9, "fear_chance": 0.25,
		"loot": [{"name": "魂晶", "chance": 0.4, "qty": 1}, {"name": "幽魂残渣", "chance": 0.5, "qty": 1}]
	},
	"仙蛊傀儡": {
		"name": "仙蛊傀儡", "region": "中洲", "max_hp": 180,
		"base_damage": 25, "ai_type": "仙蛊傀儡", "yuan_reward": 20,
		"extra_attack_chance": 0.3,
		"loot": [{"name": "仙蛊残方碎片", "chance": 0.5, "qty": 1}, {"name": "傀儡核心", "chance": 0.3, "qty": 1}]
	},
	"古修残念": {
		"name": "古修残念", "region": "中洲", "max_hp": 80,
		"base_damage": 20, "ai_type": "古修残念", "yuan_reward": 15,
		"self_damage_ratio": 0.1,
		"loot": [{"name": "古老传承", "chance": 0.4, "qty": 1}, {"name": "残念结晶", "chance": 0.5, "qty": 1}]
	},
	"正道巡查使": {
		"name": "正道巡查使", "region": "中洲", "max_hp": 90,
		"base_damage": 22, "ai_type": "正道巡查使", "yuan_reward": 18,
		"loot": [{"name": "巡查令牌", "chance": 0.5, "qty": 1}, {"name": "元石", "chance": 0.6, "qty": 5}]
	},
	"气海老祖留影": {
		"name": "气海老祖留影", "region": "东海", "max_hp": 150,
		"base_damage": 20, "ai_type": "气海老祖留影", "yuan_reward": 25,
		"water_pressure_chance": 0.25,
		"loot": [{"name": "气海珠", "chance": 0.5, "qty": 1}, {"name": "老祖心得", "chance": 0.3, "qty": 1}]
	},
	"海兽": {
		"name": "海兽", "region": "东海", "max_hp": 120,
		"base_damage": 18, "ai_type": "海兽", "yuan_reward": 15,
		"wave_attack_threshold": 0.7,
		"loot": [{"name": "海兽鳞甲", "chance": 0.6, "qty": 1}, {"name": "兽骨", "chance": 0.5, "qty": 1}]
	},
	"深海妖藤": {
		"name": "深海妖藤", "region": "东海", "max_hp": 70,
		"base_damage": 14, "ai_type": "深海妖藤", "yuan_reward": 12,
		"bind_chance": 0.3,
		"loot": [{"name": "妖藤触手", "chance": 0.6, "qty": 1}, {"name": "深海精华", "chance": 0.3, "qty": 1}]
	},
}

# === 战斗状态 ===
var player_data: CharacterData
var enemy_hp: float = 0
var enemy_max_hp: float = 0
var enemy_ai_type: String = ""
var enemy_name: String = ""
var is_player_turn: bool = true
var is_defending: bool = false
var battle_over: bool = false
var turn_count: int = 0
var player_damage_mult: float = 1.0
var battle_context: String = ""
var battle_reward: String = ""

# 战术暗示系统
var enemy_next_damage_mult: float = 1.0
var enemy_hint_flee_chance: float = 0.0
var _flavor_generated: Dictionary = {}
var _hint_applied: bool = false

# 状态记录
var enemy_status_effects: Array = []

func _ready():
	_setup_battle()
	_connect_signals()
	_refresh_ui()

func _setup_battle():
	player_data = Global.player_data
	enemy_name = Global.current_enemy if Global.current_enemy != "" else "电狼"

	# 检查是否由外部指定了敌人数据
	if Global.custom_enemy_data.has("name"):
		enemy_name = Global.custom_enemy_data["name"]

	var template = ENEMY_TYPES.get(enemy_name, ENEMY_TYPES["电狼"])
	enemy_max_hp = template["max_hp"]
	enemy_hp = enemy_max_hp
	enemy_ai_type = template["ai_type"]
	battle_context = Global.pending_battle_reward if Global.pending_battle_reward != "" else ""
	Global.pending_battle_reward = ""
	Global.custom_enemy_data = {}

	# 世界事件调整
	for event in Global.world_events:
		if event["effect"] == "harder_enemies":
			enemy_max_hp = int(enemy_max_hp * 1.3)
			enemy_hp = enemy_max_hp

	is_player_turn = true
	is_defending = false
	battle_over = false
	turn_count = 0
	player_damage_mult = 1.0
	enemy_next_damage_mult = 1.0
	enemy_hint_flee_chance = 0.0
	_flavor_generated = {}
	_hint_applied = false
	enemy_status_effects = []

	# 人祖传伤害加成
	var bonus = Global.get_collection_bonus()
	if bonus.has("all_damage"):
		player_damage_mult *= bonus["all_damage"]

	_add_log("[b]%s 出现了！[/b]" % enemy_name)
	_add_log("战斗开始！")

func _connect_signals():
	attack_btn.pressed.connect(_on_attack_pressed)
	gu_skill_btn.pressed.connect(_on_gu_skill_pressed)
	defend_btn.pressed.connect(_on_defend_pressed)
	switch_gu_btn.pressed.connect(_on_switch_gu_pressed)
	item_btn.pressed.connect(_on_item_pressed)
	escape_btn.pressed.connect(_on_escape_pressed)

	quick_btn1.pressed.connect(_on_quick_item_used.bind(0))
	quick_btn2.pressed.connect(_on_quick_item_used.bind(1))
	quick_btn3.pressed.connect(_on_quick_item_used.bind(2))

	gu_btn1.pressed.connect(_on_gu_used.bind(0))
	gu_btn2.pressed.connect(_on_gu_used.bind(1))
	gu_btn3.pressed.connect(_on_gu_used.bind(2))
	gu_btn4.pressed.connect(_on_gu_used.bind(3))
	gu_btn5.pressed.connect(_on_gu_used.bind(4))

func _refresh_ui():
	enemy_name_label.text = "%s  HP: %.0f/%.0f" % [enemy_name, enemy_hp, enemy_max_hp]
	enemy_yuan_bar.max_value = enemy_max_hp
	enemy_yuan_bar.value = enemy_hp

	momentum_bar.max_value = 100
	momentum_bar.value = player_data.momentum

	player_status_label.text = "寿元:%d/%d  真元:%.0f/%.0f  气血:%.0f/%.0f" % [
		player_data.current_lifespan, player_data.max_lifespan,
		player_data.current_yuan, player_data.max_yuan,
		player_data.current_health, player_data.max_health
	]

	_refresh_gu_buttons()
	_refresh_quick_slots()

	var can_act = is_player_turn and not battle_over
	attack_btn.disabled = not can_act
	defend_btn.disabled = not can_act
	escape_btn.disabled = not can_act
	gu_skill_btn.disabled = not can_act or player_data.momentum < 100 or Global.unlocked_killer_moves.size() == 0

func _refresh_gu_buttons():
	var btns = [gu_btn1, gu_btn2, gu_btn3, gu_btn4, gu_btn5]
	for i in range(5):
		if i < Global.player_gu_list.size():
			var gu = Global.player_gu_list[i]
			btns[i].text = "%s\n%d" % [gu.gu_name, gu.yuan_cost]
			btns[i].disabled = not is_player_turn or battle_over or player_data.current_yuan < gu.yuan_cost or gu.is_hibernating
			btns[i].visible = true
		else:
			btns[i].visible = false

func _refresh_quick_slots():
	var btns = [quick_btn1, quick_btn2, quick_btn3]
	for i in range(3):
		if i < Global.quick_slots.size() and Global.quick_slots[i] != null:
			btns[i].text = Global.quick_slots[i].item_name
			btns[i].disabled = not is_player_turn or battle_over
		else:
			btns[i].text = "空"
			btns[i].disabled = true

# ============================================================
# 玩家操作
# ============================================================

func _on_attack_pressed():
	if not is_player_turn or battle_over:
		return
	is_player_turn = false
	_add_log("你向%s发起攻击！" % enemy_name)
	await get_tree().create_timer(0.3).timeout
	_perform_attack()
	if not battle_over:
		_enemy_turn()

func _on_gu_used(slot: int):
	if not is_player_turn or battle_over:
		return
	if slot >= Global.player_gu_list.size():
		return
	var gu = Global.player_gu_list[slot]
	if gu.is_hibernating:
		_add_log("%s正在休眠，无法使用。" % gu.gu_name)
		return
	if player_data.current_yuan < gu.yuan_cost:
		_add_log("真元不足！")
		return

	is_player_turn = false
	player_data.consume_yuan(gu.yuan_cost)

	var damage = gu.base_damage * (1.0 + gu.rank * 0.15)
	var hunger_penalty = gu.get_damage_penalty()
	damage *= hunger_penalty

	# 流派加成
	if player_data.affinity != "":
		damage *= player_data.get_affinity_bonus()
	damage *= player_damage_mult

	# 魂/炎道克制沙漠幽魂
	if enemy_name == "沙漠幽魂" and player_data.affinity in ["魂道", "炎道"]:
		damage *= 1.5
		_add_log("你的%s攻击对幽魂造成了额外伤害！" % player_data.affinity)

	# 物理抵抗
	var template = ENEMY_TYPES.get(enemy_name, {})
	if template.get("physical_resist", 0) > 0 and player_data.affinity not in ["魂道", "炎道"]:
		damage *= (1.0 - template["physical_resist"])
		_add_log("物理攻击对幽魂收效甚微……")

	var crit = randf() < 0.2
	if crit:
		damage *= 1.8
		_add_log("[color=yellow]暴击！[/color]")

	enemy_hp -= damage
	_add_log("%s造成了%.0f点伤害！" % [gu.gu_name, damage])

	# 暴击flavor
	if crit and Global.ai_battle_flavor_enabled:
		_generate_battle_flavor("critical_hit", {"damage": damage})

	# 夺势值
	player_data.momentum = min(100, player_data.momentum + 15)

	_check_enemy_defeated()
	_refresh_ui()
	if not battle_over:
		await get_tree().create_timer(0.5).timeout
		_enemy_turn()

func _on_gu_skill_pressed():
	if not is_player_turn or battle_over:
		return
	if player_data.momentum < 100:
		_add_log("夺势值不足，无法释放杀招！")
		return
	if Global.unlocked_killer_moves.size() == 0:
		_add_log("尚未解锁任何杀招。")
		return

	is_player_turn = false
	player_data.momentum = 0

	# 选择杀招（优先流派匹配）
	var move_key = Global.unlocked_killer_moves[0]
	if player_data.affinity != "" and player_data.affinity in Global.killer_moves and player_data.affinity in Global.unlocked_killer_moves:
		move_key = player_data.affinity

	var move = Global.killer_moves[move_key]
	var damage = move["damage"] * player_damage_mult * (1.0 + player_data.rank * 0.2)

	if player_data.affinity != "" and player_data.affinity in Global.unlocked_killer_moves:
		damage *= player_data.get_affinity_bonus()

	var crit = randf() < 0.35
	if crit:
		damage *= 2.0
		_add_log("[color=yellow]杀招暴击！毁天灭地！[/color]")

	enemy_hp -= damage
	_add_log("[color=orange]杀招「%s」！[/color]造成了%.0f点伤害！" % [move["name"], damage])
	_add_log("——%s" % move["desc"])

	# 暴击flavor
	if crit and Global.ai_battle_flavor_enabled:
		_generate_battle_flavor("critical_hit", {"damage": damage})

	_check_enemy_defeated()
	_refresh_ui()
	if not battle_over:
		await get_tree().create_timer(0.5).timeout
		_enemy_turn()

func _on_defend_pressed():
	if not is_player_turn or battle_over:
		return
	is_player_turn = false
	is_defending = true
	_add_log("你摆出了防御姿态。")
	_enemy_turn()

func _on_switch_gu_pressed():
	if not is_player_turn or battle_over:
		return
	_add_log("战斗中暂不支持切换蛊虫，请先结束战斗。")

func _on_item_pressed():
	if not is_player_turn or battle_over:
		return
	item_quick_panel.visible = not item_quick_panel.visible

func _on_quick_item_used(slot: int):
	if not is_player_turn or battle_over:
		return
	if slot >= Global.quick_slots.size() or Global.quick_slots[slot] == null:
		return

	var item: BattleItemData = Global.quick_slots[slot]
	is_player_turn = false
	item_quick_panel.visible = false

	_add_log("你使用了%s。" % item.item_name)

	match item.effect_type:
		"heal":
			var heal_amount = item.effect_value
			player_data.restore_health(heal_amount)
			_add_log("恢复了%.0f点气血。" % heal_amount)
		"damage":
			var dmg = item.effect_value * player_damage_mult
			enemy_hp -= dmg
			_add_log("对%s造成了%.0f点伤害。" % [enemy_name, dmg])
		"shield":
			player_data.add_shield(item.effect_value, 3)
			_add_log("获得%.0f点护盾，持续3回合。" % item.effect_value)
		"yuan_restore":
			player_data.restore_yuan(item.effect_value)
			_add_log("恢复了%.0f点真元。" % item.effect_value)
		"status_cure":
			player_data.status_effects = []
			_add_log("清除了所有负面状态。")
		_:
			_add_log("使用了物品。")

	Global.remove_battle_item(item.item_name)
	for i in range(3):
		if Global.quick_slots[i] != null and Global.quick_slots[i].item_name == item.item_name:
			Global.quick_slots[i] = null
			break

	# Bug fix: 检查战斗是否结束
	_check_enemy_defeated()
	if not battle_over:
		_refresh_ui()
		await get_tree().create_timer(0.5).timeout
		_enemy_turn()

func _on_escape_pressed():
	if not is_player_turn or battle_over:
		return
	is_player_turn = false

	var base_chance = 0.5
	if player_data.rank >= 3:
		base_chance += 0.15
	if player_data.affinity == "宇道":
		base_chance += 0.2

	if randf() < base_chance:
		_add_log("你成功逃离了战斗！")
		battle_over = true
		await get_tree().create_timer(0.8).timeout
		SceneManager.go_back()
	else:
		_add_log("逃跑失败！")
		await get_tree().create_timer(0.5).timeout
		_enemy_turn()

# ============================================================
# 攻击计算
# ============================================================

func _perform_attack():
	var base_damage = 12.0 + player_data.rank * 3.0

	# 装备蛊虫加成
	if Global.player_gu_list.size() > 0:
		var equipped_damage = 0.0
		var count = 0
		for gu in Global.player_gu_list:
			if not gu.is_hibernating:
				equipped_damage += gu.base_damage * gu.get_damage_penalty()
				count += 1
		if count > 0:
			base_damage += equipped_damage / count * 0.6

	# 流派加成
	if player_data.affinity != "":
		base_damage *= player_data.get_affinity_bonus()
	base_damage *= player_damage_mult

	# 幽魂物理抵抗
	var template = ENEMY_TYPES.get(enemy_name, {})
	if template.get("physical_resist", 0) > 0 and player_data.affinity not in ["魂道", "炎道"]:
		base_damage *= (1.0 - template["physical_resist"])
		_add_log("物理攻击穿过了幽魂……")

	# 暴击
	var crit = randf() < 0.25
	if crit:
		base_damage *= 1.6
		_add_log("[color=yellow]暴击！[/color]")

	enemy_hp -= base_damage
	_add_log("造成了%.0f点伤害。" % base_damage)

	# 暴击flavor
	if crit and Global.ai_battle_flavor_enabled:
		_generate_battle_flavor("critical_hit", {"damage": base_damage})

	# 夺势值
	player_data.momentum = min(100, player_data.momentum + 10)

	_check_enemy_defeated()
	_refresh_ui()

func _check_enemy_defeated():
	if enemy_hp <= 0:
		enemy_hp = 0
		battle_over = true
		_add_log("[b]%s被击败了！[/b]" % enemy_name)
		if Global.ai_battle_flavor_enabled:
			_generate_battle_flavor("victory", {})

		# 掉落
		await get_tree().process_frame
		_generate_loot()
		player_data.momentum = 0

		# 奖励处理
		if battle_context != "":
			_add_log("[color=green]获得奖励：%s[/color]" % battle_context)
			Global.pending_battle_reward = battle_context

		# 杀敌计数
		if not Global.enemy_kill_count.has(enemy_name):
			Global.enemy_kill_count[enemy_name] = 0
		Global.enemy_kill_count[enemy_name] += 1

		await get_tree().create_timer(1.5).timeout
		SceneManager.go_back()

func _check_player_defeated():
	if player_data.is_knocked_out():
		battle_over = true
		_add_log("[color=red]你倒下了……[/color]")
		Global.player_data = player_data
		await get_tree().create_timer(1.0).timeout
		SceneManager.switch_to_root(SceneManager.SCENE_DEATH)

# ============================================================
# 伤害系统
# ============================================================

func _deal_damage_to_player(raw_damage: float, flavor: String = "", effects: Dictionary = {}):
	if player_data.current_shield > 0:
		var absorbed = min(player_data.current_shield, raw_damage)
		player_data.current_shield -= absorbed
		raw_damage -= absorbed
		if absorbed > 0:
			_add_log("护盾吸收了%.0f点伤害。" % absorbed)

	# 状态减伤
	raw_damage *= player_data.get_status_damage_multiplier()

	# 防御姿态
	if is_defending:
		raw_damage *= 0.4
		is_defending = false

	player_data.current_health = max(0, player_data.current_health - raw_damage)
	_add_log("%s造成了%.0f点伤害。" % [enemy_name, raw_damage])

	if flavor != "":
		_add_log(flavor)

	# 附加效果
	if effects.has("freeze") and randf() < effects["freeze"]:
		player_data.add_status(StatusEffect.new())
		var fx = player_data.status_effects[player_data.status_effects.size() - 1]
		fx.effect_name = "冰冻"
		fx.duration = 2
		fx.skip_turn = true
		_add_log("[color=cyan]你被冰冻了！跳过下一回合。[/color]")

	if effects.has("fear") and randf() < effects["fear"]:
		player_data.add_status(StatusEffect.new())
		var fx = player_data.status_effects[player_data.status_effects.size() - 1]
		fx.effect_name = "恐惧"
		fx.duration = 2
		fx.damage_reduction = 0.7
		_add_log("[color=purple]你感到恐惧，伤害降低30%%。[/color]")

	if effects.has("bind") and randf() < effects["bind"]:
		player_data.add_status(StatusEffect.new())
		var fx = player_data.status_effects[player_data.status_effects.size() - 1]
		fx.effect_name = "缠绕"
		fx.duration = 2
		fx.skip_turn = true
		_add_log("[color=green]你被妖藤缠绕！跳过下一回合。[/color]")

	if effects.has("water_pressure") and randf() < effects["water_pressure"]:
		player_data.add_status(StatusEffect.new())
		var fx = player_data.status_effects[player_data.status_effects.size() - 1]
		fx.effect_name = "水压"
		fx.duration = 2
		fx.damage_reduction = 0.8
		_add_log("[color=blue]水压使你行动迟缓，伤害降低20%%。[/color]")

	_refresh_ui()
	_check_player_defeated()

# ============================================================
# 敌AI行为树
# ============================================================

func _enemy_turn():
	if battle_over:
		return
	turn_count += 1
	is_defending = false

	# 玩家状态tick
	player_data.tick_shield()
	player_data.tick_statuses()

	# 敌人状态tick
	var remaining_effects: Array = []
	for effect in enemy_status_effects:
		effect.duration -= 1
		if effect.duration > 0:
			remaining_effects.append(effect)
	enemy_status_effects = remaining_effects

	# 跳过回合检查
	if player_data.is_status_skip_turn():
		_add_log("你被控制无法行动……")
		is_player_turn = true
		_refresh_ui()
		return

	# 战术暗示系统
	_apply_hint_modifiers()
	_hint_applied = false

	# 生成敌人行动flavor
	if Global.ai_battle_flavor_enabled:
		_generate_enemy_action_flavor()

	# 敌AI行为
	match enemy_ai_type:
		"电狼": _ai_electric_wolf()
		"劫修": _ai_bandit()
		"正道追兵": _ai_righteous_pursuer()
		"魔道灭口者": _ai_assassin()
		"石甲虫": _ai_stone_beetle()
		"雪狼": _ai_snow_wolf()
		"北原劫修": _ai_northern_bandit()
		"沙虫": _ai_sand_worm()
		"沙匪": _ai_sand_bandit()
		"沙漠幽魂": _ai_desert_wraith()
		"仙蛊傀儡": _ai_immortal_puppet()
		"古修残念": _ai_ancient_remnant()
		"正道巡查使": _ai_righteous_inspector()
		"气海老祖留影": _ai_qi_sea_ancestor()
		"海兽": _ai_sea_beast()
		"深海妖藤": _ai_deep_sea_vine()
		_:
			_ai_generic()

	_refresh_ui()
	await get_tree().create_timer(0.5).timeout

	if not battle_over:
		is_player_turn = true
		_refresh_ui()

func _ai_electric_wolf():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["电狼"]["base_damage"] * enemy_next_damage_mult
	if hp_ratio < 0.3:
		dmg *= 1.3
		_add_log("电狼发出最后的嚎叫，电光炽烈！")
	_deal_damage_to_player(dmg, "电狼释放电弧攻击。")

func _ai_bandit():
	var hp_ratio = enemy_hp / enemy_max_hp
	var threshold = ENEMY_TYPES["劫修"].get("flee_threshold", 0.3)
	if hp_ratio < threshold or randf() < enemy_hint_flee_chance:
		_add_log("劫修见势不妙，转身逃跑！")
		battle_over = true
		await get_tree().create_timer(0.8).timeout
		SceneManager.go_back()
		return
	var dmg = ENEMY_TYPES["劫修"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "劫修狞笑着扑了上来！")

func _ai_righteous_pursuer():
	var dmg = ENEMY_TYPES["正道追兵"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "正道追兵沉声喝道：'妖人，伏法吧！'天罗地网般的攻击笼罩而来。")

func _ai_assassin():
	# Bug fix: 检查元石
	var dmg = ENEMY_TYPES["魔道灭口者"]["base_damage"] * enemy_next_damage_mult
	if Global.yuan_stone > 0:
		# 消耗玩家元石
		var steal = min(3, Global.yuan_stone)
		Global.yuan_stone -= steal
		_add_log("魔道灭口者趁机掠走了你%d枚元石！" % steal)
		dmg *= 1.2
	_deal_damage_to_player(dmg, "魔道灭口者悄无声息地发起暗杀！")

func _ai_stone_beetle():
	var hp_ratio = enemy_hp / enemy_max_hp
	if hp_ratio > 0.7:
		# 缩壳加护盾
		_add_log("石甲虫缩进了坚硬的甲壳中！获得护盾。")
		enemy_hp += 20
		enemy_hp = min(enemy_hp, enemy_max_hp * 1.3)
		return
	var dmg = ENEMY_TYPES["石甲虫"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "石甲虫伸出头颅，猛地撞击！")

func _ai_snow_wolf():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["雪狼"]["base_damage"] * enemy_next_damage_mult
	if hp_ratio < 0.3:
		dmg *= 1.3
		_add_log("雪狼的冰蓝色眼眸燃烧着最后的野性！")
	_deal_damage_to_player(dmg, "雪狼喷出一道冰息。", {"freeze": ENEMY_TYPES["雪狼"].get("freeze_chance", 0.2)})

func _ai_northern_bandit():
	var hp_ratio = enemy_hp / enemy_max_hp
	if hp_ratio < 0.3:
		_add_log("北原劫修用情报换取性命，仓皇逃窜！")
		battle_over = true
		await get_tree().create_timer(0.8).timeout
		SceneManager.go_back()
		return
	var dmg = ENEMY_TYPES["北原劫修"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "北原劫修骂骂咧咧地挥刀砍来。")

func _ai_sand_worm():
	var hp_ratio = enemy_hp / enemy_max_hp
	if hp_ratio < ENEMY_TYPES["沙虫"].get("burrow_threshold", 0.5):
		_add_log("沙虫钻入沙中规避攻击！")
		enemy_hp += 20
		enemy_hp = min(enemy_hp, enemy_max_hp)
		# 恢复+丢失一回合输出
		return
	var dmg = ENEMY_TYPES["沙虫"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "沙虫从沙中猛然窜出！")

func _ai_sand_bandit():
	if turn_count == 1 and ENEMY_TYPES["沙匪"].get("first_strike", false):
		var dmg = ENEMY_TYPES["沙匪"]["base_damage"] * 1.5 * enemy_next_damage_mult
		_deal_damage_to_player(dmg, "沙匪抢占先机，率先发起突袭！")
		return
	var hp_ratio = enemy_hp / enemy_max_hp
	if hp_ratio < ENEMY_TYPES["沙匪"].get("flee_threshold", 0.4) or randf() < enemy_hint_flee_chance:
		_add_log("沙匪见势不妙，策马逃走！")
		battle_over = true
		await get_tree().create_timer(0.8).timeout
		SceneManager.go_back()
		return
	var dmg = ENEMY_TYPES["沙匪"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "沙匪挥舞弯刀砍来。")

func _ai_desert_wraith():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["沙漠幽魂"]["base_damage"] * enemy_next_damage_mult
	if hp_ratio < 0.3:
		dmg *= 1.5
		_add_log("沙漠幽魂发出凄厉的哀嚎，孤注一掷！")
	_deal_damage_to_player(dmg, "沙漠幽魂穿透了你的防御。", {"fear": ENEMY_TYPES["沙漠幽魂"].get("fear_chance", 0.25)})

func _ai_immortal_puppet():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["仙蛊傀儡"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "仙蛊傀儡挥舞巨臂砸下！")
	if randf() < ENEMY_TYPES["仙蛊傀儡"].get("extra_attack_chance", 0.3):
		await get_tree().create_timer(0.3).timeout
		if not battle_over:
			_add_log("仙蛊傀儡发动了追加攻击！")
			_deal_damage_to_player(dmg * 0.6, "")

func _ai_ancient_remnant():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["古修残念"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "古修残念释放出一道神通余波……")
	if hp_ratio < 0.5:
		var self_dmg = enemy_max_hp * ENEMY_TYPES["古修残念"].get("self_damage_ratio", 0.1)
		enemy_hp -= self_dmg
		_add_log("古修残念的力量正在自我损耗……")
		_check_enemy_defeated()

func _ai_righteous_inspector():
	var dmg = ENEMY_TYPES["正道巡查使"]["base_damage"] * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "巡查使祭出天罗地网，攻势凌厉！")

func _ai_qi_sea_ancestor():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["气海老祖留影"]["base_damage"] * enemy_next_damage_mult
	if hp_ratio > 0.7:
		dmg *= 1.2
		_add_log("气海老祖留影气势磅礴……")
	_deal_damage_to_player(dmg, "一道气海掌印从天而降！", {"water_pressure": ENEMY_TYPES["气海老祖留影"].get("water_pressure_chance", 0.25)})

func _ai_sea_beast():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["海兽"]["base_damage"] * enemy_next_damage_mult
	if hp_ratio > ENEMY_TYPES["海兽"].get("wave_attack_threshold", 0.7):
		dmg *= 1.4
		_add_log("海兽掀起滔天巨浪！")
	_deal_damage_to_player(dmg, "海兽咆哮着冲撞而来！")

func _ai_deep_sea_vine():
	var hp_ratio = enemy_hp / enemy_max_hp
	var dmg = ENEMY_TYPES["深海妖藤"]["base_damage"] * enemy_next_damage_mult
	if hp_ratio < 0.3:
		dmg *= 1.3
		_add_log("深海妖藤疯狂地挥舞触手！")
	_deal_damage_to_player(dmg, "深海妖藤的触手抽打过来。", {"bind": ENEMY_TYPES["深海妖藤"].get("bind_chance", 0.3)})

func _ai_generic():
	var dmg = 10.0 * enemy_next_damage_mult
	_deal_damage_to_player(dmg, "%s发起了攻击。" % enemy_name)

# ============================================================
# 战术暗示系统
# ============================================================

func _apply_hint_modifiers():
	var hp_ratio = enemy_hp / enemy_max_hp
	var hint_prompt = AIPrompts.MONSTER_PROMPTS.get(enemy_name, "你是一个%s，不会说话。只能输出动作描述。10字以内。用【】括起来。" % enemy_name)
	var status_text = ""
	if hp_ratio > 0.7:
		status_text = "体力充沛，气势汹汹。接下来很可能全力猛攻。"
	elif hp_ratio > 0.3:
		status_text = "受伤但仍在战斗。可能在寻找反击机会。"
	else:
		status_text = "重伤，开始胆怯。可能试图逃跑或拼死一搏。"
	hint_prompt += "\n当前状态：" + status_text
	hint_prompt += "\n请用1句话（15字以内）描述你接下来将要做什么。用【】括起来，只写动作。"

	if Global.ai_battle_flavor_enabled and not _hints_generated.get(enemy_name + "_" + str(turn_count), false):
		_hints_generated[enemy_name + "_" + str(turn_count)] = true
		LLMClient.chat(hint_prompt, "（描述你接下来的动作）", func(text, ok, _ctx):
			if ok and text != "":
				# 解析暗示
				var t = text.to_lower()
				if any_of(["全力", "暴怒", "猛攻", "怒", "杀"], t):
					enemy_next_damage_mult = 1.3
				elif any_of(["逃跑", "逃", "撤退", "退"], t):
					enemy_hint_flee_chance = 0.5
				elif any_of(["防守", "防御", "护", "守"], t):
					enemy_next_damage_mult = 0.7
				else:
					enemy_next_damage_mult = 1.0
				_add_log("[i]（敌人意图：%s）[/i]" % text.strip_edges())
		, "monster_hint")
	_hint_applied = true

func any_of(keywords: Array, text: String) -> bool:
	for kw in keywords:
		if kw in text:
			return true
	return false

# ============================================================
# 战斗叙事生成
# ============================================================

func _generate_battle_flavor(event_type: String, extra: Dictionary):
	var enemy_id = enemy_name.replace(" ", "_")
	var flavor_key = enemy_id + "_" + event_type + "_" + str(turn_count)
	if _flavor_generated.get(flavor_key, false):
		return
	_flavor_generated[flavor_key] = true

	match event_type:
		"critical_hit":
			var cached = LLMClient.get_cached_response(enemy_name + "_crit")
			if cached != "":
				_add_log(cached)
		"low_hp_enemy":
			var cached = LLMClient.get_cached_response(enemy_name + "_low_hp")
			if cached != "":
				_add_log(cached)
		"victory":
			var cached = LLMClient.get_cached_response(enemy_name + "_victory")
			if cached != "":
				_add_log(cached)

func _generate_enemy_action_flavor():
	var flavor_key = enemy_name + "_action_" + str(turn_count)
	if _flavor_generated.get(flavor_key, false):
		return
	_flavor_generated[flavor_key] = true

	var hp_ratio = enemy_hp / enemy_max_hp
	if hp_ratio < 0.3:
		_add_log("%s已身受重伤，但仍在挣扎……" % enemy_name)

# ============================================================
# 掉落生成
# ============================================================

func _generate_loot():
	var template = ENEMY_TYPES.get(enemy_name, {})
	var loot_table = template.get("loot", [])
	var yuan_reward = template.get("yuan_reward", 2)

	Global.yuan_stone += yuan_reward
	_add_log("获得%d枚元石。" % yuan_reward)

	for loot in loot_table:
		if randf() < loot["chance"]:
			var item = ItemData.new()
			item.item_name = loot["name"]
			item.quantity = loot.get("qty", 1)
			item.item_type = "material"
			Global.add_item(item)
			_add_log("获得%s x%d。" % [loot["name"], loot.get("qty", 1)])

	# 声望
	var rep_map = {
		"南疆": [{"faction": "古月山寨", "amount": 2}, {"faction": "散修", "amount": 1}],
		"北原": [{"faction": "散修", "amount": 2}],
		"西漠": [{"faction": "沙民", "amount": 2}, {"faction": "西漠商路", "amount": 1}],
		"中洲": [{"faction": "天庭", "amount": -1}, {"faction": "散修", "amount": 2}],
		"东海": [{"faction": "散修", "amount": 2}],
	}
	var region = template.get("region", "南疆")
	var reps = rep_map.get(region, [])
	for rep in reps:
		Global.change_reputation(rep["faction"], rep["amount"])

# ============================================================
# 日志
# ============================================================

func _add_log(text: String):
	battle_log.append_text(text + "\n")

