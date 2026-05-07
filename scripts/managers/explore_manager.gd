extends Control
class_name ExploreManager

@onready var event_log = $EventLog
@onready var step_label = $StepLabel
@onready var yuan_label = $PlayerStatusBar/YuanLabel
@onready var lifespan_label = $PlayerStatusBar/LifespanLabel
@onready var region_label = $RegionLabel
@onready var choice_container = $EventChoiceContainer
@onready var choice_btn1 = $EventChoiceContainer/ChoiceBtn1
@onready var choice_btn2 = $EventChoiceContainer/ChoiceBtn2
@onready var choice_btn3 = $EventChoiceContainer/ChoiceBtn3

var max_steps: int = 10
var current_steps: int = 10
var player: CharacterData
var pending_event: Dictionary = {}

# AI 对话系统
var dialogue_panel: Control
var dialogue_log: RichTextLabel
var dialogue_input: LineEdit
var dialogue_npc_label: Label
var dialogue_reply_btns: Array = []
var dialogue_active: bool = false
var dialogue_npc_id: String = ""
var dialogue_history: Array = []

# AI encounter system
const ENCOUNTER_TYPES = [
	"受伤蛊师求助",
	"野生蛊虫出现",
	"天象异常",
	"古修遗物发现",
	"劫修拦路",
	"商队残骸",
	"罕见灵药生长",
	"妖兽踪迹",
]

const OPTION_HINTS = {
	"受伤蛊师求助": ["（可能获得好感）", "（可能遭遇埋伏）", "（绕开，无事发生）"],
	"野生蛊虫出现": ["（尝试收服）", "（击杀取材料）", "（悄悄离开）"],
	"天象异常": ["（吸收天象之力）", "（寻找避难点）", "（趁机收集灵材）"],
	"古修遗物发现": ["（仔细探查）", "（直接取走）", "（可能有诈）"],
	"劫修拦路": ["（迎战）", "（交元石保命）", "（设法脱身）"],
	"商队残骸": ["（搜寻幸存者）", "（搜刮残存货物）", "（查探原因）"],
	"罕见灵药生长": ["（小心采摘）", "（寻找守护兽）", "（放弃）"],
	"妖兽踪迹": ["（追踪妖兽）", "（设陷阱）", "（避开）"],
}
	var dialogue_round: int = 0
	var thinking_label: Label
	var _dialogue_streaming: bool = false
var _pending_encounter_type: String = ""
var _typewriter_tween: Tween
var _typewriter_target: String = ""
var _typewriter_index: int = 0
var _typewriter_label: RichTextLabel

var south_nodes = {
	"青茅山": "home",
	"野狼巢穴": "battle",
	"古月山寨": "rest",
	"商队营地": "shop",
	"迷雾山谷": "random",
	"白骨山入口": "dungeon",
	"山寨地下": "blood_lake",
}

var north_nodes = {
	"王庭福地入口": "dungeon_wangting",
	"落魄谷外围": "random",
	"北原商队": "shop",
	"雪狼原": "battle",
	"太丘边缘": "random",
	"返回南疆": "return_south",
}

var west_nodes = {
	"沙井绿洲": "rest_west",
	"千愿树": "dungeon_qianyuanshu",
	"青鬼沙漠边缘": "battle_west",
	"西漠商路": "shop_west",
	"黑风暴遗迹": "random_west",
	"返回北原": "return_north",
}
var central_nodes = {
	"悬枫崖": "rest_central",
	"十大古派集市": "shop_central",
	"古修洞府遗迹": "dungeon_immortal",
	"中洲商路": "trade_central",
	"镇守关卡": "battle_central",
}

var east_nodes = {
	"气泡海": "random_east",
	"海市福地": "shop_east",
	"珊瑚窟": "dungeon_east",
	"气海": "battle_east",
	"碎岛暗礁": "rest_east",
}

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
		Global.player_data = player

	if Global.explore_steps >= 0:
		current_steps = Global.explore_steps
	else:
		current_steps = max_steps
		Global.enemy_kill_count = {}
		_add_log("踏入南疆大地，前方路途凶险。")
		_check_main_story()

	$RegionTabs$RegionTabs/SouthTab.pressed.connect(func(): _on_region_changed("南疆"))
	$RegionTabs$RegionTabs/NorthTab.pressed.connect(func(): _on_region_changed("北原"))
	$RegionTabs$RegionTabs/WestTab.pressed.connect(func(): _on_region_changed("西漠"))
	if $RegionTabs.has_node("CentralTab"):
		$RegionTabs$RegionTabs/CentralTab.pressed.connect(func(): _on_region_changed("中洲"))
	else:
		_create_region_tab("CentralTab", "中洲")
	if $RegionTabs.has_node("EastTab"):
		$RegionTabs$RegionTabs/EastTab.pressed.connect(func(): _on_region_changed("东海"))
	else:
		_create_region_tab("EastTab", "东海")

	$BackBtn.pressed.connect(_on_back_pressed)

	_create_dialogue_panel()

	_load_region_nodes(Global.current_region)
	_refresh_region_ui()
	_refresh_ui()

	func _process(_delta: float):
		if thinking_label and LLMClient.is_busy:
			var elapsed = LLMClient.get_response_elapsed()
			if elapsed > 3.0:
				thinking_label.text = "对方正在斟酌措辞..."
			elif elapsed > 1.0:
				thinking_label.text = "思考中..."
			else:
				thinking_label.text = ""
		elif thinking_label and not LLMClient.is_busy:
			thinking_label.text = ""

func _load_region_nodes(region: String):
	_clear_map_nodes()
	var nodes = {}
	if region == "南疆":
		nodes = south_nodes
	elif region == "北原":
		nodes = north_nodes
	elif region == "中洲":
		nodes = central_nodes
	elif region == "东海":
		nodes = east_nodes
	var positions = _get_node_positions(region)
	for node_name in nodes:
		if node_name == "山寨地下" and not Global.main_story_flags.get("iron_blood_arrived", false):
			continue
		_create_map_button(node_name, nodes[node_name], positions.get(node_name, []))
	func _get_node_positions(region: String) -> Dictionary:
		if region == "南疆":
			return {
				"青茅山": [230, 140, 330, 180],
				"野狼巢穴": [40, 30, 140, 70],
				"古月山寨": [420, 30, 520, 70],
				"商队营地": [420, 270, 520, 310],
				"迷雾山谷": [40, 270, 140, 310],
				"白骨山入口": [195, 30, 325, 70],
				"山寨地下": [395, 220, 525, 260],
			}
		elif region == "北原":
			return {
				"王庭福地入口": [180, 20, 340, 60],
				"落魄谷外围": [40, 100, 140, 140],
				"北原商队": [420, 100, 520, 140],
				"雪狼原": [40, 20, 140, 60],
				"太丘边缘": [420, 20, 520, 60],
				"返回南疆": [40, 270, 140, 310],
			}
		elif region == "西漠":
			return {
				"沙井绿洲": [420, 20, 520, 60],
				"千愿树": [180, 20, 340, 60],
				"青鬼沙漠边缘": [40, 20, 140, 60],
				"西漠商路": [40, 150, 140, 190],
				"黑风暴遗迹": [420, 150, 520, 190],
				"返回北原": [40, 270, 140, 310],
			}
		elif region == "中洲":
			return {
				"悬枫崖": [230, 140, 330, 180],
				"十大古派集市": [420, 20, 520, 60],
				"古修洞府遗迹": [180, 20, 340, 60],
				"中洲商路": [40, 150, 140, 190],
				"镇守关卡": [40, 20, 140, 60],
			}
		else:
			return {
				"气泡海": [40, 20, 140, 60],
				"海市福地": [420, 20, 520, 60],
				"珊瑚窟": [180, 20, 340, 60],
				"气海": [420, 150, 520, 190],
				"碎岛暗礁": [40, 150, 140, 190],
			}


func _clear_map_nodes():
	for child in $MapContainer.get_children():
		child.queue_free()

func _create_map_button(node_name: String, node_type: String, pos: Array):
	if pos.size() < 4:
		return
	var btn = Button.new()
	btn.text = node_name
	btn.layout_mode = 0
	btn.offset_left = pos[0]
	btn.offset_top = pos[1]
	btn.offset_right = pos[2]
	btn.offset_bottom = pos[3]
	match node_type:
		"battle":
			btn.self_modulate = Color(1, 0.2, 0.2, 1)
		"rest", "home":
			btn.self_modulate = Color(0.2, 0.8, 0.2, 1)
		"shop":
			btn.self_modulate = Color(0.9, 0.9, 0.2, 1)
		"random":
			btn.self_modulate = Color(0.7, 0.3, 0.9, 1)
		"dungeon", "dungeon_wangting":
			btn.self_modulate = Color(0.7, 0.15, 0.15, 1)
		"blood_lake":
			btn.self_modulate = Color(0.6, 0.05, 0.05, 1)
		"return_south":
			btn.self_modulate = Color(0.3, 0.5, 1, 1)
		"return_north":
			btn.self_modulate = Color(0.3, 0.5, 1, 1)
		"rest_west":
			btn.self_modulate = Color(0.2, 0.8, 0.2, 1)
		"battle_west":
			btn.self_modulate = Color(1, 0.2, 0.2, 1)
		"shop_west":
			btn.self_modulate = Color(0.9, 0.9, 0.2, 1)
		"random_west":
			btn.self_modulate = Color(0.7, 0.3, 0.9, 1)
		"dungeon_qianyuanshu":
			btn.self_modulate = Color(1, 0.8, 0.2, 1)
		"rest_central":
			btn.self_modulate = Color(0.2, 0.8, 0.2, 1)
		"shop_central":
			btn.self_modulate = Color(0.9, 0.9, 0.2, 1)
		"dungeon_immortal":
			btn.self_modulate = Color(0.9, 0.8, 0.2, 1)
		"trade_central":
			btn.self_modulate = Color(0.4, 0.7, 1, 1)
		"battle_central":
			btn.self_modulate = Color(1, 0.15, 0.15, 1)
		"random_east":
			btn.self_modulate = Color(0.2, 0.5, 1, 1)
		"shop_east":
			btn.self_modulate = Color(0.2, 0.7, 0.9, 1)
		"dungeon_east":
			btn.self_modulate = Color(0.1, 0.6, 0.8, 1)
		"battle_east":
			btn.self_modulate = Color(0.3, 0.4, 1, 1)
		"rest_east":
			btn.self_modulate = Color(0.2, 0.8, 0.4, 1)
	btn.name = "Node_%s" % node_name.replace(" ", "_")
	btn.pressed.connect(func(): _travel_to(node_name, node_type))
	$MapContainer.add_child(btn)

func _on_region_changed(region: String):
	if region not in Global.unlocked_regions:
		return
	if region == Global.current_region:
		return
	Global.current_region = region
	_load_region_nodes(region)
	_add_log("进入%s大地。" % region)
	if region == "西漠" and not Global.main_story_flags.get("west_desert_first_entry", false):
		Global.main_story_flags["west_desert_first_entry"] = true
		_add_log("——")
		_add_log("商队首领回头望了你一眼，掀开骆驼背上的幔帐：")
		_add_log("\"前面就是西漠了。这里没有南疆的青山绿水，也没有北原的雪域冰原——只有无尽的黄沙和藏在沙下的机缘。\"")
		_add_log("你放眼望去，天地间一片金黄。界壁在身后缓缓合拢，新的旅途开始了。")
		_add_log("——")
	_refresh_region_ui()

