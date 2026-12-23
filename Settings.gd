extends Control
## Settings screen: audio, graphics, controls, language; fully functional sliders,
## toggles and buttons, persisted to SaveSys and applied live.

const UiFx := preload("res://scripts/ui/UiFx.gd")
const UiKit := preload("res://scripts/ui/UiKit.gd")

var from_screen: String = "menu"
var _bg: TextureRect
var _title: Label
var _sub: Label
var _tabs: Array = []
var _tab_audio: Control
var _tab_graphics: Control
var _tab_controls: Control
var _tab_language: Control
var _tab_index: int = 0
var _back: Button
var _saved: Label
var _sliders: Dictionary = {}
var _labels: Dictionary = {}
var _quality_buttons: Array = []
var _mute_button: Button
var _lang_buttons: Array = []
var _reset: Button
var _t: float = 0.0
var _saved_t: float = 0.0
var _lang_note: Label
var _mute_val: Label


func _ready() -> void:
	from_screen = str(Game.pending_params.get("from", "menu"))
	_build()
	if not Loc.language_changed.is_connected(_refresh):
		Loc.language_changed.connect(_refresh)
	if not Router.back_pressed.is_connected(_on_back):
		Router.back_pressed.connect(_on_back)
	if _threaded_audio():
		Audio.play_music("music_menu", 0.8)
	Audio.play_ambience("amb_wind", 1.0)
	_refresh()


func _threaded_audio() -> bool:
	return from_screen == "menu"


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if from_screen == "menu":
		_bg = TextureRect.new()
		_bg.texture = load("res://assets/backgrounds/menu_bg.png")
		_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bg.modulate = Color(0.22, 0.21, 0.22)
		add_child(_bg)
	else:
		var bgc := ColorRect.new()
		bgc.color = Color(0.035, 0.035, 0.04)
		bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bgc)
	add_child(UiFx.new())
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.035, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_title = _lbl("", 46, true, Color(0.96, 0.93, 0.88))
	add_child(_title)
	_sub = _lbl("", 19, false, Color(0.88, 0.84, 0.78, 0.85))
	add_child(_sub)

	for i in range(4):
		var tb := Button.new()
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_override("font", Loc.font(true))
		tb.add_theme_font_size_override("font_size", 20)
		tb.pressed.connect(_set_tab.bind(i))
		tb.mouse_entered.connect(func() -> void: Audio.ui_move())
		add_child(tb)
		_tabs.append(tb)

	_tab_audio = _make_panel()
	_tab_graphics = _make_panel()
	_tab_controls = _make_panel()
	_tab_language = _make_panel()
	add_child(_tab_audio)
	add_child(_tab_graphics)
	add_child(_tab_controls)
	add_child(_tab_language)

	# ---- AUDIO
	_add_slider(_tab_audio, "master", "set_master")
	_add_slider(_tab_audio, "music", "set_music")
	_add_slider(_tab_audio, "sfx", "set_sfx")
	_add_slider(_tab_audio, "ambient", "set_ambient")
	_mute_button = Button.new()
	_mute_button.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_mute_button, false, 20)
	_mute_button.pressed.connect(_toggle_mute)
	_tab_audio.add_child(_mute_button)
	_mute_val = _lbl("", 20, true, Color(0.96, 0.9, 0.84))
	_mute_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tab_audio.add_child(_mute_val)

	# ---- GRAPHICS
	var ql := _lbl("", 22, true, Color(0.94, 0.9, 0.85))
	ql.name = "QualityLabel"
	_tab_graphics.add_child(ql)
	for i in range(3):
		var qb := Button.new()
		qb.focus_mode = Control.FOCUS_NONE
		UiKit.style_button(qb, false, 21)
		qb.pressed.connect(_set_quality.bind(i))
		_tab_graphics.add_child(qb)
		_quality_buttons.append(qb)
	var note := _lbl("", 17, false, Color(0.8, 0.77, 0.72, 0.8))
	note.name = "QualityNote"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tab_graphics.add_child(note)

	# ---- CONTROLS
	_add_slider(_tab_controls, "sensitivity", "set_sensitivity", 0.4, 1.6)
	_add_slider(_tab_controls, "ui_scale", "set_ui_scale", 0.8, 1.25)

	# ---- LANGUAGE
	var ll := _lbl("", 22, true, Color(0.94, 0.9, 0.85))
	ll.name = "LangLabel"
	_tab_language.add_child(ll)
	for i in range(3):
		var lb := Button.new()
		lb.focus_mode = Control.FOCUS_NONE
		UiKit.style_button(lb, false, 22)
		lb.pressed.connect(_set_lang.bind(i))
		_tab_language.add_child(lb)
		_lang_buttons.append(lb)
	_lang_note = _lbl("", 17, false, Color(0.82, 0.79, 0.74, 0.85))
	_tab_language.add_child(_lang_note)

	_reset = Button.new()
	_reset.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_reset, false, 19)
	_reset.pressed.connect(_reset_defaults)
	add_child(_reset)
	_back = Button.new()
	_back.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_back, true, 22)
	_back.pressed.connect(_on_back)
	add_child(_back)
	_saved = _lbl("", 20, true, Color(0.98, 0.92, 0.86))
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_saved)
	_saved.modulate.a = 0.0


