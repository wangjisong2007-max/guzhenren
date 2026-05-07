extends Control
class_name BloodLakeManager

@onready var log_label = $LogPanel/LogLabel
@onready var progress_label = $ProgressLabel
@onready var action_btn1 = $ActionContainer/ActionBtn1
@onready var action_btn2 = $ActionContainer/ActionBtn2
@onready var continue_btn = $ContinueBtn

var phase: int = 1
var player: CharacterData
var has_cicada: bool = false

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

	has_cicada = Global.has_spring_autumn_cicada

	action_btn1.pressed.connect(_on_action1_pressed)
	action_btn2.pressed.connect(_on_action2_pressed)
	continue_btn.pressed.connect(_on_continue_pressed)
	$LeaveBtn.pressed.connect(_on_leave_pressed)

	action_btn1.visible = false
	action_btn2.visible = false
	$ActionContainer.visible = false

	_start_phase(1)

func _start_phase(p: int):
	phase = p
	progress_label.text = "第%d阶段" % phase
	match phase:
		1: _phase1_cave()
		2: _phase2_blood_lake()
		3: _phase3_battle()
		4: _phase4_escape()

func _phase1_cave():
	_add_log("")
	_add_log("元泉深处爆发出一股耀眼的血芒——巨大的吸力将你拽入泉底。")
	_add_log("水流转为血红，裹着你向下坠去，天蓬蛊的白光虚甲勉强护住周身。")
	_add_log("……")
	_add_log("你从高空坠落。这是一处地下空间，充斥着诡异的红光。")
	_add_log("下方是一片殷红的地下湖泊——不是湖水，是血水！")
	_add_log("刺鼻的血腥味扑面而来。")
	_add_log("")
	_add_log("数百个黑点从血湖底部升起，向你飞来——")
	_add_log("那是……刀翅血蝠！三转蛊虫，两对翅膀边缘锋利如刀。")
	_add_log("")

	_show_choices("催动春秋蝉气息", "寻找落脚点")

func _on_action1_pressed():
	match phase:
		1: _cave_cicada()
		2: _lake_hide()
		3: _battle_grab()
		4: _escape_route1()

func _on_action2_pressed():
	match phase:
		1: _cave_land()
		2: _lake_watch()
		3: _battle_wait()
		4: _escape_route2()

func _on_continue_pressed():
	_start_phase(phase + 1)

func _cave_cicada():
	if has_cicada:
		_add_log("你催动空窍中的春秋蝉，六转仙蛊的庞大气息扩散开来——")
		_add_log("刀翅血蝠群瞬间慌乱，如退潮般四散飞逃！")
		_add_log("春秋蝉的气息镇压了一切。你在山壁上找到一处断面，安全落脚。")
		_add_log("")
		_add_log("你仔细打量这地下空间。壁顶有数百个洞口，水流不断冲刷下来。")
		_add_log("血湖波涛翻滚，浪花中翻出鱼骨、熊骨……以及人的骨架。")
		_add_log("这是一片庞大的葬地。")
		_add_log("")
		_add_log("你注意到周围的土是赤红色的——和花酒行者秘洞中的赤土一模一样。")
		_add_log("原来那不是花酒行者的布置，源头是这片血湖。")
	else:
		_add_log("你凝神聚气，但空窍中并无春秋蝉的威压。")
		_add_log("刀翅血蝠群越来越近——好在锯齿金蜈帮你凿出一个岩洞！")
		_add_log("你钻进狭窄的岩洞中，血蝠在洞外盘旋良久，终于散去。")
		_add_log("你受了些皮肉伤（-5气血），但总算保住了性命。")
		player.take_damage(5)
		if player.is_knocked_out():
			_player_dead()
			return
	_advance_to_phase2()

func _cave_land():
	_add_log("你拼命震动雷翼蛊，但双翅上掺杂着诡异的猩红之色，疲软无力。")
	_add_log("好在锯齿金蜈及时扎进山壁，你勉强落在峭壁的断面上。")
	_add_log("脚下一滑——赤土松软！你差点坠入血湖，惊出一身冷汗。")
	_add_log("你稳住身形，开始观察这个诡异的地方。")
	_add_log("")
	_add_log("血湖波涛翻滚，浪花中翻出鱼骨、熊骨……以及人的骨架。")
	_advance_to_phase2()