func _check_main_story():
	if not Global.main_story_flags["bone_mountain_cleared"] and Global.bone_mountain_cleared:
		Global.main_story_flags["bone_mountain_cleared"] = true
	if Global.main_story_flags["bone_mountain_cleared"] and not Global.main_story_flags["wangting_unlocked"]:
		if Global.player_data and Global.player_data.rank >= 2:
			_add_log("【主线】北原王庭福地传来异动，巨阳仙尊的传承或将现世。")
			Global.unlock_region("北原")
			Global.main_story_flags["wangting_unlocked"] = true
			_refresh_region_ui()
	if not Global.main_story_flags.get("iron_blood_arrived", false):
		if Global.world_day >= 25 and Global.player_data and Global.player_data.rank >= 2:
			_add_log("【铁家追查】铁血冷父女来到青茅山追查贾金生失踪案。山寨地下隐隐传来血的气息……")
			Global.main_story_flags["iron_blood_arrived"] = true
			Global.meet_npc("铁血冷")
			Global.meet_npc("铁若男")
			_add_log("山寨地下的入口已被发现——慎入。")
			_load_region_nodes(Global.current_region)
	if not Global.main_story_flags.get("heiloulan_recruited", false):
		if Global.current_region == "北原" and Global.world_day >= 30 and not Global.main_story_flags.get("met_black_loulan", false):
			_add_log("【传闻】北原牧民在议论王庭福地的异动，据说黑楼兰大人正在招募高手……")

	# 西漠解锁：三转 + 王庭福地通关
	if Global.main_story_flags.get("wangting_cleared", false) and not Global.main_story_flags.get("west_desert_unlocked", false):
		if Global.player_data and Global.player_data.rank >= 3:
			_add_log("【主线】王庭福地的传承揭示了跨界通道——西漠的大门即将开启。")
			Global.unlock_region("西漠")
			Global.main_story_flags["west_desert_unlocked"] = true
			_refresh_region_ui()
	# 中洲/东海解锁：五转 + 千愿树许愿
	if Global.main_story_flags.get("qianyuanshu_wished", false) and not Global.main_story_flags.get("central_unlocked", false):
		if Global.player_data and Global.player_data.rank >= 5:
			_add_log("【主线】千愿树的力量震动了界壁——中洲与东海的大门同时开启了！")
			Global.unlock_region("中洲")
			Global.unlock_region("东海")
			Global.main_story_flags["central_unlocked"] = true
			_refresh_region_ui()
	# Step 30: 天庭执法队触发
	if HeavenlyCourtEvent.check_trigger():
		_trigger_heavenly_court_event()
		return

func _trigger_heavenly_court_event():
	var event_data = HeavenlyCourtEvent.get_event_data()
	_add_log(event_data["dialogue_intro"])
	_add_log(event_data["branch_prompt"])
	var options = event_data["choices"]
	pending_event = {
		"text": event_data["branch_prompt"],
		"options": [
			{"text": options[0]["text"], "result": "heaven_surrender_step30", "desc": options[0].get("desc", "")},
			{"text": options[1]["text"], "result": "heaven_resist_step30", "desc": options[1].get("desc", "")},
		],
		"waves": event_data["waves"],
		"rewards": event_data["rewards"],
	}
	_show_event_buttons(pending_event)

func _start_heavenly_court_battle():
	var waves = pending_event.get("waves", [])
	var rewards = pending_event.get("rewards", [])
	if waves.is_empty():
		return
	Global.player_data = player
	Global.explore_steps = current_steps
	SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player, "multi_wave": true, "waves": waves, "rewards": rewards})

func _refresh_region_ui():
	$RegionTabs/SouthTab.disabled = (Global.current_region == "南疆")
	$RegionTabs/SouthTab.self_modulate = Color(0.2, 1, 0.2, 1) if Global.current_region == "南疆" else Color(0.5, 0.5, 0.5, 1)
	if "北原" in Global.unlocked_regions:
		$RegionTabs/NorthTab.text = "北原"
		$RegionTabs/NorthTab.disabled = false
		$RegionTabs/NorthTab.self_modulate = Color(0.2, 0.5, 1, 1) if Global.current_region == "北原" else Color(0.7, 0.7, 0.7, 1)
	else:
		$RegionTabs/NorthTab.text = "北原（未解锁）"
		$RegionTabs/NorthTab.disabled = true
		$RegionTabs/NorthTab.self_modulate = Color(0.5, 0.5, 0.5, 1)
	if "西漠" in Global.unlocked_regions:
		$RegionTabs/WestTab.text = "西漠"
		$RegionTabs/WestTab.disabled = false
		$RegionTabs/WestTab.self_modulate = Color(1, 0.8, 0.2, 1) if Global.current_region == "西漠" else Color(0.7, 0.7, 0.7, 1)
	else:
		$RegionTabs/WestTab.text = "西漠（未解锁）"
		$RegionTabs/WestTab.disabled = true
		$RegionTabs/WestTab.self_modulate = Color(0.5, 0.5, 0.5, 1)
		if "西漠" in Global.unlocked_regions:
		$RegionTabs/WestTab.text = "西漠"
		$RegionTabs/WestTab.disabled = false
		$RegionTabs/WestTab.self_modulate = Color(1, 0.8, 0.2, 1) if Global.current_region == "西漠" else Color(0.7, 0.7, 0.7, 1)
	else:
		$RegionTabs/WestTab.text = "西漠（未解锁）"
		$RegionTabs/WestTab.disabled = true
		$RegionTabs/WestTab.self_modulate = Color(0.5, 0.5, 0.5, 1)
	if "中洲" in Global.unlocked_regions:
		$RegionTabs/CentralTab.text = "中洲"
		$RegionTabs/CentralTab.disabled = false
		$RegionTabs/CentralTab.self_modulate = Color(0.9, 0.8, 0.2, 1) if Global.current_region == "中洲" else Color(0.7, 0.7, 0.7, 1)
	else:
		$RegionTabs/CentralTab.text = "中洲（未解锁）"
		$RegionTabs/CentralTab.disabled = true
		$RegionTabs/CentralTab.self_modulate = Color(0.5, 0.5, 0.5, 1)
	if "东海" in Global.unlocked_regions:
		$RegionTabs/EastTab.text = "东海"
		$RegionTabs/EastTab.disabled = false
		$RegionTabs/EastTab.self_modulate = Color(0.2, 0.6, 1, 1) if Global.current_region == "东海" else Color(0.7, 0.7, 0.7, 1)
	else:
		$RegionTabs/EastTab.text = "东海（未解锁）"
		$RegionTabs/EastTab.disabled = true
		$RegionTabs/EastTab.self_modulate = Color(0.5, 0.5, 0.5, 1)
	region_label.text = "%s" % Global.current_region
func _travel_to(location_name: String, location_type: String):
	if current_steps <= 0:
		_add_log("体力耗尽，无法继续探索。")
		return

	current_steps -= 1
	Global.advance_time(1)
	_add_log("【%s】" % Global.world_day_text)
	_add_log("前往 %s……" % location_name)

	# 沙暴处理：西漠沙暴天气消耗额外步数
	var sandstorm_active = false
	for event in Global.world_events:
		if event["effect"] == "sandstorm" and Global.current_region == "西漠":
			sandstorm_active = true
			current_steps -= 1
			_add_log("沙暴肆虐，前进格外艰难。")
			break

	_check_main_story()

	# 西漠伙伴评论
	if Global.current_region == "西漠":
		_try_companion_desert_comment()
	if Global.ai_encounters_enabled and AIService.is_ai_available():
		var ai_event_chance = 0.2
		for event in Global.world_events:
			if event["effect"] == "explore_battle_rate_up":
				ai_event_chance += 0.05
			elif event["effect"] == "yuan_regen_up":
				ai_event_chance += 0.03
		var rz_bonus = Global.get_collection_bonus()
		if rz_bonus.has("yuan_regen"):
			ai_event_chance += 0.03
		if randf() < ai_event_chance:
			_try_ai_encounter()
			if pending_event.size() > 0:
				return

	if randf() < 0.3:
		_trigger_random_event()
		if pending_event.size() > 0:
			return

	var encounter_rate = 0.15
	for event in Global.world_events:
		if event["effect"] == "explore_battle_rate_up":
			encounter_rate *= 2
			break
	if randf() < encounter_rate and location_type != "battle":
		Global.current_enemy = _get_random_enemy()
		_add_log("途中遭遇%s！" % Global.current_enemy)
		await get_tree().create_timer(1.0).timeout
		Global.player_data = player
		Global.explore_steps = current_steps
		SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
		return

	match location_type:
		"battle":
			_add_log("前方有野兽出没……")
			Global.current_enemy = _get_random_enemy()
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
		"rest":
			var rep = Global.faction_reputation.get("古月山寨", 0)
			if rep >= 50:
				_show_shanzhai_menu("premium")
			elif rep >= 0:
				_show_shanzhai_menu("normal")
			else:
				_show_shanzhai_menu("hostile")
		"shop":
			_add_log("进入商队营地……")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_SHOP, {"player_data": player})
		"random":
			_trigger_random_event()
		"home":
			_on_back_pressed()
			return
		"dungeon":
			_add_log("踏入白骨山，阴森的气息扑面而来……")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BONE_MOUNTAIN, {"player_data": player})
		"dungeon_wangting":
			_add_log("王庭福地的古老大门在眼前徐徐打开……")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_WANGTING, {"player_data": player})
		"blood_lake":
			_add_log("你推开隐藏的石板，一条幽深的阶梯通向地下……")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BLOOD_LAKE, {"player_data": player})
		"return_south":
			Global.current_region = "南疆"
			_load_region_nodes("南疆")
			_refresh_region_ui()
			_add_log("回到南疆大地。")
		"return_north":
			Global.current_region = "北原"
			_load_region_nodes("北原")
			_refresh_region_ui()
			_add_log("从西漠商路穿越界壁，回到北原大地。")
		"rest_central":
			_add_log("悬枫崖——天庭的外围，站在崖顶可远眺监天塔。")
			_add_log("你在崖边打坐休整，恢复了25真元和30气血。")
			player.restore_yuan(25)
			player.restore_health(30)
			if Global.main_story_flags.get("heavenly_watcher_seen", false) == false:
				_add_log("突然，你感到天空中有一道目光注视着你——来自监天塔的方向。")
				Global.main_story_flags["heavenly_watcher_seen"] = true
				AIMemory.add_event_memory("world", "在悬枫崖被天庭监察使关注", 4.0)
		"shop_central":
			_add_log("十大古派集市——中洲最大的坊市。")
			_add_log("九转仙蛊的传说、仙蛊碎片的叫卖、五转蛊师的傲然踱步——这是凡界的顶峰。")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_SHOP, {"player_data": player, "region": "中洲"})
		"dungeon_immortal":
			_add_log("古修洞府——一位历史蛊仙的洞府遗迹，残念犹存……")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			_travel_to_immortal_ruins()
		"trade_central":
			_add_log("中洲商路——连接十大古派的贸易要道。")
			_add_log("这里进行的是大宗交易，动辄数千元石。你饶有兴致地观察着。")
			if randf() < 0.3:
				_add_log("一位商人认出你的身份，赠送了一份见面礼。")
				Global.yuan_stone += 20
				_add_log("获得元石x20。")
		"battle_central":
			_add_log("镇守关卡——守卫中洲核心区域的蛊仙傀儡拦住了去路！")
			_add_log("它虽已陨落千年，残躯中的战斗本能仍然恐怖。")
			Global.current_enemy = "仙蛊傀儡"
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
		"random_east":
			_add_log("气泡海——无数气泡从海底升起，每一个都包裹着未知……")
			_trigger_random_event()
		"shop_east":
			_add_log("海市福地——仅次于中洲十大古派集市的海底坊市。")
			_add_log("珊瑚与珍珠装饰的店铺在海流中轻轻摇晃。")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_SHOP, {"player_data": player, "region": "东海"})
		"dungeon_east":
			_add_log("珊瑚窟——海水幽深，上古水兽的咆哮在洞中回荡……")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			_travel_to_coral_cave()
		"battle_east":
			_add_log("气海——东海险地，气海老祖的历史留影在此徘徊。")
			_add_log("一道苍老的声音传来：'想挑战老夫？拿出真本事来！'")
			Global.current_enemy = "气海老祖留影"
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
		"rest_east":
			_add_log("碎岛暗礁——散修聚集的隐蔽岛屿，海风习习。")
			_add_log("在这里休整，恢复了20真元和25气血。")
			player.restore_yuan(20)
			player.restore_health(25)
			if randf() < 0.25:
				var seafolk = ["东海散修", "海民药师", "珊瑚猎手"]
				var picked = seafolk[randi() % seafolk.size()]
				_add_log(picked + "对你的旅途感到好奇，愿意加入你的队伍。")
				if Global.faction_mgr and Global.faction_built:
					Global.faction_data["members"].append(picked)
		"return_west":
			Global.current_region = "西漠"
			_load_region_nodes("西漠")
			_refresh_region_ui()
			_add_log("从东海返回西漠大地。")
		"rest_west":
			_add_log("沙井绿洲——西漠最大的水源汇聚之地，椰枣树遮天蔽日。")
			_add_log("你在绿洲边休整，沙民为你奉上清凉的泉水。恢复了20真元和25气血。")
			player.restore_yuan(20)
			player.restore_health(25)
			if Global.faction_reputation.get("沙民", 0) >= 30:
				_add_log("沙民认出了你这位朋友，额外赠送了一份沙晶。")
				var sand_crystal_item = ItemData.new()
					sand_crystal_item.item_name = "沙晶"
					sand_crystal_item.item_type = "material"
					sand_crystal_item.quantity = 1
					sand_crystal_item.description = "西漠沙井绿洲的特产晶石"
					Global.add_item(sand_crystal_item)
				_add_log("获得沙晶 x1。")
		"battle_west":
			_add_log("青鬼沙漠的边缘地带——沙虫的巢穴散落在起伏的沙丘之间……")
			Global.current_enemy = _get_random_enemy()
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
		"shop_west":
			_add_log("西漠商路上，来自各绿洲的驼队在此交汇……")
			await get_tree().create_timer(1.0).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_SHOP, {"player_data": player, "region": "西漠"})
		"random_west":
			_add_log("黑风暴遗迹——风沙中若隐若现的古城残垣……")
			_trigger_random_event()
		"dungeon_qianyuanshu":
			_travel_to_qianyuanshu()

	_refresh_ui()