func _lbl(text: String, size: int, bold: bool, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Loc.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_panel() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _add_slider(parent: Control, key: String, label_key: String, minv := 0.0, maxv := 1.0) -> void:
	var l := _lbl("", 21, true, Color(0.94, 0.9, 0.85))
	parent.add_child(l)
	var val := _lbl("", 20, false, Color(0.88, 0.84, 0.78))
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	parent.add_child(val)
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = 0.01
	s.focus_mode = Control.FOCUS_NONE
	s.value = float(SaveSys.settings.get(key, 0.8))
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.12, 0.12, 0.13, 0.9)
	track.border_color = Color(0.91, 0.87, 0.81, 0.3)
	track.set_border_width_all(1)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.71, 0.07, 0.125)
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var grab := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.97, 0.94, 0.89))
	g.set_color(1, Color(0.88, 0.84, 0.78))
	grab.gradient = g
	s.add_theme_icon_override("grabber", grab)
	s.add_theme_icon_override("grabber_highlight", grab)
	s.value_changed.connect(_on_slider.bind(key))
	parent.add_child(s)
	_sliders[key] = s
	_labels[key] = {"label": l, "value": val, "key": label_key}


func _refresh() -> void:
	if _title == null:
		return
	var rtl := Loc.is_rtl()
	_title.text = Loc.t("settings_title")
	_sub.text = Loc.t("settings_sub")
	var tab_names := ["set_audio", "set_graphics", "set_controls", "set_language"]
	for i in range(4):
		_tabs[i].text = Loc.t(tab_names[i])
		_tabs[i].add_theme_font_override("font", Loc.font(true))
		_tabs[i].layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_labels["master"]["label"].text = Loc.t("set_master")
	_labels["music"]["label"].text = Loc.t("set_music")
	_labels["sfx"]["label"].text = Loc.t("set_sfx")
	_labels["ambient"]["label"].text = Loc.t("set_ambient")
	_labels["sensitivity"]["label"].text = Loc.t("set_sensitivity")
	_labels["ui_scale"]["label"].text = Loc.t("set_ui_scale")
	_mute_button.text = Loc.t("set_mute")
	_reset.text = Loc.t("set_reset")
	_back.text = Loc.t("btn_back") if from_screen == "menu" else Loc.t("btn_confirm")
	var ql: Label = _tab_graphics.get_node("QualityLabel")
	ql.text = Loc.t("set_quality")
	var note: Label = _tab_graphics.get_node("QualityNote")
	note.text = Loc.t("set_language_note") if false else ""
	var qnames := ["quality_low", "quality_medium", "quality_high"]
	for i in range(3):
		_quality_buttons[i].text = Loc.t(qnames[i])
	var lgn: Label = _tab_language.get_node("LangLabel")
	lgn.text = Loc.t("set_language_label")
	for i in range(3):
		_lang_buttons[i].text = Loc.lang_label(["en", "fa", "ja"][i])
		_lang_buttons[i].add_theme_font_override("font", Loc.font(true) if ["en", "fa", "ja"][i] != "ja" else Loc.font(true))
	_lang_note.text = Loc.t("set_language_note")
	for key in _sliders.keys():
		_sliders[key].value = float(SaveSys.settings.get(key, 0.8))
	_layout()
	_sync_values()


