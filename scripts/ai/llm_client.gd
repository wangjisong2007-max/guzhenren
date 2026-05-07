extends Node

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
var pending_requests: Array = []
var last_check_time: float = 0.0
var cached_responses: Dictionary = {}
var http_node: HTTPRequest

signal ai_response_received(original_context: String, ai_text: String)
signal server_status_changed(available: bool)

func _ready():
	http_node = HTTPRequest.new()
	add_child(http_node)
	_populate_cache()
	check_server_availability()

func _process(_delta: float):
	if Time.get_ticks_msec() / 1000.0 - last_check_time > HEALTH_CHECK_INTERVAL:
		if not is_processing:
			check_server_availability()

func check_server_availability():
	var prev = server_available
	var req = HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(_result, code, _headers, _body):
		server_available = (code >= 200 and code < 500)
		if server_available != prev:
			emit_signal("server_status_changed", server_available)
		req.queue_free()
	)
	var err = req.request(HEALTH_URL)
	if err != OK:
		server_available = false
		if server_available != prev:
			emit_signal("server_status_changed", server_available)
		req.queue_free()
	last_check_time = Time.get_ticks_msec() / 1000.0

func is_server_ready() -> bool:
	return server_available

func chat(system_prompt: String, user_message: String, callback: Callable, context: String = ""):
	# 1. Check AICache first
	var cached = AICache.get_cached(system_prompt, user_message)
	if cached != "":
		callback.call(cached, true, context)
		return

	if is_processing:
		pending_requests.append({
			"system": system_prompt,
			"user": user_message,
			"callback": callback,
			"context": context
		})
		return

	# 2. Check if AIService reports disconnected
	if not AIService.is_ai_available():
		callback.call(get_cached_response(context), false, context)
		_process_next_request()
		return

	# 3. Retry protection
	if not AIAudit.track_retry(context):
		callback.call(get_cached_response(context), false, context)
		_process_next_request()
		return

	_send_request(system_prompt, user_message, callback, context)

func chat_with_npc(npc_id: String, user_message: String, context: Dictionary, callback: Callable):
	var prompt = AIPrompts.get_npc_prompt(npc_id)
	if context.has("player_rank"):
		prompt += "\n当前说话的是一位%d转蛊师。" % context["player_rank"]
	if context.has("extra"):
		prompt += "\n" + context["extra"]
	# Inject memory context
	prompt = AIMemory.inject_memory_context(npc_id, prompt)
	chat(prompt, user_message, callback, "npc_" + npc_id)

func chat_monster_action(monster_id: String, hp_ratio: float, callback: Callable):
	var prompt = AIPrompts.MONSTER_PROMPTS.get(monster_id, "你是一个%s，不会说话。只能输出动作描述。10字以内。用【】括起来。" % monster_id)
	var status_text = ""
	if hp_ratio > 0.7:
		status_text = "体力充沛，气势汹汹。"
	elif hp_ratio > 0.3:
		status_text = "受伤但仍在战斗。"
	else:
		status_text = "重伤，开始胆怯。"
	chat(prompt + "\n当前状态：" + status_text, "（描述你此刻的动作）", callback, "monster_action")

var is_busy: bool = false
var response_start_time: float = 0.0

