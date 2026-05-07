extends Control
class_name CharacterCreateManager

var current_aptitude: int = 3
var current_background: String = "山寨子弟"
var current_affinity: String = ""
var current_special_body: String = ""
var current_start_gu: String = "月光蛊"

var background_pool = [
	{"name": "山寨子弟", "desc": "古月山寨普通家族子弟", "start_yuan_stone": 20, "start_gu": "月光蛊"},
	{"name": "商队后裔", "desc": "贾家商队旁支，见多识广", "start_yuan_stone": 50, "start_gu": "酒虫"},
	{"name": "猎户之子", "desc": "山林猎户家庭，体魄强健", "start_yuan_stone": 15, "start_gu": "白豕蛊"},
	{"name": "流浪孤儿", "desc": "无父无母，自生自灭", "start_yuan_stone": 5, "start_gu": "月光蛊"},
	{"name": "落魄世家", "desc": "曾经辉煌的家族末裔", "start_yuan_stone": 30, "start_gu": "月光蛊"},
]

var affinity_pool = ["力道", "奴道", "血道", "魂道", "智道", "炎道", "剑道"]

var special_body_pool = [
	{"name": "北冥冰魄体", "effect": "冰系伤害+50%，情感逐渐冻结", "chance": 0.02, "original_owner": "白凝冰"},
	{"name": "大力真武体", "effect": "力道上限+80%，需伪装性别", "chance": 0.02, "original_owner": "黑楼兰"},
]

func _ready():
	$RandomAllBtn.pressed.connect(_on_random_all)
	$CreationPanel/AptitudeRandomBtn.pressed.connect(_on_random_aptitude)
	$CreationPanel/BackgroundRandomBtn.pressed.connect(_on_random_background)
	$CreationPanel/AffinityRandomBtn.pressed.connect(_on_random_affinity)
	$CreationPanel/StartBtn.pressed.connect(_on_start_game)
	current_background = background_pool[0]["name"]
	current_start_gu = background_pool[0]["start_gu"]
	_refresh_ui()

func _on_random_all():
	_on_random_aptitude()
	_on_random_background()
	_on_random_affinity()
	_roll_special_body()

func _get_affinity_desc(affinity: String) -> String:
	match affinity:
		"力道": return "普攻+30%，杀招【四臂地王】"
		"奴道": return "每回合兽群撕咬3~8点，杀招【万兽奔腾】"
		"血道": return "伤害20%转气血，杀招【血漂流】"
		"魂道": return "敌方伤害-15%，杀招【魂灭】"
		"智道": return "逃遁+25%，杀招【万星飞萤】"
		"炎道": return "附加灼烧，杀招【追命火】"
		"剑道": return "15%暴击2倍伤害，杀招【一剑破万法】"
	return ""

func _on_random_aptitude():
	var roll = randf()
	if roll < 0.1: current_aptitude = 1
	elif roll < 0.3: current_aptitude = 2
	elif roll < 0.8: current_aptitude = 3
	else: current_aptitude = 4
	_refresh_ui()

func _on_random_background():
	var bg = background_pool[randi() % background_pool.size()]
	current_background = bg["name"]
	current_start_gu = bg["start_gu"]
	_refresh_ui()

func _on_random_affinity():
	if randf() < 0.3:
		current_affinity = ""
	else:
		current_affinity = affinity_pool[randi() % affinity_pool.size()]
	_refresh_ui()

func _roll_special_body():
	current_special_body = ""
	for sb in special_body_pool:
		if randf() < sb["chance"]:
			current_special_body = sb["name"]
			break
	_refresh_ui()

func _refresh_ui():
	var panel = $CreationPanel
	panel.get_node("AptitudeLabel").text = "资质：" + CharacterData.new().APTITUDE_NAMES[current_aptitude - 1]
	panel.get_node("BackgroundLabel").text = "出身：" + current_background
	panel.get_node("AffinityLabel").text = "流派：" + (current_affinity if current_affinity else "无")

	var preview = panel.get_node("PreviewPanel")
	preview.get_node("PreviewName").text = panel.get_node("NameInput").text
	preview.get_node("PreviewApt").text = "资质：%s" % CharacterData.new().APTITUDE_NAMES[current_aptitude - 1]
	preview.get_node("PreviewBg").text = "出身：%s" % current_background
	preview.get_node("PreviewAffinity").text = "流派倾向：%s" % (current_affinity if current_affinity else "无")
	preview.get_node("PreviewAffinityDesc").text = _get_affinity_desc(current_affinity)
	preview.get_node("PreviewStartGu").text = "初始蛊虫：%s" % current_start_gu

	if current_special_body != "":
		match current_special_body:
			"北冥冰魄体":
				preview.get_node("PreviewSpecBody").text = "绝体：北冥冰魄体（原著：白凝冰）"
			"大力真武体":
				preview.get_node("PreviewSpecBody").text = "绝体：大力真武体（原著：黑楼兰）"
	else:
		preview.get_node("PreviewSpecBody").text = "绝体：无"

