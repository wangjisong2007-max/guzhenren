extends RefCounted
class_name AIConfig

## Securely stores and retrieves API keys with XOR encryption derived from device ID.

const CONFIG_PATH = "user://ai_config.cfg"
var cached_keys: Dictionary = {}

static func save_api_key(provider_id: String, api_key: String):
	var config = _load_config()
	if api_key == "":
		config.erase(provider_id)
	else:
		config[provider_id] = _encrypt(api_key)
	_save_config(config)

static func load_api_key(provider_id: String) -> String:
	var config = _load_config()
	if config.has(provider_id):
		return _decrypt(config[provider_id])
	return ""

static func save_setting(key: String, value):
	var config = _load_config()
	config[key] = value
	_save_config(config)

static func load_setting(key: String, default = null):
	var config = _load_config()
	return config.get(key, default)

static func clear_all_settings():
	_save_config({})

static func _encrypt(text: String) -> String:
	var key = _derive_key()
	var result = PackedByteArray()
	var text_bytes = text.to_utf8_buffer()
	for i in range(text_bytes.size()):
		result.append(text_bytes[i] ^ key[i % key.size()])
	return Marshalls.utf8_to_base64(result)

static func _decrypt(encrypted: String) -> String:
	var key = _derive_key()
	var bytes = Marshalls.base64_to_utf8(encrypted).to_utf8_buffer()
	var result = PackedByteArray()
	for i in range(bytes.size()):
		result.append(bytes[i] ^ key[i % key.size()])
	return result.get_string_from_utf8()

static func _derive_key() -> PackedByteArray:
	var device_id = OS.get_unique_id()
	var key = device_id.sha256_text().to_utf8_buffer()
	return key

static func _load_config() -> Dictionary:
	if FileAccess.file_exists(CONFIG_PATH):
		var file = FileAccess.open(CONFIG_PATH, FileAccess.READ)
		if file:
			var content = file.get_as_text()
			file.close()
			var json = JSON.new()
			if json.parse(content) == OK:
				var data = json.get_data()
				if data is Dictionary:
					return data
	return {}

static func _save_config(config: Dictionary):
	var file = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(config))
		file.close()
