extends Node

# LLMClient Autoload — 管理 LLM 对话请求
# 注意: 此脚本是 autoload，不要添加 class_name

const BASE_URL = "http://127.0.0.1:8080/v1/chat/completions"
const HEALTH_URL = "http://127.0.0.1:8080/health"
const TIMEOUT_SECONDS: float = 5.0
const MAX_TOKENS: int = 256
const DEFAULT_TEMPERATURE: float = 0.8

const SPEED_MODES: Dictionary = {
	"fast": {"temperature": 0.6, "max_tokens": 100},
	"standard": {"temperature": 0.7, "max_tokens": 150},
	"creative": {"temperature": 0.9, "max_tokens": 200},
}
const HEALTH_CHECK_INTERVAL: float = 60.0

var server_available: bool = false
var is_processing: bool = false
var pending_requests: int = 0
var dialogue_history: Dictionary = {}
var last_health_check: float = 0.0

signal chat_response_received(npc_id: String, response: String)
signal chat_stream_token(npc_id: String, token: String)
signal chat_stream_done(npc_id: String, full_text: String, success: bool)
signal suggested_replies_ready(replies: Array)
signal battle_flavor_ready(text: String)

func _ready():
	_check_server()

func _process(_delta: float):
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_health_check > HEALTH_CHECK_INTERVAL:
		last_health_check = now
		_check_server()
		_process_queue()

func _check_server():
	if AIService:
		server_available = AIService.is_ai_available()
	else:
		server_available = false

func _get_speed_options() -> Dictionary:
	return SPEED_MODES.get(Global.ai_speed_mode, SPEED_MODES["standard"])

func get_dialogue_history(npc_id: String) -> Array:
	if not dialogue_history.has(npc_id):
		dialogue_history[npc_id] = []
	return dialogue_history[npc_id]

func clear_dialogue_history(npc_id: String):
	if dialogue_history.has(npc_id):
		dialogue_history[npc_id].clear()

# ============================================================
# NPC 对话
# ============================================================

func chat_with_npc(npc_id: String, player_text: String, callback: Callable = func(_t, _ok): pass):
	if is_processing:
		callback.call("（正在思考中，请稍候……）", false)
		return

	# 输入过滤
	var filter_result = ContentFilter.sanitize_input(player_text, npc_id)
	if filter_result.blocked:
		callback.call(filter_result.text, false)
		return

	var safe_text = filter_result.text

	# 检查 NPC 冷却
	if ContentFilter.is_npc_on_cooldown(npc_id):
		var name = npc_id
		if Global.npc_database.has(npc_id):
			name = Global.npc_database[npc_id].get("npc_name", npc_id)
		callback.call("（%s背过身去，拒绝交谈。）" % name, false)
		return

	# 构建提示词
	var prompt = AIPrompts.NPC_PROMPTS.get(npc_id, AIPrompts.NPC_PROMPTS["default"])
	var history = get_dialogue_history(npc_id)

	# 构建 messages
	var messages: Array = []
	messages.append({"role": "system", "content": prompt})

	# 加入角色特质信息
	var char_info = _get_npc_char_info(npc_id)
	if char_info != "":
		messages[0]["content"] += "\n" + char_info

	for entry in history:
		messages.append({"role": "user", "content": entry["user"]})
		messages.append({"role": "assistant", "content": entry["ai"]})

	messages.append({"role": "user", "content": safe_text})

	var speed_opts = _get_speed_options()
	var options = {
		"temperature": speed_opts.get("temperature", DEFAULT_TEMPERATURE),
		"max_tokens": speed_opts.get("max_tokens", MAX_TOKENS),
		"stop": ["\n\n", "玩家：", "玩家:"],
	}

	is_processing = true
	pending_requests += 1

	if AIService and AIService.is_ai_available():
		AIService.get_active_provider().chat(messages, func(response_text: String, success: bool):
			is_processing = false
			pending_requests -= 1

			if success and response_text != "":
				var filtered = ContentFilter.filter_output(response_text, npc_id)
				var final_text = filtered.text
				history.append({"user": safe_text, "ai": final_text})
				if history.size() > 20:
					history.pop_front()
				callback.call(final_text, true)
				emit_signal("chat_response_received", npc_id, final_text)

				# 解析 AI 意图
				var intent = IntentParser.extract_intent(final_text)
				if intent in ["attack", "flee", "surrender"]:
					AIAudit.log_violation(npc_id, "intent_" + intent, final_text.left(50))
			else:
				var fallback = AIPrompts.get_fallback_text("npc_" + npc_id)
				callback.call(fallback, false)
				emit_signal("chat_response_received", npc_id, fallback)
		, options)
	else:
		# 离线模式
		is_processing = false
		pending_requests -= 1
		var fallback = FallbackPresets.get_npc_reply(npc_id, _classify_input(safe_text))
		history.append({"user": safe_text, "ai": fallback})
		if history.size() > 20:
			history.pop_front()
		callback.call(fallback, false)
		emit_signal("chat_response_received", npc_id, fallback)