func _advance_to_phase2():
	_clear_choices()
	continue_btn.text = "继续探索"
	continue_btn.visible = true
	phase = 1
	for conn in continue_btn.pressed.get_connections():
		continue_btn.pressed.disconnect(conn.callable)
	continue_btn.pressed.connect(func():
		continue_btn.visible = false
		_start_phase(2)
		for c in continue_btn.pressed.get_connections():
			continue_btn.pressed.disconnect(c.callable)
		continue_btn.pressed.connect(_on_continue_pressed)
	)

func _phase2_blood_lake():
	progress_label.text = "第二阶段：血湖墓地"
	_add_log("")
	_add_log("你仔细观察。壁顶的洞口不断有水流冲刷下来，夹带着扇贝、乌龟、蛇鱼。")
	_add_log("它们落入血湖，几个呼吸间浑身血液被抽尽，成了干尸。")
	_add_log("而血湖便更增一分殷红之色。")
	_add_log("")
	_add_log("忽然——血湖中一股暗流涌动起来。")
	_add_log("来自五转蛊的庞大气息，从血湖深处渗透而出！")
	_add_log("一条长达四十多米的巨蟒，在血水中渐渐显现身形——")
	_add_log("血河蟒！浑身血红鳞甲，蛇头大如象，眉骨处长着赤金色的刀刺。")
	_add_log("它抬起头，紫色的蛇瞳锁定了你。")
	_add_log("")
	_add_log("就在这危急时刻——")
	_add_log("洞顶传来一个低沉如铁石的声音，在整个空间中嗡嗡回响：")
	_add_log("\"果然啊，这里藏着血祸！\"")
	_add_log("")
	_add_log("一个面带青铜面具的人影，从洞口缓缓飘落。他背负双手，气势磅礴。")
	_add_log("神捕——铁血冷！")
	_add_log("")

	_show_choices("躲藏起来", "静观其变")

func _lake_hide():
	_add_log("你立即收敛气息，缩入岩壁的凹陷处。")
	_add_log("铁血冷的目光扫过你藏身之处，略微停顿，但旋即移开了。")
	_add_log("他的注意力完全被血河蟒吸引了。")
	_add_log("")
	_trigger_iron_blood_arrival()

func _lake_watch():
	_add_log("你按住山壁，冷静地观察局势。铁血冷——铁家神捕，四转巅峰强者。")
	_add_log("他为何会在此处？难道是追查你的案子而来？")
	_add_log("不，他的目标显然是这片血湖。")
	_add_log("")
	_trigger_iron_blood_arrival()

func _trigger_iron_blood_arrival():
	_add_log("铁血冷面对血河蟒，凛然不惧。他身上爆发出磅礴的正气——正气蛊！")
	_add_log("血河蟒狂暴地扑向铁血冷，血浪滔天！")
	_add_log("铁血冷一掌拍出，天地宏音蛊的声浪震得整个洞穴嗡嗡作响。")
	_add_log("")
	_add_log("就在这时——血湖深处，一口漆黑的棺椁缓缓浮出水面。")
	_add_log("棺盖炸裂！一股比血河蟒更恐怖的气息冲天而起——")
	_add_log("")
	_add_log("一个半人半兽的身影，从棺椁中站了起来。")
	_add_log("他身躯半腐，白骨外露，但双眼中的血芒比这整片血湖还要浓烈。")
	_add_log("")
	_add_log("古月一代：\"铁家的小辈……也敢扰我沉眠？\"")
	_add_log("")
	_add_log("古月一代的声音沙哑如砂石摩擦，在洞穴中回荡。")
	_add_log("他是古月一族的初代族长——五转巅峰的强者！")
	_add_log("为追求长生，他将子嗣后代的鲜血炼成这片血湖，以人兽葬生蛊维持半死不活。")
	_add_log("他存在了近千年，操纵了古月山寨的每一代族长。")
	_add_log("")

	_clear_choices()
	continue_btn.text = "继续"
	continue_btn.visible = true
	phase = 2

