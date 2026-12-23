extends Node
## Scene router with ink-fade transition and Android back-button relay.

signal back_pressed

const SCENES := {
	"main": "res://scenes/main/Main.tscn",
	"menu": "res://scenes/menus/MainMenu.tscn",
	"saves": "res://scenes/menus/SaveSelect.tscn",
	"characters": "res://scenes/menus/CharacterSelect.tscn",
	"map": "res://scenes/menus/WorldMap.tscn",
	"settings": "res://scenes/menus/Settings.tscn",
	"credits": "res://scenes/menus/Credits.tscn",
	"gameplay": "res://scenes/gameplay/Gameplay.tscn",
}

var busy: bool = false
var instant: bool = false
var _layer: CanvasLayer
var _fade: ColorRect
var _seal: TextureRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.035, 0.035, 0.035, 1.0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_seal = TextureRect.new()
	_seal.texture = load("res://assets/ui/seal.png")
	_seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_seal.custom_minimum_size = Vector2(92, 92)
	_seal.size = Vector2(92, 92)
	_seal.set_anchors_preset(Control.PRESET_CENTER)
	_seal.position = Vector2(-46, -46)
	_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal.modulate.a = 0.0
	_layer.add_child(_seal)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back_pressed.emit()


func goto(key: String, params := {}) -> void:
	if busy or not SCENES.has(key):
		return
	busy = true
	Game.pending_params = params
	if not instant:
		await fade_out()
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENES[key])
	if not instant:
		await get_tree().process_frame
		await get_tree().process_frame
		await fade_in()
	busy = false


func fade_out(duration := 0.32) -> void:
	if instant:
		return
	_seal.modulate.a = 1.0
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween().set_parallel(true)
	t.tween_property(_fade, "color:a", 1.0, duration)
	t.tween_property(_seal, "modulate:a", 0.0, duration)
	await t.finished


func fade_in(duration := 0.42) -> void:
	if instant:
		return
	var t := create_tween()
	t.tween_property(_fade, "color:a", 0.0, duration)
	await t.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal.modulate.a = 0.0


func quiesce() -> void:
	# Used by tests to skip animation waits.
	_fade.color.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal.modulate.a = 0.0
