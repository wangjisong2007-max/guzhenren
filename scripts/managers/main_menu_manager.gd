extends Control
class_name MainMenuManager

@onready var name_label = $PlayerInfoPanel/NameLabel
@onready var rank_label = $PlayerInfoPanel/RankLabel
@onready var yuan_label = $PlayerInfoPanel/YuanLabel
@onready var lifespan_label = $PlayerInfoPanel/LifespanLabel
@onready var health_label = $PlayerInfoPanel/HealthLabel
@onready var log_label = $LogLabel
@onready var breakthrough_bar = $ProgressPanel/BreakthroughBar
@onready var breakthrough_label = $ProgressPanel/BreakthroughBarLabel
@onready var breakthrough_btn = $ProgressPanel/BreakthroughBtn

var player_data: CharacterData
var save_manager: SaveManager = SaveManager.new()
var ai_status_label: Label
var ai_settings_panel: Control

func _ready():
	$ActionList/ExploreBtn.pressed.connect(_on_explore_pressed)
	$ActionList/CultivateBtn.pressed.connect(_on_cultivate_pressed)
	$ActionList/GuManageBtn.pressed.connect(_on_gu_manage_pressed)
	$ActionList/AlchemyBtn.pressed.connect(_on_alchemy_pressed)
	$ActionList/RestBtn.pressed.connect(_on_rest_pressed)
	$ProgressPanel/BreakthroughBtn.pressed.connect(_on_breakthrough_pressed)
	$RestartBtn.pressed.connect(_on_restart_pressed)
	$SaveLoadBar/SaveBtn.pressed.connect(_on_save_pressed)
	$SaveLoadBar/LoadBtn.pressed.connect(_on_load_pressed)
	$SaveLoadPanel/CloseSaveBtn.pressed.connect(_on_close_save_pressed)
	$ActionList/RensuZhuanBtn.pressed.connect(_on_rensu_zhuan_pressed)
	$RensuZhuanPanel/CloseRZBtn.pressed.connect(_on_close_rz_pressed)
	if $ActionList.has_node("AffinityTrialBtn"):
		$ActionList/AffinityTrialBtn.pressed.connect(_on_affinity_trial_pressed)

	for i in range(3):
		var slot = i + 1
		$SaveLoadPanel/SlotContainer.get_node("Slot%d" % slot).get_node("Slot%dSaveBtn" % slot).pressed.connect(_on_save_slot.bind(i))
		$SaveLoadPanel/SlotContainer.get_node("Slot%d" % slot).get_node("Slot%dLoadBtn" % slot).pressed.connect(_on_load_slot.bind(i))

	if Global.player_data != null:
		player_data = Global.player_data
	else:
		_init_new_game()
	_check_world_events()
	_update_guidance()
	_refresh_ui()
	_add_log("青茅山，古月山寨。")
	_create_ai_status_indicator()
	_create_ai_settings_panel()
	_create_faction_button()
	_create_fragment_button()
	Global.faction_mgr = FactionManager.new()
	add_child(Global.faction_mgr)
	Global.immortal_frag_mgr = ImmortalFragmentSystem.new()
	add_child(Global.immortal_frag_mgr)
	Global.tribulation_mgr = TribulationManager.new()
	add_child(Global.tribulation_mgr)
	Global.diplomacy_mgr = DiplomacyManager.new()
	add_child(Global.diplomacy_mgr)
	Global.diplomacy_mgr.init_diplomacy()
	Global.grotto_mgr = GrottoManager.new()
	add_child(Global.grotto_mgr)
	Global.bounty_mgr = BountyManager.new()
	add_child(Global.bounty_mgr)
	AIService.connection_changed.connect(_on_ai_connection_changed)
	AIService.status_changed.connect(_on_ai_status_changed)
	_on_ai_connection_changed(AIService.is_connected)

	if not Global.main_story_flags.get("cave_first_enter", false):
		Global.main_story_flags["cave_first_enter"] = true
		_add_log("")
		_add_log("【新手引导】修炼冲击光膜可突破，光膜全开才能进阶。")
		_add_log("使用元石推动光膜层数，每层消耗5元石。")
		_add_log("资质决定你能达到的最高境界——这就是蛊世界的残酷法则。")

func _init_new_game():
	player_data = CharacterData.new()
	player_data.char_name = "方源"
	player_data.rank = 1
	player_data.max_lifespan = 80
	player_data.current_lifespan = 80
	player_data.max_yuan = player_data.calculate_max_yuan()
	player_data.current_yuan = player_data.max_yuan
	player_data.max_health = player_data.calculate_max_health()
	player_data.current_health = player_data.max_health
	player_data.total_films_needed = CharacterData.RANK_FILM_LAYERS.get(2, 3)
	Global.player_data = player_data

func _on_explore_pressed():
	_add_log("%s踏出洞府……" % player_data.char_name)
	Global.player_data = player_data
	await get_tree().create_timer(0.3).timeout
	SceneManager.switch_to(SceneManager.SCENE_EXPLORE, {"player_data": player_data})