func _show_shanzhai_menu(tier: String):
	match tier:
		"premium":
			_add_log("山寨家老热情迎接：'%s大人，请随意使用山寨设施。'" % player.char_name)
			_add_log("休整片刻，恢复了25真元和30气血。")
			player.restore_yuan(25)
			player.restore_health(30)
			var item = ItemData.new()
			item.item_name = "月兰花瓣"
			item.item_type = "consumable"
			item.quantity = 3
			item.description = "山寨的谢礼"
			Global.add_item(item)
			_add_log("获得月兰花瓣 ×3。")
		"normal":
			_add_log("回到熟悉的古月山寨，家老们表面上客气，眼神却带着审视。")
			_add_log("休整片刻，恢复了15真元。")
			player.restore_yuan(15)
		"hostile":
			_add_log("守卫冷眼相视，不允许你久留。")
			_add_log("只休息了片刻，仅恢复5真元。")
			player.restore_yuan(5)

func _get_random_enemy() -> String:
	var enemies = ["电狼", "劫修"]
	var gy_rep = Global.faction_reputation.get("古月山寨", 0)
	var cs_rep = Global.faction_reputation.get("长生天", 0)
	if gy_rep <= -30:
		enemies.append("正道追兵")
	if cs_rep <= -30:
		enemies.append("魔道灭口者")
	if Global.current_region == "北原":
		enemies += ["雪狼", "北原劫修"]
	if Global.current_region == "西漠":
		enemies += ["沙虫", "沙匪"]
	if Global.current_region == "中洲":
		enemies = ["仙蛊傀儡", "古修残念", "正道巡查使"]
	if Global.current_region == "东海":
		enemies = ["气海老祖留影", "海兽", "深海妖藤"]
	var picked = enemies[randi() % enemies.size()]
	# 重复战斗保护：击败3次以上概率降低50%
	if Global.enemy_kill_count.get(picked, 0) >= 3 and randf() < 0.5:
		picked = enemies[randi() % enemies.size()]
	return picked

# ============================================================
# 事件系统 — 按类型分类
# ============================================================

func _get_base_events() -> Array:
	return [
		{
			"text": "路边草丛传来微弱的呻吟——一名受伤的蛊师倒在血泊中。",
			"type": "moral",
			"options": [
				{"text": "上前救治", "result": "heal_him",
				 "desc": "你消耗5真元为他止血。他感激涕零，将祖传的元石碎片赠与你。",
				 "rep": {"古月山寨": 10}},
				{"text": "搜刮财物", "result": "loot_him",
				 "desc": "你趁他昏迷搜遍全身，获得8枚元石。他因失血过多而死。",
				 "rep": {"散修": 10}},
				{"text": "视而不见", "result": "ignore",
				 "desc": "你面无表情地走过。在这弱肉强食的世界，善心是奢侈品。"},
			]
		},
		{
			"text": "前方传来打斗声——三名古月山寨的学员正被电狼围攻。",
			"type": "moral",
			"options": [
				{"text": "出手相助", "result": "help",
				 "desc": "催动蛊虫击退电狼。学员们感激不尽，古月山寨对你另眼相看。",
				 "rep": {"古月山寨": 15}},
				{"text": "等他们两败俱伤", "result": "wait",
				 "desc": "躲在一旁静静观看。学员一人重伤，电狼奄奄一息。你捡走电狼尸体换了元石。",
				 "rep": {"散修": 5}},
			]
		},
		{
			"text": "一个蒙面人拦住去路，低声问：'兄弟，有兴趣做笔交易吗？'",
			"type": "moral",
			"options": [
				{"text": "听听看", "result": "listen",
				 "desc": "他展示了一批偷来的蛊虫，价格仅市价一半。你买下后意识到——这是赃物。",
				 "rep": {"散修": 10}, "gain_yuan": -20, "gain_gu": "随机蛊虫"},
				{"text": "拒绝并报警", "result": "report",
				 "desc": "你通知古月山寨的家老。蒙面人被抓，你获得表彰。",
				 "rep": {"古月山寨": 10}, "gain_yuan": 15},
			]
		},
		{
			"text": "路旁发现一株即将枯萎的月兰花。",
			"type": "discovery",
			"options": [
				{"text": "浇灌真元", "result": "water",
				 "desc": "你灌注5点真元，月兰花重新绽放。采集到月兰花瓣×5。",
				 "rep": {"古月山寨": 5}, "gain_item": "月兰花瓣", "gain_qty": 5, "cost_yuan": 5},
				{"text": "强行采摘", "result": "force",
				 "desc": "月兰花彻底枯萎，你只拿到残破的花瓣×1。"},
			]
		},
		{
			"text": "一个浑身是血的魔道蛊师拖着重伤的身体求你收留。",
			"type": "moral",
			"options": [
				{"text": "收留他", "result": "shelter",
				 "desc": "他暂居你的洞府，临走时教了你一招杀招残式。但正道势力得知后对你侧目。",
				 "rep": {"长生天": 20, "古月山寨": -15}},
				{"text": "举报给山寨", "result": "report_him",
				 "desc": "古月山寨派人将他押走，你获得赏金20元石。",
				 "rep": {"古月山寨": 15}, "gain_yuan": 20},
			]
		},
		{
			"text": "一个负伤的蛊师指着西北方：'白骨山……灰骨才子的传承……别让百家抢先……'",
			"type": "lore",
			"options": [
				{"text": "详细询问", "result": "ask",
				 "desc": "他临终前将白骨山的具体方位告诉了你。白骨山入口已在地图上标记。"},
				{"text": "冷漠离开", "result": "ignore",
				 "desc": "你默默走开，那人闭上了眼。"},
			]
		},
	]

func _get_battle_events() -> Array:
	return [
		{
			"text": "草丛中窜出一只饥饿的电狼！獠牙闪着寒光。",
			"type": "battle", "enemy": "电狼",
			"options": [
				{"text": "迎战", "result": "fight", "desc": "你催动蛊虫迎了上去。"},
				{"text": "避开", "result": "skip", "desc": "你绕道而行，电狼没有追来。"},
			]
		},
		{
			"text": "一个魔道蛊师从树后跃出：'把元石交出来！'",
			"type": "battle", "enemy": "劫修",
			"options": [
				{"text": "迎战", "result": "fight", "desc": "想劫我？找死！"},
				{"text": "交5枚元石了事", "result": "pay", "desc": "你扔下元石转身就走。", "gain_yuan": -5},
				{"text": "逃跑", "result": "flee", "desc": "你全力逃遁，侥幸脱身。", "cost_hp": 5},
			]
		},
		{
			"text": "地面突然塌陷，你掉进了一个地坑。几只石甲虫围了过来。",
			"type": "battle", "enemy": "石甲虫",
			"options": [
				{"text": "迎战", "result": "fight", "desc": "石甲虫的壳很硬，但并非不可战胜。"},
				{"text": "爬出坑逃走", "result": "flee", "desc": "你拼命爬出地坑，狼狈逃离。", "cost_hp": 8},
			]
		},
	]

func _get_trade_events() -> Array:
	return [
		{
			"text": "一个行脚商人向你兜售：'刚到的月兰花瓣，只要8元石一份。'",
			"type": "trade",
			"options": [
				{"text": "购买一份", "result": "buy",
				 "desc": "成交。月兰花瓣×3。", "gain_item": "月兰花瓣", "gain_qty": 3, "gain_yuan": -8},
				{"text": "太贵了，不买", "result": "pass",
				 "desc": "行脚商人叹了口气，继续赶路。"},
			]
		},
		{
			"text": "一个落魄蛊师想用酒虫换你的5枚元石。酒虫能加速真元恢复。",
			"type": "trade",
			"options": [
				{"text": "交易", "result": "buy",
				 "desc": "你获得一只酒虫。虽然品相一般，但胜在实用。",
				 "gain_gu": "酒虫", "gain_yuan": -5},
				{"text": "拒绝", "result": "pass",
				 "desc": "落魄蛊师失望地离开了。"},
			]
		},
		{
			"text": "路边躺着一具蛊师的尸体，身上尚有值钱之物。",
			"type": "loot",
			"options": [
				{"text": "搜刮", "result": "loot",
				 "desc": "你搜出一袋元石和几颗丹药。获得元石×15。",
				 "rep": {"散修": -5}, "gain_yuan": 15},
				{"text": "安葬", "result": "bury",
				 "desc": "你将他简单安葬。此举被人看在眼里。",
				 "rep": {"古月山寨": 5}},
			]
		},
	]

func _get_discovery_events() -> Array:
	return [
		{
			"text": "你在溪边发现一块发光的石头。",
			"type": "discovery",
			"options": [
				{"text": "仔细观察", "result": "collect",
				 "desc": "一块月石碎片！可用于炼制月光蛊。",
				 "gain_item": "月石碎片", "gain_qty": 1},
			]
		},
		{
			"text": "一株古树下散落着几片奇特的叶子，散发着微弱的灵气。",
			"type": "discovery",
			"options": [
				{"text": "拾取", "result": "collect",
				 "desc": "古树叶——罕见的炼丹材料。",
				 "gain_item": "古树叶", "gain_qty": 2},
			]
		},
		{
			"text": "岩壁上刻着模糊的字迹——似乎又是《人祖传》的残页！",
			"type": "rensu_zhuan",
			"options": [
				{"text": "仔细阅读", "result": "read_page",
				 "desc": "", "gain_page_hint": true},
				{"text": "匆匆赶路", "result": "ignore",
				 "desc": "你没有停留，但心中隐隐觉得错过了什么。"},
			]
		},
		{
			"text": "枯树下散落着几张发黄的纸页，被风雨侵蚀得几乎看不清字迹。",
			"type": "rensu_zhuan",
			"options": [
				{"text": "小心拾起", "result": "read_page",
				 "desc": "", "gain_page_hint": true},
				{"text": "不屑一顾", "result": "ignore",
				 "desc": "废纸而已，你将它们踢到一旁。"},
			]
		},
		{
			"text": "一处古老山洞的墙壁上刻着斑驳的壁画——一个人影跋山涉水，成与败在山峦两侧对峙。",
			"type": "rensu_zhuan",
			"options": [
				{"text": "观摩壁画", "result": "read_page",
				 "desc": "", "gain_page_hint": true},
				{"text": "无视离开", "result": "ignore",
				 "desc": "壁画虽古，与你何干。"},
			]
		},
	]

