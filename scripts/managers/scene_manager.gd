extends Node

const SCENE_MAIN_MENU = "res://scenes/main_menu.tscn"
const SCENE_EXPLORE = "res://scenes/explore.tscn"
const SCENE_BATTLE = "res://scenes/battle.tscn"
const SCENE_SHOP = "res://scenes/shop.tscn"
const SCENE_GU_MANAGE = "res://scenes/gu_manage.tscn"
const SCENE_ALCHEMY = "res://scenes/alchemy.tscn"
const SCENE_CHARACTER_CREATE = "res://scenes/character_create.tscn"
const SCENE_DEATH = "res://scenes/death_screen.tscn"
const SCENE_TRIBULATION = "res://scenes/tribulation.tscn"
const SCENE_BONE_MOUNTAIN = "res://scenes/bone_mountain.tscn"
const SCENE_BLOOD_LAKE = "res://scenes/blood_lake.tscn"
const SCENE_WANGTING = "res://scenes/wangting_dungeon.tscn"
const SCENE_AFFINITY_TRIAL = "res://scenes/affinity_trial.tscn"
const SCENE_GROTTO = "res://scenes/ui/grotto_screen.tscn"

var current_scene: String = ""
var previous_scene: String = ""
var scene_stack: Array = []
var fade_overlay: CanvasLayer

const FADE_DURATION: float = 0.25

func _ready():
	current_scene = get_tree().current_scene.scene_file_path
	_create_fade_overlay()
	# 首次进入场景自动淡入
	_fade_in()

func _create_fade_overlay():
	fade_overlay = CanvasLayer.new()
	fade_overlay.layer = 128
	var color_rect = ColorRect.new()
	color_rect.color = Color(0, 0, 0, 1)
	color_rect.size = DisplayServer.window_get_size()
	color_rect.name = "FadeRect"
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_overlay.add_child(color_rect)
	add_child(fade_overlay)

func _fade_in():
	var rect: ColorRect = fade_overlay.get_node("FadeRect")
	rect.size = DisplayServer.window_get_size()
	var tween = create_tween()
	tween.tween_property(rect, "color:a", 0.0, FADE_DURATION)

func _fade_out_and_switch(scene_path: String):
	var rect: ColorRect = fade_overlay.get_node("FadeRect")
	rect.size = DisplayServer.window_get_size()
	rect.color.a = 1.0
	await get_tree().process_frame
	get_tree().change_scene_to_file(scene_path)
	call_deferred("_fade_in")

func switch_to(scene_path: String, data: Dictionary = {}):
	if data.has("player_data"):
		Global.player_data = data["player_data"]
	if current_scene != "":
		scene_stack.append(current_scene)
	previous_scene = current_scene
	current_scene = scene_path
	_fade_out_and_switch(scene_path)

func go_back():
	if scene_stack.size() > 0:
		var target = scene_stack.pop_back()
		previous_scene = current_scene
		current_scene = target
		_fade_out_and_switch(target)
	else:
		switch_to(SCENE_MAIN_MENU)

func switch_to_root(scene_path: String):
	scene_stack.clear()
	previous_scene = current_scene
	current_scene = scene_path
	_fade_out_and_switch(scene_path)

func open_grotto():
	switch_to(SCENE_GROTTO)
