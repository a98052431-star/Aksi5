extends Node
## Global game state: settings bridge, character roster, save-slot progress, input map.

signal progress_changed
signal settings_changed

const RED := Color("b51220")
const INK := Color("090909")
const CHARCOAL := Color("202020")
const GRAY := Color("777777")
const IVORY := Color("e8dfcf")
const PAPER := Color("f6f2e9")
const BEIGE := Color("a59a8c")

const WORLD_WIDTH := 5200.0
const GROUND_Y := 0.0
const MissionDB := preload("res://scripts/missions/MissionDB.gd")

## Three original heroes. Modifiers are applied by Player.gd, so selection is gameplay-relevant.
const CHARACTERS := {
	"akai": {
		"name_key": "char_akai_name", "title_key": "char_akai_title", "bio_key": "char_akai_bio",
		"persona_key": "char_akai_persona", "mod_key": "char_akai_mod",
		"portrait": "res://assets/characters/portrait_akai.png",
		"vitality": 0.68, "stamina": 0.66, "speed": 0.68, "power": 0.68, "spirit": 0.66,
		"hp_mult": 1.0, "speed_mult": 1.0, "dmg_mult": 1.0, "regen_mult": 1.0, "stamina_mult": 1.0,
		"accent": Color("b51220"), "accent2": Color("e8dfcf"), "sash": Color("b51220"),
	},
	"yuki": {
		"name_key": "char_yuki_name", "title_key": "char_yuki_title", "bio_key": "char_yuki_bio",
		"persona_key": "char_yuki_persona", "mod_key": "char_yuki_mod",
		"portrait": "res://assets/characters/portrait_yuki.png",
		"vitality": 0.46, "stamina": 0.86, "speed": 0.90, "power": 0.54, "spirit": 0.88,
		"hp_mult": 0.82, "speed_mult": 1.12, "dmg_mult": 0.92, "regen_mult": 1.4, "stamina_mult": 1.15,
		"accent": Color("e8dfcf"), "accent2": Color("b51220"), "sash": Color("d8cfc0"),
	},
	"kaze": {
		"name_key": "char_kaze_name", "title_key": "char_kaze_title", "bio_key": "char_kaze_bio",
		"persona_key": "char_kaze_persona", "mod_key": "char_kaze_mod",
		"portrait": "res://assets/characters/portrait_kaze.png",
		"vitality": 0.92, "stamina": 0.54, "speed": 0.52, "power": 0.92, "spirit": 0.52,
		"hp_mult": 1.22, "speed_mult": 0.94, "dmg_mult": 1.22, "regen_mult": 0.85, "stamina_mult": 0.92,
		"accent": Color("8a1420"), "accent2": Color("a59a8c"), "sash": Color("a59a8c"),
	},
}
const CHARACTER_ORDER := ["akai", "yuki", "kaze"]
const QUALITY_ORDER := ["low", "medium", "high"]

var pending_params: Dictionary = {}
var slot_index: int = -1
var mission_id: String = "m1"
var selected_character: String = "akai"
var quality: String = "medium"
var smoke_test: bool = false
var session := {"foes": 0, "horse_distance": 0.0, "time": 0.0}
var _particle_budget: float = 0.75


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_inputs()
	selected_character = str(SaveSys.settings.get("character", "akai"))
	if not CHARACTERS.has(selected_character):
		selected_character = "akai"
	quality = str(SaveSys.settings.get("quality", "medium"))
	if not QUALITY_ORDER.has(quality):
		quality = "medium"
	smoke_test = "--smoke-test" in OS.get_cmdline_user_args()
	apply_quality()


func _add_key(action: String, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)