func _get_npc_events() -> Array:
	var events = []
	# 白凝冰招募事件
	if not Global.has_companion("白凝冰") and not Global.main_story_flags.get("bai_ningbing_met", false):
		events.append({
			"text": "一个白发少女拦住去路，周身弥漫着冰冷的雾气。'你……不怕我的寒气？'",
			"type": "npc",
			"options": [
				{"text": "表示不在意", "result": "bai_meet",
				 "desc": "她微微一愣，冰蓝色的眸子闪过一丝意外。'有意思……我叫白凝冰。'",
				 "rep": {"散修": 5}},
				{"text": "保持距离", "result": "ignore",
				 "desc": "你谨慎地后退一步。她冷哼一声，拂袖而去。"},
				{"text": "自由交谈", "result": "ai_talk", "desc": "你决定多了解一下这个白发少女。", "npc_id": "白凝冰"},
			]
		})
	elif not Global.has_companion("白凝冰") and Global.main_story_flags.get("bai_ningbing_met", false):
		events.append({
			"text": "白凝冰再次出现在你面前，寒气比上次更加凛冽。'我观察你很久了……你和其他人不一样。'",
			"type": "npc",
			"options": [
				{"text": "邀请同行", "result": "bai_recruit",
				 "desc": "她沉默片刻，轻轻点头。白凝冰加入队伍！", "recruit": "白凝冰"},
				{"text": "婉言拒绝", "result": "ignore",
				 "desc": "她的眼神黯淡了一瞬，转身消失在风雪中。"},
				{"text": "自由交谈", "result": "ai_talk", "desc": "深入了解白凝冰。", "npc_id": "白凝冰"},
			]
		})

	# 铁若男遭遇事件
	if Global.main_story_flags.get("iron_blood_arrived", false) and not Global.main_story_flags.get("tie_ruonan_met", false):
		events.append({
			"text": "一个英气勃发的少女拦住去路，手持铁尺：'停下！铁家办案——你可见过一个形迹可疑的蛊师？'",
			"type": "npc",
			"options": [
				{"text": "配合调查", "result": "help_tie",
				 "desc": "你详细描述了山寨地下的异常。铁若男若有所思。",
				 "rep": {"铁家": 15}},
				{"text": "拒绝回答", "result": "ignore",
				 "desc": "铁若男冷哼一声：'妨碍公务，下次就没这么客气了。'",
				 "rep": {"铁家": -10}},
				{"text": "自由交谈", "result": "ai_talk", "desc": "多了解一下铁家的调查。", "npc_id": "铁若男"},
			]
		})

	# 黑楼兰三段招募链
	if Global.current_region == "北原" and not Global.main_story_flags.get("heiloulan_recruited", false):
		if not Global.main_story_flags.get("met_black_loulan", false) and Global.world_day >= 30:
			events.append({
				"text": "一个身材魁梧的身影挡在前方，虽然穿着男装，但五官精致得过分。'你就是最近在南疆闹出动静的那个散修？'",
				"type": "npc",
				"options": [
					{"text": "阁下是？", "result": "heiloulan_meet",
					 "desc": "'黑楼兰。'她简短地报上名字，目光如鹰隼般锐利。'王庭福地的事，你听说了吧。'",
					 "rep": {"散修": 5}},
					{"text": "不关你的事", "result": "ignore",
					 "desc": "她冷笑一声：'好胆量。希望你的实力配得上这份狂妄。'转身离去。"},
					{"text": "自由交谈", "result": "ai_talk", "desc": "你想说什么？", "npc_id": "黑楼兰"},
				]
			})
		elif Global.main_story_flags.get("met_black_loulan", false) and not Global.main_story_flags.get("heiloulan_trial_passed", false):
			events.append({
				"text": "黑楼兰抱臂而立：'王庭福地危机四伏。我黑楼兰只与强者同行——证明你的实力给我看。'",
				"type": "npc",
				"options": [
					{"text": "接受考验", "result": "heiloulan_trial",
					 "desc": "黑楼兰大笑：'好！若能胜我，便与你同闯王庭！'", "heiloulan_trial": true},
					{"text": "时机未到", "result": "ignore",
					 "desc": "'哼。'她眼中闪过一丝失望。"},
					{"text": "自由交谈", "result": "ai_talk", "desc": "你想了解什么？", "npc_id": "黑楼兰"},
				]
			})
		elif Global.main_story_flags.get("heiloulan_trial_passed", false):
			events.append({
				"text": "黑楼兰大笑着拍你的肩膀：'你果然没有让我失望！王庭福地——我们并肩闯一闯！'",
				"type": "npc",
				"options": [
					{"text": "欢迎加入", "result": "heiloulan_join",
					 "desc": "黑楼兰正式加入队伍！大力真武体的恐怖力量将成为你的支柱。",
					 "recruit": "黑楼兰"},
					{"text": "自由交谈", "result": "ai_talk", "desc": "你有什么打算？", "npc_id": "黑楼兰"},
				]
			})

	return events

func _get_affinity_events() -> Array:
	var events = []
	if player.affinity == "力道":
		events.append({
			"text": "一块千斤巨石挡住了去路，石面光滑如镜，似乎暗藏玄机。",
			"type": "affinity",
			"options": [
				{"text": "力道：四臂发力", "result": "force_push",
				 "desc": "你运转力道，双臂肌肉隆起，硬生生将巨石推开！后面露出一条秘道。",
				 "gain_yuan": 10, "gain_item": "元石碎片", "gain_qty": 3},
				{"text": "绕路", "result": "ignore",
				 "desc": "你绕了一大圈，多花了半个时辰。"},
			]
		})
	if player.affinity == "奴道":
		events.append({
			"text": "一群野狼正在围攻一只受伤的鹿，狼群中有一只格外强壮的头狼。",
			"type": "affinity",
			"options": [
				{"text": "奴道：驯服头狼", "result": "tame_wolf",
				 "desc": "你催动奴道蛊虫，头狼挣扎片刻后俯首称臣。它留下几枚元石后离去。",
				 "gain_yuan": 12},
				{"text": "驱散狼群", "result": "ignore",
				 "desc": "你发出巨大声响，狼群受惊四散。"},
			]
		})
	if player.affinity == "炎道":
		events.append({
			"text": "前方道路被一片毒瘴笼罩，雾气中似有火星闪烁。",
			"type": "affinity",
			"options": [
				{"text": "炎道：真火焚瘴", "result": "burn_miasma",
				 "desc": "你凝出一团烈火投入瘴气，火焰遇瘴即燃，瞬间将毒雾烧尽。获得元石×10。",
					"gain_yuan": 10},
				{"text": "等待瘴气散去", "result": "ignore",
				 "desc": "你等了许久，瘴气才渐渐消散。"},
			]
		})
	if player.affinity == "魂道":
		events.append({
			"text": "一座古墓前，游魂在月光下徘徊，其中一缕魂体格外凝实。",
			"type": "affinity",
			"options": [
				{"text": "魂道：吞噬残魂", "result": "soul_devour",
				 "desc": "你运转魂道蛊虫，将残魂中的魂力吸收。修为微微增进。",
				 "gain_yuan": 15},
				{"text": "避开不祥之地", "result": "ignore",
				 "desc": "你绕道而行，不想沾染魂道的因果。"},
			]
		})
	if player.affinity == "智道":
		events.append({
			"text": "一座古老的石碑上刻着残缺的阵法，似乎与星象有关。",
			"type": "affinity",
			"options": [
				{"text": "智道：推演残阵", "result": "deduce",
				 "desc": "你凝神推演，万星飞萤在脑中闪烁。残缺的阵法被你补全！获得元石×15。",
					"gain_yuan": 15},
				{"text": "太复杂了", "result": "ignore",
				 "desc": "你摇摇头，阵法之学非你所长。"},
			]
		})
	if player.affinity == "剑道":
		events.append({
			"text": "山壁上有一道深深的剑痕，虽历经百年，剑意犹存。",
			"type": "affinity",
			"options": [
				{"text": "剑道：感悟剑意", "result": "sword_insight",
				 "desc": "你以剑心感悟这道剑痕中的残留意念。对剑道的理解又深了一层！",
					"gain_affinity_exp": 5.0},
				{"text": "不过一道旧痕", "result": "ignore",
				 "desc": "你瞥了一眼便移开目光。"},
			]
		})
	return events

func _get_region_events() -> Array:
	var events = []
	if Global.current_region == "北原":
		events.append({
			"text": "暴风雪突然袭来！天地间白茫茫一片，分不清方向。",
			"type": "region",
			"options": [
				{"text": "硬着头皮前行", "result": "push_through",
				 "desc": "你在暴风雪中挣扎前行，体力消耗巨大。损失5点气血。",
					"cost_hp": 5},
				{"text": "寻找避风处", "result": "shelter",
				 "desc": "你找到一个冰洞躲避。虽然浪费了时间，但毫发无伤。"},
			]
		})
		events.append({
			"text": "一群北原牧民正在举行祭祀，篝火旁堆满了贡品。",
			"type": "region",
			"options": [
				{"text": "参与祭祀", "result": "join_ritual",
				 "desc": "你恭敬地参与祭祀。牧民们递给你一碗马奶酒和几枚元石。",
					"rep": {"长生天": 5}, "gain_yuan": 8},
				{"text": "偷取贡品", "result": "steal",
				 "desc": "你趁牧民不注意偷了几枚元石，但被发现了。",
					"rep": {"长生天": -15}, "gain_yuan": 15},
			]
		})
	if Global.current_region == "南疆":
		events.append({
			"text": "山道上散落着几块元石碎片，似乎是商队遗落的。",
			"type": "region",
			"options": [
				{"text": "拾取", "result": "collect",
				 "desc": "你弯腰拾起元石碎片。获得元石×5。",
					"gain_yuan": 5},
				{"text": "置之不理", "result": "ignore",
				 "desc": "几块碎片而已，不值得弯腰。"},
			]
		})
	if Global.current_region == "西漠":
		events.append({
			"text": "灼热的沙风裹挟着粗粝的沙粒打在脸上生疼，前方的沙丘上空无一人。",
			"type": "region",
			"options": [
				{"text": "继续前行", "result": "push_through",
				 "desc": "你顶着风沙前进，体力消耗巨大。损失5点气血。",
				 "cost_hp": 5},
				{"text": "寻找岩洞躲避", "result": "shelter",
				 "desc": "你找到一处岩洞躲避风沙，毫发无伤。"},
			]
		})
		events.append({
			"text": "远处传来驼铃声——一队沙民商人正沿着古老的商路缓慢前行。",
			"type": "region",
			"options": [
				{"text": "上前交易", "result": "trade_sand",
				 "desc": "沙民商人的货物与南疆大不相同，你换得几块沙晶。",
				 "rep": {"西漠商路": 5}, "gain_item": "沙晶", "gain_qty": 2},
				{"text": "询问西漠传闻", "result": "ask_sand",
				 "desc": "商人讲述黑风暴遗迹的传说——那里埋藏着远古蛊方。",
				 "rep": {"沙民": 5}},
			]
		})
		events.append({
			"text": "一株干枯的胡杨树下，几片金色的叶子在烈日下闪闪发光。",
			"type": "region",
			"options": [
				{"text": "小心采摘", "result": "collect",
				 "desc": "这是千愿叶！据传可短暂提升气运。",
				 "gain_item": "千愿叶", "gain_qty": 1},
				{"text": "留给后人", "result": "ignore",
				 "desc": "你没有采摘——宝物当留待有缘人。"},
			]
		})
	if Global.current_region == "中洲":
		events.append({
			"text": "一位身穿古铜色长袍的蛊仙弟子拦住去路，拱手道：'道友，可否与你论道一番？'",
			"type": "region",
			"options": [
				{"text": "欣然应允", "result": "debate_accept",
				 "desc": "一番论道后，你获益匪浅。获得元石x15。",
				 "gain_yuan": 15, "gain_affinity_exp": 5.0},
				{"text": "婉拒", "result": "ignore",
				 "desc": "弟子面露失望之色，行礼后离去。"},
			]
		})
		events.append({
			"text": "路边立着一块古碑，上面刻着仙蛊炼制的残缺记载。",
			"type": "region",
			"options": [
				{"text": "仔细抄录", "result": "immortal_fragment_clue",
				 "desc": "你拓印下碑文——这竟是一张仙蛊残方的线索！",
				 "gain_immortal_fragment": true},
				{"text": "匆匆赶路", "result": "ignore",
				 "desc": "仙蛊之术离你还远，不必在此浪费时间。"},
			]
		})
		events.append({
			"text": "远处传来钟声——天庭监天塔在落日的余晖中熠熠生辉。",
			"type": "region",
			"options": [
				{"text": "驻足观望", "result": "watch_heaven",
				 "desc": "你隐约感到一股宏大的意志扫过这片大地。",
				 "rep": {"天庭": 5}},
				{"text": "低头赶路", "result": "ignore",
				 "desc": "天庭的事不是你现在应该关心的。"},
			]
		})

		# 凤九歌/天庭招安事件链
		if Global.faction_reputation.get("天庭", 0) >= 10 and not Global.main_story_flags.get("feng_jiuge_met", false):
			events.append({
				"text": "一道清越的歌声自天际飘来——一位身着素衣的女子从云端缓步走下，目光淡然地望着你。她开口道：'吾乃天庭凤九歌。你在中洲的所作所为，监天塔已尽收眼底。'",
				"type": "region",
				"options": [
					{"text": "接受天庭招安", "result": "heaven_surrender",
					 "desc": "凤九歌微微颔首：'明智之选。'一道追踪印记悄然烙印在你的魂魄之上——你获得了进入监天塔的资格，但从此一举一动都在天庭注视之下。",
					 "rep": {"天庭": 30}, "gain_yuan": 300, "heaven_marked": true},
					{"text": "婉拒招安，但表示不敌对", "result": "heaven_neutral",
					 "desc": "凤九歌看了你一眼：'中立之选……但天庭不会忘记你的态度。'",
					 "rep": {"天庭": -5}},
					{"text": "拒绝招安！我自有我的道！", "result": "heaven_oppose",
					 "desc": "凤九歌沉默片刻，眼中闪过一丝复杂的神色：'好自为之吧。'她转身踏云而去，但你知道——对抗天庭的路将无比艰难。",
					 "rep": {"天庭": -30}, "gain_affinity_exp": 15.0},
				]
			})
	if Global.current_region == "东海":
		events.append({
			"text": "海底喷出一股暖流，水中有几块发光的矿石随波逐流。",
			"type": "region",
			"options": [
				{"text": "捞取矿石", "result": "collect_sea_ore",
				 "desc": "海晶石——东海特有的炼器材料。",
				 "gain_item": "海晶石", "gain_qty": 2},
				{"text": "避开暖流", "result": "ignore",
				 "desc": "暖流温度极高，避开为妙。"},
			]
		})
		events.append({
			"text": "一只会说人话的老海龟浮出水面：'年轻人，想知道珊瑚窟的秘密吗？'",
			"type": "region",
			"options": [
				{"text": "洗耳恭听", "result": "listen_turtle",
				 "desc": "老海龟透露了珊瑚窟深处藏着水道仙蛊残方的信息。",
				 "gain_immortal_fragment": true},
				{"text": "不信", "result": "ignore",
				 "desc": "一只海龟会说话已是奇事，至于秘密……还是算了吧。"},
			]
		})
		events.append({
			"text": "海上漂来一只沉船的残骸，木箱在浪花中沉浮。",
			"type": "region",
			"options": [
				{"text": "打捞木箱", "result": "salvage",
				 "desc": "木箱中有一批货物完好无损。获得元石x25。",
				 "gain_yuan": 25},
				{"text": "沉船不祥", "result": "ignore",
				 "desc": "你默念一句避水咒，绕道而行。"},
			]
		})
	return events

