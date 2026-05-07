extends Node

var log_entries: Array = []
var max_entries: int = 200
var npc_violation_count: Dictionary = {}
var request_retry_count: Dictionary = {}
var max_retries: int = 3

## Full request logging
func log_request(npc_id: String, user_input: String, ai_raw_output: String, was_filtered: bool, filtered_output: String = ""):
	var entry = {
		"timestamp": Time.get_datetime_string_from_system(),
		"game_day": Global.world_day,
		"npc_id": npc_id,
		"user_input": user_input.left(100),
		"ai_output": ai_raw_output.left(150),
		"was_filtered": was_filtered,
		"filtered_output": filtered_output.left(150),
	}
	log_entries.push_front(entry)
	if log_entries.size() > max_entries:
		log_entries.pop_back()

	if was_filtered:
		_increment_violation(npc_id)

## Violation logging (output filter triggered)
func log_violation(npc_id: String, reason: String, detail: String):
	var entry = {
		"timestamp": Time.get_datetime_string_from_system(),
		"game_day": Global.world_day,
		"npc_id": npc_id,
		"type": "violation",
		"reason": reason,
		"detail": detail.left(100),
	}
	log_entries.push_front(entry)
	if log_entries.size() > max_entries:
		log_entries.pop_back()

	_increment_violation(npc_id)

## Check if NPC should be degraded to preset texts (3+ violations in same day)
func should_degrade_npc(npc_id: String) -> bool:
	if not npc_violation_count.has(npc_id):
		return false
	var info = npc_violation_count[npc_id]
	if info["day"] != Global.world_day:
		# Reset count on new day
		npc_violation_count[npc_id] = {"count": 0, "day": Global.world_day}
		return false
	return info["count"] >= 3

## Request retry tracking
func track_retry(context: String) -> bool:
	if not request_retry_count.has(context):
		request_retry_count[context] = 0
	request_retry_count[context] += 1
	if request_retry_count[context] >= max_retries:
		log_violation("system", "max_retries_exceeded", context)
		return false  # Should stop retrying
	return true  # Can retry

func reset_retry(context: String):
	if request_retry_count.has(context):
		request_retry_count.erase(context)

## Query functions
func get_recent_logs(count: int = 20) -> Array:
	var result: Array = []
	for i in range(min(count, log_entries.size())):
		result.append(log_entries[i])
	return result

func get_recent_summaries(count: int = 20) -> Array:
	# Returns lightweight summaries for settings panel display
	var result: Array = []
	for i in range(min(count, log_entries.size())):
		var entry = log_entries[i]
		var summary = "第%d天 | %s | %s" % [entry.get("game_day", 0), entry.get("npc_id", "?"), _type_label(entry)]
		result.append(summary)
	return result

func get_violation_count(npc_id: String = "") -> int:
	if npc_id == "":
		var total = 0
		for info in npc_violation_count.values():
			if info["day"] == Global.world_day:
				total += info["count"]
		return total
	if npc_violation_count.has(npc_id):
		var info = npc_violation_count[npc_id]
		if info["day"] == Global.world_day:
			return info["count"]
	return 0

func clear_logs():
	log_entries.clear()
	npc_violation_count.clear()
	request_retry_count.clear()

func _increment_violation(npc_id: String):
	if not npc_violation_count.has(npc_id):
		npc_violation_count[npc_id] = {"count": 0, "day": Global.world_day}
	if npc_violation_count[npc_id]["day"] == Global.world_day:
		npc_violation_count[npc_id]["count"] += 1
	else:
		npc_violation_count[npc_id] = {"count": 1, "day": Global.world_day}

func _type_label(entry: Dictionary) -> String:
	if entry.get("type", "") == "violation":
		return "[违规]" + entry.get("reason", "")
	return "[请求]" + ("已过滤" if entry.get("was_filtered", false) else "通过")