func _on_cultivate_pressed():
	if Global.yuan_stone < 5:
		_add_log("元石不足！冲击光膜需要5枚元石。")
		return

	Global.yuan_stone -= 5
	var rz_bonus = Global.get_collection_bonus()
	var film_bonus = rz_bonus.get("breakthrough_success", 0.0)
	var result = player_data.push_film(5, film_bonus)
	_add_log(result["message"])

	var regen = player_data.get_regen_amount() * 0.3
	for event in Global.world_events:
		if event["effect"] == "yuan_regen_up":
			regen *= 1.5
			break
	var bonus = Global.get_collection_bonus()
	if bonus.has("yuan_regen"):
		regen *= bonus["yuan_regen"]
	player_data.restore_yuan(regen)
	Global.advance_time(1)
	_add_log("【%s】恢复了%.0f点真元。" % [Global.world_day_text, regen])

	if player_data.can_rank_up():
		_add_log("所有光膜已推开！空窍震荡，可以尝试突破%s了！" % player_data.get_yuan_color())
		_add_log("【资质上限：%s】" % player_data.get_aptitude_limit())

	if player_data.special_body == "北冥冰魄体":
		_add_log("[北冥冰魄体] 修炼中寒气涌动，情感又冻结了一分……")

	if player_data.affinity != "":
		var leveled = player_data.gain_affinity_exp(3.0)
		_add_log("你对%s流派的感悟又深了一分。" % player_data.affinity)
		if leveled:
			_add_log("【%s流派晋升%s！伤害+%.0f%%】" % [player_data.affinity, player_data.get_affinity_level_name(), (player_data.get_affinity_bonus() - 1.0) * 100])

	_check_world_events()
	_refresh_ui()

func _on_breakthrough_pressed():
	# 人兽葬生蛊：二转→三转强制突破捷径
	if player_data.rank == 2 and _has_breakthrough_gu():
		Global.remove_item("人兽葬生蛊", 1)
		player_data.rank = 3
		player_data.films_pushed = 0
		player_data.total_films_needed = CharacterData.RANK_FILM_LAYERS.get(3, 5)
		player_data.max_yuan = player_data.calculate_max_yuan()
		player_data.current_yuan = player_data.max_yuan
		player_data.max_health = player_data.calculate_max_health()
		player_data.current_health = player_data.max_health
		player_data.aptitude = min(4, player_data.aptitude + 1)
		player_data.breakthrough_progress = 0.0
		_add_log("你取出人兽葬生蛊，那暗红色的蛊虫在掌心微微颤动。")
		_add_log("深吸一口气，你将蛊虫吞入腹中——")
		_add_log("一股狂暴的力量在空窍中炸开！光膜被强行撕裂……")
		_add_log("突破成功！晋升 %s · %s！" % [player_data.get_rank_name(), player_data.get_yuan_color()])
		_add_log("但禁术的反噬也随之而来——资质永久降至%s。" % player_data.get_aptitude_name())
		for gu in Global.player_gu_list:
			if gu.is_destiny_gu:
				gu.rank += 1
				_add_log("%s 随境界提升至 %d 转！" % [gu.gu_name, gu.rank])
		if player_data.rank >= 2 and "北原" not in Global.unlocked_regions:
			Global.unlock_region("北原")
			_add_log("【区域解锁】境界达二转，北原区域已解锁！北原敌人更强，建议提升装备后再前往。")
		_check_world_events()
		_refresh_ui()
		return

	if not player_data.can_rank_up():
		_add_log("光膜尚未完全推开，继续修炼吧。")
		return

	if player_data.aptitude > CharacterData.APTITUDE_MAX_RANK.get(player_data.rank, 9):
		_add_log("你的资质不足以突破到下一转……")
		return

	if Global.yuan_stone < player_data.breakthrough_cost:
		_add_log("元石不足！突破需要%d元石。" % player_data.breakthrough_cost)
		return

	Global.yuan_stone -= player_data.breakthrough_cost

	if player_data.perform_rank_up():
		player_data.breakthrough_progress = 0.0
		_add_log("突破成功！晋升 %s · %s！" % [player_data.get_rank_name(), player_data.get_yuan_color()])
		for gu in Global.player_gu_list:
			if gu.is_destiny_gu:
				gu.rank += 1
				_add_log("%s 随境界提升至 %d 转！" % [gu.gu_name, gu.rank])
		if player_data.rank >= 2 and "北原" not in Global.unlocked_regions:
			Global.unlock_region("北原")
			_add_log("【区域解锁】境界达二转，北原区域已解锁！北原敌人更强，建议提升装备后再前往。")
	else:
		player_data.consume_lifespan(10)
		_add_log("突破失败！元气受损，损失10年寿元。")
		_check_player_alive()

	_refresh_ui()

func _has_breakthrough_gu() -> bool:
	for item in Global.inventory:
		if item.item_name == "人兽葬生蛊" and item.item_type == "breakthrough":
			return true
	return false

func _check_destiny_awaken():
	var has_destiny = false
	for gu in Global.player_gu_list:
		if gu.is_destiny_gu:
			has_destiny = true
			break
	if not has_destiny:
		_add_log("你的修为已达一转巅峰，可选择一只蛊虫觉醒为本命蛊。")

func _check_player_alive():
	if player_data.is_lifespan_depleted():
		_add_log("%s寿元耗尽……" % player_data.char_name)
		Global.player_data = player_data
		await get_tree().create_timer(1.5).timeout
		SceneManager.switch_to_root(SceneManager.SCENE_DEATH)

func _on_rest_pressed():
	Global.advance_time(1)
	var heal = 20 + player_data.rank * 5
	player_data.restore_health(heal)
	_add_log("【%s】休整片刻，恢复了%.0f点气血。" % [Global.world_day_text, heal])
	_add_log("（寿元不会因休整而恢复——这是蛊世界的铁律。）")
	_check_world_events()
	_refresh_ui()

