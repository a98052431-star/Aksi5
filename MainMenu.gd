extends Control
## Cinematic main menu painted over the key art. All seven entries are functional.

const UiFx := preload("res://scripts/ui/UiFx.gd")
const UiKit := preload("res://scripts/ui/UiKit.gd")

var _bg: TextureRect
var _fx: CanvasLayer
var _title: Label
var _subtitle: Label
var _kanji: Label
var _tagline: Label
var _col: VBoxContainer
var _buttons: Array = []
var _t: float = 0.0
var _hint: Label
var _version: Label
var _lang_strip: HBoxContainer
var _intro_panel: Control
var _intro_step: int = 0
var _intro_text: Label
var _intro_begin: Button
var _intro_skip: Button
var _intro_title: Label
var _lang_row: Control
var _lang_buttons: Array = []


func _ready() -> void:
	Game.smoke_test = "--smoke-test" in OS.get_cmdline_user_args()
	SaveSys.last_slot = int(SaveSys.settings.get("last_slot", SaveSys.last_slot))
	_build()
	if not Loc.language_changed.is_connected(_refresh):
		Loc.language_changed.connect(_refresh)
	if not Game.settings_changed.is_connected(_refresh):
		Game.settings_changed.connect(_refresh)
	if not Router.back_pressed.is_connected(_on_back):
		Router.back_pressed.connect(_on_back)
	Audio.play_music("music_menu", 1.2)
	Audio.play_ambience("amb_wind", 1.5)
	_refresh()
	if Game.pending_params.has("show_intro") and bool(Game.pending_params.get("show_intro", false)):
		_show_intro()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_bg = TextureRect.new()
	_bg.texture = load("res://assets/backgrounds/menu_bg.png")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.modulate = Color(0.74, 0.72, 0.72)
	add_child(_bg)

	# warm ink wash to push the right side darker for text
	var wash := ColorRect.new()
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.set_color(0, Color(0.035, 0.035, 0.04, 0.0))
	grad.set_color(1, Color(0.035, 0.035, 0.04, 0.82))
	grad.add_point(0.38, Color(0.035, 0.035, 0.04, 0.0))
	grad.add_point(0.62, Color(0.035, 0.035, 0.04, 0.62))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 8
	var tr := TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.add_child(tr)
	wash.name = "Wash"
	add_child(wash)

	_fx = UiFx.new()
	add_child(_fx)

	var vig := TextureRect.new()
	vig.texture = load("res://assets/ui/vignette.png")
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.modulate.a = 0.9
	add_child(vig)

	# ---------- title block (left)
	_kanji = _lbl("赤い影", 34, false, Color(0.71, 0.07, 0.125))
	add_child(_kanji)
	_title = _lbl(Loc.t("game_title"), 122, true, Color(0.97, 0.94, 0.89))
	_title.add_theme_constant_override("shadow_outline_size", 10)
	add_child(_title)
	_subtitle = _lbl(Loc.t("game_subtitle"), 31, false, Color(0.91, 0.87, 0.81))
	add_child(_subtitle)
	_tagline = _lbl(Loc.t("tagline"), 19, false, Color(0.86, 0.82, 0.76, 0.82))
	add_child(_tagline)

	var line := TextureRect.new()
	line.name = "Rule"
	line.texture = load("res://assets/ui/brush_line.png")
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.modulate = Color(0.71, 0.07, 0.125, 0.95)
	add_child(line)

	# ---------- menu column (right)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 11)
	add_child(_col)
	var defs := [
		["menu_new", "new"], ["menu_continue", "continue"], ["menu_characters", "characters"],
		["menu_map", "map"], ["menu_settings", "settings"], ["menu_language", "language"], ["menu_credits", "credits"],
	]
	for d in defs:
		var b := Button.new()
		b.name = d[1]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(390, 57)
		b.focus_mode = Control.FOCUS_NONE
		_style_menu_button(b)
		b.pressed.connect(_on_entry.bind(d[1]))
		b.mouse_entered.connect(func() -> void:
			Audio.ui_move())
		_col.add_child(b)
		_buttons.append(b)

	# ---------- language quick row (bottom-left)
	_lang_row = HBoxContainer.new()
	_lang_row.add_theme_constant_override("separation", 10)
	add_child(_lang_row)
	for code in ["en", "fa", "ja"]:
		var lb := Button.new()
		lb.text = Loc.lang_label(code)
		lb.focus_mode = Control.FOCUS_NONE
		lb.custom_minimum_size = Vector2(104, 44)
		lb.add_theme_font_override("font", Loc.font(true))
		lb.add_theme_font_size_override("font_size", 17)
		lb.add_theme_color_override("font_color", Color(0.91, 0.87, 0.81))
		lb.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.88))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.055, 0.55)
		sb.border_color = Color(0.91, 0.87, 0.81, 0.3)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		var sbh := sb.duplicate() as StyleBoxFlat
		sbh.bg_color = Color(0.71, 0.07, 0.125, 0.85)
		sbh.border_color = Color(0.97, 0.92, 0.86, 0.8)
		lb.add_theme_stylebox_override("normal", sb)
		lb.add_theme_stylebox_override("hover", sbh)
		lb.add_theme_stylebox_override("pressed", sbh)
		lb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		lb.pressed.connect(_on_lang.bind(code))
		_lang_row.add_child(lb)
		_lang_buttons.append(lb)

	_hint = _lbl("", 17, false, Color(0.91, 0.87, 0.81, 0.66))
	add_child(_hint)
	_version = _lbl("", 15, false, Color(0.91, 0.87, 0.81, 0.5))
	add_child(_version)

	_build_intro()


