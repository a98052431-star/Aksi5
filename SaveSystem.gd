extends Node
## Robust local save: settings + 3 chronicle slots. Atomic writes, corrupt-file recovery.

const PATH := "user://akai_save.json"
const VERSION := 1
const SLOT_COUNT := 3
const DEFAULT_SETTINGS := {
	"language": "en", "character": "akai", "quality": "medium",
	"master": 0.9, "music": 0.72, "sfx": 0.88, "ambient": 0.7, "mute": false,
	"sensitivity": 1.0, "ui_scale": 1.0, "last_slot": -1,
}
## Keys that must stay inside 0..1 (sliders)
const UNIT_KEYS := ["master", "music", "sfx", "ambient", "sensitivity", "ui_scale"]

var settings: Dictionary = {}
var slots: Array = []
var last_slot: int = -1
var recovered_from_corruption: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_all()


func _default_settings() -> Dictionary:
	return DEFAULT_SETTINGS.duplicate(true)


func _empty_slots() -> Array:
	return [null, null, null]


func make_slot(character: String) -> Dictionary:
	return {
		"exists": true, "character": character, "mission": "m1",
		"completed": {}, "position": [200.0, 0.0], "playtime": 0.0,
		"saved_at": int(Time.get_unix_time_from_system()),
	}


func load_all() -> void:
	settings = _default_settings()
	slots = _empty_slots()
	last_slot = -1
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		_quarantine()
		return
	var raw_settings = parsed.get("settings", {})
	if typeof(raw_settings) == TYPE_DICTIONARY:
		for k in DEFAULT_SETTINGS.keys():
			if raw_settings.has(k) and typeof(raw_settings[k]) == typeof(DEFAULT_SETTINGS[k]) or (raw_settings.has(k) and DEFAULT_SETTINGS[k] is float and raw_settings[k] is int):
				settings[k] = raw_settings[k]
	for k in UNIT_KEYS:
		settings[k] = clampf(float(settings[k]), 0.0, 1.0)
	settings["sensitivity"] = clampf(float(settings["sensitivity"]), 0.4, 1.6) if float(settings["sensitivity"]) > 1.0 else float(settings["sensitivity"])
	settings["sensitivity"] = clampf(float(settings["sensitivity"]), 0.4, 1.6)
	settings["ui_scale"] = clampf(float(settings["ui_scale"]), 0.8, 1.25)
	if not ["en", "fa", "ja"].has(str(settings["language"])):
		settings["language"] = "en"
	if not ["low", "medium", "high"].has(str(settings["quality"])):
		settings["quality"] = "medium"
	var raw_slots = parsed.get("slots", [])
	if typeof(raw_slots) == TYPE_ARRAY:
		for i in range(min(raw_slots.size(), SLOT_COUNT)):
			var s = raw_slots[i]
			if typeof(s) == TYPE_DICTIONARY and bool(s.get("exists", false)):
				slots[i] = _sanitize_slot(s)
	last_slot = int(parsed.get("last_slot", -1))
	settings["last_slot"] = last_slot


func _sanitize_slot(s: Dictionary) -> Dictionary:
	var out := make_slot(str(s.get("character", "akai")))
	out["mission"] = str(s.get("mission", "m1"))
	var comp = s.get("completed", {})
	out["completed"] = comp if typeof(comp) == TYPE_DICTIONARY else {}
	var pos = s.get("position", [200.0, 0.0])
	out["position"] = pos if typeof(pos) == TYPE_ARRAY and pos.size() == 2 else [200.0, 0.0]
	out["playtime"] = maxf(0.0, float(s.get("playtime", 0.0)))
	out["saved_at"] = int(s.get("saved_at", 0))
	return out


func _quarantine() -> void:
	recovered_from_corruption = true
	push_warning("AKAI: save file was unreadable; quarantined and defaults restored.")
	if FileAccess.file_exists(PATH):
		var src := FileAccess.open(PATH, FileAccess.READ)
		if src != null:
			var txt := src.get_as_text()
			src.close()
			var bad := FileAccess.open(PATH + ".corrupt", FileAccess.WRITE)
			if bad != null:
				bad.store_string(txt)
				bad.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func save_all() -> bool:
	settings["last_slot"] = last_slot
	var payload := {
		"version": VERSION, "settings": settings, "slots": slots, "last_slot": last_slot,
		"updated_at": int(Time.get_unix_time_from_system()),
	}
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("AKAI: cannot write save file (%s)" % str(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(PATH))
	return err == OK


func write_slot(index: int, data: Dictionary) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	var d: Dictionary = _sanitize_slot(data)
	d["saved_at"] = int(Time.get_unix_time_from_system())
	slots[index] = d
	last_slot = index
	save_all()


func delete_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	slots[index] = null
	if last_slot == index:
		last_slot = latest_slot()
	save_all()


func has_any_save() -> bool:
	for s in slots:
		if typeof(s) == TYPE_DICTIONARY and bool(s.get("exists", false)):
			return true
	return false


func latest_slot() -> int:
	if last_slot >= 0 and last_slot < SLOT_COUNT and typeof(slots[last_slot]) == TYPE_DICTIONARY and bool(slots[last_slot].get("exists", false)):
		return last_slot
	var best := -1
	var best_t := -1
	for i in range(slots.size()):
		if typeof(slots[i]) == TYPE_DICTIONARY and bool(slots[i].get("exists", false)):
			if int(slots[i].get("saved_at", 0)) > best_t:
				best_t = int(slots[i].get("saved_at", 0))
				best = i
	return best


func slot_count() -> int:
	var n := 0
	for s in slots:
		if typeof(s) == TYPE_DICTIONARY and bool(s.get("exists", false)):
			n += 1
	return n