func _on_gu_manage_pressed():
	Global.player_data = player_data
	SceneManager.switch_to(SceneManager.SCENE_GU_MANAGE)

func _on_alchemy_pressed():
	Global.player_data = player_data
	SceneManager.switch_to(SceneManager.SCENE_ALCHEMY)

func _on_affinity_trial_pressed():
	if player_data.affinity == "":
		_add_log("尚未觉醒流派倾向，无法进入流派试炼。")
		return
	if player_data.rank < 2:
		_add_log("境界不够，需二转以上才能进入流派试炼。")
		return
	Global.player_data = player_data
	SceneManager.switch_to(SceneManager.SCENE_AFFINITY_TRIAL, {"player_data": player_data})

func _on_restart_pressed():
	_add_log("%s闭上双眼，一切重来……" % player_data.char_name)
	Global.player_data = null
	Global.player_gu_list = []
	Global.inventory = []
	Global.yuan_stone = 0
	Global.faction_reputation = {"古月山寨": 0, "百家寨": 0, "铁家": 0, "商队": 10, "长生天": 0, "散修": 0, "沙民": 0, "西漠商路": 10, "天庭": 0}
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
	Global.main_story_flags = {"bone_mountain_cleared": false, "wangting_unlocked": false, "met_black_loulan": false, "blood_lake_cleared": false, "iron_blood_arrived": false, "wangting_cleared": false, "heiloulan_trial_passed": false, "heiloulan_recruited": false, "west_desert_unlocked": false, "qianyuanshu_wished": false, "heavenly_watcher_seen": false, "feng_jiuge_met": false, "heaven_marked": false, "opposing_heaven": false, "ascended_to_immortal": false, "heavenly_court_triggered": false, "conscripted_to_heaven": false, "heavenly_court_defeated": false}
	Global.companions = []
	Global.active_companion = null
	Global.world_events = []
	Global.rensu_zhuan_pages = []
	Global.faction_data = {}
	Global.faction_built = false
	Global.pending_battle_reward = ""
	Global.central_unlocked = false
	Global.east_unlocked = false
	Global.diplomacy_relations.clear()
	Global.active_alliances.clear()
	Global.active_wars.clear()
	Global.grotto_initialized = false
	Global.grotto_area_mu = 10
	Global.grotto_spirit_energy = 0
	Global.bounty_active = false
	Global.bounty_level = 0
	Global.forced_missions.clear()
	Global.custom_enemy_data = {}
	Global.diplomacy_battle_pending = {}
	if Global.diplomacy_mgr:
		Global.diplomacy_mgr.init_diplomacy()
	if Global.grotto_mgr:
		Global.grotto_mgr.deserialize({})
	if Global.bounty_mgr:
		Global.bounty_mgr.deserialize({})
	await get_tree().create_timer(0.3).timeout
	SceneManager.switch_to_root(SceneManager.SCENE_CHARACTER_CREATE)

func _on_save_pressed():
	_refresh_save_slots()
	$SaveLoadPanel.visible = true

func _on_load_pressed():
	_refresh_save_slots()
	$SaveLoadPanel.visible = true

func _on_close_save_pressed():
	$SaveLoadPanel.visible = false

func _on_save_slot(slot: int):
	if save_manager.save_game(slot):
		_add_log("游戏已保存到存档%d。" % (slot + 1))
		_refresh_save_slots()
	else:
		_add_log("保存失败！")

func _on_load_slot(slot: int):
	if not FileAccess.file_exists("user://save_game_%d.json" % slot):
		_add_log("存档%d为空。" % (slot + 1))
		return
	if save_manager.load_game(slot):
		player_data = Global.player_data
		_add_log("存档%d读取成功！" % (slot + 1))
		$SaveLoadPanel.visible = false
		_refresh_ui()
	else:
		_add_log("存档读取失败！")

func _refresh_save_slots():
	for i in range(3):
		var slot = i + 1
		var summary = save_manager.get_save_summary(i)
		$SaveLoadPanel/SlotContainer.get_node("Slot%d" % slot).get_node("Slot%dLabel" % slot).text = "存档%d：%s" % [slot, summary]

func _check_world_events():
	var new_event = Global.check_world_event()
	if new_event:
		_add_log("【世界事件】%s！%s" % [new_event["name"], new_event["desc"]])
	_refresh_world_event_ui()

func _refresh_world_event_ui():
	if Global.world_events.size() > 0:
		var event = Global.world_events[0]
		$WorldEventLabel.text = "【%s】%s（剩余%d天）" % [event["name"], event["desc"], event["remaining_days"]]
		$WorldEventLabel.visible = true
	else:
		$WorldEventLabel.visible = false

func _on_rensu_zhuan_pressed():
	_refresh_rz_panel()
	$RensuZhuanPanel.visible = true

func _on_close_rz_pressed():
	$RensuZhuanPanel.visible = false