func _add_joy_button(action: String, button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _add_joy_axis(action: String, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _register_inputs() -> void:
	var actions := ["move_left", "move_right", "move_up", "move_down", "jump", "attack", "dodge", "interact", "run", "pause"]
	for a in actions:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.35)
	_add_key("move_left", KEY_A)
	_add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_D)
	_add_key("move_right", KEY_RIGHT)
	_add_key("move_up", KEY_W)
	_add_key("move_up", KEY_UP)
	_add_key("move_down", KEY_S)
	_add_key("move_down", KEY_DOWN)
	_add_key("jump", KEY_SPACE)
	_add_key("attack", KEY_J)
	_add_key("dodge", KEY_L)
	_add_key("interact", KEY_E)
	_add_key("run", KEY_SHIFT)
	_add_key("pause", KEY_ESCAPE)
	_add_key("pause", KEY_P)
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_button("jump", JOY_BUTTON_A)
	_add_joy_button("attack", JOY_BUTTON_X)
	_add_joy_button("dodge", JOY_BUTTON_B)
	_add_joy_button("interact", JOY_BUTTON_Y)
	_add_joy_button("run", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy_button("pause", JOY_BUTTON_START)


# ------------------------------------------------------------------ slots
func _valid_slot() -> bool:
	return slot_index >= 0 and slot_index < SaveSys.slots.size() and typeof(SaveSys.slots[slot_index]) == TYPE_DICTIONARY


func slot() -> Dictionary:
	return SaveSys.slots[slot_index] if _valid_slot() else {}


func start_new_game(index: int, character: String) -> void:
	slot_index = index
	selected_character = character if CHARACTERS.has(character) else "akai"
	mission_id = "m1"
	session = {"foes": 0, "horse_distance": 0.0, "time": 0.0}
	SaveSys.settings["character"] = selected_character
	SaveSys.last_slot = index
	SaveSys.settings["last_slot"] = index
	SaveSys.write_slot(index, SaveSys.make_slot(selected_character))
	progress_changed.emit()


func load_slot(index: int) -> bool:
	if index < 0 or index >= SaveSys.slots.size():
		return false
	var s = SaveSys.slots[index]
	if typeof(s) != TYPE_DICTIONARY or not bool(s.get("exists", false)):
		return false
	slot_index = index
	selected_character = str(s.get("character", "akai"))
	if not CHARACTERS.has(selected_character):
		selected_character = "akai"
	mission_id = str(s.get("mission", "m1"))
	if not MissionDB.MISSIONS.has(mission_id):
		mission_id = "m1"
	session = {"foes": 0, "horse_distance": 0.0, "time": 0.0}
	SaveSys.last_slot = index
	SaveSys.settings["last_slot"] = index
	SaveSys.settings["character"] = selected_character
	SaveSys.save_all()
	return true


func completed() -> Dictionary:
	var s := slot()
	var c = s.get("completed", {})
	return c if typeof(c) == TYPE_DICTIONARY else {}


func is_mission_completed(id: String) -> bool:
	return completed().has(id)


func is_mission_unlocked(id: String) -> bool:
	if not MissionDB.MISSIONS.has(id):
		return false
	if not MissionDB.MISSIONS[id].get("playable", true):
		return false
	var idx := MissionDB.ORDER.find(id)
	if idx <= 0:
		return true
	return completed().has(MissionDB.ORDER[idx - 1])


func current_mission() -> Dictionary:
	return MissionDB.MISSIONS.get(mission_id, MissionDB.MISSIONS["m1"])


func record_mission(id: String, stats: Dictionary) -> void:
	if not _valid_slot():
		return
	var s := slot()
	var comp: Dictionary = s.get("completed", {})
	if typeof(comp) != TYPE_DICTIONARY:
		comp = {}
	comp[id] = stats
	s["completed"] = comp
	var idx := MissionDB.ORDER.find(id)
	if idx >= 0:
		var next_idx: int = min(idx + 1, MissionDB.ORDER.size() - 1)
		var next_id: String = MissionDB.ORDER[next_idx]
		s["mission"] = next_id
		if MissionDB.MISSIONS[next_id].get("playable", true) and not s.has("unlocked"):
			s["unlocked"] = []
		mission_id = next_id
	SaveSys.write_slot(slot_index, s)
	progress_changed.emit()


func save_checkpoint(mission: String, pos: Vector2, extra := {}) -> void:
	if not _valid_slot():
		return
	var s := slot()
	s["mission"] = mission
	s["position"] = [pos.x, pos.y]
	s["playtime"] = float(s.get("playtime", 0.0)) + float(session.get("time", 0.0))
	for k in extra:
		s[k] = extra[k]
	SaveSys.write_slot(slot_index, s)


func char_data(id := "") -> Dictionary:
	var k := selected_character if id == "" else id
	return CHARACTERS.get(k, CHARACTERS["akai"])


func apply_quality() -> void:
	var f := 0.75
	if quality == "low":
		f = 0.45
	elif quality == "high":
		f = 1.0
	_particle_budget = f
	settings_changed.emit()


func particle_budget() -> float:
	return _particle_budget


func format_time(seconds: float) -> String:
	var total := int(seconds)
	@warning_ignore("integer_division")
	var m: int = total / 60
	var s: int = total % 60
	return "%02d:%02d" % [m, s]