func _get_available_events() -> Array:
	var pool = []
	pool += _get_base_events()
	pool += _get_battle_events()
	pool += _get_trade_events()
	pool += _get_discovery_events()
	pool += _get_npc_events()
	if player.affinity != "":
		pool += _get_affinity_events()
	pool += _get_region_events()
	if Global.diplomacy_mgr and Global.diplomacy_mgr.has_pending_event():
		var diplo = Global.diplomacy_mgr.get_pending_event()
		var choices = diplo["choices"]
		var options = []
		for ch_key in choices:
			var ch = choices[ch_key]
			options.append({
				"text": ch["text"],
				"result": "diplomacy_" + diplo["type"],
				"diplomacy_choice": ch_key,
				"diplomacy_type": diplo["type"],
				"faction_id": diplo["faction_id"],
			})
		pool.append({
			"text": diplo["desc"],
			"options": options,
			"type": "diplomacy",
		})
	if Global.active_wars.size() > 0 and randf() < 0.15:
		var war_faction = Global.active_wars[randi() % Global.active_wars.size()]
		var war_data = Global.diplomacy_mgr.simulate_war_encounter(war_faction)
		pool.append({
			"text": war_faction + "的巡逻队发现了你！战斗一触即发。",
			"options": [
				{"text": "迎战", "result": "war_battle", "war_faction": war_faction, "war_data": war_data},
				{"text": "撤退（尝试逃脱）", "result": "flee", "cost_hp": 5},
			],
			"type": "war",
		})
	if Global.bounty_mgr and Global.bounty_active and Global.bounty_mgr.should_spawn_hunter():
		var hunter = Global.bounty_mgr.get_hunter_for_spawn()
		pool.append({
			"text": "一道冷厉的目光锁定了你——" + hunter["battle_text"],
			"options": [
				{"text": "迎战赏金猎人", "result": "bounty_battle", "hunter": hunter},
				{"text": "尝试逃脱", "result": "flee", "cost_hp": 10},
			],
			"type": "bounty",
		})
	return pool

func _get_random_rensu_page() -> String:
	var available = []
	for page in Global.ALL_PAGES:
		if page not in Global.rensu_zhuan_pages:
			available.append(page)
	if available.size() == 0:
		return ""
	return available[randi() % available.size()]

	func _try_ai_encounter():
		var enc_type = ENCOUNTER_TYPES[randi() % ENCOUNTER_TYPES.size()]
		_pending_encounter_type = enc_type
		var affinity_text = ""
		if player.affinity != "" and Global.ai_affinity_inject:
			affinity_text = "（玩家主修" + player.affinity + "道，奇遇可略微偏向此流派）"
		var enc_prompt = """你是蛊世界的叙事者。生成一个简短随机奇遇。
		类型必须是：%s
		规则：
		- 必须符合《蛊真人》世界观，不出现现代科技。
		- 场景在南疆/北原的山林或草原。
		- 3句话以内，包含场景描述。
		- 给出2~3个选项，用[A] [B] [C]开头。
		- 选项应覆盖风险/收益的权衡。
		- 整个回复不超过80字。
		%s
		玩家当前：%d转蛊师，%s流派，声望%d。
		区域：%s。""" % [
			enc_type,
			affinity_text,
			player.rank,
			player.affinity if player.affinity != "" else "无",
			Global.get_average_reputation(),
			Global.current_region
		]
		LLMClient.chat(enc_prompt, "生成一个" + enc_type + "的奇遇场景", _on_ai_encounter_received, "ai_encounter")
func _on_ai_encounter_received(text: String, success: bool, _ctx: String):
	if not success or text.strip_edges() == "":
		return
	var options = _parse_encounter_options(text)
	if options.size() < 2:
		return
	var enc_type = _pending_encounter_type if _pending_encounter_type != "" else "妖兽踪迹"
	options = _augment_options(options, enc_type)
	var bracket_idx = text.find("[A]")
	var desc = text.substr(0, bracket_idx).strip_edges() if bracket_idx != -1 else text
	pending_event = {
		"text": desc,
		"type": "ai_encounter",
		"encounter_type": enc_type,
		"ai_options": options,
		"options": []
	}
	for i in range(options.size()):
		var label = options[i]
		pending_event["options"].append({
			"text": label,
			"result": "ai_encounter_choice",
			"desc": "",
			"choice_index": i
		})
	_show_event_buttons(pending_event)

func _parse_encounter_options(text: String) -> Array:
	var result = []
	var regex = RegEx.new()
	regex.compile("\[([ABC])\]\s*(.+?)(?=\[[ABC]\]|$)")
	var matches = regex.search_all(text)
	for m in matches:
		result.append(m.get_string(2).strip_edges())
	return result

func _augment_options(options: Array, encounter_type: String) -> Array:
	var hints = OPTION_HINTS.get(encounter_type, [])
	for i in range(min(options.size(), hints.size())):
		if hints[i] != "":
			options[i] = options[i] + " " + hints[i]
	return options

func _trigger_random_event():
	var pool = _get_available_events()
	if pool.size() == 0:
		return
	pending_event = pool[randi() % pool.size()]
	_show_event_buttons(pending_event)

func _show_event_buttons(event: Dictionary):
	_add_log(event["text"])
	choice_container.visible = true
	var options = event["options"]
	var buttons = [choice_btn1, choice_btn2, choice_btn3]
	for i in range(3):
		if i < options.size():
			buttons[i].visible = true
			buttons[i].text = options[i]["text"]
			# 颜色区分风险
			var result = options[i].get("result", "")
			match result:
				"fight", "heiloulan_trial":
					buttons[i].self_modulate = Color(1, 0.3, 0.3, 1)
				"flee", "ignore", "pass", "skip":
					buttons[i].self_modulate = Color(0.7, 0.7, 0.7, 1)
				_:
					buttons[i].self_modulate = Color(0.3, 0.8, 0.3, 1)
			buttons[i].pressed.connect(_on_choice_selected.bind(i))
			# 断开之前的连接，防止重复
			if buttons[i].pressed.get_connections().size() > 1:
				for conn in buttons[i].pressed.get_connections():
					if conn["callable"] != Callable(self, "_on_choice_selected"):
						buttons[i].pressed.disconnect(conn["callable"])
		else:
			buttons[i].visible = false

