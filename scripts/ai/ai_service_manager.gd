extends Node

var is_connected: bool = false
var is_checking: bool = false
var model_name: String = ""
var health_check_timer: Timer
var consecutive_failures: int = 0
var ai_enabled: bool = true
var degradation_level: int = 0

# Provider registry
var providers: Dictionary = {}
var active_provider: AIProvider = null
var active_provider_id: String = "local_llama"

signal connection_changed(connected: bool)
signal degradation_changed(level: int)
signal status_changed(status_text: String, status_color: Color)
signal provider_changed(provider_id: String)

func _ready():
	_init_providers()
	health_check_timer = Timer.new()
	health_check_timer.wait_time = 3.0
	health_check_timer.one_shot = false
	health_check_timer.timeout.connect(_check_health)
	add_child(health_check_timer)
	health_check_timer.start()
	_check_health()

func _init_providers():
	providers["local_llama"] = AIProvider.LocalLlamaProvider.new()
	providers["ollama"] = AIProvider.OllamaProvider.new()
	providers["openai"] = AIProvider.OpenAICompatibleProvider.new("openai", "OpenAI", "https://api.openai.com/v1/chat/completions", "", "gpt-4o-mini")
	providers["claude"] = AIProvider.ClaudeProvider.new()
	providers["fallback"] = AIProvider.FallbackProvider.new()
	active_provider = providers["local_llama"]
	active_provider_id = "local_llama"

func set_active_provider(provider_id: String):
	if not providers.has(provider_id):
		return
	active_provider = providers[provider_id]
	active_provider_id = provider_id
	is_connected = false
	model_name = active_provider.model_name
	_check_health()
	emit_signal("provider_changed", provider_id)
	emit_signal("status_changed", get_status_text(), get_status_color())

func get_active_provider() -> AIProvider:
	return active_provider

func get_available_providers() -> Array:
	var list = []
	for pid in providers:
		list.append({"id": pid, "name": providers[pid].get_name()})
	return list

func _check_health():
	if active_provider == null:
		return
	is_checking = true
	emit_signal("status_changed", get_status_text(), get_status_color())
	var prev = is_connected

	active_provider.health_check(func(ok: bool):
		is_connected = ok
		is_checking = false
		if is_connected:
			consecutive_failures = 0
			model_name = active_provider.model_name
			if not prev:
				warm_up_model()
		else:
			consecutive_failures += 1
			# Auto-switch to fallback after 3 consecutive failures
			if consecutive_failures >= 3 and active_provider_id != "fallback":
				var prev_provider = active_provider_id
				set_active_provider("fallback")
				AIAudit.log_violation("system", "auto_fallback", "Switched from %s after %d failures" % [prev_provider, consecutive_failures])
		if is_connected != prev:
			emit_signal("connection_changed", is_connected)
		emit_signal("status_changed", get_status_text(), get_status_color())
		if consecutive_failures >= 2 and degradation_level < 2:
			degradation_level = 2
			emit_signal("degradation_changed", degradation_level)
	)

func _fetch_model_name():
	# Provider already has model_name set during init
	if active_provider and active_provider.model_name != "":
		model_name = active_provider.model_name

func warm_up_model():
	if not is_connected or active_provider == null:
		return
	active_provider.chat([{"role": "user", "content": "1"}], func(_text, _ok):
		if model_name == "" and active_provider.model_name != "":
			model_name = active_provider.model_name
		emit_signal("status_changed", get_status_text(), get_status_color())
	, {"temperature": 0.0, "max_tokens": 1})

func get_status_text() -> String:
	if not ai_enabled:
		return "AI: 已强制关闭"
	if is_checking:
		return "AI: 连接中..."
	if is_connected:
		var display_model = model_name if model_name != "" else (active_provider.model_name if active_provider else "unknown")
		var provider_label = active_provider.get_name() if active_provider else ""
		return "AI: 在线 [%s] (%s)" % [provider_label, display_model]
	return "AI: 离线 (可继续游戏)"

func get_status_color() -> Color:
	if not ai_enabled:
		return Color(0.5, 0.5, 0.5, 1)
	if is_checking:
		return Color(0.9, 0.8, 0.2, 1)
	if is_connected:
		return Color(0.2, 1.0, 0.2, 1)
	return Color(1.0, 0.3, 0.3, 1)

func force_disable_ai():
	ai_enabled = false
	is_connected = false
	emit_signal("connection_changed", false)

func force_enable_ai():
	ai_enabled = true

func is_ai_available() -> bool:
	if not ai_enabled:
		return false
	if active_provider is AIProvider.FallbackProvider:
		return false
	return active_provider != null and active_provider.is_available() and is_connected

func try_reconnect() -> bool:
	_check_health()
	return is_connected
