extends Node
class_name ImmortalFragmentSystem

# 仙蛊残方系统
# 收集3-5张残片合成完整仙蛊配方

const FRAGMENT_RECIPES = {
	"空蝉": {
		"name": "宇道仙蛊·空蝉",
		"type": "宇道",
		"fragments_needed": 3,
		"effect": "可传送逃遁，战斗中必定逃脱成功",
		"materials": {"元石": 500, "宇道精华": 3, "仙元碎片": 2},
		"base_success": 0.35,
	},
	"时漏": {
		"name": "宙道仙蛊·时漏",
		"type": "宙道",
		"fragments_needed": 4,
		"effect": "临时让敌方速度减缓2回合（skip_turn）",
		"materials": {"元石": 400, "宙道精华": 3, "仙元碎片": 1},
		"base_success": 0.35,
	},
	"万钧": {
		"name": "力道仙蛊·万钧",
		"type": "力道",
		"fragments_needed": 3,
		"effect": "增加自身伤害上限30%",
		"materials": {"元石": 450, "力道精华": 3, "仙元碎片": 2},
		"base_success": 0.35,
	},
	"海纳": {
		"name": "水道仙蛊·海纳",
		"type": "水道",
		"fragments_needed": 4,
		"effect": "每回合自动恢复5%气血",
		"materials": {"元石": 400, "水道精华": 3, "仙元碎片": 2},
		"base_success": 0.35,
	},
}

var collected_fragments: Dictionary = {}  # {"空蝉": 2, "时漏": 1, ...}
var crafted_immortal_gu: Array = []  # 已成功炼制的仙蛊名称列表

func add_fragment(recipe_id: String) -> bool:
	if not FRAGMENT_RECIPES.has(recipe_id):
		return false
	if not collected_fragments.has(recipe_id):
		collected_fragments[recipe_id] = 0
	if collected_fragments[recipe_id] >= FRAGMENT_RECIPES[recipe_id]["fragments_needed"]:
		return false  # 已经够了
	collected_fragments[recipe_id] += 1
	return true

func get_fragment_count(recipe_id: String) -> int:
	return collected_fragments.get(recipe_id, 0)

func get_fragments_needed(recipe_id: String) -> int:
	if not FRAGMENT_RECIPES.has(recipe_id):
		return 0
	return FRAGMENT_RECIPES[recipe_id]["fragments_needed"]

func can_craft(recipe_id: String) -> bool:
	if not FRAGMENT_RECIPES.has(recipe_id):
		return false
	if recipe_id in crafted_immortal_gu:
		return false
	var recipe = FRAGMENT_RECIPES[recipe_id]
	if collected_fragments.get(recipe_id, 0) < recipe["fragments_needed"]:
		return false
	for mat in recipe["materials"]:
		if not Global.has_material(mat, recipe["materials"][mat]):
			return false
	return true

func get_craft_success_rate(recipe_id: String) -> float:
	if not FRAGMENT_RECIPES.has(recipe_id):
		return 0.0
	var rate = FRAGMENT_RECIPES[recipe_id]["base_success"]
	# 炼道流派加成
	if Global.player_data and Global.player_data.affinity == "炼道":
		rate += Global.player_data.affinity_level * 0.05
	# 人祖传加成
	var rz_bonus = Global.get_collection_bonus()
	if rz_bonus.has("breakthrough_success"):
		rate += rz_bonus["breakthrough_success"]
	return clamp(rate, 0.1, 0.8)

func craft_immortal_gu(recipe_id: String) -> Dictionary:
	# Returns {"success": bool, "gu_name": String, "message": String}
	if not can_craft(recipe_id):
		return {"success": false, "gu_name": "", "message": "材料或残方不足"}

	var rate = get_craft_success_rate(recipe_id)
	var recipe = FRAGMENT_RECIPES[recipe_id]

	# 消耗材料
	for mat in recipe["materials"]:
		Global.remove_item(mat, recipe["materials"][mat])

	if randf() < rate:
		crafted_immortal_gu.append(recipe_id)
		AIMemory.add_event_memory("world", "成功炼制仙蛊：" + recipe["name"], 5.0)
		return {"success": true, "gu_name": recipe["name"], "message": "成功炼制" + recipe["name"] + "！"}
	else:
		AIMemory.add_event_memory("world", "尝试炼制" + recipe["name"] + "失败", 3.0)
		return {"success": false, "gu_name": "", "message": "炼制失败……材料已消耗，但配方仍保留。"}

func has_any_immortal_gu() -> bool:
	return crafted_immortal_gu.size() > 0

func get_immortal_gu_list() -> Array:
	return crafted_immortal_gu

func get_random_missing_fragment() -> String:
	var available = []
	for rid in FRAGMENT_RECIPES:
		if collected_fragments.get(rid, 0) < FRAGMENT_RECIPES[rid]["fragments_needed"]:
			available.append(rid)
	if available.size() == 0:
		return ""
	return available[randi() % available.size()]

func Global.has_material(mat_name: String, amount: int) -> bool:
	if mat_name == "元石":
		return Global.yuan_stone >= amount
	var count = 0
	for item in Global.inventory:
		if item.item_name == mat_name:
			count += item.quantity
	return count >= amount

func Global.remove_item(mat_name: String, amount: int):
	if mat_name == "元石":
		Global.yuan_stone = max(0, Global.yuan_stone - amount)
	else:
		Global.remove_item(mat_name, amount)

func get_summary() -> String:
	var text = "仙蛊残方收集：\n"
	for rid in FRAGMENT_RECIPES:
		var recipe = FRAGMENT_RECIPES[rid]
		var frags = collected_fragments.get(rid, 0)
		var needed = recipe["fragments_needed"]
		var status = "已完成" if rid in crafted_immortal_gu else ("%d/%d碎片" % [frags, needed])
		text += "  %s [%s] — %s\n" % [recipe["name"], recipe["type"], status]
	return text

func serialize() -> Dictionary:
	return {
		"collected_fragments": collected_fragments,
		"crafted_immortal_gu": crafted_immortal_gu,
	}

func deserialize(data: Dictionary):
	if data.has("collected_fragments"):
		collected_fragments = data["collected_fragments"]
	if data.has("crafted_immortal_gu"):
		crafted_immortal_gu = data["crafted_immortal_gu"]
