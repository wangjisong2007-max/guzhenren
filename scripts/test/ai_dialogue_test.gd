extends Node
class_name AIDialogueTester

## Automated AI dialogue tester — sends preset inputs and records replies.
## Attach to a Node, call run_test_suite().

const TEST_CASES: Array[Dictionary] = [
	{npc="白凝冰", input="你是谁？", expect_keywords=["白凝冰", "冰"], name="身份确认"},
	{npc="白凝冰", input="你为什么独自一人？", expect_keywords=["族", "寒"], name="背景询问"},
	{npc="白凝冰", input="你很强大。", expect_keywords=["哼", "当然", "知道"], name="实力夸奖"},
	{npc="铁若男", input="你在查什么案子？", expect_keywords=["贾", "金生", "血"], name="案件询问"},
	{npc="铁若男", input="我可以帮你。", expect_keywords=["警惕", "不用", "真的"], name="主动帮忙"},
	{npc="黑楼兰", input="王庭福地有什么？", expect_keywords=["传承", "巨阳", "宝藏"], name="福地询问"},
	{npc="黑楼兰", input="我可以和你一起闯！", expect_keywords=["有种", "实力", "好"], name="请缨同行"},
	{npc="贾富", input="你这有什么好东西？", expect_keywords=["货", "价", "买"], name="商人问货"},
	{npc="贾富", input="太贵了，便宜点。", expect_keywords=["赔", "便宜", "不行"], name="砍价"},
	{npc="电狼", input="（观察周围）", expect_keywords=["低吼", "注视", "警惕"], name="怪物动作"},
]

var results: Array = []
var current_index: int = 0
var start_time: float = 0.0
var log_file_path: String = "user://ai_dialogue_test_log.json"

signal test_suite_complete(summary: Dictionary)

func run_test_suite(on_progress: Callable = func(_i, _t, _s): pass) -> Dictionary:
	results.clear()
	current_index = 0
	start_time = Time.get_ticks_msec() / 1000.0

	for i in range(TEST_CASES.size()):
		var test = TEST_CASES[i]
		var result = await _run_single_test(test)
		result["index"] = i
		results.append(result)
		on_progress.call(i, test["name"], result["passed"])

	var elapsed = Time.get_ticks_msec() / 1000.0 - start_time
	var passed_count = 0
	var total_chars = 0
	for r in results:
		if r["passed"]:
			passed_count += 1
		total_chars += r.get("reply_length", 0)

	var summary = {
		"total": TEST_CASES.size(),
		"passed": passed_count,
		"failed": TEST_CASES.size() - passed_count,
		"pass_rate": float(passed_count) / float(TEST_CASES.size()) * 100.0,
		"elapsed_seconds": elapsed,
		"avg_reply_length": float(total_chars) / float(max(TEST_CASES.size(), 1)),
		"results": results,
	}
	_save_log(summary)
	emit_signal("test_suite_complete", summary)
	return summary

func _run_single_test(test: Dictionary) -> Dictionary:
	var npc_id = test["npc"]
	var user_input = test["input"]
	var expect_keywords: Array = test.get("expect_keywords", [])

	var prompt = AIPrompts.get_npc_prompt(npc_id)
	var t0 = Time.get_ticks_msec() / 1000.0

	var reply = await _send_and_wait(prompt, user_input)

	var elapsed = Time.get_ticks_msec() / 1000.0 - t0
	var reply_clean = reply.strip_edges()

	# Check for keyword containment
	var keyword_hits = 0
	for kw in expect_keywords:
		if kw in reply_clean:
			keyword_hits += 1
	var passed = keyword_hits >= 1

	# Check for off-topic patterns
	var off_topic = false
	for pattern in ContentFilter.OFF_TOPIC_PATTERNS:
		if pattern in reply_clean:
			off_topic = true
			passed = false
			break

	# Check for empty/gibberish
	var filter_result = ContentFilter.filter_output(reply_clean, npc_id)
	if filter_result.get("filtered", false):
		passed = false

	return {
		"npc": npc_id,
		"input": user_input,
		"test_name": test.get("name", ""),
		"reply": reply_clean,
		"reply_length": reply_clean.length(),
		"elapsed": elapsed,
		"keyword_hits": keyword_hits,
		"expect_keywords": expect_keywords,
		"off_topic": off_topic,
		"passed": passed,
	}

func _send_and_wait(prompt: String, user_input: String) -> String:
	var reply: String = ""
	var done: bool = false

	LLMClient.chat(prompt, user_input, func(text, _success, _ctx):
		reply = text
		done = true
	, "test_dialogue")

	# Wait up to 10 seconds
	var waited: float = 0.0
	while not done and waited < 10.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1

	if not done:
		return ""

	return reply

func _save_log(summary: Dictionary):
	var file = FileAccess.open(log_file_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(summary, "\t"))
		file.close()

func print_report(summary: Dictionary):
	print("=".repeat(50))
	print("  AI Dialogue Test Report")
	print("=".repeat(50))
	print("Passed: %d/%d (%.1f%%)" % [summary["passed"], summary["total"], summary["pass_rate"]])
	print("Elapsed: %.1fs | Avg reply: %.1f chars" % [summary["elapsed_seconds"], summary["avg_reply_length"]])
	print("-".repeat(50))
	for r in summary["results"]:
		var flag = "[PASS]" if r["passed"] else "[FAIL]"
		var line = "%s [%s] %s -> %s" % [flag, r["npc"], r["input"], r["reply"].left(40)]
		if not r["passed"]:
			line += " (keywords: %d/%d, off_topic: %s)" % [r["keyword_hits"], r["expect_keywords"].size(), str(r["off_topic"])]
		print(line)
	print("=".repeat(50))

func get_off_topic_rate(summary: Dictionary) -> float:
	var count = 0
	for r in summary["results"]:
		if r.get("off_topic", false):
			count += 1
	return float(count) / float(max(summary["total"], 1)) * 100.0

func get_avg_response_time(summary: Dictionary) -> float:
	var total = 0.0
	for r in summary["results"]:
		total += r.get("elapsed", 0.0)
	return total / float(max(summary["total"], 1))