func chat_with_npc_stream(npc_id: String, player_text: String, on_token: Callable, on_done: Callable):
	if is_processing:
		on_done.call("（正在思考中，请稍候……）", false)
		return

	var filter_result = ContentFilter.sanitize_input(player_text, npc_id)
	if filter_result.blocked:
		on_done.call(filter_result.text, false)
		return

	var safe_text = filter_result.text

	if ContentFilter.is_npc_on_cooldown(npc_id):
		var name = npc_id
		if Global.npc_database.has(npc_id):
			name = Global.npc_database[npc_id].get("npc_name", npc_id)
		on_done.call("（%s背过身去，拒绝交谈。）" % name, false)
		return

	var prompt = AIPrompts.NPC_PROMPTS.get(npc_id, AIPrompts.NPC_PROMPTS["default"])
	var history = get_dialogue_history(npc_id)

	var messages: Array = []
	messages.append({"role": "system", "content": prompt})
	var char_info = _get_npc_char_info(npc_id)
	if char_info != "":
		messages[0]["content"] += "\n" + char_info

	for entry in history:
		messages.append({"role": "user", "content": entry["user"]})
		messages.append({"role": "assistant", "content": entry["ai"]})

	messages.append({"role": "user", "content": safe_text})

	var speed_opts = _get_speed_options()
	var options = {
		"temperature": speed_opts.get("temperature", DEFAULT_TEMPERATURE),
		"max_tokens": speed_opts.get("max_tokens", MAX_TOKENS),
		"stop": ["\n\n", "玩家：", "玩家:"],
	}

	is_processing = true

	if AIService and AIService.is_ai_available():
		AIService.get_active_provider().chat_stream(messages,
			func(token: String):
				on_token.call(token),
			func(full_text: String, success: bool):
				is_processing = false
				if success and full_text != "":
					var filtered = ContentFilter.filter_output(full_text, npc_id)
					var final_text = filtered.text
					history.append({"user": safe_text, "ai": final_text})
					if history.size() > 20:
						history.pop_front()
					on_done.call(final_text, true)
				else:
					var fallback = AIPrompts.get_fallback_text("npc_" + npc_id)
					on_done.call(fallback, false)
			, options)
	else:
		is_processing = false
		var fallback = FallbackPresets.get_npc_reply(npc_id, _classify_input(safe_text))
		history.append({"user": safe_text, "ai": fallback})
		if history.size() > 20:
			history.pop_front()
		on_done.call(fallback, false)

func _get_npc_char_info(npc_id: String) -> String:
	if not Global.npc_database.has(npc_id):
		return ""
	var data = Global.npc_database[npc_id]
	var info = ""
	if data.has("npc_title") and data["npc_title"] != "":
		info += "称号：" + data["npc_title"] + "。"
	if data.has("faction") and data["faction"] != "":
		info += "所属势力：" + data["faction"] + "。"
	if data.has("relationship"):
		info += "与玩家的关系值：" + str(data["relationship"]) + "。"
	return info

# ============================================================
# 怪物对话（战斗气氛文本）
# ============================================================

func chat_with_monster(monster_id: String, hp_ratio: float, callback: Callable = func(_t, _ok): pass):
	var prompt = AIPrompts.NPC_PROMPTS.get(monster_id, AIPrompts.NPC_PROMPTS["default"])
	var hp_text = "气血充盈" if hp_ratio > 0.8 else ("气血不足三成" if hp_ratio < 0.3 else "气血尚可")
	prompt += "\n你当前的状态：" + hp_text + "。"

	var messages: Array = [
		{"role": "system", "content": prompt},
		{"role": "user", "content": "描述一下你此刻的状态和下一步行动。"},
	]

	var options = {"temperature": 0.9, "max_tokens": 60}

	if AIService and AIService.is_ai_available():
		AIService.get_active_provider().chat(messages, func(text: String, success: bool):
			if success and text != "":
				callback.call(text, true)
			else:
				var fallback = _get_monster_fallback(monster_id, hp_ratio)
				callback.call(fallback, false)
		, options)
	else:
		var fallback = _get_monster_fallback(monster_id, hp_ratio)
		callback.call(fallback, false)

func _get_monster_fallback(monster_id: String, hp_ratio: float) -> String:
	if hp_ratio > 0.8:
		match monster_id:
			"电狼": return "【低吼，电弧在獠牙间闪烁】"
			"雪狼": return "【冰蓝色眼眸闪烁寒光，步步逼近】"
			"石甲虫": return "【蜷身缩壳，发出沉闷的嘶嘶声】"
			_: return "【蓄势待发，准备全力一击】"
	elif hp_ratio < 0.3:
		match monster_id:
			"电狼": return "【夹着尾巴后退，电弧微弱】"
			"雪狼": return "【喘息着，冰蓝色眼眸黯淡】"
			"石甲虫": return "【嘶鸣，甲壳裂开】"
			_: return "【气息微弱，摇摇欲坠】"
	else:
		match monster_id:
			"电狼": return "【绕着你踱步，电弧噼啪作响】"
			"雪狼": return "【低嗥着，寻找破绽】"
			"石甲虫": return "【缓缓逼近，甲壳泛着暗光】"
			_: return "【警惕地注视着你】"