func _style_menu_button(b: Button) -> void:
	b.add_theme_font_override("font", Loc.font(true))
	b.add_theme_font_size_override("font_size", 27)
	b.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.92))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.84))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.53, 0.5, 0.7))
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.045, 0.045, 0.05, 0.5)
	n.border_color = Color(0, 0, 0, 0)
	n.border_width_left = 4
	n.set_corner_radius_all(3)
	n.content_margin_left = 26
	n.content_margin_right = 18
	n.content_margin_top = 8
	n.content_margin_bottom = 8
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.71, 0.07, 0.125, 0.88)
	h.border_color = Color(0.98, 0.92, 0.86, 0.85)
	h.border_width_left = 6
	h.shadow_color = Color(0.71, 0.07, 0.125, 0.35)
	h.shadow_size = 14
	var p := h.duplicate() as StyleBoxFlat
	p.bg_color = Color(0.52, 0.045, 0.09, 0.96)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", n)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _lbl(text: String, size: int, bold: bool, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Loc.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _refresh() -> void:
	if _title == null:
		return
	var rtl := Loc.is_rtl()
	var s: float = float(SaveSys.settings.get("ui_scale", 1.0))
	var vp := size
	if vp.x < 8.0:
		vp = Vector2(1280, 720)
	_title.text = Loc.t("game_title")
	_subtitle.text = Loc.t("game_subtitle")
	_tagline.text = Loc.t("tagline")
	_kanji.text = Loc.t("game_kanji")
	_hint.text = Loc.t("menu_hint")
	_version.text = Loc.t("menu_version")
	var f := Loc.font(true)
	for l in [_title, _subtitle, _kanji, _tagline, _hint, _version]:
		l.add_theme_font_override("font", Loc.font(l == _title or l == _subtitle or l == _kanji))
		l.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	for b in _buttons:
		b.text = Loc.t("menu_" + str(b.name))
		b.add_theme_font_override("font", f)
		b.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
		if rtl:
			b.add_theme_stylebox_override("normal", _mirror_style(b.get_theme_stylebox("normal")))
			b.add_theme_stylebox_override("hover", _mirror_style(b.get_theme_stylebox("hover")))
			b.add_theme_stylebox_override("pressed", _mirror_style(b.get_theme_stylebox("pressed")))
		else:
			b.add_theme_stylebox_override("normal", _unmirror_style(b.get_theme_stylebox("normal")))
			b.add_theme_stylebox_override("hover", _unmirror_style(b.get_theme_stylebox("hover")))
			b.add_theme_stylebox_override("pressed", _unmirror_style(b.get_theme_stylebox("pressed")))
	# continue is disabled when there is no chronicle
	var cont: Button = _col.get_node_or_null("continue")
	if cont != null:
		cont.disabled = not SaveSys.has_any_save()
		cont.tooltip_text = Loc.t("menu_continue_missing") if cont.disabled else ""
	for i in range(_lang_buttons.size()):
		var code: String = ["en", "fa", "ja"][i]
		var lb: Button = _lang_buttons[i]
		var active: bool = code == Loc.lang
		var sb := lb.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
		sb.bg_color = Color(0.71, 0.07, 0.125, 0.9) if active else Color(0.05, 0.05, 0.055, 0.55)
		sb.border_color = Color(0.97, 0.92, 0.86, 0.85) if active else Color(0.91, 0.87, 0.81, 0.3)
		lb.add_theme_stylebox_override("normal", sb)
	_layout()


