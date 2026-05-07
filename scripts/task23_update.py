#!/usr/bin/env python3
"""Apply Task 23 edits to explore_manager.gd - handles CRLF properly"""
import io

FILE = r'F:\guzhenren\guzhenren\scripts\managers\explore_manager.gd'

with open(FILE, 'rb') as f:
    content = f.read()

# Decode but keep track of line endings
text = content.decode('utf-8')
uses_crlf = '\r\n' in text
nl = '\r\n' if uses_crlf else '\n'
print(f'File uses CRLF: {uses_crlf}')

changes = 0

# ============================================================
# 1. Add NPC portrait placeholder to dialogue panel
# ============================================================
old1 = '\tdialogue_npc_label.add_theme_color_override("font_color", Color(0.9, 0.7, 0.2, 1))'
new1 = '\tdialogue_npc_label.add_theme_color_override("font_color", Color(0.9, 0.7, 0.2, 1))\r\n\r\n\tvar portrait = ColorRect.new()\r\n\tportrait.name = "NPCPortrait"\r\n\tportrait.color = Color(0.2, 0.2, 0.3, 1)\r\n\tportrait.custom_minimum_size = Vector2(64, 64)\r\n\tportrait.size = Vector2(64, 64)\r\n\tportrait.position = Vector2(bg.size.x - 80, 10)\r\n\tbg.add_child(portrait)' if uses_crlf else '\tdialogue_npc_label.add_theme_color_override("font_color", Color(0.9, 0.7, 0.2, 1))\n\n\tvar portrait = ColorRect.new()\n\tportrait.name = "NPCPortrait"\n\tportrait.color = Color(0.2, 0.2, 0.3, 1)\n\tportrait.custom_minimum_size = Vector2(64, 64)\n\tportrait.size = Vector2(64, 64)\n\tportrait.position = Vector2(bg.size.x - 80, 10)\n\tbg.add_child(portrait)'

if old1 in text:
    text = text.replace(old1, new1)
    changes += 1
    print('OK: portrait placeholder')
else:
    print('FAIL: portrait placeholder')

# ============================================================
# 2. Add content filtering to _on_dialogue_send
# ============================================================
old2 = '\t\t_add_dialogue_entry("你", text)\r\n\t\tdialogue_input.text = ""\r\n\t\tdialogue_history.append({"role": "user", "content": text})\r\n\r\n\t\tvar intent = IntentParser.extract_intent(text)\r\n\t\tif intent != "conversation":\r\n\t\t\t_handle_dialogue_intent(intent)\r\n\t\t\treturn\r\n\r\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)' if uses_crlf else ''

if not old2:
    old2 = '\t\t_add_dialogue_entry("你", text)\n\t\tdialogue_input.text = ""\n\t\tdialogue_history.append({"role": "user", "content": text})\n\n\t\tvar intent = IntentParser.extract_intent(text)\n\t\tif intent != "conversation":\n\t\t\t_handle_dialogue_intent(intent)\n\t\t\treturn\n\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)'

new2 = '\t\tvar filtered = ContentFilter.sanitize_input(text)\r\n\t\tif filtered["blocked"]:\r\n\t\t\t_add_dialogue_entry("系统", "（你的话被咽了回去。）")\r\n\t\t\tdialogue_input.text = ""\r\n\t\t\treturn\r\n\t\ttext = filtered["text"]\r\n\r\n\t\t_add_dialogue_entry("你", text)\r\n\t\tdialogue_input.text = ""\r\n\t\tdialogue_history.append({"role": "user", "content": text})\r\n\r\n\t\tvar intent = IntentParser.extract_intent(text)\r\n\t\tif intent != "conversation":\r\n\t\t\t_handle_dialogue_intent(intent)\r\n\t\t\treturn\r\n\r\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)' if uses_crlf else '\t\tvar filtered = ContentFilter.sanitize_input(text)\n\t\tif filtered["blocked"]:\n\t\t\t_add_dialogue_entry("系统", "（你的话被咽了回去。）")\n\t\t\tdialogue_input.text = ""\n\t\t\treturn\n\t\ttext = filtered["text"]\n\n\t\t_add_dialogue_entry("你", text)\n\t\tdialogue_input.text = ""\n\t\tdialogue_history.append({"role": "user", "content": text})\n\n\t\tvar intent = IntentParser.extract_intent(text)\n\t\tif intent != "conversation":\n\t\t\t_handle_dialogue_intent(intent)\n\t\t\treturn\n\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)'

if old2 and old2 in text:
    text = text.replace(old2, new2)
    changes += 1
    print('OK: content filter in _on_dialogue_send')