func _layout() -> void:
	var vp := size
	if vp.x < 8.0:
		return
	var rtl := Loc.is_rtl()
	_title.position = Vector2(vp.x * 0.06, vp.y * 0.055)
	_title.size = Vector2(vp.x * 0.7, 56)
	_sub.position = Vector2(vp.x * 0.06, vp.y * 0.055 + 52.0)
	_sub.size = Vector2(vp.x * 0.7, 28)
	var tw: float = minf(vp.x * 0.19, 212.0)
	var tx0: float = vp.x * 0.06
	for i in range(4):
		var tb: Button = _tabs[i]
		tb.position = Vector2(tx0 + i * (tw + 8.0), vp.y * 0.215)
		tb.size = Vector2(tw, 48)
	var panel_pos := Vector2(tx0, vp.y * 0.215 + 66.0)
	var pw: float = vp.x * 0.88
	var ph: float = vp.y * 0.50
	for p in [_tab_audio, _tab_graphics, _tab_controls, _tab_language]:
		p.position = panel_pos
		p.size = Vector2(pw, ph)
	# audio sliders
	var y: float = 26.0
	for key in ["master", "music", "sfx", "ambient"]:
		var d: Dictionary = _labels[key]
		d["label"].position = Vector2(8, y)
		d["label"].size = Vector2(300, 30)
		d["label"].layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		d["label"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
		d["value"].position = Vector2(pw - 108, y)
		d["value"].size = Vector2(100, 30)
		d["value"].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if rtl else HORIZONTAL_ALIGNMENT_RIGHT
		var s: HSlider = _sliders[key]
		s.position = Vector2(8, y + 34)
		s.size = Vector2(pw - 16, 26)
		y += 76.0
	_mute_button.position = Vector2(8, y + 4)
	_mute_button.size = Vector2(240, 48)
	_mute_val.position = Vector2(pw - 200, y + 12)
	_mute_val.size = Vector2(192, 32)
	# graphics
	var ql: Label = _tab_graphics.get_node("QualityLabel")
	ql.position = Vector2(8, 26)
	ql.size = Vector2(320, 32)
	ql.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	var qw: float = (pw - 16.0 - 24.0) / 3.0
	for i in range(3):
		var qb: Button = _quality_buttons[i]
		qb.position = Vector2(8 + i * (qw + 12.0), 78)
		qb.size = Vector2(qw, 62)
	# controls
	var cy: float = 26.0
	for key in ["sensitivity", "ui_scale"]:
		var d2: Dictionary = _labels[key]
		d2["label"].position = Vector2(8, cy)
		d2["label"].size = Vector2(340, 30)
		d2["label"].layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		d2["label"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
		d2["value"].position = Vector2(pw - 108, cy)
		d2["value"].size = Vector2(100, 30)
		d2["value"].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if rtl else HORIZONTAL_ALIGNMENT_RIGHT
		var s2: HSlider = _sliders[key]
		s2.position = Vector2(8, cy + 34)
		s2.size = Vector2(pw - 16, 26)
		cy += 86.0
	# language
	var lgn: Label = _tab_language.get_node("LangLabel")
	lgn.position = Vector2(8, 26)
	lgn.size = Vector2(360, 32)
	lgn.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	lgn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	var lw: float = minf((pw - 16.0 - 24.0) / 3.0, 240.0)
	for i in range(3):
		var lb: Button = _lang_buttons[i]
		lb.position = Vector2(8 + i * (lw + 12.0), 78)
		lb.size = Vector2(lw, 62)
	_lang_note.position = Vector2(8, 162)
	_lang_note.size = Vector2(pw - 16.0, 50)
	_lang_note.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_lang_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	# footer
	_reset.position = Vector2(vp.x - vp.x * 0.06 - 240.0 if not rtl else tx0, vp.y - 78.0)
	_reset.size = Vector2(240, 52)
	_back.position = Vector2(tx0 if not rtl else vp.x - vp.x * 0.06 - 200.0, vp.y - 78.0)
	_back.size = Vector2(200, 52)
	_saved.position = Vector2(vp.x * 0.5 - 150, vp.y - 74.0)
	_saved.size = Vector2(300, 40)


func _sync_values() -> void:
	var rtl := Loc.is_rtl()
	for key in _sliders.keys():
		var d: Dictionary = _labels[key]
		var v: float = float(SaveSys.settings.get(key, 0.8))
		d["value"].text = "%d%%" % int(round(v * 100.0))
		d["label"].add_theme_font_override("font", Loc.font(true))
	_mute_val.text = Loc.t("set_mute_on") if bool(SaveSys.settings.get("mute", false)) else Loc.t("set_mute_off")
	_mute_val.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_mute_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if rtl else HORIZONTAL_ALIGNMENT_RIGHT
	for key in _sliders.keys():
		var s: HSlider = _sliders[key]
		var v2: float = float(SaveSys.settings.get(key, 0.8))
		if absf(s.value - v2) > 0.001:
			s.set_value_no_signal(v2)
	var q: String = str(SaveSys.settings.get("quality", "medium"))
	var qi: int = ["low", "medium", "high"].find(q)
	if qi < 0:
		qi = 1
	for i in range(3):
		var active: bool = i == qi
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.71, 0.07, 0.125, 0.92) if active else Color(0.10, 0.10, 0.11, 0.9)
		sb.border_color = Color(0.97, 0.92, 0.86, 0.8) if active else Color(0.91, 0.87, 0.81, 0.3)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		_quality_buttons[i].add_theme_stylebox_override("normal", sb)
		_quality_buttons[i].add_theme_stylebox_override("hover", sb)
		_quality_buttons[i].add_theme_stylebox_override("pressed", sb)
	for i in range(3):
		var code: String = ["en", "fa", "ja"][i]
		var active2: bool = code == Loc.lang
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = Color(0.71, 0.07, 0.125, 0.92) if active2 else Color(0.10, 0.10, 0.11, 0.9)
		sb2.border_color = Color(0.97, 0.92, 0.86, 0.8) if active2 else Color(0.91, 0.87, 0.81, 0.3)
		sb2.set_border_width_all(2)
		sb2.set_corner_radius_all(6)
		_lang_buttons[i].add_theme_stylebox_override("normal", sb2)
		_lang_buttons[i].add_theme_stylebox_override("hover", sb2)
		_lang_buttons[i].add_theme_stylebox_override("pressed", sb2)
	# tab highlight
	for i in range(4):
		var tb: Button = _tabs[i]
		var active3: bool = i == _tab_index
		var sb3 := StyleBoxFlat.new()
		sb3.bg_color = Color(0.71, 0.07, 0.125, 0.9) if active3 else Color(0.09, 0.09, 0.1, 0.72)
		sb3.border_color = Color(0.97, 0.92, 0.86, 0.75) if active3 else Color(0.91, 0.87, 0.81, 0.24)
		sb3.set_border_width_all(1)
		sb3.set_corner_radius_all(5)
		tb.add_theme_stylebox_override("normal", sb3)
		tb.add_theme_stylebox_override("hover", sb3)
		tb.add_theme_stylebox_override("pressed", sb3)
		tb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		tb.add_theme_color_override("font_color", Color(1, 0.97, 0.93) if active3 else Color(0.9, 0.86, 0.8))
	_tab_audio.visible = _tab_index == 0
	_tab_graphics.visible = _tab_index == 1
	_tab_controls.visible = _tab_index == 2
	_tab_language.visible = _tab_index == 3


func _set_tab(i: int) -> void:
	if i == _tab_index:
		return
	_tab_index = i
	Audio.ui_move()
	_sync_values()


func _on_slider(value: float, key: String) -> void:
	SaveSys.settings[key] = value
	if key == "ui_scale":
		SaveSys.settings[key] = clampf(value, 0.8, 1.25)
	Audio.apply_settings()
	_sync_values()
	_commit(false)


func _toggle_mute() -> void:
	SaveSys.settings["mute"] = not bool(SaveSys.settings.get("mute", false))
	Audio.apply_settings()
	Audio.ui_confirm()
	_sync_values()
	_commit(true)


func _set_quality(i: int) -> void:
	SaveSys.settings["quality"] = ["low", "medium", "high"][i]
	Game.quality = str(SaveSys.settings["quality"])
	Game.apply_quality()
	Audio.ui_confirm()
	_sync_values()
	_commit(true)


func _set_lang(i: int) -> void:
	var code: String = ["en", "fa", "ja"][i]
	Audio.ui_confirm()
	Loc.set_lang(code)
	_refresh()
	_commit(true)


func _reset_defaults() -> void:
	Audio.ui_confirm()
	var keep_lang: String = Loc.lang
	var keep_char: String = Game.selected_character
	SaveSys.settings = SaveSys._default_settings()
	SaveSys.settings["language"] = keep_lang
	SaveSys.settings["character"] = keep_char
	Audio.apply_settings()
	Game.quality = "medium"
	Game.apply_quality()
	_sync_values()
	_commit(true)
	_saved.text = Loc.t("set_reset_done")


func _commit(flash: bool) -> void:
	SaveSys.save_all()
	Game.settings_changed.emit()
	if flash:
		_saved.text = Loc.t("set_applied")
		_saved_t = 1.6
		_saved.modulate.a = 1.0


func _process(delta: float) -> void:
	_t += delta
	if _saved_t > 0.0:
		_saved_t -= delta
		_saved.modulate.a = clampf(_saved_t / 0.5, 0.0, 1.0)
	if _bg != null:
		_bg.modulate = Color(0.22 + 0.012 * sin(_t * 0.5), 0.21 + 0.012 * sin(_t * 0.5), 0.22)


func _on_back() -> void:
	Audio.ui_back()
	SaveSys.save_all()
	Audio.apply_settings()
	if from_screen == "gameplay":
		Router.goto("gameplay", {"mission": str(Game.pending_params.get("mission", Game.mission_id))})
	else:
		Router.goto("menu")
