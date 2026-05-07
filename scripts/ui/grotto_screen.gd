extends Control
class_name GrottoScreen

@onready var title_label = $TitleLabel
@onready var spirit_label = $SpiritLabel
@onready var area_label = $AreaLabel
@onready var facility_container = $FacilityContainer
@onready var log_label = $LogLabel
@onready var event_label = $EventLabel
@onready var back_btn = $BackBtn
@onready var expand_btn = $ExpandBtn

func _ready():
	back_btn.pressed.connect(func(): SceneManager.go_back())
	expand_btn.pressed.connect(_on_expand_pressed)
	_refresh_ui()

func _refresh_ui():
	if not Global.grotto_mgr:
		return
	var grotto = Global.grotto_mgr
	var summary = grotto.get_summary()
	title_label.text = "洞天福地"
	spirit_label.text = "灵气：%d" % summary["spirit_energy"]
	area_label.text = "面积：%d亩" % summary["area_mu"]
	if summary.get("mini_event", "") != "":
		event_label.text = "今日事件：" + summary["mini_event"]
	else:
		event_label.text = "今日平安无事。"
	var log_text = "近期产出：\n"
	var prod_log = grotto.get_production_log()
	for entry in prod_log:
		var p = entry.get("production", {})
		log_text += "第%d天：食料+%d 元石恢复+%d%% 合蛊%d次\n" % [entry["day"], p.get("food", 0), p.get("yuan_recovery", 0), p.get("gu_combined", 0)]
	log_label.text = log_text
	_refresh_facility_buttons()

func _refresh_facility_buttons():
	for child in facility_container.get_children():
		child.queue_free()
	var facilities = ["spirit_field", "gu_cave", "spirit_array", "time_chamber"]
	for fac_id in facilities:
		var info = Global.grotto_mgr.get_facility_info(fac_id)
		var hbox = HBoxContainer.new()
		var label = Label.new()
		label.text = "%s Lv.%d" % [info["name"], info["level"]]
		hbox.add_child(label)
		if info["upgrading"]:
			var prog_label = Label.new()
			prog_label.text = "（升级中：%d天）" % info["upgrade_days_remaining"]
			hbox.add_child(prog_label)
		elif info["level"] < info["max_level"]:
			var btn = Button.new()
			btn.text = "升级（%d元石/%d灵气）" % [info["next_cost_yuan"], info["next_cost_spirit"]]
			btn.pressed.connect(func(): _on_upgrade_pressed(fac_id))
			hbox.add_child(btn)
		facility_container.add_child(hbox)

func _on_upgrade_pressed(facility_id: String):
	var result = Global.grotto_mgr.start_upgrade(facility_id)
	event_label.text = result.get("message", "")
	_refresh_ui()

func _on_expand_pressed():
	var result = Global.grotto_mgr.expand_grotto()
	event_label.text = result.get("message", "")
	_refresh_ui()