func _refresh_rz_panel():
	var collected = Global.rensu_zhuan_pages.size()
	$RensuZhuanPanel/RZProgressLabel.text = "收集进度：%d/9页" % collected

	var hint = Global.get_next_page_hint()
	$RensuZhuanPanel/RZHintLabel.text = "线索：" + hint

	var bonus = Global.get_collection_bonus()
	var bonus_text = "当前增益："
	if bonus.has("yuan_regen"):
		bonus_text += " 真元恢复+20%"
	if bonus.has("breakthrough_success"):
		bonus_text += " 突破成功率+10%"
	if bonus.has("all_damage"):
		bonus_text += " 伤害+15% - " + bonus.get("desc", "")
	if bonus.size() == 0:
		bonus_text = "集齐3/6/9页解锁增益"
	$RensuZhuanPanel/RZBonusLabel.text = bonus_text

	var list = $RensuZhuanPanel/RZPageList
	for child in list.get_children():
		child.queue_free()
	for page in Global.ALL_PAGES:
		var label = Label.new()
		var found = page in Global.rensu_zhuan_pages
		if found:
			label.text = "  ✓ " + page
			label.self_modulate = Color(0.2, 0.9, 0.2, 1)
		else:
			label.text = "  ✗ " + page
			label.self_modulate = Color(0.5, 0.5, 0.5, 1)
		list.add_child(label)

func _update_guidance():
	var guidance = ""
	if not Global.main_story_flags.get("bone_mountain_cleared", false) and not Global.bone_mountain_cleared:
		guidance = "传闻白骨山有灰骨才子的传承，不妨去探索地图西北方看看。"
	elif not Global.main_story_flags.get("blood_lake_cleared", false):
		guidance = "铁家的追查似乎指向山寨地下……需先触发铁家追查事件（第25天后）。"
	elif not Global.main_story_flags.get("wangting_cleared", false):
		if "北原" in Global.unlocked_regions:
			guidance = "前往北原王庭福地，巨阳仙尊的传承等着你。"
		else:
			guidance = "继续修炼，晋升二转后可解锁北原区域。"
	elif not Global.main_story_flags.get("heiloulan_recruited", false) and "北原" in Global.unlocked_regions:
		guidance = "北原王庭之主黑楼兰正在招募高手，去北原探索或许能遇到她。"
	elif player_data.rank < 3:
		guidance = "继续修炼，争取早日突破三转。"
		if _has_breakthrough_gu():
			guidance += "（背包中有人兽葬生蛊，可助你强行突破）"
	elif player_data.rank < 5:
		guidance = "三转之上还有更高境界。推光膜、积势气，方能踏入更高层次。"
	else:
		guidance = "五转之上即为仙人之境。集齐人祖传九页、洞悉真相，方能打破宿命。"

	if $GuidancePanel.has_node("GuidanceText"):
		$GuidancePanel/GuidanceText.text = guidance


func _refresh_ui():
	name_label.text = player_data.char_name
	yuan_label.text = "真元：%d/%d" % [player_data.current_yuan, player_data.max_yuan]

	var apt = player_data.get_aptitude_name()
	var aff = player_data.affinity if player_data.affinity else "无"
	var body = player_data.special_body if player_data.special_body else "无"
	rank_label.text = "境界：%s · %s | 资质：%s" % [player_data.get_rank_name(), player_data.get_yuan_color(), apt]
	var aff_text = aff
	if player_data.affinity != "":
		aff_text = "%s · %s Lv.%d" % [player_data.affinity, player_data.get_affinity_level_name(), player_data.affinity_level + 1]
	lifespan_label.text = "寿元：%d年（不可恢复）| 流派：%s | 绝体：%s" % [player_data.current_lifespan, aff_text, body]

	breakthrough_bar.max_value = player_data.total_films_needed
	breakthrough_bar.value = player_data.films_pushed
	breakthrough_label.text = "光膜进度：%d/%d层  消耗：%d元石/次  %d元石（突破）" % [
		player_data.films_pushed, player_data.total_films_needed,
		5, player_data.breakthrough_cost
	]
	breakthrough_btn.disabled = not player_data.can_rank_up()

	_update_guidance()

func _add_log(text: String):
	log_label.append_text(text + "\n")

func _create_ai_status_indicator():
	ai_status_label = Label.new()
	ai_status_label.name = "AIStatusLabel"
	ai_status_label.text = AIService.get_status_text()
	ai_status_label.add_theme_color_override("font_color", AIService.get_status_color())
	ai_status_label.add_theme_font_size_override("font_size", 11)
	ai_status_label.position = Vector2(8, 8)
	add_child(ai_status_label)
	ai_status_label.gui_input.connect(_on_ai_status_clicked)

func _on_ai_connection_changed(_connected: bool):
	if ai_status_label:
		ai_status_label.text = AIService.get_status_text()
		ai_status_label.add_theme_color_override("font_color", AIService.get_status_color())

func _on_ai_status_changed(status_text: String, status_color: Color):
	if ai_status_label:
		ai_status_label.text = status_text
		ai_status_label.add_theme_color_override("font_color", status_color)