else:
    print('FAIL: _on_dialogue_send - trying alternate approach')
    # Try finding just the key line
    marker2 = '_add_dialogue_entry("你", text)'
    if marker2 in text:
        print('  marker found, but replacement failed')

# ============================================================
# 3. Add content filtering to _on_dialogue_reply
# ============================================================
old3 = '\t\t_add_dialogue_entry("你", text)\r\n\t\tdialogue_history.append({"role": "user", "content": text})\r\n\r\n\t\tvar intent = IntentParser.extract_intent(text)\r\n\t\tif intent != "conversation":\r\n\t\t\t_handle_dialogue_intent(intent)\r\n\t\t\treturn\r\n\r\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)' if uses_crlf else ''

if not old3:
    old3 = '\t\t_add_dialogue_entry("你", text)\n\t\tdialogue_history.append({"role": "user", "content": text})\n\n\t\tvar intent = IntentParser.extract_intent(text)\n\t\tif intent != "conversation":\n\t\t\t_handle_dialogue_intent(intent)\n\t\t\treturn\n\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)'

new3 = '\t\tvar filtered = ContentFilter.sanitize_input(text)\r\n\t\tif filtered["blocked"]:\r\n\t\t\t_add_dialogue_entry("系统", "（你的话被咽了回去。）")\r\n\t\t\treturn\r\n\t\ttext = filtered["text"]\r\n\r\n\t\t_add_dialogue_entry("你", text)\r\n\t\tdialogue_history.append({"role": "user", "content": text})\r\n\r\n\t\tvar intent = IntentParser.extract_intent(text)\r\n\t\tif intent != "conversation":\r\n\t\t\t_handle_dialogue_intent(intent)\r\n\t\t\treturn\r\n\r\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)' if uses_crlf else '\t\tvar filtered = ContentFilter.sanitize_input(text)\n\t\tif filtered["blocked"]:\n\t\t\t_add_dialogue_entry("系统", "（你的话被咽了回去。）")\n\t\t\treturn\n\t\ttext = filtered["text"]\n\n\t\t_add_dialogue_entry("你", text)\n\t\tdialogue_history.append({"role": "user", "content": text})\n\n\t\tvar intent = IntentParser.extract_intent(text)\n\t\tif intent != "conversation":\n\t\t\t_handle_dialogue_intent(intent)\n\t\t\treturn\n\n\t\tvar prompt = AIPrompts.get_npc_prompt(dialogue_npc_id)'

if old3 and old3 in text:
    text = text.replace(old3, new3)
    changes += 1
    print('OK: content filter in _on_dialogue_reply')
else:
    print('FAIL: _on_dialogue_reply')

# ============================================================
# 4. Add OutputFilter + audit to _on_dialogue_ai_response
# ============================================================
old4 = '\t\tvar filtered = IntentParser.filter_response(ai_text)\r\n\t\tvar display_text = ai_text\r\n\t\tif filtered != "":\r\n\t\t\tdisplay_text = filtered' if uses_crlf else '\t\tvar filtered = IntentParser.filter_response(ai_text)\n\t\tvar display_text = ai_text\n\t\tif filtered != "":\n\t\t\tdisplay_text = filtered'

new4 = '\t\tvar cf_result = ContentFilter.filter_output(ai_text, dialogue_npc_id)\r\n\t\tvar was_filtered = cf_result["filtered"]\r\n\t\tvar display_text = cf_result["text"]\r\n\t\tvar intent_filtered = IntentParser.filter_response(display_text)\r\n\t\tif intent_filtered != "":\r\n\t\t\tdisplay_text = intent_filtered\r\n\t\t\twas_filtered = true\r\n\r\n\t\tvar last_user_msg = ""\r\n\t\tfor i in range(dialogue_history.size() - 1, -1, -1):\r\n\t\t\tif dialogue_history[i]["role"] == "user":\r\n\t\t\t\tlast_user_msg = dialogue_history[i]["content"]\r\n\t\t\t\tbreak\r\n\t\tAIAudit.log_request(dialogue_npc_id, last_user_msg, ai_text, was_filtered, display_text)' if uses_crlf else '\t\tvar cf_result = ContentFilter.filter_output(ai_text, dialogue_npc_id)\n\t\tvar was_filtered = cf_result["filtered"]\n\t\tvar display_text = cf_result["text"]\n\t\tvar intent_filtered = IntentParser.filter_response(display_text)\n\t\tif intent_filtered != "":\n\t\t\tdisplay_text = intent_filtered\n\t\t\twas_filtered = true\n\n\t\tvar last_user_msg = ""\n\t\tfor i in range(dialogue_history.size() - 1, -1, -1):\n\t\t\tif dialogue_history[i]["role"] == "user":\n\t\t\t\tlast_user_msg = dialogue_history[i]["content"]\n\t\t\t\tbreak\n\t\tAIAudit.log_request(dialogue_npc_id, last_user_msg, ai_text, was_filtered, display_text)'

