extends RefCounted
class_name AIProvider

var provider_id: String = "base"
var provider_name: String = "base"
var base_url: String = ""
var api_key: String = ""
var model_name: String = ""
var is_connected: bool = false

func _init(p_id: String = "base", p_name: String = "base", url: String = "", key: String = "", model: String = ""):
	provider_id = p_id
	provider_name = p_name
	base_url = url
	api_key = key
	model_name = model

func chat(messages: Array, callback: Callable, options: Dictionary = {}):
	return

func chat_stream(messages: Array, on_token: Callable, on_done: Callable, options: Dictionary = {}):
	return

func health_check(callback: Callable = func(_ok): return):
	callback.call(false)

func is_available() -> bool:
	return false

func get_name() -> String:
	return provider_name

func _http_get(url: String, headers: Array, callback: Callable):
	var req = HTTPRequest.new()
	Engine.get_main_loop().root.add_child(req)
	req.request_completed.connect(func(_r, code, _h, body):
		callback.call(code, body.get_string_from_utf8())
		req.queue_free())
	req.request(url, headers)

func _http_post(url: String, body: String, headers: Array, callback: Callable):
	var req = HTTPRequest.new()
	Engine.get_main_loop().root.add_child(req)
	req.request_completed.connect(func(_r, code, _h, resp_body):
		callback.call(code, resp_body.get_string_from_utf8())
		req.queue_free())
	var err = req.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		callback.call(0, "")
		req.queue_free()

# ============================================================
# LocalLlamaProvider — llama.cpp HTTP server
# ============================================================
class LocalLlamaProvider extends AIProvider:
	func _init(url: String = "http://127.0.0.1:8080/v1/chat/completions", model: String = "local-model"):
		super._init("local_llama", "本地 Llama", url, "", model)

	func chat(messages: Array, callback: Callable, options: Dictionary = {}):
		var body = JSON.stringify({
			"messages": messages,
			"temperature": options.get("temperature", 0.7),
			"max_tokens": options.get("max_tokens", 150),
			"stop": options.get("stop", ["\n\n", "玩家：", "玩家:"]),
			"stream": false
		})
		var headers = ["Content-Type: application/json; charset=utf-8"]
		_http_post(base_url, body, headers, func(code, resp):
			if code == 200:
				callback.call(_extract_content(resp), true)
			else:
				callback.call("", false))

	func chat_stream(messages: Array, on_token: Callable, on_done: Callable, options: Dictionary = {}):
		var body = JSON.stringify({
			"messages": messages,
			"temperature": options.get("temperature", 0.7),
			"max_tokens": options.get("max_tokens", 150),
			"stop": options.get("stop", ["\n\n"]),
			"stream": true
		})
		var headers = ["Content-Type: application/json; charset=utf-8"]
		# Fall back to non-streaming for llama.cpp if stream unsupported
		_http_post(base_url, body, headers, func(code, resp):
			if code == 200:
				var text = _extract_content(resp)
				if text != "":
					for ch in text.split(""):
						if ch != "":
							on_token.call(ch)
					on_done.call(text, true)
					return
			var fallback = "（对方沉默不语）"
			for ch in fallback.split(""):
				if ch != "":
					on_token.call(ch)
			on_done.call(fallback, false))

	func health_check(callback: Callable = func(_ok): return):
		_http_get("http://127.0.0.1:8080/health", [], func(code, _resp):
			is_connected = (code == 200)
			callback.call(is_connected))

	func is_available() -> bool:
		return true

	func _extract_content(resp: String) -> String:
		var json = JSON.new()
		if json.parse(resp) == OK:
			var data = json.get_data()
			if data is Dictionary and data.has("choices"):
				var choices = data["choices"]
				if choices is Array and choices.size() > 0:
					var msg = choices[0].get("message", {})
					return msg.get("content", "").strip_edges()
		return ""