func _on_ai_status_clicked(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		ai_settings_panel.visible = not ai_settings_panel.visible

func _create_ai_settings_panel():
	ai_settings_panel = Control.new()
	ai_settings_panel.name = "AISettingsPanel"
	ai_settings_panel.visible = false
	add_child(ai_settings_panel)

	var bg = ColorRect.new()
	bg.name = "AISettingsBg"
	bg.color = Color(0.05, 0.05, 0.08, 0.95)
	bg.size = Vector2(440, 520)
	bg.anchor_left = 0.5; bg.anchor_top = 0.5
	bg.offset_left = -220; bg.offset_top = -260
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ai_settings_panel.add_child(bg)

	var scroll = ScrollContainer.new()
	scroll.size = Vector2(420, 500)
	scroll.position = Vector2(10, 10)
	bg.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size = Vector2(400, 0)
	vbox.add_theme_constant_override("separation", 5)
	scroll.add_child(vbox)

	var title = Label.new()
	title.text = "AI 设置"
	title.add_theme_color_override("font_color", Color(0.9, 0.7, 0.2, 1))
	title.add_theme_font_size_override("font_size", 16)
	vbox.add_child(title)

	# ==== Section: Backend ====
	var section1 = _make_section_label("── 后端选择 ──")
	vbox.add_child(section1)

	var backend_row = HBoxContainer.new()
	var backend_label = Label.new()
	backend_label.text = "AI后端："
	backend_label.custom_minimum_size = Vector2(100, 0)
	backend_row.add_child(backend_label)
	var backend_opt = OptionButton.new()
	backend_opt.name = "BackendSelector"
	for p in AIService.get_available_providers():
		backend_opt.add_item(p["name"])
	backend_opt.selected = 0  # local_llama
	backend_opt.item_selected.connect(func(idx):
		var providers = AIService.get_available_providers()
		if idx < providers.size():
			var pid = providers[idx]["id"]
			AIService.set_active_provider(pid)
			_refresh_api_key_visibility()
			_on_ai_connection_changed(AIService.is_connected))
	backend_row.add_child(backend_opt)
	vbox.add_child(backend_row)

	# ==== Section: API Config ====
	var section2 = _make_section_label("── API 配置 ──")
	vbox.add_child(section2)

	var api_base_row = HBoxContainer.new()
	var api_base_label = Label.new()
	api_base_label.text = "Base URL："
	api_base_label.custom_minimum_size = Vector2(100, 0)
	api_base_row.add_child(api_base_label)
	var api_base_input = LineEdit.new()
	api_base_input.name = "ApiBaseInput"
	api_base_input.placeholder_text = "https://api.openai.com/v1/chat/completions"
	api_base_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	api_base_input.text_changed.connect(func(t):
		if AIService.active_provider:
			AIService.active_provider.base_url = t)
	api_base_row.add_child(api_base_input)
	vbox.add_child(api_base_row)

	var api_key_row = HBoxContainer.new()
	var api_key_label = Label.new()
	api_key_label.text = "API Key："
	api_key_label.custom_minimum_size = Vector2(100, 0)
	api_key_row.add_child(api_key_label)
	var api_key_input = LineEdit.new()
	api_key_input.name = "ApiKeyInput"
	api_key_input.secret = true
	api_key_input.placeholder_text = "sk-..."
	api_key_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	api_key_input.text_changed.connect(func(t):
		if AIService.active_provider:
			AIService.active_provider.api_key = t
		AIConfig.save_api_key(AIService.active_provider_id, t))
	api_key_row.add_child(api_key_input)
	vbox.add_child(api_key_row)

	var model_row = HBoxContainer.new()
	var model_label = Label.new()
	model_label.text = "模型名："
	model_label.custom_minimum_size = Vector2(100, 0)
	model_row.add_child(model_label)
	var model_input = LineEdit.new()
	model_input.name = "ModelInput"
	model_input.placeholder_text = "gpt-4o-mini"
	model_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	model_input.text_changed.connect(func(t):
		if AIService.active_provider:
			AIService.active_provider.model_name = t
		AIService.model_name = t)
	model_row.add_child(model_input)
	vbox.add_child(model_row)

	# Load saved key on provider switch
	var _refresh_api_key_visibility = func():
		var is_local = AIService.active_provider_id in ["local_llama", "ollama", "fallback"]
		api_base_input.editable = not is_local
		api_key_input.editable = not is_local
		if not is_local:
			var saved_key = AIConfig.load_api_key(AIService.active_provider_id)
			if saved_key != "":
				api_key_input.text = saved_key
			else:
				api_key_input.text = ""
		else:
			api_key_input.text = ""
	_refresh_api_key_visibility.call()

	# ==== Section: AI Features ====
	var section3 = _make_section_label("── 功能开关 ──")
	vbox.add_child(section3)

	var ai_enable_row = _make_toggle_row("启用AI对话", Global.ai_enabled, func(v):
		Global.ai_enabled = v
		if v: AIService.force_enable_ai()
		else: AIService.force_disable_ai())
	vbox.add_child(ai_enable_row)

	var ai_encounter_row = _make_toggle_row("启用AI奇遇", Global.ai_encounters_enabled, func(v): Global.ai_encounters_enabled = v)
	vbox.add_child(ai_encounter_row)

	var ai_battle_row = _make_toggle_row("启用战斗AI演出", Global.ai_battle_flavor_enabled, func(v): Global.ai_battle_flavor_enabled = v)
	vbox.add_child(ai_battle_row)

	var ai_affinity_row = _make_toggle_row("流派倾向注入", Global.ai_affinity_inject, func(v): Global.ai_affinity_inject = v)
	vbox.add_child(ai_affinity_row)

	var speed_row = HBoxContainer.new()
	var speed_label = Label.new()
	speed_label.text = "AI响应速度："
	speed_label.custom_minimum_size = Vector2(100, 0)
	speed_row.add_child(speed_label)
	var speed_opt = OptionButton.new()
	speed_opt.add_item("快速"); speed_opt.add_item("标准"); speed_opt.add_item("创意")
	speed_opt.selected = {"fast": 0, "standard": 1, "creative": 2}.get(Global.ai_speed_mode, 1)
	speed_opt.item_selected.connect(func(idx): Global.ai_speed_mode = ["fast", "standard", "creative"][idx])
	speed_row.add_child(speed_opt)
	vbox.add_child(speed_row)

	# ==== Section: Memory ====
	var section4 = _make_section_label("── 记忆系统 ──")
	vbox.add_child(section4)

	var mem_enable_row = _make_toggle_row("启用记忆注入", AIMemory.memory_injection_enabled, func(v): AIMemory.memory_injection_enabled = v)
	vbox.add_child(mem_enable_row)

	var mem_count_row = HBoxContainer.new()
	var mem_count_label = Label.new()
	mem_count_label.text = "注入记忆数："
	mem_count_label.custom_minimum_size = Vector2(100, 0)
	mem_count_row.add_child(mem_count_label)
	var mem_count_slider = HSlider.new()
	mem_count_slider.min_value = 1; mem_count_slider.max_value = 10
	mem_count_slider.step = 1; mem_count_slider.value = AIMemory.max_injection_count
	mem_count_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mem_count_slider.value_changed.connect(func(v): AIMemory.max_injection_count = int(v))
	mem_count_row.add_child(mem_count_slider)
	var mem_count_val = Label.new()
	mem_count_val.text = str(AIMemory.max_injection_count)
	mem_count_val.custom_minimum_size = Vector2(24, 0)
	mem_count_slider.value_changed.connect(func(v): mem_count_val.text = str(int(v)))
	mem_count_row.add_child(mem_count_val)
	vbox.add_child(mem_count_row)

	var mem_compress_row = HBoxContainer.new()
	var mem_compress_label = Label.new()
	mem_compress_label.text = "压缩间隔(天)："
	mem_compress_label.custom_minimum_size = Vector2(100, 0)
	mem_compress_row.add_child(mem_compress_label)
	var mem_compress_input = LineEdit.new()
	mem_compress_input.text = str(AIMemory.compression_interval_days)
	mem_compress_input.custom_minimum_size = Vector2(50, 0)
	mem_compress_input.text_changed.connect(func(t): AIMemory.compression_interval_days = int(t) if t.is_valid_int() else 5)
	mem_compress_row.add_child(mem_compress_input)
	vbox.add_child(mem_compress_row)

	# Memory stats
	var mem_stats_label = Label.new()
	mem_stats_label.name = "MemStatsLabel"
	mem_stats_label.text = "当前记忆：%d 条" % AIMemory.get_total_memory_count()
	mem_stats_label.add_theme_font_size_override("font_size", 11)
	mem_stats_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 1))
	vbox.add_child(mem_stats_label)

	# ==== Section: Status ====
	var section5 = _make_section_label("── 状态 ──")
	vbox.add_child(section5)

	var status_row = HBoxContainer.new()
	var status_icon = ColorRect.new()
	status_icon.name = "StatusIcon"
	status_icon.color = AIService.get_status_color()
	status_icon.custom_minimum_size = Vector2(14, 14)
	status_row.add_child(status_icon)
	var status_text = Label.new()
	status_text.name = "StatusText"
	status_text.text = AIService.get_status_text()
	status_row.add_child(status_text)
	vbox.add_child(status_row)

	# ==== Section: Buttons ====
	var btn_row1 = HBoxContainer.new()
	var test_btn = Button.new()
	test_btn.text = "测试连接"
	test_btn.custom_minimum_size = Vector2(100, 28)
	test_btn.pressed.connect(func():
		status_text.text = "测试中..."
		var start_time = Time.get_ticks_msec()
		if AIService.active_provider:
			AIService.active_provider.chat([{"role": "user", "content": "你好"}], func(result, ok, _ctx):
				var elapsed = Time.get_ticks_msec() - start_time
				if ok and result != "":
					status_text.text = "连接正常（%dms）" % elapsed
					status_icon.color = Color.GREEN
				else:
					status_text.text = "连接失败，检查服务是否启动"
					status_icon.color = Color.RED
			, {"max_tokens": 20})
		)
	btn_row1.add_child(test_btn)

	var clear_btn = Button.new()
	clear_btn.text = "清除AI记忆"
	clear_btn.custom_minimum_size = Vector2(100, 28)
	clear_btn.pressed.connect(func():
		var confirm_dialog = ConfirmationDialog.new()
		confirm_dialog.title = "确认"
		confirm_dialog.dialog_text = "确定要清除所有 AI 记忆吗？\n这将清空对话缓存、记忆库和奇遇日志。"
		confirm_dialog.confirmed.connect(func():
			AICache.clear_cache()
			AIMemory.clear_all()
			Global.dialogue_history_store.clear()
			Global.clear_encounter_log()
			status_text.text = "记忆已清除"
			mem_stats_label.text = "当前记忆：0 条"
			await get_tree().create_timer(1.5).timeout
			status_text.text = AIService.get_status_text()
		)
		add_child(confirm_dialog)
		confirm_dialog.popup_centered()
	)
	btn_row1.add_child(clear_btn)
	vbox.add_child(btn_row1)

	var btn_row2 = HBoxContainer.new()
	var restart_btn = Button.new()
	restart_btn.text = "重启本地AI服务"
	restart_btn.self_modulate = Color(0.9, 0.6, 0.2, 1)
	restart_btn.pressed.connect(func():
		status_text.text = "正在重启AI服务..."
		status_icon.color = Color(0.9, 0.8, 0.2, 1)
		LLMClient.restart_server()
		await get_tree().create_timer(2.0).timeout
		AIService.try_reconnect()
		await get_tree().create_timer(1.0).timeout
		status_text.text = AIService.get_status_text()
		status_icon.color = AIService.get_status_color()
	)
	btn_row2.add_child(restart_btn)

	var close_btn = Button.new()
	close_btn.text = "关闭面板"
	close_btn.custom_minimum_size = Vector2(80, 28)
	close_btn.pressed.connect(func(): ai_settings_panel.visible = false)
	btn_row2.add_child(close_btn)
	vbox.add_child(btn_row2)

	var force_off_btn = Button.new()
	force_off_btn.text = "强制关闭AI（纯固定文本模式）"
	force_off_btn.self_modulate = Color(1, 0.3, 0.3, 1)
	force_off_btn.pressed.connect(func():
		Global.ai_enabled = false
		Global.ai_encounters_enabled = false
		Global.ai_battle_flavor_enabled = false
		AIService.force_disable_ai()
		_on_ai_connection_changed(false))
	vbox.add_child(force_off_btn)

