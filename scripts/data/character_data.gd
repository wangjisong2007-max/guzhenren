extends Resource
class_name CharacterData

# === 基础信息 ===
@export var char_name: String = ""

# === 境界系统 ===
@export var rank: int = 1  # 1-9转

const RANK_COLORS = {
	1: "青铜真元（翠绿）",
	2: "赤铁真元（赤红）",
	3: "白银真元",
	4: "黄金真元",
	5: "晶紫真元",
	6: "青提仙元",
	7: "仙元",
	8: "仙元",
	9: "仙尊之力",
}

const RANK_FILM_LAYERS = {
	1: 0,
	2: 3,
	3: 5,
	4: 7,
	5: 10,
	6: 15,
	7: 20,
	8: 30,
	9: 50,
}

@export var films_pushed: int = 0
@export var total_films_needed: int = 3

# === 资质系统 ===
@export var aptitude: int = 3  # 1甲 2乙 3丙 4丁
const APTITUDE_NAMES = ["甲等", "乙等", "丙等", "丁等"]
const APTITUDE_MAX_RANK = {1: 9, 2: 6, 3: 5, 4: 3}
const APTITUDE_BASE_YAUN = {1: 120, 2: 100, 3: 80, 4: 50}

# 兼容旧境界阶段名称
@export var rank_stage: int = 0
var rank_stage_names: Array = ["初阶", "中阶", "高阶", "巅峰"]

# === 真元系统 ===
@export var max_yuan: float = 100.0
@export var current_yuan: float = 100.0
@export var yuan_regen_rate: float = 5.0
@export var aptitude_yuan_ratio: float = 1.0

func get_yuan_density() -> float:
	return 1.0 + (rank - 1) * 0.5

func calculate_max_yuan() -> float:
	var base = APTITUDE_BASE_YAUN[aptitude]
	return base * (1.0 + (rank - 1) * 0.8) * get_yuan_density()

func get_regen_amount() -> float:
	var base = [25.0, 20.0, 15.0, 10.0][aptitude - 1]
	return base * (1.0 + rank * 0.2)

# === 寿元系统（寿命上限，极其罕见可恢复） ===
@export var max_lifespan: float = 80.0
@export var current_lifespan: float = 80.0

func consume_lifespan(years: float) -> bool:
	current_lifespan = max(0, current_lifespan - years)
	return current_lifespan > 0

func extend_lifespan(years: float):
	current_lifespan += years
	max_lifespan = max(max_lifespan, current_lifespan)

func is_lifespan_depleted() -> bool:
	return current_lifespan <= 0

# === 气血系统（战斗HP，可恢复） ===
@export var max_health: float = 100.0
@export var current_health: float = 100.0

func calculate_max_health() -> float:
	return 80.0 + rank * 20.0

func restore_health(amount: float):
	current_health = min(max_health, current_health + amount)

func is_knocked_out() -> bool:
	return current_health <= 0

# === 伤害处理（优先护盾，再扣气血） ===
func take_damage(amount: float):
	if current_shield > 0:
		var absorbed = min(current_shield, amount)
		current_shield -= absorbed
		amount -= absorbed
	current_health = max(0, current_health - amount)

func take_damage_with_shield(amount: float) -> float:
	if current_shield > 0:
		var absorbed = min(current_shield, amount)
		current_shield -= absorbed
		return amount - absorbed
	return amount

# === 真元 ===
func consume_yuan(amount: float) -> bool:
	if current_yuan >= amount:
		current_yuan -= amount
		return true
	return false

func restore_yuan(amount: float):
	current_yuan = min(max_yuan, current_yuan + amount)

# === 光膜突破 ===
func push_film(_yuan_stone_cost: int, success_bonus: float = 0.0) -> Dictionary:
	if films_pushed >= total_films_needed:
		return {"success": true, "message": "光膜已全部推开，可尝试突破境界！", "damage": 0}
	var base_success = 0.8 - (films_pushed * 0.05) + success_bonus
	if randf() < base_success:
		films_pushed += 1
		return {"success": true, "message": "成功推开第%d层光膜！剩余%d层。" % [films_pushed, total_films_needed - films_pushed], "damage": 0}
	else:
		var years_lost = 1.0 + films_pushed * 0.5
		current_lifespan -= years_lost
		return {"success": false, "message": "冲击失败！真元倒灌，损失%.1f年寿元。" % years_lost, "damage": years_lost}