func _phase3_battle():
	progress_label.text = "第三阶段：五转激战"
	_add_log("")
	_add_log("铁血冷凝视古月一代，沉声道：")
	_add_log("\"古月一代，你潜藏了近千年，布下这个局。可惜到如今，要功亏一篑了。\"")
	_add_log("")
	_add_log("古月一代发出刺耳的笑声：\"就凭你一个四转？\"")
	_add_log("")
	_add_log("铁血冷不再多言。正气蛊的光芒暴涨——他竟是……五转！")
	_add_log("原来铁血冷早已是五转修为，一直以重伤之躯掩饰真正的实力。")
	_add_log("")
	_add_log("两位五转强者的战斗，掀起了滔天血浪！")
	_add_log("天地宏音蛊的声波撕裂血幕，古月一代的血道杀招化作万千血箭。")
	_add_log("血河蟒在两人交锋的余波中挣扎——")
	_add_log("")
	_add_log("你在岩壁上死死抓住锯齿金蜈，巨大的气浪几乎将你卷飞。")
	_add_log("这就是五转级别的战斗……二转蛊师在旁，不过是暴风中一片枯叶。")
	_add_log("")
	_add_log("但你的目光落在了战场边缘——")
	_add_log("古月一代的棺椁旁，散落着一些古老的卷轴和一枚暗红色的蛊虫残骸。")
	_add_log("")

	_show_choices("趁乱抢夺秘卷", "等待时机")

func _battle_grab():
	_add_log("你咬紧牙关——就是现在！")
	_add_log("趁着古月一代与铁血冷全力对轰的瞬间，你从岩壁上纵身跃下！")
	_add_log("雷翼蛊勉强振翅缓冲了坠落，你在棺椁旁翻滚落地。")
	_add_log("一把抓起那些古卷和蛊虫残骸——")
	_add_log("古月一代猛然回头：\"小辈敢尔！！\"")
	_add_log("一道血箭擦着你的后背掠过，天蓬蛊的白光虚甲瞬间碎裂！")
	_add_log("你连滚带爬回到岩壁上，心跳如鼓，但手中紧紧攥着战利品。")
	_add_log("")
	player.take_damage(15)
	_give_rewards()

func _battle_wait():
	_add_log("你强迫自己耐心等待。五转强者的战斗不会持续太久——")
	_add_log("果然，一声巨响！铁血冷与古月一代各自倒飞出去。")
	_add_log("铁血冷喷出一口鲜血，古月一代的半个身躯被正气蛊轰得粉碎。")
	_add_log("两人陷入短暂的对峙僵持。")
	_add_log("你抓住这一瞬间的机会，悄无声息地滑向棺椁——")
	_add_log("得手了！古卷和蛊虫残骸被你收入囊中。")
	_give_rewards()

func _give_rewards():
	var item = ItemData.new()
	item.item_name = "古月秘卷碎片"
	item.item_type = "material"
	item.quantity = 1
	item.sell_price = 15
	item.description = "古月历代族长留下的秘卷碎片，记载着血道秘术。"
	Global.add_item(item)
	_add_log("获得 古月秘卷碎片 ×1。")

	var recipe = ItemData.new()
	recipe.item_name = "人兽葬生蛊秘方"
	recipe.item_type = "recipe"
	recipe.quantity = 1
	recipe.sell_price = 50
	recipe.description = "古代魔道教主所创禁术——炼制人兽葬生蛊，可助二转蛊师强行突破至三转。需近十种材料。使用后资质将略有下降。"
	Global.add_item(recipe)
	_add_log("获得【人兽葬生蛊秘方】——可助二转蛊师强行突破至三转的禁术。")

	if randf() < 0.4:
		var page = "古月阴荒与成败山"
		if page not in Global.rensu_zhuan_pages:
			Global.add_page(page)
			_add_log("在秘卷夹层中，你发现了《人祖传·古月阴荒与成败山》的残页！")

	if player.is_knocked_out():
		_player_dead()
		return

	_clear_choices()
	continue_btn.text = "继续"
	continue_btn.visible = true
	phase = 3