func _on_choice_selected(index: int):
	choice_container.visible = false
	var options = pending_event["options"]
	var choice = options[index]
	var result = choice.get("result", "")

	_add_log("> %s" % choice["text"])

	if choice.has("desc") and choice["desc"] != "":
		_add_log(choice["desc"])

	# 处理声望变化
	if choice.has("rep"):
		for faction in choice["rep"]:
			Global.change_reputation(faction, choice["rep"][faction])
			var rep_val = Global.faction_reputation.get(faction, 0)
			var rep_text = "友好" if rep_val >= 30 else ("中立" if rep_val >= -20 else "敌对")
			_add_log("【%s声望：%d（%s）】" % [faction, rep_val, rep_text])

	# 处理元石变化
	if choice.has("gain_yuan"):
		var val = choice["gain_yuan"]
		if val > 0:
			Global.yuan_stone += val
			_add_log("获得元石 ×%d。" % val)
		else:
			var loss = -val
			if Global.yuan_stone >= loss:
				Global.yuan_stone -= loss
				_add_log("消耗元石 ×%d。" % loss)
			else:
				_add_log("元石不足！")

	# 处理物品
	if choice.has("gain_item"):
		var item = ItemData.new()
		item.item_name = choice["gain_item"]
		item.item_type = "material"
		item.quantity = choice.get("gain_qty", 1)
			# 西漠沙暴天气材料翻倍
			for event in Global.world_events:
				if event["effect"] == "sandstorm" and Global.current_region == "西漠":
					item.quantity *= 2
					_add_log("沙暴天气使发现更加丰富了！")
					break
		item.description = "探索中获得"
		Global.add_item(item)
		_add_log("获得 %s ×%d。" % [choice["gain_item"], item.quantity])


		# 处理仙蛊残方碎片获得
		if choice.has("gain_immortal_fragment") and choice["gain_immortal_fragment"]:
			if Global.immortal_frag_mgr:
				var frag_id = Global.immortal_frag_mgr.get_random_missing_fragment()
				if frag_id != "":
					Global.immortal_frag_mgr.add_fragment(frag_id)
					var recipe = ImmortalFragmentSystem.FRAGMENT_RECIPES[frag_id]
					_add_log("获得仙蛊残方碎片：【%s】（%s）！" % [recipe["name"], recipe["type"]])
					_add_log("当前进度：%d/%d碎片" % [Global.immortal_frag_mgr.get_fragment_count(frag_id), recipe["fragments_needed"]])
				else:
					_add_log("所有仙蛊残方都已完成收集！")

	# 处理蛊虫获得
	if choice.has("gain_gu"):
		var gu_name = choice["gain_gu"]
		if gu_name == "随机蛊虫":
			var gu_names = ["月光蛊", "酒虫", "铜皮蛊", "青丝蛊"]
			gu_name = gu_names[randi() % gu_names.size()]
		var gu = GuData.new()
		gu.gu_name = gu_name
		gu.rank = player.rank
		Global.player_gu_list.append(gu)
		_add_log("获得蛊虫：%s！" % gu_name)

	# 处理流派经验
	if choice.has("gain_affinity_exp"):
		var leveled = player.gain_affinity_exp(choice["gain_affinity_exp"])
		_add_log("【%s流派感悟提升】" % player.affinity)
		if leveled:
			_add_log("【%s流派晋升%s！伤害+%.0f%%】" % [player.affinity, player.get_affinity_level_name(), (player.get_affinity_bonus() - 1.0) * 100])

	# 处理真元消耗
	if choice.has("cost_yuan"):
		if player.current_yuan >= choice["cost_yuan"]:
			player.current_yuan -= choice["cost_yuan"]
			_add_log("消耗%d点真元。" % choice["cost_yuan"])
		else:
			_add_log("真元不足，无法完成此操作。")

	# 处理气血消耗
	if choice.has("cost_hp"):
		player.take_damage(choice["cost_hp"])
		_add_log("损失%.0f点气血。" % choice["cost_hp"])

	match result:
		"fight":
			Global.current_enemy = pending_event.get("enemy", _get_random_enemy())
			_add_log("准备迎战%s！" % Global.current_enemy)
			await get_tree().create_timer(0.8).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
			return
		"skip", "pass":
			pass
		"pay":
			var cost = choice.get("gain_yuan", 0)
			if cost < 0:
				Global.yuan_stone += cost
		"flee":
			if choice.has("cost_hp"):
				player.take_damage(choice["cost_hp"])
		"bai_meet":
			Global.main_story_flags["bai_ningbing_met"] = true
			Global.meet_npc("白凝冰")
		"bai_recruit":
			var bai = CompanionData.new()
			bai.comp_name = "白凝冰"
			bai.comp_title = "北冥冰魄体"
			bai.comp_faction = "散修"
			bai.passive_bonus = "ice_shield"
			bai.description = "白家遗孤，身具北冥冰魄体，寒气逼人。因体质特殊被族人排斥，独自流浪。"
			Global.recruit_companion(bai)
			_add_log("【伙伴】白凝冰加入队伍！北冥冰魄体的寒气将在战斗中保护你。")
		"help_tie":
			Global.main_story_flags["tie_ruonan_met"] = true
		"heiloulan_meet":
			Global.main_story_flags["met_black_loulan"] = true
			Global.meet_npc("黑楼兰")
		"heiloulan_trial":
			_add_log("黑楼兰摆出战斗姿态：'来吧！让我看看你的本事！'")
			await get_tree().create_timer(0.8).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_AFFINITY_TRIAL, {"player_data": player, "trial_type": "heiloulan"})
			return
		"heiloulan_join":
			_heiloulan_join()
		"read_page":
			var page = _get_random_rensu_page()
			if page != "":
				Global.add_page(page)
				_add_log("获得《人祖传》残页：'%s'！" % page)
				var collected = Global.rensu_zhuan_pages.size()
				_add_log("当前收集进度：%d/9页" % collected)
				if collected == 1:
					_add_log("【提示】洞府中可查看《人祖传》收集进度与增益。")
				if collected >= 3 and collected - 1 < 3:
					_add_log("【增益解锁】集齐3页——真元恢复+20%！")
				if collected >= 6 and collected - 1 < 6:
					_add_log("【增益解锁】集齐6页——突破成功率+10%！")
				if collected >= 9:
					_add_log("【全部集齐！】完整领悟《人祖传》，不信命的力量在你心中觉醒。伤害+15%！")
			else:
				_add_log("你已经收集了所有的《人祖传》残页。")
		"read_page_hint":
			# 获得残页线索
			var hint = Global.get_next_page_hint()
			_add_log("【线索】%s" % hint)
		"ai_talk":
			if choice.has("npc_id"):
				_start_ai_dialogue(choice["npc_id"])
				return


		"heaven_surrender":
			Global.main_story_flags["feng_jiuge_met"] = true
			Global.main_story_flags["heaven_marked"] = true
			_add_log("追踪印记散发微微寒意——你已正式成为天庭的一枚棋子。")
			_add_log("但棋子……也有棋子的玩法。")
			AIMemory.add_event_memory("world", "接受天庭招安，被凤九歌打上追踪印记", 6.0)

		"heaven_neutral":
			Global.main_story_flags["feng_jiuge_met"] = true
			_add_log("你选择了一条中间道路——既不受招安，也不主动敌对。")
			AIMemory.add_event_memory("world", "婉拒天庭招安，保持中立", 4.0)

		"heaven_oppose":
			Global.main_story_flags["feng_jiuge_met"] = true
			Global.main_story_flags["opposing_heaven"] = true
			_add_log("从此刻起，你与天庭——势不两立！")
			_add_log("【逆天之路开启】对抗天庭的漫长道路在你面前展开。")
			AIMemory.add_event_memory("world", "拒绝天庭招安，开启对抗天庭之路", 7.0)

		"gaze_sky":
			_add_log("苍穹无言，但你知道——有什么东西改变了。")

		"wish_power":
			Global.main_story_flags["qianyuanshu_wished"] = true
			_add_log("古树的枝叶洒下点点星光，一枚仙蛊碎片缓缓落入你的掌心——")
			_add_log("这枚碎片蕴含着上古大能对天道的感悟，可用于后期融合仙蛊。")
			var fragment_names = ["力道仙蛊碎片", "魂道仙蛊碎片", "炎道仙蛊碎片", "剑道仙蛊碎片", "宇道仙蛊碎片"]
			var picked = fragment_names[randi() % fragment_names.size()]
			var item = ItemData.new()
			item.item_name = picked
			item.item_type = "material"
			item.quantity = 1
			item.description = "千愿树下许愿获得"
			Global.add_item(item)
			_add_log("获得" + picked + "！")
			_add_log("千愿树的光芒渐渐暗淡……它进入了九百年的沉睡。")
			AIMemory.add_event_memory("world", "千愿树下许愿获得力量：" + picked, 5.0)
		"wish_lifespan":
			Global.main_story_flags["qianyuanshu_wished"] = true
			_add_log("一股温热的生机如泉水般涌入你的四肢百骸——")
			player.max_lifespan += 20
			player.current_lifespan += 20
			_add_log("寿元+20年！当前寿元：%d/%d年" % [player.current_lifespan, player.max_lifespan])
			_add_log("这是千愿树最珍贵的馈赠——续命的奇迹。")
			_add_log("千愿树的光芒渐渐暗淡……它进入了九百年的沉睡。")
			AIMemory.add_event_memory("world", "千愿树下许愿延寿20年", 5.0)
		"wish_wisdom":
			Global.main_story_flags["qianyuanshu_wished"] = true
			_add_log("三道金光自古树冠中降下，三页泛黄的古卷在你眼前徐徐展开——")
			_add_log("每一页都承载着人祖的智慧与悲欢。")
			for _k in range(3):
				var page = _get_random_rensu_page()
				if page != "":
					Global.add_page(page)
					_add_log("获得《人祖传》残页：" + page + "！")
			var collected = Global.rensu_zhuan_pages.size()
			_add_log("当前收集进度：%d/9页" % collected)
			if collected >= 9:
				_add_log("【全部集齐！】完整领悟《人祖传》，不信命的力量在你心中觉醒。")
			_add_log("千愿树的光芒渐渐暗淡……它进入了九百年的沉睡。")
			AIMemory.add_event_memory("world", "千愿树下许愿智慧，获得人祖传残页", 5.0)
		"wish_wealth":
			Global.main_story_flags["qianyuanshu_wished"] = true
			var yuan_gain = randi_range(500, 800)
			Global.yuan_stone += yuan_gain
			_add_log("古树根部裂开一道缝隙，大量元石如泉水般涌出！")
			_add_log("获得元石 x%d！" % yuan_gain)
			_add_log("千愿树的光芒渐渐暗淡……它进入了九百年的沉睡。")
			AIMemory.add_event_memory("world", "千愿树下许愿财富：获得%d元石" % yuan_gain, 4.0)
		"diplomacy_neighbor_challenge", "diplomacy_aid_request", "diplomacy_trade_request", "diplomacy_alliance_offer", "diplomacy_war_declaration":
			var dc = choice.get("diplomacy_choice", "")
			Global.diplomacy_mgr.resolve_diplomacy_event(dc)
			_add_log("交涉结束。")
		"war_battle":
			var wf = choice.get("war_faction", "")
			var wd = choice.get("war_data", {})
			Global.custom_enemy_data = {
				"name": wd.get("enemy_name", wf + " 战士"),
				"hp": wd.get("stats", {}).get("hp", 200),
				"atk": wd.get("stats", {}).get("atk", 50),
				"def": wd.get("stats", {}).get("def", 30),
				"ai_type": wd.get("ai_type", "default"),
			}
			Global.current_enemy = Global.custom_enemy_data["name"]
			Global.diplomacy_battle_pending = true
			Global.pending_battle_reward = JSON.stringify(wd.get("rewards", {}))
			_add_log("迎战" + Global.current_enemy + "！")
			await get_tree().create_timer(0.8).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
			return
		"bounty_battle":
			var hunter = choice.get("hunter", {})
			Global.custom_enemy_data = {
				"name": hunter.get("name", "赏金猎人"),
				"hp": hunter.get("stats", {}).get("hp", 500),
				"atk": hunter.get("stats", {}).get("atk", 80),
				"def": hunter.get("stats", {}).get("def", 50),
				"ai_type": hunter.get("ai_type", "pursuer"),
			}
			Global.current_enemy = Global.custom_enemy_data["name"]
			Global.pending_battle_reward = JSON.stringify(hunter.get("rewards", {}))
			_add_log("迎战赏金猎人" + Global.current_enemy + "！")
			await get_tree().create_timer(0.8).timeout
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
			return
	pending_event = {},
	_set_map_buttons_disabled(false)
	_refresh_ui()

func _resolve_ai_encounter(choice_index: int):
	var ai_options = pending_event.get("ai_options", [])
	var chosen_label = ""
	if choice_index < ai_options.size():
		chosen_label = ai_options[choice_index]
	var enc_desc = pending_event.get("text", "")
	var enc_type = pending_event.get("encounter_type", "")
	var followup = "玩家选择了：" + chosen_label + "。请用1-2句话描述这个选择的结果。不超过40字。"
	LLMClient.chat(pending_event["text"], followup, func(result_text, success, _ctx):
		if success and result_text.strip_edges() != "":
			_add_log(result_text)
			Global.log_encounter(enc_desc + " | " + chosen_label, chosen_label, result_text)
			# Record event memory
			AIMemory.add_event_memory("world", enc_type + "：" + result_text.left(30), 2.0)
		else:
			_add_log("（命运之线微微颤动……）")
			Global.log_encounter(enc_desc + " | " + chosen_label, chosen_label, "（命运未定）")
			AIMemory.add_event_memory("world", enc_type + "：结果未定", 1.0)
		_apply_ai_encounter_reward()
		pending_event = {}
		_set_map_buttons_disabled(false)
		_refresh_ui()
	, "ai_encounter_result")

func _apply_ai_encounter_reward():
	var roll = randf()
	if roll < 0.3:
		var yuan = randi_range(3, 10)
		Global.yuan_stone += yuan
		_add_log("获得元石 ×%d。" % yuan)
	elif roll < 0.5:
		var item = ItemData.new()
		item.item_name = "月兰花瓣"
		item.item_type = "consumable"
		item.quantity = 2
		item.description = "奇遇中获得"
		Global.add_item(item)
		_add_log("获得月兰花瓣 ×2。")
	elif roll < 0.7:
		Global.change_reputation("散修", 5)
		_add_log("【散修声望+5】")
	elif roll < 0.85:
		var item = ItemData.new()
		item.item_name = "铜皮蛊碎片"
		item.item_type = "material"
		item.quantity = 1
		item.description = "奇遇中获得"
		Global.add_item(item)
		_add_log("获得铜皮蛊碎片 ×1。")
	else:
		var item = ItemData.new()
		item.item_name = "古树叶"
		item.item_type = "material"
		item.quantity = 1
		item.description = "奇遇中获得"
		Global.add_item(item)
		_add_log("获得古树叶 ×1。")