if old4 in text:
    text = text.replace(old4, new4)
    changes += 1
    print('OK: output filter + audit in _on_dialogue_ai_response')
else:
    print('FAIL: _on_dialogue_ai_response')

# ============================================================
# 5. Add 8-round dialogue limit + memory
# ============================================================
old5 = '\t\tdialogue_history.append({"role": "assistant", "content": display_text})\r\n\t\t_add_dialogue_entry(name, display_text)\r\n\r\n\t\tif dialogue_history.size() <= 3:' if uses_crlf else '\t\tdialogue_history.append({"role": "assistant", "content": display_text})\n\t\t_add_dialogue_entry(name, display_text)\n\n\t\tif dialogue_history.size() <= 3:'

new5 = '\t\tdialogue_history.append({"role": "assistant", "content": display_text})\r\n\t\t_add_dialogue_entry(name, display_text)\r\n\r\n\t\t# Save to persistent store\r\n\t\tif not Global.dialogue_history_store.has(dialogue_npc_id):\r\n\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = []\r\n\t\tGlobal.dialogue_history_store[dialogue_npc_id].append({"role": "assistant", "content": display_text})\r\n\t\tif Global.dialogue_history_store[dialogue_npc_id].size() > 30:\r\n\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = Global.dialogue_history_store[dialogue_npc_id].slice(-20)\r\n\r\n\t\t# Auto-add AI memory\r\n\t\tif last_user_msg != "":\r\n\t\t\tAIMemory.add_dialogue_memory(dialogue_npc_id, last_user_msg, display_text)\r\n\r\n\t\t# 8-round dialogue limit\r\n\t\tvar user_turns = 0\r\n\t\tfor entry in dialogue_history:\r\n\t\t\tif entry["role"] == "user":\r\n\t\t\t\tuser_turns += 1\r\n\t\tif user_turns >= 8:\r\n\t\t\t_add_dialogue_entry("系统", "【%s看了看天色，表示该告辞了。】" % name)\r\n\t\t\tawait get_tree().create_timer(1.5).timeout\r\n\t\t\t_close_dialogue()\r\n\t\t\treturn\r\n\r\n\t\t# Check NPC degradation\r\n\t\tif AIAudit.should_degrade_npc(dialogue_npc_id):\r\n\t\t\t_add_dialogue_entry("系统", "【%s心不在焉，不再回应AI生成。】" % name)\r\n\r\n\t\tif dialogue_history.size() <= 3:' if uses_crlf else '\t\tdialogue_history.append({"role": "assistant", "content": display_text})\n\t\t_add_dialogue_entry(name, display_text)\n\n\t\t# Save to persistent store\n\t\tif not Global.dialogue_history_store.has(dialogue_npc_id):\n\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = []\n\t\tGlobal.dialogue_history_store[dialogue_npc_id].append({"role": "assistant", "content": display_text})\n\t\tif Global.dialogue_history_store[dialogue_npc_id].size() > 30:\n\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = Global.dialogue_history_store[dialogue_npc_id].slice(-20)\n\n\t\t# Auto-add AI memory\n\t\tif last_user_msg != "":\n\t\t\tAIMemory.add_dialogue_memory(dialogue_npc_id, last_user_msg, display_text)\n\n\t\t# 8-round dialogue limit\n\t\tvar user_turns = 0\n\t\tfor entry in dialogue_history:\n\t\t\tif entry["role"] == "user":\n\t\t\t\tuser_turns += 1\n\t\tif user_turns >= 8:\n\t\t\t_add_dialogue_entry("系统", "【%s看了看天色，表示该告辞了。】" % name)\n\t\t\tawait get_tree().create_timer(1.5).timeout\n\t\t\t_close_dialogue()\n\t\t\treturn\n\n\t\t# Check NPC degradation\n\t\tif AIAudit.should_degrade_npc(dialogue_npc_id):\n\t\t\t_add_dialogue_entry("系统", "【%s心不在焉，不再回应AI生成。】" % name)\n\n\t\tif dialogue_history.size() <= 3:'

if old5 in text:
    text = text.replace(old5, new5)
    changes += 1
    print('OK: 8-round limit + memory + degradation')
else:
    print('FAIL: 8-round limit section')