func _phase4_escape():
	progress_label.text = "第四阶段：逃离血湖"
	_add_log("")
	_add_log("铁血冷与古月一代仍在激战——两人都已身受重创，但谁都不肯退让。")
	_add_log("古月一代咆哮道：\"我的千年大计……不能毁在你手上！\"")
	_add_log("铁血冷喝道：\"以子嗣血脉续命，天理不容！\"")
	_add_log("")
	_add_log("血湖开始剧烈翻腾——古月一代似乎催动了某种玉石俱焚的杀招。")
	_add_log("整个地下洞穴开始震动，洞顶的石块纷纷坠落。")
	_add_log("")
	_add_log("你必须马上离开这里！但往哪走？")
	_add_log("")

	_show_choices("攀爬洞顶水道（危险但快）", "寻找侧面岔道（迂回但稳）")

func _escape_route1():
	_add_log("你催动雷翼蛊和锯齿金蜈，向洞顶的一个水道口攀爬。")
	_add_log("血水从上方冲刷下来，几乎让你睁不开眼。")
	if randf() < 0.6:
		_add_log("你成功了！钻入水道，逆流而上——身后的血湖越来越远。")
		_add_log("终于，你从一个泉眼中冲出，重见天日。")
	else:
		_add_log("水道中一块落石砸中你的肩膀——你闷哼一声，但仍咬牙坚持。")
		player.take_damage(10)
		_add_log("终于从泉眼中冲出。青茅山的夜风吹在脸上，你大口喘息。")
	_dungeon_end()

func _escape_route2():
	_add_log("你沿着血湖边缘的赤土峭壁移动，发现了一条隐蔽的岔道。")
	_add_log("岔道蜿蜒向上，似乎是古人凿出的逃生暗道。")
	_add_log("你沿着岔道不断攀爬——身后血湖的轰鸣渐渐远去。")
	_add_log("不知过了多久，前方透出一丝光亮。你推开一块石板——")
	_add_log("竟然是古月山寨后山的一口枯井！你安全了。")
	_dungeon_end()

func _dungeon_end():
	_add_log("")
	_add_log("你回头望向黑漆漆的井口。地下隐隐传来最后的轰鸣——")
	_add_log("铁血冷与古月一代的战斗，不知结局如何。")
	_add_log("但你知道：古月一族的秘密，远比任何人想象的都要黑暗。")
	_add_log("")
	_add_log("血湖副本——通关。")
	_add_log("")

	var yuan_drop = randi_range(8, 20)
	Global.yuan_stone += yuan_drop
	_add_log("获得元石 ×%d。" % yuan_drop)

	Global.main_story_flags["blood_lake_cleared"] = true
	Global.meet_npc("铁血冷")
	_add_log("【已发现铁血冷——铁家神捕正在追查血湖事件】")

	$ActionContainer.visible = false
	continue_btn.visible = false
	if player.is_knocked_out():
		_player_dead()
		return

	await get_tree().create_timer(2.5).timeout
	Global.player_data = player
	SceneManager.go_back()

func _player_dead():
	_add_log("%s昏死过去……" % player.char_name)
	$ActionContainer.visible = false
	continue_btn.visible = false
	Global.player_data = player
	await get_tree().create_timer(2.0).timeout
	SceneManager.go_back()

func _show_choices(opt1: String, opt2: String):
	action_btn1.text = opt1
	action_btn2.text = opt2
	action_btn1.visible = true
	action_btn2.visible = true
	$ActionContainer.visible = true
	continue_btn.visible = false

func _clear_choices():
	action_btn1.visible = false
	action_btn2.visible = false
	$ActionContainer.visible = false

func _on_leave_pressed():
	_add_log("你试图原路返回，但水道太过复杂……")
	_add_log("也许应该先找到安全的出路再撤退。")

func _add_log(text: String):
	log_label.append_text(text + "\n")