func _mirror_style(sb: StyleBox) -> StyleBox:
	var d := sb.duplicate() as StyleBoxFlat
	if d != null:
		d.border_width_left = 0
		d.border_width_right = 4
		d.content_margin_left = 18
		d.content_margin_right = 26
	return d


func _unmirror_style(sb: StyleBox) -> StyleBox:
	var d := sb.duplicate() as StyleBoxFlat
	if d != null:
		d.border_width_left = 4
		d.border_width_right = 0
		d.content_margin_left = 26
		d.content_margin_right = 18
	return d


func _layout() -> void:
	var vp := size
	if vp.x < 8.0:
		return
	var rtl := Loc.is_rtl()
	var k: float = clampf(vp.y / 720.0, 0.62, 1.25)
	var s: float = float(SaveSys.settings.get("ui_scale", 1.0))
	var left_x: float = vp.x * 0.058
	var right_block_w: float = 390.0 * s

	# title block sits on the calm left part of the painting
	_kanji.position = Vector2(left_x + 2.0, vp.y * 0.105)
	_kanji.size = Vector2(360.0 * k, 44.0 * k)
	_title.position = Vector2(left_x - 4.0, vp.y * 0.105 + 34.0 * k)
	_title.size = Vector2(640.0 * k, 140.0 * k)
	_title.add_theme_font_size_override("font_size", int(118.0 * k * s))
	_subtitle.position = Vector2(left_x, vp.y * 0.105 + 158.0 * k)
	_subtitle.size = Vector2(620.0 * k, 40.0 * k)
	_subtitle.add_theme_font_size_override("font_size", int(29.0 * k * s))
	var rule: TextureRect = get_node_or_null("Rule")
	if rule != null:
		rule.position = Vector2(left_x, vp.y * 0.105 + 206.0 * k)
		rule.size = Vector2(330.0 * k, 14.0 * k)
	_tagline.position = Vector2(left_x, vp.y * 0.105 + 226.0 * k)
	_tagline.size = Vector2(560.0 * k, 28.0 * k)
	_tagline.add_theme_font_size_override("font_size", int(18.0 * k * s))

	# menu column on the right (or left in RTL)
	var col_h: float = _buttons.size() * 57.0 * s + (_buttons.size() - 1) * 11.0
	var col_x: float = (vp.x * 0.06) if rtl else (vp.x - right_block_w - vp.x * 0.075)
	_col.position = Vector2(col_x, (vp.y - col_h) * 0.5 + 6.0)
	_col.size = Vector2(right_block_w, col_h)

	# language strip bottom-left
	var lw: float = _lang_buttons.size() * 104.0 + (_lang_buttons.size() - 1) * 10.0
	_lang_row.position = Vector2((vp.x - lw - vp.x * 0.058) if rtl else vp.x * 0.058, vp.y - 68.0)
	_lang_row.size = Vector2(lw, 44.0)
	_hint.position = Vector2(vp.x * 0.058, vp.y - 104.0)
	_hint.size = Vector2(460.0, 26.0)
	_version.position = Vector2(vp.x - 320.0 - vp.x * 0.058, vp.y - 44.0)
	_version.size = Vector2(320.0, 24.0)
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _process(delta: float) -> void:
	_t += delta
	# slow ken-burns breath on the key art keeps the menu painting alive
	if _bg != null:
		var z := 1.035 + 0.012 * sin(_t * 0.22)
		_bg.pivot_offset = size * 0.45
		_bg.scale = Vector2(z, z)
		_bg.position = Vector2(-size.x * 0.018, -size.y * 0.012)


func _on_lang(code: String) -> void:
	Audio.ui_confirm()
	Loc.set_lang(code)
	Audio.play_sfx("ui_page", 0.03, -3.0)
	_refresh()