func _make_section_label(text: String) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.6, 1))
	label.add_theme_font_size_override("font_size", 11)
	return label

func _make_toggle_row(label_text: String, default_val: bool, on_toggle: Callable) -> HBoxContainer:
	var row = HBoxContainer.new()
	var label = Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(150, 0)
	row.add_child(label)
	var checkbox = CheckBox.new()
	checkbox.button_pressed = default_val
	checkbox.toggled.connect(on_toggle)
	row.add_child(checkbox)
	return row


# ============================================================
# 势力建设系统 UI
# ============================================================
var faction_btn: Button
var faction_panel: Control

func _create_faction_button():
	faction_btn = Button.new()
	faction_btn.text = "势力建设"
	faction_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	faction_btn.custom_minimum_size = Vector2(120, 30)
	faction_btn.pressed.connect(_on_faction_pressed)
	$ActionList.add_child(faction_btn)

func _on_faction_pressed():
	if faction_panel and faction_panel.visible:
		faction_panel.visible = false
		return
	_show_faction_panel()

func _show_faction_panel():
	if faction_panel == null:
		_create_faction_panel()
	faction_panel.visible = true
	_refresh_faction_panel()

func _create_faction_panel():
	faction_panel = Control.new()
	faction_panel.layout_mode = 1
	faction_panel.anchors_preset = Control.PRESET_CENTER
	faction_panel.offset_left = -280
	faction_panel.offset_top = -200
	faction_panel.offset_right = 280
	faction_panel.offset_bottom = 200
	faction_panel.z_index = 100

	var bg = ColorRect.new()
	bg.layout_mode = 1
	bg.anchors_preset = Control.PRESET_FULL_RECT
	bg.color = Color(0.05, 0.05, 0.08, 0.95)
	faction_panel.add_child(bg)

	var title = Label.new()
	title.text = "势力建设"
	title.layout_mode = 0
	title.position = Vector2(20, 10)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.8, 0.2, 1))
	faction_panel.add_child(title)

	var close_btn = Button.new()
	close_btn.text = "X"
	close_btn.layout_mode = 0
	close_btn.position = Vector2(520, 10)
	close_btn.size = Vector2(30, 30)
	close_btn.pressed.connect(func(): faction_panel.visible = false)
	faction_panel.add_child(close_btn)

	# Content label
	var content = Label.new()
	content.name = "FactionContent"
	content.layout_mode = 0
	content.position = Vector2(20, 50)
	content.size = Vector2(520, 280)
	content.add_theme_font_size_override("font_size", 14)
	faction_panel.add_child(content)

	# Action buttons container
	var btn_container = HBoxContainer.new()
	btn_container.name = "FactionBtnContainer"
	btn_container.layout_mode = 0
	btn_container.position = Vector2(20, 340)
	btn_container.add_theme_constant_override("separation", 10)
	faction_panel.add_child(btn_container)

	add_child(faction_panel)
	faction_panel.visible = false