# ============================================================
# OpenAICompatibleProvider — OpenAI / Ollama / OpenRouter
# ============================================================
class OpenAICompatibleProvider extends AIProvider:
	var _request_times: Array = []
	var _max_requests_per_minute: int = 20

	func _init(p_id: String = "openai", p_name: String = "OpenAI 兼容", url: String = "https://api.openai.com/v1/chat/completions", key: String = "", model: String = "gpt-3.5-turbo"):
		super._init(p_id, p_name, url, key, model)

	func chat(messages: Array, callback: Callable, options: Dictionary = {}):
		if not _check_rate_limit():
			callback.call("（请求过于频繁，请稍候……）", false)
			return
		var body = JSON.stringify({
			"model": model_name,
			"messages": messages,
			"temperature": options.get("temperature", 0.7),
			"max_tokens": options.get("max_tokens", 150),
			"stream": false
		})
		var headers = _build_headers()
		_http_post(base_url, body, headers, func(code, resp):
			if code == 200:
				var text = _extract_content(resp)
				if text != "":
					callback.call(text, true)
					return
			elif code == 429:
				callback.call("（API 请求速率限制，请稍后再试。）", false)
			else:
				callback.call("", false))

	func chat_stream(messages: Array, on_token: Callable, on_done: Callable, options: Dictionary = {}):
		# Non-streaming backend: get full response then simulate token-by-token
		chat(messages, func(text, ok):
			if ok and text != "":
				for ch in text.split(""):
					if ch != "":
						on_token.call(ch)
				on_done.call(text, true)
			else:
				on_done.call("", false)
		, options)

	func health_check(callback: Callable = func(_ok): return):
		if api_key == "" or base_url == "":
			is_connected = false
			callback.call(false)
			return
		# Lightweight check: list models or send minimal request
		var test_body = JSON.stringify({
			"model": model_name,
			"messages": [{"role": "user", "content": "1"}],
			"max_tokens": 1
		})
		_http_post(base_url, test_body, _build_headers(), func(code, _resp):
			is_connected = (code == 200)
			callback.call(is_connected))

	func is_available() -> bool:
		return api_key != "" and base_url != ""

	func _build_headers() -> Array:
		var h = ["Content-Type: application/json; charset=utf-8"]
		if api_key != "":
			h.append("Authorization: Bearer " + api_key)
		return h

	func _extract_content(resp: String) -> String:
		var json = JSON.new()
		if json.parse(resp) == OK:
			var data = json.get_data()
			if data is Dictionary:
				if data.has("choices"):
					var choices = data["choices"]
					if choices is Array and choices.size() > 0:
						return choices[0].get("message", {}).get("content", "").strip_edges()
		return ""

	func _check_rate_limit() -> bool:
		var now = Time.get_ticks_msec() / 1000.0
		_request_times = _request_times.filter(func(t): return now - t < 60.0)
		if _request_times.size() >= _max_requests_per_minute:
			return false
		_request_times.append(now)
		return true

