extends Node
## Centralized localization for English, Persian (RTL) and Japanese.

signal language_changed

const LANGS := ["en", "fa", "ja"]
const PATHS := {
	"en": "res://assets/fonts/ShipporiMincho-Regular.ttf",
	"ja": "res://assets/fonts/ShipporiMincho-Regular.ttf",
	"en_bold": "res://assets/fonts/ShipporiMincho-Bold.ttf",
	"ja_bold": "res://assets/fonts/ShipporiMincho-Bold.ttf",
	"fa": "res://assets/fonts/Vazirmatn-Regular.ttf",
	"fa_bold": "res://assets/fonts/Vazirmatn-Regular.ttf",
}
const STRINGS_PATH := "res://localization/strings.json"

var lang: String = "en"
var data: Dictionary = {}
var _fonts: Dictionary = {}


func _ready() -> void:
	load_strings()
	var saved := str(SaveSys.settings.get("language", "en"))
	lang = saved if LANGS.has(saved) else "en"


func load_strings() -> void:
	data = {}
	if not FileAccess.file_exists(STRINGS_PATH):
		push_error("AKAI: localization/strings.json is missing")
		return
	var f := FileAccess.open(STRINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		data = parsed
	else:
		push_error("AKAI: localization/strings.json is not valid JSON")


func set_lang(code: String) -> void:
	if not LANGS.has(code):
		return
	if code == lang:
		return
	lang = code
	SaveSys.settings["language"] = code
	SaveSys.save_all()
	language_changed.emit()


func is_rtl() -> bool:
	return lang == "fa"


func t(key: String, args: Array = []) -> String:
	var table: Dictionary = data.get(lang, {})
	var s: String = str(table.get(key, ""))
	if s == "":
		var en: Dictionary = data.get("en", {})
		s = str(en.get(key, key))
	if args.size() > 0 and s.contains("%"):
		s = s % args
	return s


func font(bold := false) -> Font:
	var key := (lang + ("_bold" if bold else "")) if lang != "en" else ("en_bold" if bold else "en")
	if lang == "ja":
		key = "ja_bold" if bold else "ja"
	if _fonts.has(key):
		return _fonts[key]
	var path: String = PATHS.get(key, PATHS["en"])
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path) as Font
	if f == null:
		f = ThemeDB.fallback_font
	_fonts[key] = f
	return f


func lang_label(code: String) -> String:
	match code:
		"en": return "English"
		"fa": return "فارسی"
		"ja": return "日本語"
	return code
