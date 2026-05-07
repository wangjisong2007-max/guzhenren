extends Node

class MemoryEntry:
	var type: String
	var content: String
	var importance: float
	var timestamp: int
	var last_recalled: int

	func _init(p_type: String, p_content: String, p_importance: float, p_timestamp: int):
		type = p_type
		content = p_content
		importance = p_importance
		timestamp = p_timestamp
		last_recalled = 0

var memories: Dictionary = {}
var max_memories_per_entity: int = 20
var compression_interval_days: int = 5
var last_compression_day: int = 0
var memory_injection_enabled: bool = true
var max_injection_count: int = 5

func add_memory(entity_id: String, mem_type: String, content: String, importance: float = 1.0):
	if not memories.has(entity_id):
		memories[entity_id] = []
	var entry = MemoryEntry.new(mem_type, content, clamp(importance, 0.1, 5.0), Global.world_day)
	memories[entity_id].append(entry)

	if memories[entity_id].size() > max_memories_per_entity:
		_compress_memories(entity_id)

func recall(entity_id: String, context_query: String = "", max_count: int = 5) -> Array:
	if not memories.has(entity_id):
		return []

	var entries: Array = memories[entity_id]
	var results: Array = []

	for entry in entries:
		var relevance = entry.importance
		if context_query != "":
			relevance += _keyword_match_score(entry.content, context_query)

		# Time-based decay
		var days_passed = Global.world_day - entry.timestamp
		var decay = 1.0 / (1.0 + days_passed * 0.1 / entry.importance)
		relevance *= decay

		# Boost recently recalled
		if entry.last_recalled > 0:
			var recall_recency = Global.world_day - entry.last_recalled
			if recall_recency <= 3:
				relevance *= 1.2

		results.append({"entry": entry, "score": relevance})

	results.sort_custom(func(a, b): return a["score"] > b["score"])

	var top: Array = []
	for i in range(min(max_count, results.size())):
		var entry = results[i]["entry"]
		entry.last_recalled = Global.world_day
		top.append(entry.content)
	return top

func recall_as_text(entity_id: String, context_query: String = "", max_count: int = -1) -> String:
	var count = max_count if max_count > 0 else max_injection_count
	var items = recall(entity_id, context_query, count)
	if items.size() == 0:
		return ""
	var text = "\n[记忆："
	for item in items:
		text += "· " + item + " "
	text += "]"
	return text

func inject_memory_context(npc_id: String, base_prompt: String) -> String:
	if not memory_injection_enabled:
		return base_prompt
	var mem_text = recall_as_text(npc_id, "", max_injection_count)
	if mem_text == "":
		return base_prompt
	return base_prompt + "\n" + mem_text + "\n请基于上述记忆与玩家互动，体现你们之间的过往。"

func add_dialogue_memory(npc_id: String, player_text: String, npc_text: String, importance: float = 1.0):
	var summary = _summarize_dialogue(npc_id, player_text, npc_text)
	add_memory(npc_id, "对话", summary, importance)

	# Also record a reciprocal memory for the player
	if not memories.has("player"):
		memories["player"] = []
	var player_summary = "与" + npc_id + "进行了一番对话"
	if npc_text.length() > 0:
		player_summary += "，" + npc_id + "说：" + npc_text.left(20)
	add_memory("player", "对话", player_summary, max(1.0, importance - 1.0))

func add_battle_memory(npc_id: String, outcome: String):
	var summary = ""
	var imp = 3.0
	match outcome:
		"victory": summary = "与你并肩作战并取得了胜利"
		"defeat": summary = "与你一同战斗但落败"
		"enemy_defeated":
			summary = "被你击败"
			imp = 4.0
		"enemy_fled": summary = "在你面前逃跑了"
		"player_victory":
			summary = "目睹你取得了战斗胜利"
			imp = 3.0
		"player_defeated":
			summary = "目睹你在战斗中落败"
			imp = 3.0
	add_memory(npc_id, "战斗", summary, imp)