# ============================================================
# 6. Update _close_dialogue to save history to Global
# ============================================================
old6 = '\tfunc _close_dialogue():\r\n\t\tdialogue_active = false\r\n\t\tdialogue_panel.visible = false\r\n\t\tdialogue_npc_id = ""\r\n\t\tdialogue_history.clear()\r\n\t\t_set_map_buttons_disabled(false)\r\n\t\t_refresh_ui()' if uses_crlf else '\tfunc _close_dialogue():\n\t\tdialogue_active = false\n\t\tdialogue_panel.visible = false\n\t\tdialogue_npc_id = ""\n\t\tdialogue_history.clear()\n\t\t_set_map_buttons_disabled(false)\n\t\t_refresh_ui()'

new6 = '\tfunc _close_dialogue():\r\n\t\tif dialogue_npc_id != "":\r\n\t\t\tif not Global.dialogue_history_store.has(dialogue_npc_id):\r\n\t\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = []\r\n\t\t\tfor entry in dialogue_history:\r\n\t\t\t\tif entry["role"] in ["user", "assistant"]:\r\n\t\t\t\t\tGlobal.dialogue_history_store[dialogue_npc_id].append(entry)\r\n\t\t\tif Global.dialogue_history_store[dialogue_npc_id].size() > 30:\r\n\t\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = Global.dialogue_history_store[dialogue_npc_id].slice(-20)\r\n\t\tdialogue_active = false\r\n\t\tdialogue_panel.visible = false\r\n\t\tdialogue_npc_id = ""\r\n\t\tdialogue_history.clear()\r\n\t\t_set_map_buttons_disabled(false)\r\n\t\t_refresh_ui()' if uses_crlf else '\tfunc _close_dialogue():\n\t\tif dialogue_npc_id != "":\n\t\t\tif not Global.dialogue_history_store.has(dialogue_npc_id):\n\t\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = []\n\t\t\tfor entry in dialogue_history:\n\t\t\t\tif entry["role"] in ["user", "assistant"]:\n\t\t\t\t\tGlobal.dialogue_history_store[dialogue_npc_id].append(entry)\n\t\t\tif Global.dialogue_history_store[dialogue_npc_id].size() > 30:\n\t\t\t\tGlobal.dialogue_history_store[dialogue_npc_id] = Global.dialogue_history_store[dialogue_npc_id].slice(-20)\n\t\tdialogue_active = false\n\t\tdialogue_panel.visible = false\n\t\tdialogue_npc_id = ""\n\t\tdialogue_history.clear()\n\t\t_set_map_buttons_disabled(false)\n\t\t_refresh_ui()'

if old6 in text:
    text = text.replace(old6, new6)
    changes += 1
    print('OK: _close_dialogue history persistence')
else:
    print('FAIL: _close_dialogue')

# ============================================================
# 7. Add encounter type variety to _try_ai_encounter
# ============================================================
old7 = '\tfunc _try_ai_encounter():\r\n\t\tvar enc_prompt = """你是蛊世界的叙事者。根据玩家状态生成一个简短的随机奇遇。' if uses_crlf else '\tfunc _try_ai_encounter():\n\t\tvar enc_prompt = """你是蛊世界的叙事者。根据玩家状态生成一个简短的随机奇遇。'

new7 = '\tfunc _try_ai_encounter():\r\n\t\tvar encounter_types = [\r\n\t\t\t"受伤蛊师求助",\r\n\t\t\t"野生蛊虫出现",\r\n\t\t\t"天象异常（灵雨/地动/雷暴）",\r\n\t\t\t"古修遗物发现",\r\n\t\t\t"劫修拦路",\r\n\t\t\t"商队残骸",\r\n\t\t\t"罕见灵药生长",\r\n\t\t\t"妖兽踪迹",\r\n\t\t]\r\n\t\tvar enc_type = encounter_types[randi() % encounter_types.size()]\r\n\t\tvar enc_prompt = """你是蛊世界的叙事者。根据玩家状态生成一个简短的随机奇遇。\r\n\t\t类型必须是：%s' if uses_crlf else '\tfunc _try_ai_encounter():\n\t\tvar encounter_types = [\n\t\t\t"受伤蛊师求助",\n\t\t\t"野生蛊虫出现",\n\t\t\t"天象异常（灵雨/地动/雷暴）",\n\t\t\t"古修遗物发现",\n\t\t\t"劫修拦路",\n\t\t\t"商队残骸",\n\t\t\t"罕见灵药生长",\n\t\t\t"妖兽踪迹",\n\t\t]\n\t\tvar enc_type = encounter_types[randi() % encounter_types.size()]\n\t\tvar enc_prompt = """你是蛊世界的叙事者。根据玩家状态生成一个简短的随机奇遇。\n\t\t类型必须是：%s'

