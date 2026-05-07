extends RefCounted
class_name HeavenlyCourtEvent

const EVENT_ID = "heavenly_court_enforcement"

static func check_trigger() -> bool:
	var player = Global.player_data
	if not player or player.rank < 6:
		return false
	if Global.main_story_flags.get("heavenly_court_triggered", false):
		return false
	var tianting_rep = Global.faction_reputation.get("天庭", 0)
	if tianting_rep < 20:
		return false
	if Global.current_region != "中洲":
		return false
	return true

static func get_event_data() -> Dictionary:
	return {
		"id": EVENT_ID,
		"dialogue_intro": "云端裂开一道金光——凤九歌脚踏虚空，缓缓降下。\n她身后，残阳老君与威灵仰的气息隐隐锁定你的全身。",
		"branch_prompt": "凤九歌冷然道：「逆天修行，已犯天条。两条路——归顺天庭，为天所用；或执迷不悟，天威立至。」",
		"choices": [
			{"text": "归顺天庭，接受招安", "outcome": "surrender", "desc": "凤九歌微微颔首：「还算明智。天庭不会亏待识时务之人。」"},
			{"text": "誓死不从！逆天到底！", "outcome": "resist", "desc": "凤九歌眼中寒光一闪：「好胆！既然选择了逆天之路，便承受天罚吧！」"},
		],
		"waves": [
			{
				"enemy_name": "凤九歌",
				"stats": {"hp": 2500, "atk": 120, "def": 70, "lifespan": 500, "yuan": 300},
				"ai_type": "qihai_elder",
				"killer_moves": [
					{"move_id": "destiny_song_prelude", "name": "命运歌·序章", "effect_type": "buff_self", "power": 3, "description": "以歌声扰乱命运，强化自身。"},
					{"move_id": "destiny_reversal", "name": "命运逆转", "effect_type": "stat_debuff", "power": 3, "description": "逆转敌方命运，削弱其攻击。"},
				],
				"pre_battle_text": "凤九歌缓缓取出一支玉笛：「此曲名为——命运。」",
				"post_battle_text": "凤九歌咳出一口鲜血：「你……竟能战胜命运之歌……」",
			},
			{
				"enemy_name": "残阳老君",
				"stats": {"hp": 4000, "atk": 180, "def": 90, "lifespan": 800, "yuan": 400},
				"ai_type": "immortal_puppet",
				"killer_moves": [
					{"move_id": "canyang_as_blood", "name": "残阳如血", "effect_type": "hp_drain", "power": 4, "description": "残阳余晖化为吸血之焰。"},
					{"move_id": "zhui_ming_huo", "name": "追命火", "effect_type": "fixed_damage", "power": 25, "description": "追根溯源之火，无法躲避。"},
				],
				"pre_battle_text": "残阳老君缓缓走出：「能胜过九歌，不简单。但天庭威严，不容挑衅。」",
				"post_battle_text": "残阳老君身躯摇晃：「追命火……竟被挡下了……老夫败了……」",
			},
			{
				"enemy_name": "威灵仰",
				"stats": {"hp": 6000, "atk": 250, "def": 130, "lifespan": 1200, "yuan": 600},
				"ai_type": "immortal_puppet",
				"killer_moves": [
					{"move_id": "wei_ya_tiandi", "name": "威压天地", "effect_type": "stun", "power": 1, "description": "无上威压令敌方无法动弹。"},
					{"move_id": "lingyang_divine", "name": "灵仰神威", "effect_type": "damage_multiplier", "power": 5, "description": "神威降临，毁灭一切。"},
					{"move_id": "tianting_zhu", "name": "天庭令·诛", "effect_type": "fixed_damage", "power": 40, "description": "天庭诛杀令，一击定生死。"},
				],
				"pre_battle_text": "威灵仰声如洪钟：「犯天威者，唯有一死！伏诛吧！」",
				"post_battle_text": "威灵仰跪倒在地，仰天嘶吼：「天……庭……不会放过你……」",
			},
		],
		"rewards": [
			{"type": "permanent_buff", "id": "命运歌", "desc": "命运歌：战斗中暴击率永久+5%"},
			{"type": "recipe", "id": "追命火_残方", "name": "追命火仙蛊残方", "desc": "记载了残阳老君追命火炼制法的残方，可用于融合仙蛊。", "sell_price": 2000},
			{"type": "yuan", "amount": 2000},
		],
	}

static func process_outcome(outcome: String):
	Global.main_story_flags["heavenly_court_triggered"] = true
	if outcome == "surrender":
		Global.main_story_flags["conscripted_to_heaven"] = true
		Global.faction_reputation["天庭"] += 30
		Global.forced_missions = [
			{"target": "北原魔道精英", "reward_text": "天庭贡献+100", "reward_yuan": 500},
			{"target": "血道宗长老", "reward_text": "天庭贡献+200", "reward_yuan": 800},
			{"target": "叛逃者·陈凡", "reward_text": "天庭贡献+300", "reward_yuan": 1200},
		]
	elif outcome == "resist":
		Global.main_story_flags["opposing_heaven"] = true
		Global.main_story_flags["heavenly_court_defeated"] = true
		Global.faction_reputation["天庭"] = -50
		Global.faction_reputation["北原魔道"] = min(100, Global.faction_reputation.get("北原魔道", 0) + 20)
		Global.faction_reputation["血道宗"] = min(100, Global.faction_reputation.get("血道宗", 0) + 15)

static func get_enemy_killer_moves(enemy_name: String) -> Array:
	match enemy_name:
		"凤九歌":
			return [
				{"move_id": "destiny_song_prelude", "name": "命运歌·序章", "effect_type": "buff_self", "power": 3},
				{"move_id": "destiny_reversal", "name": "命运逆转", "effect_type": "stat_debuff", "power": 3},
			]
		"残阳老君":
			return [
				{"move_id": "canyang_as_blood", "name": "残阳如血", "effect_type": "hp_drain", "power": 4},
				{"move_id": "zhui_ming_huo", "name": "追命火", "effect_type": "fixed_damage", "power": 25},
			]
		"威灵仰":
			return [
				{"move_id": "wei_ya_tiandi", "name": "威压天地", "effect_type": "stun", "power": 1},
				{"move_id": "lingyang_divine", "name": "灵仰神威", "effect_type": "damage_multiplier", "power": 5},
				{"move_id": "tianting_zhu", "name": "天庭令·诛", "effect_type": "fixed_damage", "power": 40},
			]
	return []