func add_event_memory(entity_id: String, event_desc: String, importance: float = 2.0):
	add_memory(entity_id, "事件", event_desc, importance)
	# Also record world event memory
	add_memory("world", "事件", event_desc, importance)

func decay_all_memories():
	# Called on time advance — decay importance of old memories
	for entity_id in memories:
		var entries: Array = memories[entity_id]
		var to_remove = []
		for i in range(entries.size()):
			var entry = entries[i]
			var days = Global.world_day - entry.timestamp
			var decay_rate = 0.05 / entry.importance
			var decayed = entry.importance / (1.0 + days * decay_rate)
			if decayed < 0.1 and days > 30:
				to_remove.append(i)
		# Remove from end to maintain indices
		for i in range(to_remove.size() - 1, -1, -1):
			entries.remove_at(to_remove[i])
		memories[entity_id] = entries

	# Auto-compress if time has passed
	if Global.world_day - last_compression_day >= compression_interval_days:
		for entity_id in memories:
			if memories[entity_id].size() > max_memories_per_entity * 0.75:
				_compress_memories(entity_id)
		last_compression_day = Global.world_day

func _compress_memories(entity_id: String):
	var entries: Array = memories[entity_id]
	if entries.size() < 2:
		return

	# Sort by importance ascending (least important first for merging)
	entries.sort_custom(func(a, b): return a.importance < b.importance)

	# Only merge low-importance memories (below 4.0)
	var low_priority = []
	for entry in entries:
		if entry.importance < 4.0:
			low_priority.append(entry)

	if low_priority.size() >= 2:
		var merged = low_priority[0].content + "；" + low_priority[1].content
		if merged.length() > 60:
			merged = merged.left(57) + "…"
		low_priority[1].content = merged
		low_priority[1].importance = max(low_priority[0].importance, low_priority[1].importance) * 0.8
		entries.erase(low_priority[0])

	# Remove completely decayed memories
	var to_remove = []
	for i in range(entries.size()):
		var days = Global.world_day - entries[i].timestamp
		var decayed = entries[i].importance / (1.0 + days * 0.05)
		if decayed < 0.1:
			to_remove.append(i)
	for i in range(to_remove.size() - 1, -1, -1):
		entries.remove_at(to_remove[i])

	memories[entity_id] = entries

func _keyword_match_score(content: String, query: String) -> float:
	var score = 0.0
	var content_lower = content.to_lower()
	var query_words = query.to_lower().split(" ")
	for word in query_words:
		if word in content_lower:
			score += 1.0
	return score * 0.5

func _summarize_dialogue(npc_id: String, player_text: String, npc_text: String) -> String:
	var summary = ""
	if player_text.length() > 15:
		summary = "玩家谈及了" + player_text.left(15)
	else:
		summary = "玩家说：" + player_text
	if npc_text.length() > 20:
		summary += "，" + npc_id + "回应了相关话题"
	else:
		summary += "，" + npc_id + "说：" + npc_text.left(20)
	if summary.length() > 50:
		summary = summary.left(50)
	return summary

func get_entity_memory_count(entity_id: String) -> int:
	if memories.has(entity_id):
		return memories[entity_id].size()
	return 0

func get_total_memory_count() -> int:
	var count = 0
	for entries in memories.values():
		count += entries.size()
	return count

func clear_all():
	memories.clear()

func clear_entity(entity_id: String):
	if memories.has(entity_id):
		memories.erase(entity_id)

func serialize() -> Dictionary:
	var result = {}
	for entity_id in memories:
		var entries = []
		for entry in memories[entity_id]:
			entries.append({
				"type": entry.type,
				"content": entry.content,
				"importance": entry.importance,
				"timestamp": entry.timestamp,
			})
		result[entity_id] = entries
	return result

func deserialize(data: Dictionary):
	memories.clear()
	for entity_id in data:
		memories[entity_id] = []
		for ed in data[entity_id]:
			var entry = MemoryEntry.new(
				ed.get("type", ""),
				ed.get("content", ""),
				ed.get("importance", 1.0),
				ed.get("timestamp", Global.world_day)
			)
			memories[entity_id].append(entry)