func _refresh_faction_panel():
	var content = faction_panel.get_node("FactionContent") as Label
	var btn_container = faction_panel.get_node("FactionBtnContainer") as HBoxContainer
	for child in btn_container.get_children():
		child.queue_free()

	if not Global.faction_built:
		content.text = "势力建设系统

"
		content.text += "当玩家达到【四转】且任意区域声望达到【崇敬(60+)】，
"
		content.text += "可在洞府中创建属于自己的势力。

"
		content.text += "创建后可以：
"
		content.text += "  建造各类建筑，获得被动加成
"
		content.text += "  招募散修成员，壮大势力
"
		content.text += "  每日自动产出资源
"
		content.text += "  触发势力事件，获得奖励

"

		# Check unlock condition
		var can_create = false
		if Global.player_data and Global.player_data.rank >= 4:
			for rep in Global.faction_reputation.values():
				if rep >= 60:
					can_create = true
					break
		if can_create:
			var create_btn = Button.new()
			create_btn.text = "创建势力"
			create_btn.pressed.connect(_on_create_faction)
			btn_container.add_child(create_btn)
		else:
			content.text += "【未满足条件】需要四转 + 任一区域声望60+"
	else:
		var summary = Global.faction_mgr.get_buildings_summary() if Global.faction_mgr else ""
		content.text = summary.replace("
", "
")
		content.text += "
建造进度："
		for bid in FactionManager.BUILDINGS:
			var prog = Global.faction_mgr.get_build_progress(bid) if Global.faction_mgr else ""
			content.text += "
  " + FactionManager.BUILDINGS[bid]["name"] + "：" + prog

		# Building buttons
		for bid in FactionManager.BUILDINGS:
			var bld = FactionManager.BUILDINGS[bid]
			if Global.faction_mgr.can_build(bid):
				var btn = Button.new()
				var cost_text = " ".join(bld["cost"].keys().map(func(k): return k + "x" + str(bld["cost"][k])))
				btn.text = "建" + bld["name"] + "(" + cost_text + ")"
				btn.pressed.connect(func(): _on_build(bid))
				btn_container.add_child(btn)

func _on_create_faction():
	# Simple dialog - name the faction
	var region = Global.current_region
	var name = Global.player_data.char_name + "的势力"
	if Global.faction_mgr and Global.faction_mgr.init_faction(name, region):
		_add_log("【势力建设】" + name + "在" + region + "正式成立！")
		_refresh_faction_panel()

func _on_build(building_id: String):
	if Global.faction_mgr and Global.faction_mgr.start_build(building_id):
		var bld = FactionManager.BUILDINGS[building_id]
		_add_log("【势力】开始建造" + bld["name"] + "，预计" + str(bld["build_days"]) + "天完成。")
		_refresh_faction_panel()
var fragment_btn: Button = null
var fragment_panel: Control = null

func _create_fragment_button():
	fragment_btn = Button.new()
	fragment_btn.text = "仙蛊残方"
	fragment_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fragment_btn.custom_minimum_size = Vector2(120, 30)
	fragment_btn.pressed.connect(_on_fragment_pressed)
	$ActionList.add_child(fragment_btn)

func _on_fragment_pressed():
	if fragment_panel and fragment_panel.visible:
		fragment_panel.visible = false
		return
	_show_fragment_panel()

func _show_fragment_panel():
	if fragment_panel == null:
		_create_fragment_panel()
	fragment_panel.visible = true
	_refresh_fragment_panel()

func _create_fragment_panel():
	fragment_panel = Control.new()
	fragment_panel.layout_mode = 1
	fragment_panel.anchors_preset = Control.PRESET_CENTER
	fragment_panel.offset_left = -280
	fragment_panel.offset_top = -200
	fragment_panel.offset_right = 280
	fragment_panel.offset_bottom = 200
	fragment_panel.z_index = 100

	var bg = ColorRect.new()
	bg.layout_mode = 1
	bg.anchors_preset = Control.PRESET_FULL_RECT
	bg.color = Color(0.05, 0.05, 0.08, 0.95)
	fragment_panel.add_child(bg)

	var title = Label.new()
	title.text = "仙蛊残方"
	title.layout_mode = 0
	title.position = Vector2(20, 10)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1, 0.6, 0.1, 1))
	fragment_panel.add_child(title)

	var close_btn = Button.new()
	close_btn.text = "X"
	close_btn.layout_mode = 0
	close_btn.position = Vector2(520, 10)
	close_btn.size = Vector2(30, 30)
	close_btn.pressed.connect(func(): fragment_panel.visible = false)
	fragment_panel.add_child(close_btn)

	var content = Label.new()
	content.name = "FragmentContent"
	content.layout_mode = 0
	content.position = Vector2(20, 50)
	content.size = Vector2(520, 280)
	content.add_theme_font_size_override("font_size", 14)
	fragment_panel.add_child(content)

	var btn_container = HBoxContainer.new()
	btn_container.name = "FragmentBtnContainer"
	btn_container.layout_mode = 0
	btn_container.position = Vector2(20, 340)
	btn_container.add_theme_constant_override("separation", 10)
	fragment_panel.add_child(btn_container)

	add_child(fragment_panel)
	fragment_panel.visible = false

func _refresh_fragment_panel():
	var content = fragment_panel.get_node("FragmentContent") as Label
	var btn_container = fragment_panel.get_node("FragmentBtnContainer") as HBoxContainer
	for child in btn_container.get_children():
		child.queue_free()

	if not Global.immortal_frag_mgr:
		content.text = "系统未初始化"
		return

	content.text = Global.immortal_frag_mgr.get_summary()
	content.text += "
"

	# Craft buttons for each recipe
	for rid in ImmortalFragmentSystem.FRAGMENT_RECIPES:
		var recipe = ImmortalFragmentSystem.FRAGMENT_RECIPES[rid]
		if Global.immortal_frag_mgr.can_craft(rid):
			var btn = Button.new()
			var rate = Global.immortal_frag_mgr.get_craft_success_rate(rid)
			btn.text = "炼制「%s」（%.0f%%）" % [recipe["name"], rate * 100]
			btn.pressed.connect(func(): _on_craft_fragment(rid))
			btn_container.add_child(btn)

func _on_craft_fragment(recipe_id: String):
	if not Global.immortal_frag_mgr:
		return
	var result = Global.immortal_frag_mgr.craft_immortal_gu(recipe_id)
	_add_log(result["message"])
	_refresh_fragment_panel()

