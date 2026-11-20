extends Node
## Scene changes with a short fade, so every transition looks the same.

const SCENES := {
	"intro": "res://scenes/menus/intro.tscn",
	"menu": "res://scenes/menus/main_menu.tscn",
	"game": "res://scenes/city/world.tscn",
}

var _fade: ColorRect
var _layer: CanvasLayer


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.02, 0.05, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)


func go(scene_key: String, fade_time := 0.6) -> void:
	var path: String = SCENES.get(scene_key, scene_key)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, fade_time * 0.5)
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, fade_time * 0.5)