func _on_entry(id: String) -> void:
	if Router.busy:
		return
	Audio.ui_confirm()
	match id:
		"new":
			Router.goto("saves", {"mode": "new"})
		"continue":
			var idx := SaveSys.latest_slot()
			if idx >= 0 and Game.load_slot(idx):
				Router.goto("map")
		"characters":
			Router.goto("characters")
		"map":
			if SaveSys.has_any_save():
				var li := SaveSys.latest_slot()
				if li >= 0:
					Game.load_slot(li)
				Router.goto("map")
			else:
				Router.goto("saves", {"mode": "new"})
		"settings":
			Router.goto("settings", {"from": "menu"})
		"language":
			Cycle_language()
		"credits":
			Router.goto("credits")


func Cycle_language() -> void:
	var i: int = Loc.LANGS.find(Loc.lang)
	_on_lang(Loc.LANGS[(i + 1) % Loc.LANGS.size()])


func _on_back() -> void:
	if _intro_panel != null and _intro_panel.visible:
		_intro_advance()
		return
	if Loc.lang != "en":
		_on_lang("en")


# ------------------------------------------------------------------ intro cinematic
func _build_intro() -> void:
	_intro_panel = Control.new()
	_intro_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro_panel.visible = false
	add_child(_intro_panel)

	var dim := ColorRect.new()
	dim.color = Color(0.028, 0.028, 0.032, 0.93)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_panel.add_child(dim)

	var img := TextureRect.new()
	img.texture = load("res://assets/backgrounds/menu_bg.png")
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.modulate = Color(0.55, 0.52, 0.52, 0.55)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_panel.add_child(img)

	_intro_title = _lbl("", 30, false, Color(0.71, 0.075, 0.125))
	_intro_panel.add_child(_intro_title)

	_intro_text = _lbl("", 31, false, Color(0.96, 0.93, 0.88))
	_intro_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_intro_panel.add_child(_intro_text)

	var seal := TextureRect.new()
	seal.texture = load("res://assets/ui/seal.png")
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	seal.size = Vector2(86, 86)
	seal.position = Vector2(64, 54)
	_intro_panel.add_child(seal)

	_intro_begin = Button.new()
	_intro_begin.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_intro_begin, true, 26)
	_intro_begin.pressed.connect(_intro_finish)
	_intro_panel.add_child(_intro_begin)

	_intro_skip = Button.new()
	_intro_skip.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_intro_skip, false, 20)
	_intro_skip.pressed.connect(_intro_finish)
	_intro_panel.add_child(_intro_skip)


func _show_intro() -> void:
	_intro_step = 0
	_intro_panel.visible = true
	_refresh_intro()


func _refresh_intro() -> void:
	var vp := size
	if vp.x < 8.0:
		vp = Vector2(1280, 720)
	var rtl := Loc.is_rtl()
	_intro_title.text = Loc.t("game_kanji") + "   " + Loc.t("game_subtitle")
	_intro_title.add_theme_font_override("font", Loc.font(true))
	_intro_title.position = Vector2(170, 64)
	_intro_title.size = Vector2(920, 44)
	_intro_text.text = Loc.t("intro_%d" % (_intro_step + 1))
	_intro_text.add_theme_font_override("font", Loc.font(false))
	_intro_text.add_theme_font_size_override("font_size", 32 if not rtl else 30)
	_intro_text.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_intro_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_intro_text.position = Vector2(vp.x * 0.12, vp.y * 0.30)
	_intro_text.size = Vector2(vp.x * 0.76, vp.y * 0.34)
	_intro_begin.text = Loc.t("intro_begin") if _intro_step >= 2 else Loc.t("btn_continue")
	_intro_begin.position = Vector2(vp.x * 0.5 - 170, vp.y - 148)
	_intro_begin.size = Vector2(340, 62)
	_intro_begin.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_intro_skip.text = Loc.t("intro_skip")
	_intro_skip.position = Vector2(vp.x - 190, 62)
	_intro_skip.size = Vector2(140, 46)


func _intro_advance() -> void:
	_intro_step += 1
	if _intro_step >= 3:
		_intro_finish()
	else:
		Audio.play_sfx("ui_page", 0.03, -2.0)
		_refresh_intro()


func _intro_finish() -> void:
	Audio.ui_confirm()
	_intro_panel.visible = false
	Router.goto("saves", {"mode": "new"})