func can_rank_up() -> bool:
	return films_pushed >= total_films_needed

func perform_rank_up() -> bool:
	if not can_rank_up():
		return false
	if aptitude > APTITUDE_MAX_RANK.get(rank, 9):
		return false
	rank += 1
	films_pushed = 0
	total_films_needed = RANK_FILM_LAYERS.get(rank, 999)
	max_yuan = calculate_max_yuan()
	current_yuan = max_yuan
	max_health = calculate_max_health()
	current_health = max_health
	rank_stage = min(rank_stage + 1, 3)
	return true

func get_yuan_color() -> String:
	return RANK_COLORS.get(rank, "未知")

func get_aptitude_name() -> String:
	return APTITUDE_NAMES[aptitude - 1]

func get_aptitude_limit() -> String:
	var max_r = APTITUDE_MAX_RANK[aptitude]
	return "%s资质，最高可至%d转" % [get_aptitude_name(), max_r]

# === 护盾 ===
@export var current_shield: float = 0.0
@export var shield_remaining_turns: int = 0

func add_shield(amount: float, duration: int):
	current_shield += amount
	shield_remaining_turns = max(shield_remaining_turns, duration)

func tick_shield():
	if shield_remaining_turns > 0:
		shield_remaining_turns -= 1
		if shield_remaining_turns <= 0:
			current_shield = 0

# === 状态效果 ===
@export var status_effects: Array = []

func add_status(effect):
	for existing in status_effects:
		if existing.effect_name == effect.effect_name:
			existing.duration = max(existing.duration, effect.duration)
			return
	status_effects.append(effect)

func tick_statuses():
	for effect in status_effects:
		if effect.damage_per_turn > 0:
			take_damage(effect.damage_per_turn)
		effect.duration -= 1
	status_effects = status_effects.filter(func(e): return e.duration > 0)

func get_status_damage_multiplier() -> float:
	var mult = 1.0
	for effect in status_effects:
		if effect.damage_reduction < 1.0:
			mult = min(mult, effect.damage_reduction)
	return mult

func is_status_skip_turn() -> bool:
	for effect in status_effects:
		if effect.skip_turn:
			return true
	return false

# === 流派熟练度 ===
@export var affinity: String = ""
@export var affinity_level: int = 0
@export var affinity_exp: float = 0.0
@export var affinity_exp_to_next: float = 100.0

const AFFINITY_LEVEL_NAMES = ["初窥", "入门", "小成", "大成", "圆满", "宗师"]

func gain_affinity_exp(amount: float):
	if affinity == "":
		return false
	var old_level = affinity_level
	affinity_exp += amount
	while affinity_exp >= affinity_exp_to_next and affinity_level < 5:
		affinity_exp -= affinity_exp_to_next
		affinity_level += 1
		affinity_exp_to_next = affinity_exp_to_next * 1.5
	return affinity_level > old_level

func get_affinity_bonus() -> float:
	return 1.0 + affinity_level * 0.08

func get_affinity_level_name() -> String:
	if affinity_level < AFFINITY_LEVEL_NAMES.size():
		return AFFINITY_LEVEL_NAMES[affinity_level]
	return "未知"

# === 战斗相关 ===
@export var equipped_gu: Array = []
@export var momentum: float = 0.0
@export var special_body: String = ""
@export var special_body_side_effect: String = ""

# 突破相关
@export var breakthrough_progress: float = 0.0
@export var breakthrough_cost: int = 50
@export var breakthrough_risk: float = 0.3

func get_rank_name() -> String:
	return "%d转%s" % [rank, rank_stage_names[rank_stage]]

func get_rank_max_yuan() -> float:
	return calculate_max_yuan()

func can_breakthrough() -> bool:
	return can_rank_up()

func get_max_lifespan_by_rank() -> float:
	match rank:
		1: return 80.0
		2: return 100.0
		3: return 150.0
		4: return 250.0
		5: return 400.0
	return 80.0

const YUAN_COLORS = {
	1: Color(0.2, 0.7, 0.3),
	2: Color(0.8, 0.2, 0.1),
	3: Color(0.75, 0.75, 0.8),
	4: Color(0.9, 0.8, 0.1),
	5: Color(0.6, 0.3, 0.9),
	6: Color(0.4, 0.8, 0.6),
}