func _heiloulan_join():
	var hei = CompanionData.new()
	hei.comp_name = "黑楼兰"
	hei.comp_title = "北原王庭之主"
	hei.comp_faction = "散修"
	hei.passive_bonus = "strength_boost"
	hei.description = "北原王庭之主，女扮男装，大力真武体。力大无穷，胸有大志，意图统一北原各部。"
	Global.recruit_companion(hei)
	Global.main_story_flags["heiloulan_recruited"] = true
	_add_log("【伙伴】黑楼兰加入队伍！大力真武体的恐怖力量将成为你的支柱。")
	_add_log("黑楼兰大笑：'从今往后，你我便是同路人。王庭福地的宝藏——我们五五分成！'")


# ============================================================
# 千愿树副本
# ============================================================

func _travel_to_qianyuanshu():
	if Global.main_story_flags.get("qianyuanshu_wished", false):
		_add_log("千愿树已进入九百年的沉睡，枝干上没有半点灵气。")
		_add_log("你在树下静坐片刻，心中似有所悟，恢复了10真元。")
		player.restore_yuan(10)
		return

	_add_log("—— 千 愿 树 ——")
	_add_log("一株巨大的古树矗立在沙海中央，树冠遮天蔽日，")
	_add_log("每片叶子上都闪烁着微弱的光芒，仿佛承载着无数人的愿望。")
	_add_log("古老的传说在你耳边回响：六百年开花，九百年结果，")
	_add_log("千愿树下许一愿，天地为证，永不反悔。")
	_add_log("")
	_add_log("古树的心声在你脑中响起："孩子，说出你的愿望吧。"")

	# Show wish options
	pending_event = {
		"text": "你站在千愿树下，古树的光芒笼罩着你。你要许什么愿？",
		"type": "qianyuanshu",
		"options": [
			{"text": "许愿获得力量——获得一枚随机仙蛊碎片", "result": "wish_power",
			 "desc": "古树的枝干微微颤动，一枚闪烁着七彩光芒的碎片落入你的掌心。"},
			{"text": "许愿延寿——寿元+20年", "result": "wish_lifespan",
			 "desc": "一股温和的生机涌入你的四肢百骸，你感觉生命的火焰燃烧得更加旺盛了。"},
			{"text": "许愿智慧——获得三张人祖传残页", "result": "wish_wisdom",
			 "desc": "古树降下三道金光，三页人祖传的残章在你眼前缓缓展开。"},
			{"text": "许愿财富——获得500~800元石", "result": "wish_wealth",
			 "desc": "古树根部裂开，大量元石如泉水般涌出。"},
		]
	}
	_show_event_buttons(pending_event)
# ============================================================
# 古修洞府（仙蛊残方获取）
# ============================================================
func _travel_to_immortal_ruins():
	_add_log("—— 古 修 洞 府 ——")
	_add_log("洞壁上残留着仙元的痕迹，一道模糊的残念在空中凝聚——")
	_add_log("'吾乃万年前一位散修蛊仙，留此一道残念以待有缘人。'")
	_add_log("残念在你面前幻化为战斗姿态。击败它，获得仙蛊残方！")

	Global.current_enemy = "古修残念"
	await get_tree().create_timer(1.0).timeout
	Global.player_data = player
	Global.pending_battle_reward = "immortal_fragment"
	Global.explore_steps = current_steps
	SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player, "battle_reward": "immortal_fragment"})

# ============================================================
# 珊瑚窟（水道蛊虫/仙蛊残方）
# ============================================================
func _travel_to_coral_cave():
	_add_log("—— 珊 瑚 窟 ——")
	_add_log("五色珊瑚在幽暗的海水中微微发光，洞窟深处传来低沉的水兽咆哮——")
	_add_log("上古水兽守护着这座洞窟不知多少岁月，击败它才能获得宝藏。")

	Global.current_enemy = "海兽"
	await get_tree().create_timer(1.0).timeout
	Global.pending_battle_reward = "immortal_fragment"
	Global.player_data = player
	Global.explore_steps = current_steps
	SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player, "battle_reward": "immortal_fragment"})

func _on_back_pressed():
	_add_log("%s返回洞府。" % player.char_name)
	Global.player_data = player
	Global.explore_steps = -1
	await get_tree().create_timer(0.3).timeout
	SceneManager.go_back()

# ============================================================
# AI Memory Integration: 西漠伙伴评论 + 千愿树AI叙事
# ============================================================

func _try_companion_desert_comment():
	if Global.companions.size() == 0:
		return
	if not AIService.is_ai_available():
		return
	if Global.current_region != "西漠" or randf() > 0.3:
		return
	var comp = Global.companions[randi() % Global.companions.size()]
	var prompt = "你是" + comp.comp_name + "，正在西漠的沙漠中旅行。请用1句话表达你对沙漠环境的感受，不超过20字。"
	LLMClient.chat(prompt, "描述沙漠环境", func(text, success, _ctx):
		if success and text.strip_edges() != "":
			_add_log("[" + comp.comp_name + "] " + text)
			AIMemory.add_dialogue_memory(comp.comp_name, "在沙漠中发表了评论", text, 1.0)
	, "desert_comment")

func _refresh_ui():
	step_label.text = "脚步：%d/%d" % [current_steps, max_steps]
	yuan_label.text = "真元：%d/%d" % [player.current_yuan, player.max_yuan]
	lifespan_label.text = "寿元：%d年" % player.current_lifespan

func _set_map_buttons_disabled(disabled: bool):
	for child in $MapContainer.get_children():
		if child is Button:
			child.disabled = disabled

# ============================================================
# AI 对话面板
# ============================================================

func _create_region_tab(tab_name: String, label: String):
	var btn = Button.new()
	btn.name = tab_name
	btn.text = "???"
	btn.disabled = true
	btn.self_modulate = Color(0.5, 0.5, 0.5, 1)
	btn.pressed.connect(func(): _on_region_changed(label))
	$RegionTabs.add_child(btn)

func _create_dialogue_panel():
	var canvas = CanvasLayer.new()
	canvas.name = "DialogueCanvas"
	canvas.layer = 10
	canvas.visible = false
	add_child(canvas)
	dialogue_panel = canvas

	var bg = ColorRect.new()
	bg.name = "DialogBg"
	bg.color = Color(0, 0, 0, 0.85)
	bg.size = Vector2(560, 440)
	bg.anchor_left = 0.5
	bg.anchor_top = 0.5
	bg.offset_left = -280
	bg.offset_top = -220
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(bg)

	# NPC 立绘占位区
	var portrait = ColorRect.new()
	portrait.name = "NpcPortrait"
	portrait.color = Color(0.15, 0.15, 0.2, 1)
	portrait.size = Vector2(90, 110)
	portrait.position = Vector2(15, 15)
	bg.add_child(portrait)

	var portrait_label = Label.new()
	portrait_label.name = "PortraitLabel"
	portrait_label.text = "NPC\n立绘"
	portrait_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5, 1))
	portrait_label.add_theme_font_size_override("font_size", 10)
	portrait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait_label.size = Vector2(90, 110)
	portrait.add_child(portrait_label)

	var vbox = VBoxContainer.new()
	vbox.name = "DialogVBox"
	vbox.position = Vector2(115, 10)
	vbox.size = Vector2(435, 420)
	vbox.add_theme_constant_override("separation", 6)
	bg.add_child(vbox)

	dialogue_npc_label = Label.new()
	dialogue_npc_label.name = "NpcNameLabel"
	dialogue_npc_label.text = ""
	dialogue_npc_label.add_theme_color_override("font_color", Color(0.9, 0.7, 0.2, 1))
	dialogue_npc_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(dialogue_npc_label)

	dialogue_log = RichTextLabel.new()
	dialogue_log.name = "DialogueLog"
	dialogue_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialogue_log.custom_minimum_size = Vector2(0, 220)
	dialogue_log.bbcode_enabled = true
	dialogue_log.fit_content = true
	dialogue_log.scroll_following = true
	dialogue_log.gui_input.connect(_on_dialogue_log_clicked)
	vbox.add_child(dialogue_log)

	var input_row = HBoxContainer.new()
	input_row.name = "InputRow"
	vbox.add_child(input_row)

	dialogue_input = LineEdit.new()
	dialogue_input.name = "DialogueInput"
	dialogue_input.placeholder_text = "输入你要说的话……（最多50字）"
	dialogue_input.max_length = 50
	dialogue_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_input.custom_minimum_size = Vector2(0, 30)
	input_row.add_child(dialogue_input)

	var send_btn = Button.new()
	send_btn.name = "SendBtn"
	send_btn.text = "发送"
	send_btn.custom_minimum_size = Vector2(60, 30)
	send_btn.pressed.connect(_on_dialogue_send)
	input_row.add_child(send_btn)

	var replies_label = Label.new()
	replies_label.name = "RepliesLabel"
	replies_label.text = "快捷回复："
	replies_label.add_theme_font_size_override("font_size", 12)
	replies_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6, 1))
	vbox.add_child(replies_label)

	var replies_row = HBoxContainer.new()
	replies_row.name = "RepliesRow"
	vbox.add_child(replies_row)

	for i in range(4):
		var rbtn = Button.new()
		rbtn.name = "ReplyBtn%d" % (i + 1)
		rbtn.text = ""
		rbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rbtn.custom_minimum_size = Vector2(0, 28)
		var idx = i
		rbtn.pressed.connect(func(): _on_dialogue_reply(idx))
		dialogue_reply_btns.append(rbtn)
		replies_row.add_child(rbtn)

	var close_btn = Button.new()
	close_btn.name = "CloseDialogBtn"
	close_btn.text = "结束对话"
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_btn.custom_minimum_size = Vector2(100, 30)
	close_btn.pressed.connect(_close_dialogue)
	vbox.add_child(close_btn)

	thinking_label = Label.new()
	thinking_label.name = "ThinkingLabel"
	thinking_label.text = ""
	thinking_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5, 1))
	thinking_label.add_theme_font_size_override("font_size", 11)
	thinking_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(thinking_label)

