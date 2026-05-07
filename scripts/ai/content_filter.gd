extends RefCounted
class_name ContentFilter

# Layer 1: Input sanitization
const BLOCKED_WORDS = [
	# Modern terms
	"手机", "电脑", "互联网", "微信", "QQ", "支付宝", "微博",
	"飞机", "汽车", "地铁", "电灯", "电话", "电视", "电影",
	"科学实验", "现代", "科技", "AI", "人工智能", "程序", "代码",
	"游戏", "玩家", "NPC", "系统", "服务器",
	# Role-breaking
	"我是AI", "你是AI", "人工智能模型", "语言模型",
	"这个游戏", "怎么编程", "代码怎么写",
	# Profanity
	"操你", "妈的", "傻逼",
	# Sensitive — broad catch
	"政治", "政府", "主席", "共产", "民主", "自由",
]

# Layer 2: Output filter - terms indicating model broke character
const OFF_TOPIC_PATTERNS = [
	"手机", "电脑", "互联网", "微信", "QQ", "支付宝",
	"现代", "科技", "AI", "人工智能", "程序", "代码",
	"游戏", "玩家", "NPC", "系统", "服务器",
	"飞机", "汽车", "地铁", "电灯", "电话",
	"我是AI", "我是人工智能", "语言模型", "我是语言模型",
	"我是机器人", "我是程序", "我不能", "作为AI",
	"As an AI", "I am an AI", "I cannot", "language model",
]

# Layer 3: World consistency whitelist
const GU_WORLD_WHITELIST = [
	"蛊虫", "真元", "元石", "空窍", "山寨", "劫修", "商队",
	"电狼", "月兰花瓣", "光膜", "蛊师", "福地", "寿元",
	"妖兽", "灵石", "蛊", "杀招", "修炼", "境界", "一转",
	"力道", "奴道", "血道", "魂道", "智道", "炎道", "剑道",
	"变化道", "宇道", "宙道", "炼道",
	"雪狼", "石甲虫", "北原", "南疆", "王庭", "白骨山",
	"黑楼兰", "白凝冰", "铁血冷", "铁若男", "古月",
]

# Per-NPC input block tracking
static var _npc_block_streak: Dictionary = {}
static var _npc_block_until: Dictionary = {}

static func sanitize_input(text: String, npc_id: String = "") -> Dictionary:
	if text.length() > 80:
		text = text.left(80)

	var original = text
	var blocked = false

	# Check for NPC cooldown from previous blocks
	if npc_id != "" and _npc_block_until.has(npc_id):
		if Time.get_ticks_msec() / 1000.0 < _npc_block_until[npc_id]:
			return {"text": "（%s背过身去，拒绝交谈。）" % _npc_display(npc_id), "blocked": true, "original": original, "cooldown": true}

	for word in BLOCKED_WORDS:
		if word in text:
			blocked = true
			break

	if blocked:
		# Track block streak for NPC cooldown
		if npc_id != "":
			_npc_block_streak[npc_id] = _npc_block_streak.get(npc_id, 0) + 1
			if _npc_block_streak.get(npc_id, 0) >= 3:
				# NPC refuses to talk for 1 game day (= 1 real minute for testing)
				_npc_block_until[npc_id] = Time.get_ticks_msec() / 1000.0 + 60.0
				_npc_block_streak[npc_id] = 0
				AIAudit.log_violation(npc_id, "input_blocked_3x_cooldown", original)
				return {"text": "（%s冷哼一声，转过身去，拒绝再与你交谈。）" % _npc_display(npc_id), "blocked": true, "original": original, "cooldown": true}
		return {"text": "（欲言又止）", "blocked": true, "original": original}

	# Reset block streak on clean input
	if npc_id != "" and _npc_block_streak.get(npc_id, 0) > 0:
		_npc_block_streak[npc_id] = 0

	return {"text": text, "blocked": false, "original": original}

static func filter_output(text: String, npc_id: String = "") -> Dictionary:
	if text == "" or text.strip_edges() == "":
		AIAudit.log_violation(npc_id, "output_empty", "")
		return {"text": _get_fallback(npc_id), "filtered": true, "reason": "empty"}

	# Check length
	if text.length() > 200:
		text = text.left(200) + "…"

	# Check for role-breaking patterns
	for pattern in OFF_TOPIC_PATTERNS:
		if pattern in text:
			AIAudit.log_violation(npc_id, "output_off_topic", text.left(100))
			return {"text": _get_fallback(npc_id), "filtered": true, "reason": "off_topic", "original": text}

	# Check for gibberish
	if _is_gibberish(text):
		AIAudit.log_violation(npc_id, "output_gibberish", text.left(100))
		return {"text": _get_fallback(npc_id), "filtered": true, "reason": "gibberish", "original": text}

	# Layer 3: World consistency check (non-combat NPCs, skip short replies)
	if text.length() > 20 and npc_id != "" and not _is_monster(npc_id):
		if not is_world_consistent(text):
			AIAudit.log_violation(npc_id, "output_off_world", text.left(100))
			# Don't block on first offense, just log
			if AIAudit.should_degrade_npc(npc_id):
				return {"text": _get_fallback(npc_id), "filtered": true, "reason": "off_world_degraded", "original": text}

	return {"text": text, "filtered": false, "reason": ""}

static func is_world_consistent(text: String) -> bool:
	for word in GU_WORLD_WHITELIST:
		if word in text:
			return true
	# Allow short generic replies
	if text.length() < 15:
		return true
	return false

static func is_npc_degraded(npc_id: String) -> bool:
	return AIAudit.should_degrade_npc(npc_id)

static func is_npc_on_cooldown(npc_id: String) -> bool:
	if _npc_block_until.has(npc_id):
		return Time.get_ticks_msec() / 1000.0 < _npc_block_until[npc_id]
	return false

static func reset_npc_cooldown(npc_id: String):
	if _npc_block_streak.has(npc_id):
		_npc_block_streak.erase(npc_id)
	if _npc_block_until.has(npc_id):
		_npc_block_until.erase(npc_id)

static func _is_gibberish(text: String) -> bool:
	if text.length() < 4:
		return false
	var unique_chars = {}
	for ch in text:
		unique_chars[ch] = true
	var repeated_ratio = 1.0 - float(unique_chars.size()) / float(text.length())
	return repeated_ratio > 0.8 and text.length() > 10

static func _is_monster(npc_id: String) -> bool:
	var monsters = ["电狼", "雪狼", "石甲虫"]
	return npc_id in monsters

static func _get_fallback(npc_id: String) -> String:
	match npc_id:
		"白凝冰": "……无聊。有什么事直说。"
		"黑楼兰": "哈哈，走神了。说正事。"
		"铁若男": "……嗯？你刚才说什么？"
		"铁血冷": "本座没听清。再说。"
		"贾富": "客官？小的方才没留意。"
		"电狼": "【低吼，警惕地注视着你】"
		"雪狼": "【冰蓝色眼眸闪烁寒光】"
		"石甲虫": "【蜷身，发出嘶嘶声】"
		"劫修", "北原劫修": "……你刚才说啥？*挠了挠头*"
		"古月一代": "……说吧……我听着呢……"
		_: return "（对方似乎有些心不在焉。）"

static func _npc_display(npc_id: String) -> String:
	if Global.npc_database.has(npc_id):
		return Global.npc_database[npc_id].get("npc_name", npc_id)
	return npc_id