if old7 in text:
    text = text.replace(old7, new7)
    changes += 1
    print('OK: encounter type variety')
else:
    print('FAIL: encounter type variety')

# Now update the prompt string to include enc_type
old7b = '- 必须符合《蛊真人》世界观，不出现现代科技。' if True else ''
if old7b in text:
    text = text.replace(old7b,
        '- 类型：""" + enc_type + """\r\n- 必须符合《蛊真人》世界观，不出现现代科技。' if uses_crlf else
        '- 类型：""" + enc_type + """\n- 必须符合《蛊真人》世界观，不出现现代科技。')
    changes += 1
    print('OK: encounter type injected into prompt')
else:
    print('INFO: encounter type prompt injection skipped (will use original prompt)')

# ============================================================
# 8. Add encounter log recording
# ============================================================
old8 = '\t\t# Extract scene description (text before [A])\r\n\t\tvar bracket_idx = text.find("[A]")' if uses_crlf else '\t\t# Extract scene description (text before [A])\n\t\tvar bracket_idx = text.find("[A]")'
new8 = '\t\tGlobal.log_encounter(text.left(80), "", "")\r\n\t\t# Extract scene description (text before [A])\r\n\t\tvar bracket_idx = text.find("[A]")' if uses_crlf else '\t\tGlobal.log_encounter(text.left(80), "", "")\n\t\t# Extract scene description (text before [A])\n\t\tvar bracket_idx = text.find("[A]")'

if old8 in text:
    text = text.replace(old8, new8)
    changes += 1
    print('OK: encounter log on receive')
else:
    print('FAIL: encounter log')

# ============================================================
# 9. Add encounter result logging
# ============================================================
old9 = '\t\t\t_apply_ai_encounter_reward()\r\n\t\t\tpending_event = {}\r\n\t\t\t_set_map_buttons_disabled(false)\r\n\t\t\t_refresh_ui()\r\n\t\t, "ai_encounter_result")' if uses_crlf else '\t\t\t_apply_ai_encounter_reward()\n\t\t\tpending_event = {}\n\t\t\t_set_map_buttons_disabled(false)\n\t\t\t_refresh_ui()\n\t\t, "ai_encounter_result")'
new9 = '\t\t\tGlobal.log_encounter("", chosen_label, result_text)\r\n\t\t\t_apply_ai_encounter_reward()\r\n\t\t\tpending_event = {}\r\n\t\t\t_set_map_buttons_disabled(false)\r\n\t\t\t_refresh_ui()\r\n\t\t, "ai_encounter_result")' if uses_crlf else '\t\t\tGlobal.log_encounter("", chosen_label, result_text)\n\t\t\t_apply_ai_encounter_reward()\n\t\t\tpending_event = {}\n\t\t\t_set_map_buttons_disabled(false)\n\t\t\t_refresh_ui()\n\t\t, "ai_encounter_result")'

if old9 in text:
    text = text.replace(old9, new9)
    changes += 1
    print('OK: encounter result log')
else:
    print('FAIL: encounter result log')

# ============================================================
# 10. Restore dialogue history in _start_ai_dialogue
# ============================================================
old10 = '\t\tdialogue_npc_id = npc_id\r\n\t\tdialogue_history.clear()\r\n\t\tdialogue_active = true' if uses_crlf else '\t\tdialogue_npc_id = npc_id\n\t\tdialogue_history.clear()\n\t\tdialogue_active = true'
new10 = '\t\tdialogue_npc_id = npc_id\r\n\t\tdialogue_history.clear()\r\n\t\t# Restore previous conversation history\r\n\t\tif Global.dialogue_history_store.has(npc_id):\r\n\t\t\tfor entry in Global.dialogue_history_store[npc_id]:\r\n\t\t\t\tdialogue_history.append(entry)\r\n\t\tdialogue_active = true' if uses_crlf else '\t\tdialogue_npc_id = npc_id\n\t\tdialogue_history.clear()\n\t\t# Restore previous conversation history\n\t\tif Global.dialogue_history_store.has(npc_id):\n\t\t\tfor entry in Global.dialogue_history_store[npc_id]:\n\t\t\t\tdialogue_history.append(entry)\n\t\tdialogue_active = true'

if old10 in text:
    text = text.replace(old10, new10)
    changes += 1
    print('OK: dialogue history restore')
else:
    print('FAIL: dialogue history restore')

# ============================================================
# Write back
# ============================================================
with open(FILE, 'wb') as f:
    f.write(text.encode('utf-8'))

print(f'DONE - {changes}/10 changes applied')