func chat_stream(system_prompt: String, user_message: String, on_token: Callable, on_done: Callable, context: String = ""):
	var cached = AICache.get_cached(system_prompt, user_message)
	if cached != "":
		var chars = cached.split("")
		for ch in chars:
			if ch != "":
				on_token.call(ch)
		on_done.call(cached, true, context)
		return

	if not AIService.is_ai_available():
		var fallback = get_cached_response(context)
		for ch in fallback.split(""):
			if ch != "":
				on_token.call(ch)
		on_done.call(fallback, false, context)
		return

	is_busy = true
	response_start_time = Time.get_ticks_msec() / 1000.0

	var body = JSON.stringify({
		"messages": [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": user_message}
		],
		"temperature": _get_temperature(),
		"max_tokens": _get_max_tokens(),
		"stop": ["\n\n", "玩家：", "玩家:", "NPC：", "系统："],
		"stream": false
	})

	var headers = [
		"Content-Type: application/json; charset=utf-8",
		"Accept: application/json; charset=utf-8"
	]

	var req = HTTPRequest.new()
	add_child(req)

	var timed_out = false
	var timer = get_tree().create_timer(TIMEOUT_SECONDS)
	timer.timeout.connect(func():
		if not timed_out:
			timed_out = true
			req.cancel_request()
			req.queue_free()
			is_busy = false
			var fallback = get_cached_response(context)
			for ch in fallback.split(""):
				if ch != "":
					on_token.call(ch)
			on_done.call(fallback, false, context)
	)

	req.request_completed.connect(func(_result, code, _headers, body_bytes):
		if timed_out:
			return
		timed_out = true
		is_busy = false
		timer.timeout.disconnect(func(): pass)
		req.queue_free()

		if code == 200:
			var resp_body = body_bytes.get_string_from_utf8()
			var text = _extract_text(resp_body)
			if text != "":
				server_available = true
				AICache.set_cache(system_prompt, user_message, text)
				var chars = text.split("")
				for ch in chars:
					if ch != "":
						on_token.call(ch)
				on_done.call(text, true, context)
			else:
				var fallback = "（对方沉默不语）"
				for ch in fallback.split(""):
					if ch != "":
						on_token.call(ch)
				on_done.call(fallback, false, context)
		else:
			server_available = false
			var fallback = get_cached_response(context)
			for ch in fallback.split(""):
				if ch != "":
					on_token.call(ch)
			on_done.call(fallback, false, context)
	)

	var err = req.request(BASE_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		if not timed_out:
			timed_out = true
			is_busy = false
			req.queue_free()
			var fallback = get_cached_response(context)
			for ch in fallback.split(""):
				if ch != "":
					on_token.call(ch)
			on_done.call(fallback, false, context)

func get_response_elapsed() -> float:
	if is_busy:
		return Time.get_ticks_msec() / 1000.0 - response_start_time
	return -1.0

func queue_chat(system_prompt: String, user_message: String, callback: Callable, context: String = ""):
	pending_requests.append({
		"system": system_prompt,
		"user": user_message,
		"callback": callback,
		"context": context
	})

func _send_request(system_prompt: String, user_message: String, callback: Callable, context: String):
	is_processing = true
	var body = JSON.stringify({
		"messages": [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": user_message}
		],
		"temperature": _get_temperature(),
		"max_tokens": _get_max_tokens(),
		"stop": ["\n\n", "玩家：", "玩家:", "NPC：", "系统："],
		"stream": false
	})
	var headers = [
		"Content-Type: application/json; charset=utf-8",
		"Accept: application/json; charset=utf-8"
	]
	var req = HTTPRequest.new()
	add_child(req)

	var timed_out = false
	var timer = get_tree().create_timer(TIMEOUT_SECONDS)
	timer.timeout.connect(func():
		if not timed_out:
			timed_out = true
			req.cancel_request()
			req.queue_free()
			var fallback = get_cached_response(context)
			callback.call(fallback, false, context)
			emit_signal("ai_response_received", context, fallback)
			is_processing = false
			_process_next_request()
	)

	req.request_completed.connect(func(_result, code, _headers, body_bytes):
		if timed_out:
			return
		timed_out = true
		timer.timeout.disconnect(func(): pass)
		req.queue_free()

		if code == 200:
			AIAudit.reset_retry(context)
			var resp_body = body_bytes.get_string_from_utf8()
			var text = _extract_text(resp_body)
			if text != "":
				server_available = true
				AICache.set_cache(system_prompt, user_message, text)
				callback.call(text, true, context)
				emit_signal("ai_response_received", context, text)
			else:
				var fallback = "（对方沉默不语）"
				callback.call(fallback, false, context)
				emit_signal("ai_response_received", context, fallback)
		else:
			server_available = false
			var fallback = get_cached_response(context)
			callback.call(fallback, false, context)
			emit_signal("ai_response_received", context, fallback)

		is_processing = false
		_process_next_request()
	)

	var err = req.request(BASE_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		if not timed_out:
			timed_out = true
			req.queue_free()
			var fallback = get_cached_response(context)
			callback.call(fallback, false, context)
			emit_signal("ai_response_received", context, fallback)
			is_processing = false
			_process_next_request()

func _process_next_request():
	if pending_requests.size() > 0:
		var next_req = pending_requests.pop_front()
		chat(next_req["system"], next_req["user"], next_req["callback"], next_req["context"])

func _extract_text(body: String) -> String:
	var json = JSON.new()
	if json.parse(body) == OK:
		var data = json.get_data()
		if data is Dictionary and data.has("choices"):
			var choices = data["choices"]
			if choices is Array and choices.size() > 0:
				var first = choices[0]
				if first is Dictionary and first.has("message"):
					var msg = first["message"]
					if msg is Dictionary and msg.has("content"):
						return msg["content"].strip_edges()
	return ""

func get_cached_response(key: String) -> String:
	if cached_responses.has(key):
		return cached_responses[key]
	if key.begins_with("npc_"):
		var npc_id = key.replace("npc_", "")
		var name = npc_id
		if Global.npc_database.has(npc_id):
			name = Global.npc_database[npc_id].get("npc_name", npc_id)
		return "（%s看着你，沉默不语。）" % name
	return "（对方似乎不想说话。）"

func set_cached_response(key: String, text: String):
	cached_responses[key] = text

func _populate_cache():
	cached_responses["greeting"] = "你打了个招呼。"
	cached_responses["battle_flavor"] = ""
	cached_responses["monster_action"] = ""
	cached_responses["shop_greeting"] = "商队成员热情地招呼你。"
	cached_responses["rest_greeting"] = "守卫点了点头。"
	cached_responses["generic_fallback"] = "（对方没有回应。）"

	cached_responses["电狼_crit"] = "电狼发出震耳欲聋的嚎叫！"
	cached_responses["电狼_low_hp"] = "电狼踉跄后退，毛发上沾满血迹……"
	cached_responses["电狼_victory"] = "电狼发出最后一声哀嚎，倒在地上。"

	cached_responses["劫修_crit"] = "劫修的眼中闪过疯狂的光芒！"
	cached_responses["劫修_low_hp"] = "劫修捂住了伤口，神色慌乱。"
	cached_responses["劫修_victory"] = "劫修跪倒在地，气息消散。"

	cached_responses["雪狼_crit"] = "雪狼的冰蓝色眼眸燃烧着最后的野性！"
	cached_responses["雪狼_low_hp"] = "雪狼的呼吸变得急促，冰霜之力在减弱……"
	cached_responses["雪狼_victory"] = "雪狼倒在雪地中，冰息渐渐消散。"

	cached_responses["石甲虫_crit"] = "石甲虫的甲壳裂开，发出尖锐的嘶鸣！"
	cached_responses["石甲虫_low_hp"] = "石甲虫缩进破损的甲壳，瑟瑟发抖。"
	cached_responses["石甲虫_victory"] = "石甲虫翻了个身，六条腿蜷缩不动了。"

	cached_responses["正道追兵_crit"] = "正道追兵沉声道：'妖人，伏法吧！'"
	cached_responses["正道追兵_low_hp"] = "追兵擦去嘴角血迹：'正道……不会放过你……'"
	cached_responses["正道追兵_victory"] = "追兵倒地，手中令牌滑落在地。"

	cached_responses["魔道灭口者_crit"] = "魔道蛊师的眼中闪过残忍的笑意！"
	cached_responses["魔道灭口者_low_hp"] = "魔道蛊师低吼道：'想杀我？没那么容易……'"
	cached_responses["魔道灭口者_victory"] = "魔道蛊师气绝身亡，至死仍紧握着蛊虫。"

func _get_temperature() -> float:
	var mode = Global.ai_speed_mode if Global else "standard"
	return SPEED_MODES.get(mode, {}).get("temperature", 0.7)

func _get_max_tokens() -> int:
	var mode = Global.ai_speed_mode if Global else "standard"
	return SPEED_MODES.get(mode, {}).get("max_tokens", 150)

func kill_server() -> bool:
	var req = HTTPRequest.new()
	add_child(req)
	var killed = false
	req.request_completed.connect(func(_r, code, _h, _b):
		killed = (code == 200)
		req.queue_free()
	)
	var err = req.request("http://127.0.0.1:8080/shutdown", [], HTTPClient.METHOD_POST)
	if err != OK:
		req.queue_free()
		var output = []
		OS.execute("taskkill", ["/F", "/IM", "llama-server.exe"], output)
		killed = true
	server_available = false
	emit_signal("server_status_changed", false)
	return killed

func restart_server():
	# Kill existing server
	kill_server()
	# Wait briefly then relaunch via batch file
	var output = []
	var bat_path = ProjectSettings.globalize_path("res://start_ai_server.bat")
	OS.execute("cmd.exe", ["/c", "start", "/min", bat_path], output)
	# Reset state
	server_available = false
	is_processing = false
	pending_requests.clear()
	cached_responses.clear()
	_populate_cache()