# ============================================================
# ClaudeProvider — Anthropic Messages API
# ============================================================
class ClaudeProvider extends AIProvider:
	func _init(url: String = "https://api.anthropic.com/v1/messages", key: String = "", model: String = "claude-sonnet-4-6"):
		super._init("claude", "Claude", url, key, model)

	func chat(messages: Array, callback: Callable, options: Dictionary = {}):
		# Convert OpenAI-style messages to Anthropic format
		var system_prompt = ""
		var user_messages: Array = []
		for msg in messages:
			if msg["role"] == "system":
				system_prompt += msg["content"] + "\n"
			else:
				user_messages.append({"role": msg["role"], "content": msg["content"]})

		var body = JSON.stringify({
			"model": model_name,
			"max_tokens": options.get("max_tokens", 150),
			"system": system_prompt.strip_edges(),
			"messages": user_messages,
			"temperature": options.get("temperature", 0.7),
		})

		var headers = [
			"Content-Type: application/json; charset=utf-8",
			"x-api-key: " + api_key,
			"anthropic-version: 2023-06-01"
		]

		_http_post(base_url, body, headers, func(code, resp):
			if code == 200:
				var json = JSON.new()
				if json.parse(resp) == OK:
					var data = json.get_data()
					if data is Dictionary and data.has("content"):
						var content_blocks = data["content"]
						if content_blocks is Array and content_blocks.size() > 0:
							var text = content_blocks[0].get("text", "").strip_edges()
							if text != "":
								callback.call(text, true)
								return
			callback.call("", false))

	func is_available() -> bool:
		return api_key != "" and base_url != ""

	func health_check(callback: Callable = func(_ok): return):
		if api_key == "":
			is_connected = false
			callback.call(false)
			return
		var test_body = JSON.stringify({
			"model": model_name,
			"max_tokens": 1,
			"messages": [{"role": "user", "content": "1"}]
		})
		var headers = [
			"Content-Type: application/json",
			"x-api-key: " + api_key,
			"anthropic-version: 2023-06-01"
		]
		_http_post(base_url, test_body, headers, func(code, _resp):
			is_connected = (code == 200)
			callback.call(is_connected))

# ============================================================
# OllamaProvider — local Ollama
# ============================================================
class OllamaProvider extends AIProvider:
	func _init(url: String = "http://127.0.0.1:11434/api/chat", model: String = "qwen2.5:1.5b"):
		super._init("ollama", "Ollama", url, "", model)

	func chat(messages: Array, callback: Callable, options: Dictionary = {}):
		var body = JSON.stringify({
			"model": model_name,
			"messages": messages,
			"stream": false,
			"options": {
				"temperature": options.get("temperature", 0.7),
				"num_predict": options.get("max_tokens", 150),
			}
		})
		var headers = ["Content-Type: application/json"]
		_http_post(base_url, body, headers, func(code, resp):
			if code == 200:
				var json = JSON.new()
				if json.parse(resp) == OK:
					var data = json.get_data()
					if data is Dictionary and data.has("message"):
						var text = data["message"].get("content", "").strip_edges()
						if text != "":
							callback.call(text, true)
							return
			callback.call("", false))

	func health_check(callback: Callable = func(_ok): return):
		_http_get(base_url.replace("/api/chat", "/api/tags"), [], func(code, _resp):
			is_connected = (code == 200)
			callback.call(is_connected))

	func is_available() -> bool:
		return true

# ============================================================
# FallbackProvider — offline preset text
# ============================================================
class FallbackProvider extends AIProvider:
	func _init():
		super._init("fallback", "离线模式（预设文本）")

	func chat(messages: Array, callback: Callable, options: Dictionary = {}):
		var last_msg = ""
		var npc_id = "default"
		for msg in messages:
			if msg.get("role", "") == "user":
				last_msg = msg.get("content", "")
			elif msg.get("role", "") == "system":
				# Try to extract NPC name from system prompt
				for name in ["白凝冰", "黑楼兰", "铁若男", "铁血冷", "贾富", "古月一代"]:
					if name in msg.get("content", ""):
						npc_id = name
						break
		var fallback = FallbackPresets.get_npc_reply(npc_id, _classify_input(last_msg))
		callback.call(fallback, false)

	func chat_stream(messages: Array, on_token: Callable, on_done: Callable, options: Dictionary = {}):
		chat(messages, func(text, ok):
			for ch in text.split(""):
				if ch != "":
					on_token.call(ch)
			on_done.call(text, false)
		, options)

	func is_available() -> bool:
		return true

	func _classify_input(text: String) -> String:
		if text == "" or text.length() < 3:
			return "generic"
		if "打" in text or "杀" in text or "死" in text:
			return "hostile"
		if "买" in text or "卖" in text or "价钱" in text:
			return "trade"
		if "谢" in text or "好" in text or "朋友" in text:
			return "friendly"
		return "generic"
