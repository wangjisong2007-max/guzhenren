extends Control
class_name DeathScreenManager

func _ready():
	$GameOverBtn.pressed.connect(_on_game_over)
	if Global.has_spring_autumn_cicada:
		$CicadaPanel.visible = true
		$CicadaPanel/RebirthBtn.pressed.connect(_on_rebirth)
		$DeathTitle.text = "寿元耗尽……但春秋蝉在发光。"
	else:
		$CicadaPanel.visible = false
		$DeathTitle.text = "真正的死亡……没有重来的机会。"

func _on_rebirth():
	Global.prepare_rebirth()
	Global.rebirth_count += 1

	var player = CharacterData.new()
	player.char_name = "方源"
	player.rank = 1
	player.max_lifespan = 80
	player.current_lifespan = 80
	player.max_yuan = player.calculate_max_yuan()
	player.current_yuan = player.max_yuan
	player.max_health = player.calculate_max_health()
	player.current_health = player.max_health
	player.total_films_needed = CharacterData.RANK_FILM_LAYERS.get(2, 3)
	Global.apply_rebirth_bonus(player)
	Global.player_data = player

	var saved_gu = []
	for gu in Global.player_gu_list:
		if gu.is_destiny_gu:
			saved_gu.append(gu)
	Global.player_gu_list = saved_gu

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
	Global.battle_items = []
	Global.quick_slots = [null, null, null]
	Global.yuan_stone = Global.yuan_stone / 3
	Global.world_day = 1
	Global.world_day_text = "第一天"
	Global.main_story_flags.clear()
	Global.unlocked_regions = ["南疆"]
	Global.current_region = "南疆"
	Global.bone_mountain_cleared = false
	Global.companions = []
	Global.active_companion = null
	Global.world_events = []

	await get_tree().create_timer(1.5).timeout
	SceneManager.switch_to_root(SceneManager.SCENE_MAIN_MENU)

func _on_game_over():
	Global.player_data = null
	Global.player_gu_list = []
	Global.inventory = []
	Global.yuan_stone = 0
	Global.faction_reputation = {"古月山寨": 0, "百家寨": 0, "铁家": 0, "商队": 10, "长生天": 0, "散修": 0}
	Global.explore_steps = -1
	Global.world_day = 1
	Global.world_day_text = "第一天"
	Global.bone_mountain_cleared = false
	Global.battle_items = []
	Global.quick_slots = [null, null, null]
	Global.has_spring_autumn_cicada = false
	Global.rebirth_count = 0
	Global.unlocked_regions = ["南疆"]
	Global.current_region = "南疆"
	Global.main_story_flags = {"bone_mountain_cleared": false, "wangting_unlocked": false, "met_black_loulan": false}
	await get_tree().create_timer(1.0).timeout
	SceneManager.switch_to_root(SceneManager.SCENE_CHARACTER_CREATE)
