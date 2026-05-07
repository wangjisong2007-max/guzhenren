extends Node

var cache: Dictionary = {}
var max_cache_size: int = 200

func get_cached(system: String, user: String) -> String:
	var key = _hash(system.left(100) + user.left(100))
	return cache.get(key, "")

func set_cache(system: String, user: String, reply: String):
	if cache.size() >= max_cache_size:
		cache.clear()
	var key = _hash(system.left(100) + user.left(100))
	cache[key] = reply

func has_cache(system: String, user: String) -> bool:
	var key = _hash(system.left(100) + user.left(100))
	return cache.has(key)

func clear_cache():
	cache.clear()

func _hash(text: String) -> String:
	return text.sha256_text()