# ============================================================
# 战斗气氛文本
# ============================================================

func generate_battle_flavor(event_type: String, enemy_name: String, extra: Dictionary, callback: Callable = func(_t): pass):
	if not Global.ai_battle_flavor_enabled:
		callback.call("")
		return

	if AIService and AIService.is_ai_available():
		var prompt = AIPrompts.get_battle_flavor_prompt(enemy_name, event_type, extra)
		var messages = [{"role": "user", "content": prompt}]
		var options = {"temperature": 0.9, "max_tokens": 80}
		AIService.get_active_provider().chat(messages, func(text: String, success: bool):
			if success and text != "":
				callback.call(text)
			else:
				callback.call(FallbackPresets.get_battle_flavor(event_type, enemy_name))
		, options)
	else:
		callback.call(FallbackPresets.get_battle_flavor(event_type, enemy_name))

# ============================================================
# 建议回复
# ============================================================

func generate_suggested_replies(npc_id: String, callback: Callable = func(_a): pass):
	var history = get_dialogue_history(npc_id)

	if AIService and AIService.is_ai_available():
		var prompt = AIPrompts.get_suggested_replies_prompt(npc_id, history)
		var messages = [
			{"role": "user", "content": prompt},
		]
		var options = {"temperature": 0.8, "max_tokens": 80}
		AIService.get_active_provider().chat(messages, func(text: String, success: bool):
			if success and text != "":
				var lines = text.split("\n")
				var replies = []
				for line in lines:
					var clean = line.strip_edges()
					# Remove numbering
					while clean.length() > 0 and (clean[0].is_valid_int() or clean.begins_with(".") or clean.begins_with("、") or clean.begins_with("-") or clean.begins_with("*")):
						clean = clean.substr(1).strip_edges()
					if clean.length() > 0 and clean.length() <= 20:
						replies.append(clean)
				if replies.size() >= 2:
					callback.call(replies.slice(0, 3))
					return
			# Fallback
			var quick_templates = AIPrompts.get_quick_reply_templates(npc_id)
			quick_templates.shuffle()
			callback.call(quick_templates.slice(0, 3))
		, options)
	else:
		var quick_templates = AIPrompts.get_quick_reply_templates(npc_id)
		quick_templates.shuffle()
		callback.call(quick_templates.slice(0, 3))

# ============================================================
# 意图分析
# ============================================================

func analyze_intent(text: String) -> String:
	return IntentParser.extract_intent(text)

func filter_ai_response(text: String, npc_id: String = "") -> Dictionary:
	return ContentFilter.filter_output(text, npc_id)

# ============================================================
# 通用对话（供 explore_manager 等调用）
# ============================================================

var _response_start_time: float = 0.0

var is_busy:
	get: return is_processing

func get_response_elapsed() -> float:
	if _response_start_time > 0:
		return (Time.get_ticks_msec() / 1000.0) - _response_start_time
	return 0.0

func chat(system_prompt: String, user_text: String, callback: Callable, context_id: String = ""):
	if not AIService or not AIService.is_ai_available():
		callback.call("", false, context_id)
		return
	var messages: Array = [
		{"role": "system", "content": system_prompt},
		{"role": "user", "content": user_text},
	]
	is_processing = true
	_response_start_time = Time.get_ticks_msec() / 1000.0
	var speed_opts = _get_speed_options()
	var options = {
		"temperature": speed_opts.get("temperature", DEFAULT_TEMPERATURE),
		"max_tokens": speed_opts.get("max_tokens", MAX_TOKENS),
	}
	AIService.get_active_provider().chat(messages, func(response_text: String, success: bool):
		is_processing = false
		_response_start_time = 0.0
		callback.call(response_text, success, context_id)
	, options)

var _chat_queue: Array = []

func queue_chat(system_prompt: String, user_text: String, callback: Callable, context_id: String = ""):
	if is_processing:
		_chat_queue.append({"system": system_prompt, "user": user_text, "callback": callback, "context_id": context_id})
	else:
		chat(system_prompt, user_text, callback, context_id)

func _process_queue():
	if _chat_queue.size() > 0 and not is_processing:
		var item = _chat_queue.pop_front()
		chat(item["system"], item["user"], item["callback"], item["context_id"])


# ============================================================
# 工具方法
# ============================================================

func _classify_input(text: String) -> String:
	if text == "" or text.length() < 3:
		return "generic"
	if "打" in text or "杀" in text or "死" in text:
		return "hostile"
	if "买" in text or "卖" in text or "价钱" in text or "交易" in text:
		return "trade"
	if "谢" in text or "好" in text or "朋友" in text or "一起" in text:
		return "friendly"
	return "generic"

func is_ai_available() -> bool:
	if not Global.ai_enabled:
		return false
	if AIService:
		return AIService.is_ai_available()
	return false

func force_stop():
	is_processing = false
	pending_requests = 0
