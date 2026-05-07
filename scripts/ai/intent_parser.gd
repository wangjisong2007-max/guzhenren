extends RefCounted
class_name IntentParser

# ============================================================
# 意图关键词映射
# ============================================================

const INTENT_KEYWORDS: Dictionary = {
	"attack": ["攻击", "动手", "宰了你", "受死", "杀了你", "干掉", "弄死", "灭了你",
		"找死", "打", "杀了", "开战", "决一死战", "纳命来", "不客气", "出手"],
	"trade": ["交易", "交换", "卖给你", "出个价", "买", "卖", "便宜", "价钱",
		"元石", "货物", "商品", "做生意", "商铺"],
	"flee": ["告辞", "后会有期", "溜了", "走了", "不送", "再见", "离开",
		"逃", "跑", "闪人", "告退", "退下", "后会无期"],
	"ally": ["联手", "组队", "一起走", "结盟", "合作", "同行", "伙伴",
		"加入", "收留", "带上", "并肩", "共进退"],
	"surrender": ["饶命", "求饶", "放过", "投降", "认输", "服了",
		"不敢了", "饶了我", "饶你一命", "臣服"],
}

const MONSTER_ACTION_KEYWORDS: Dictionary = {
	"normal_attack": ["撕咬", "扑咬", "撞击", "冲撞", "挥刀", "砍", "抓",
		"拍", "撞", "拳", "掌", "踢"],
	"electric_skill": ["电击", "电弧", "放电", "雷电", "电光", "电芒", "缠绕"],
	"ice_skill": ["冰息", "冰冻", "冰霜", "寒气", "冻结", "冰封", "凝冰"],
	"flee": ["逃跑", "逃遁", "溜走", "撤退", "逃离", "转身就跑", "夺路而逃"],
	"defend": ["缩壳", "防御", "抵挡", "格挡", "硬扛", "护体", "护身"],
}

# 不适合当前语境的内容 — 检测到则用回退文本替换
const OFF_TOPIC_PATTERNS: Array = [
	"手机", "电脑", "互联网", "微信", "QQ", "支付宝",
	"现代", "科技", "AI", "人工智能", "程序", "代码",
	"游戏", "玩家", "NPC", "系统", "服务器",
	"飞机", "汽车", "地铁", "电灯", "电话",
]

static func extract_intent(ai_text: String) -> String:
	var lower = ai_text.to_lower()
	var best_intent = "conversation"
	var best_score = 0

	for intent in INTENT_KEYWORDS:
		var score = 0
		for keyword in INTENT_KEYWORDS[intent]:
			if keyword in ai_text:
				score += 1
		if score > best_score:
			best_score = score
			best_intent = intent

	return best_intent

static func extract_monster_action(ai_text: String) -> String:
	var best_action = "normal_attack"
	var best_score = 0

	for action in MONSTER_ACTION_KEYWORDS:
		var score = 0
		for keyword in MONSTER_ACTION_KEYWORDS[action]:
			if keyword in ai_text:
				score += 1
		if score > best_score:
			best_score = score
			best_action = action

	return best_action

static func filter_response(text: String) -> String:
	if text == "":
		return "（对方似乎不想说话。）"

	for pattern in OFF_TOPIC_PATTERNS:
		if pattern in text:
			return "（对方疑惑地看着你，没有回应。）"

	# 检查是否包含明显的现代用语或元游戏讨论
	var danger_signals = ["这个游戏", "你是AI", "你是人工智能", "代码怎么写", "怎么编程"]
	for signal in danger_signals:
		if signal in text:
			return "（对方皱起眉头，完全听不懂你在说什么。）"

	return ""

static func is_safe(text: String) -> bool:
	return filter_response(text) == ""