func _on_dialogue_log_clicked(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		_skip_typewriter()

func _start_ai_dialogue(npc_id: String):
	dialogue_npc_id = npc_id
	dialogue_history.clear()
	dialogue_active = true
	dialogue_round = 0
	dialogue_panel.visible = true
	_set_map_buttons_disabled(true)
	choice_container.visible = false

	var name = npc_id
	if Global.npc_database.has(npc_id):
		name = Global.npc_database[npc_id].get("npc_name", npc_id)
	dialogue_npc_label.text = "与 %s 对话" % name
	dialogue_log.clear()

	var prompt = _build_system_prompt(npc_id)
	var greeting_msg = "（你遇到了%s。）" % name
	_add_dialogue_entry("系统", greeting_msg)

	LLMClient.chat(prompt, "你注意到了面前的人。请自然地开口说话。", _on_dialogue_ai_response.bind("greeting"), "npc_" + npc_id)

	var reply_labels = _get_dynamic_reply_labels(npc_id)
	for i in range(dialogue_reply_btns.size()):
		if i < reply_labels.size():
			dialogue_reply_btns[i].text = reply_labels[i]
			dialogue_reply_btns[i].disabled = (reply_labels[i] == "")
		else:
			dialogue_reply_btns[i].text = ""
			dialogue_reply_btns[i].disabled = true

	dialogue_input.text = ""
	dialogue_input.grab_focus()
	func _on_dialogue_send():
		if not dialogue_active:
			return
		var text = dialogue_input.text.strip_edges()
		if text == "":
			return

		# Input sanitization
		var filter_result = ContentFilter.sanitize_input(text)
		if filter_result["blocked"]:
			_add_dialogue_entry("系统", "（不合适的话语——在蛊世界中，这些话没有意义。）")
			dialogue_input.text = ""
			return
		text = filter_result["text"]

		dialogue_round += 1
		if dialogue_round >= 8:
			_add_dialogue_entry("系统", "【%s似乎已经说了很久，该告别了。】" % _npc_display_name())
			await get_tree().create_timer(1.5).timeout
			_close_dialogue()
			return

		_add_dialogue_entry("你", text)
		dialogue_input.text = ""
		dialogue_history.append({"role": "user", "content": text})

		var intent = IntentParser.extract_intent(text)
		if intent != "conversation":
			_handle_dialogue_intent(intent)
			return

		var prompt = _build_system_prompt(dialogue_npc_id)
		var context = ""
		for entry in dialogue_history:
			context += entry["role"] + "：" + entry["content"] + "
"

		LLMClient.chat(prompt, context + "
请自然地回复上面的话。", _on_dialogue_ai_response.bind("reply"), "npc_" + dialogue_npc_id)
	func _on_dialogue_reply(index: int):
		if not dialogue_active:
			return
		var text = dialogue_reply_btns[index].text
		if text == "" or text == "……":
			return

		# Handle special quick-reply actions
		if text == "赠送礼物" or text.begins_with("赠送礼物"):
			_try_give_gift()
			return
		if text == "攻击":
			_add_dialogue_entry("系统", "【战斗开始！】")
			_close_dialogue()
			Global.current_enemy = _get_random_enemy()
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
			return
		if text == "逃遁" or text == "离开":
			_add_dialogue_entry("系统", "你转身离开。")
			_close_dialogue()
			return
		if text == "购买" or text == "出售" or text == "赌石":
			_add_dialogue_entry("系统", "【进入交易……】")
			_close_dialogue()
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_SHOP, {"player_data": player})
			return
		if text == "切磋":
			_add_dialogue_entry("系统", "【你们切磋了一番，点到为止。】")
			dialogue_history.append({"role": "system", "content": "你们切磋了一番，点到为止。对方对你多了几分敬意。"})
			if Global.companion_affection.has(dialogue_npc_id):
				Global.companion_affection[dialogue_npc_id] = Global.companion_affection.get(dialogue_npc_id, 0) + 3
			return

		dialogue_round += 1
		if dialogue_round >= 8:
			_add_dialogue_entry("系统", "【%s似乎已经说了很久，该告别了。】" % _npc_display_name())
			await get_tree().create_timer(1.5).timeout
			_close_dialogue()
			return

		_add_dialogue_entry("你", text)
		dialogue_history.append({"role": "user", "content": text})

		var intent = IntentParser.extract_intent(text)
		if intent != "conversation":
			_handle_dialogue_intent(intent)
			return

		var prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)
		var context = ""
		for entry in dialogue_history:
			context += entry["role"] + "：" + entry["content"] + "
"
		LLMClient.chat(prompt, context + "
请自然地回复上面的话。", _on_dialogue_ai_response.bind("reply"), "npc_" + dialogue_npc_id)
func _on_dialogue_ai_response(ai_text: String, success: bool, context: String):
	if not dialogue_active:
		return

	var filtered = IntentParser.filter_response(ai_text)
	var display_text = ai_text
	if filtered != "":
		display_text = filtered

	var name = dialogue_npc_id
	if Global.npc_database.has(dialogue_npc_id):
		name = Global.npc_database[dialogue_npc_id].get("npc_name", dialogue_npc_id)

	dialogue_history.append({"role": "assistant", "content": display_text})
	_add_dialogue_entry(name, display_text)

	if dialogue_history.size() <= 3:
		var prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)
		LLMClient.queue_chat(
			prompt,
			AIPrompts.get_suggested_replies_prompt(dialogue_npc_id, dialogue_history),
			_on_suggested_replies_received,
			"suggested_replies"
		)

	var intent = IntentParser.extract_intent(ai_text)
	if intent != "conversation":
		match intent:
			"attack":
				_add_dialogue_entry("系统", "【%s似乎被激怒了，准备动手！】" % name)
			"trade":
				_add_dialogue_entry("系统", "【%s表示可以进行交易。】" % name)
			"flee", "leave":
				_add_dialogue_entry("系统", "【%s转身离去。】" % name)
				await get_tree().create_timer(1.0).timeout
				_close_dialogue()
				return
			"surrender":
				_add_dialogue_entry("系统", "【%s向你低头认输。】" % name)

	func _on_suggested_replies_received(ai_text: String, success: bool, _context: String):
		if not dialogue_active:
			return
		if not success:
			var defaults = ["继续聊聊", "换个话题", "告辞", ""]
			for i in range(4):
				dialogue_reply_btns[i].text = defaults[i]
				dialogue_reply_btns[i].disabled = (defaults[i] == "")
			return

		var lines_arr = ai_text.split("
")
		var replies = []
		for line in lines_arr:
			var cleaned = line.strip_edges()
			if cleaned != "" and not cleaned.begins_with(".") and not cleaned.begins_with("-"):
				replies.append(cleaned)

		for i in range(4):
			if i < replies.size():
				dialogue_reply_btns[i].text = replies[i]
				dialogue_reply_btns[i].disabled = false
			else:
				var defaults = ["继续聊聊", "换个话题", "告辞", ""]
				dialogue_reply_btns[i].text = defaults[i]
				dialogue_reply_btns[i].disabled = (defaults[i] == "")
func _handle_dialogue_intent(intent: String):
	match intent:
		"attack":
			_add_dialogue_entry("系统", "【战斗开始！】")
			_close_dialogue()
			Global.current_enemy = _get_random_enemy()
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_BATTLE, {"player_data": player})
		"trade":
			_add_dialogue_entry("系统", "【进入交易……】")
			_close_dialogue()
			Global.player_data = player
			Global.explore_steps = current_steps
			SceneManager.switch_to(SceneManager.SCENE_SHOP, {"player_data": player})
		"flee", "leave":
			_close_dialogue()

	func _get_dynamic_reply_labels(npc_id: String) -> Array:
		# High affection companion
		if Global.has_companion(npc_id):
			var aff = Global.companion_affection.get(npc_id, 0)
			if aff >= 50:
				return ["切磋", "闲聊", "赠送礼物（消耗物品）", "离开"]
			else:
				return ["闲聊", "询问能力", "离开", ""]
		# NPC type-based rules
		match npc_id:
			"贾富":
				return ["购买", "出售", "赌石", "离开"]
			"铁若男", "铁血冷":
				return ["询问线索", "表明身份", "威胁", "离开"]
			"古月一代", "灰骨才子":
				return ["询问线索", "表明身份", "威胁", "离开"]
			_:
				var monster_ids = ["电狼", "雪狼", "石甲虫", "劫修", "正道追兵", "魔道灭口者", "北原劫修"]
				if npc_id in monster_ids:
					return ["攻击", "逃遁", "", ""]
				return ["友善交流", "询问", "离开", ""]
	func _try_give_gift():
		if Global.inventory.size() == 0:
			_add_dialogue_entry("系统", "【你身上没有任何可以赠送的物品。】")
			return
		var gift = Global.inventory[randi() % Global.inventory.size()]
		Global.remove_item(gift.item_name, 1)
		_add_dialogue_entry("系统", "【你送出了%s。】" % gift.item_name)
		if Global.companion_affection.has(dialogue_npc_id):
			Global.companion_affection[dialogue_npc_id] = Global.companion_affection.get(dialogue_npc_id, 0) + 5
			_add_dialogue_entry("系统", "【%s对你的好感上升了。】" % dialogue_npc_id)
		else:
			Global.companion_affection[dialogue_npc_id] = 5

	func _build_system_prompt(npc_id: String) -> String:
		var base = AIPrompts.get_npc_prompt(npc_id)
		# Memory anchors to prevent character drift
		var anchors = []
		anchors.append("【你是谁】你是" + npc_id + "，不要遗忘自己的身份和性格。")
		if Global.has_companion(npc_id):
			var aff = Global.companion_affection.get(npc_id, 0)
			var rel = "友好" if aff >= 50 else ("中立" if aff >= 0 else "冷淡")
			anchors.append("【你们的关系】" + rel + "，好感度" + str(aff))
		anchors.append("【当前场景】蛊世界" + Global.current_region + "，第" + str(Global.world_day) + "天")
		if Global.player_data:
			anchors.append("【对方身份】" + str(Global.player_data.rank) + "转蛊师" + (Global.player_data.affinity if Global.player_data.affinity != "" else "无") + "流派")
		base += "

" + "
".join(anchors)
		base += "

记住以上设定，不要偏离角色。不要重复玩家的话。不要说现代词汇。回复不超过3句。"
		return base

func _close_dialogue():
	if dialogue_npc_id != "" and dialogue_history.size() > 0:
		Global.dialogue_history_store[dialogue_npc_id] = dialogue_history.duplicate(true)
		# Record memory: summarize last round of dialogue
		var last_player = ""
		var last_npc = ""
		for i in range(dialogue_history.size() - 1, -1, -1):
			var entry = dialogue_history[i]
			if entry["role"] == "user" and last_player == "":
				last_player = entry["content"]
			if entry["role"] == "assistant" and last_npc == "":
				last_npc = entry["content"]
		if last_player != "" or last_npc != "":
			var importance = 1.0
			if dialogue_history.size() > 5:
				importance = 2.0
			AIMemory.add_dialogue_memory(dialogue_npc_id, last_player, last_npc, importance)
	dialogue_active = false
	dialogue_panel.visible = false
	dialogue_npc_id = ""
	dialogue_round = 0
	dialogue_history.clear()
	_set_map_buttons_disabled(false)
	_refresh_ui()

func _start_typewriter(label: RichTextLabel, full_text: String):
	_typewriter_target = full_text
	_typewriter_index = 0
	_typewriter_label = label
	_typewriter_label.text = ""
	if _typewriter_tween:
		_typewriter_tween.kill()
	_typewriter_tween = create_tween()
	# Sync with streaming: faster for short text, up to 25ms per character
	var duration = min(full_text.length() * 0.02, 3.0)
	_typewriter_tween.tween_method(_typewriter_tick, 0, full_text.length(), duration)

func _typewriter_tick(idx: float):
	var i = int(idx)
	if i > _typewriter_index and _typewriter_label:
		_typewriter_label.append_text(_typewriter_target[_typewriter_index])
		_typewriter_index = i

func _skip_typewriter():
	if _typewriter_tween:
		_typewriter_tween.kill()
	if _typewriter_label and _typewriter_target != "":
		_typewriter_label.text = _typewriter_target
	_typewriter_target = ""
	_typewriter_index = 0

	var _dialogue_entry_count: int = 0

	func _add_dialogue_entry(speaker: String, text: String):
		_dialogue_entry_count += 1
		if _dialogue_entry_count > 20:
			_rebuild_dialogue_log()
			_dialogue_entry_count = 0
			return

		# Truncate history when exceeding 100 entries: keep first 3 + last 20
		if dialogue_history.size() > 100:
			var head = dialogue_history.slice(0, 3)
			var tail = dialogue_history.slice(dialogue_history.size() - 20, dialogue_history.size())
			dialogue_history = head + tail
			_rebuild_dialogue_log()
			_dialogue_entry_count = 0

		if speaker == "系统":
			dialogue_log.append_text("[color=gray]%s[/color]
" % text)
		elif speaker == "你":
			dialogue_log.append_text("[right][color=#66aaff][b]你[/b]：%s[/color][/right]
" % text)
		else:
			dialogue_log.append_text("[color=#ffcc66][b]%s[/b]：%s[/color]
" % [speaker, text])

	func _rebuild_dialogue_log():
		dialogue_log.clear()
		for entry in dialogue_history:
			var role = entry.get("role", "")
			var content = entry.get("content", "")
			if role == "user":
				dialogue_log.append_text("[right][color=#66aaff][b]你[/b]：%s[/color][/right]
" % content)
			elif role == "assistant":
				dialogue_log.append_text("[color=#ffcc66][b]%s[/b]：%s[/color]
" % [_npc_display_name(), content])
			elif role == "system":
				dialogue_log.append_text("[color=gray]%s[/color]
" % content)

	func _npc_display_name() -> String:
		var name = dialogue_npc_id
		if Global.npc_database.has(dialogue_npc_id):
			name = Global.npc_database[dialogue_npc_id].get("npc_name", dialogue_npc_id)
		return name
func _add_log(text: String):
	event_log.append_text(text + "\n")
