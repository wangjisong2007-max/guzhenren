extends Resource
class_name GuData

@export var gu_name: String = ""
@export var rank: int = 1
@export var skill_name: String = ""
@export var skill_desc: String = ""
@export var yuan_cost: float = 10.0
@export var base_damage: float = 15.0
@export var loyalty: float = 100.0

@export var hunger_days_max: int = 7
@export var hunger_days_current: int = 0
@export var food_type: String = ""
@export var is_hibernating: bool = false

@export var is_defense_gu: bool = false
@export var shield_amount: float = 0.0
@export var shield_duration: int = 0

@export var is_equipped: bool = false
@export var slot_index: int = -1
@export var is_destiny_gu: bool = false
@export var destiny_bonus: float = 1.2

func get_hunger_state() -> String:
	var ratio = float(hunger_days_current) / float(hunger_days_max)
	if ratio >= 1.0:
		return "濒死"
	elif ratio >= 0.7:
		return "虚弱"
	elif ratio >= 0.4:
		return "饥饿"
	else:
		return "饱足"

func get_damage_penalty() -> float:
	match get_hunger_state():
		"濒死": return 0.25
		"虚弱": return 0.5
		"饥饿": return 0.75
		_: return 1.0

func feed():
	hunger_days_current = 0

func pass_day():
	if not is_hibernating:
		hunger_days_current += 1
	if hunger_days_current >= hunger_days_max + 3:
		return "dead"
	if hunger_days_current >= hunger_days_max and randf() < 0.3:
		return "escape"
	return "ok"