func _on_start_game():
	var player = CharacterData.new()
	player.char_name = $CreationPanel/NameInput.text
	if player.char_name == "": player.char_name = "方源"
	player.aptitude = current_aptitude
	player.affinity = current_affinity
	player.special_body = current_special_body

	var yuan_ratios = [1.0, 0.85, 0.7, 0.5]
	player.aptitude_yuan_ratio = yuan_ratios[current_aptitude - 1]
	player.max_yuan = 100.0 * player.aptitude_yuan_ratio
	player.current_yuan = player.max_yuan
	player.breakthrough_risk = [0.1, 0.2, 0.3, 0.5][current_aptitude - 1]

	# 寿元（不可恢复）
	player.max_lifespan = 80.0
	player.current_lifespan = 80.0

	# 气血（可恢复）
	player.max_health = player.calculate_max_health()
	player.current_health = player.max_health

	Global.player_data = player

	for bg in background_pool:
		if bg["name"] == current_background:
			Global.yuan_stone = bg["start_yuan_stone"]
			current_start_gu = bg["start_gu"]

	var gu = GuData.new()
	match current_start_gu:
		"月光蛊":
			gu.gu_name = "月光蛊"
			gu.skill_name = "月光"
			gu.skill_desc = "散发月光照明，可精炼为月芒蛊。月华微光可作弱攻击。"
			gu.yuan_cost = 5
			gu.base_damage = 10
			gu.food_type = "月兰花瓣"
		"酒虫":
			gu.gu_name = "酒虫"
			gu.skill_name = "精炼"
			gu.skill_desc = "提纯真元，精炼修为"
			gu.yuan_cost = 5
			gu.base_damage = 0
			gu.food_type = "青竹酒"
		"白豕蛊":
			gu.gu_name = "白豕蛊"
			gu.skill_name = "冲撞"
			gu.skill_desc = "猛力冲撞，天蓬蛊进化链的起点"
			gu.yuan_cost = 15
			gu.base_damage = 30
			gu.food_type = "野猪肉"
	gu.hunger_days_current = 0
	gu.hunger_days_max = 7
	Global.player_gu_list = [gu]

	# 春秋蝉——方源的本命仙蛊，从五百年后带回
	Global.has_spring_autumn_cicada = true
	var cicada = GuData.new()
	cicada.gu_name = "春秋蝉"
	cicada.rank = 6
	cicada.skill_name = "春秋蝉鸣"
	cicada.skill_desc = "六转宙道仙蛊——释放仙蛊气息威压野生蛊虫，降低探索遇敌率。十大奇蛊第七，红莲魔尊之本命蛊。"
	cicada.yuan_cost = 0
	cicada.base_damage = 0
	cicada.hunger_days_max = 999
	cicada.hunger_days_current = 0
	cicada.food_type = ""
	cicada.is_destiny_gu = true
	cicada.destiny_bonus = 1.25
	cicada.is_hibernating = false
	Global.player_gu_list.append(cicada)

	Global.inventory = []

	_create_starting_food()

	SceneManager.switch_to_root(SceneManager.SCENE_MAIN_MENU)

func _create_starting_food():
	var food_item = ItemData.new()
	food_item.item_type = "consumable"
	food_item.quantity = 3
	food_item.sell_price = 1
	match current_start_gu:
		"月光蛊":
			food_item.item_name = "月兰花瓣"
			food_item.description = "月光蛊的食料。"
		"酒虫":
			food_item.item_name = "青竹酒"
			food_item.description = "酒虫的食料。"
		"白豕蛊":
			food_item.item_name = "野猪肉"
			food_item.description = "白豕蛊的食料。"
	Global.add_item(food_item)
