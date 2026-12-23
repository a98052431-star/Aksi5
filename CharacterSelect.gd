extends Control
## Character selection & information: three original heroes with portrait,
## name, biography, personality, stat bars and gameplay traits.

const UiFx := preload("res://scripts/ui/UiFx.gd")
const UiKit := preload("res://scripts/ui/UiKit.gd")

var _bg: TextureRect
var _title: Label
var _sub: Label
var _portrait: TextureRect
var _name: Label
var _ctitle: Label
var _bio: Label
var _persona: Label
var _mod: Label
var _cards: Array = []
var _arrows: Array = []
var _confirm: Button
var _back: Button
var _chosen_tag: Label
var _index: int = 0
var _t: float = 0.0
var _stat_names: Array = []
var _stat_vals: Array = []
var _portrait_frame: Control
var _hint: Label
var _rng: AudioStreamPlayer


func _ready() -> void:
	var cur := Game.CHARACTER_ORDER.find(Game.selected_character)
	_index = cur if cur >= 0 else 0
	_build()
	if not Loc.language_changed.is_connected(_refresh):
		Loc.language_changed.connect(_refresh)
	if not Router.back_pressed.is_connected(_on_back):
		Router.back_pressed.connect(_on_back)
	Audio.play_music("music_menu", 0.8)
	_refresh()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = TextureRect.new()
	_bg.texture = load("res://assets/backgrounds/menu_bg.png")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.modulate = Color(0.22, 0.21, 0.22)
	add_child(_bg)
	add_child(UiFx.new())
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.035, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_title = _lbl("", 50, true, Color(0.96, 0.93, 0.88))
	add_child(_title)
	_sub = _lbl("", 21, false, Color(0.88, 0.84, 0.78, 0.88))
	add_child(_sub)

	_portrait_frame = Panel.new()
	_portrait_frame.add_theme_stylebox_override("panel", UiKit.paper_card_style(0.97))
	_portrait_frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_frame.add_child(_portrait)

	_name = _lbl("", 46, true, Color(0.97, 0.94, 0.89))
	add_child(_name)
	_ctitle = _lbl("", 23, false, Color("d13a45"))
	add_child(_ctitle)
	_bio = _lbl("", 20, false, Color(0.92, 0.89, 0.84, 0.94))
	_bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_bio)
	_persona = _lbl("", 18, false, Color(0.86, 0.83, 0.78, 0.86))
	_persona.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_persona)
	_mod = _lbl("", 18, true, Color(0.96, 0.88, 0.82, 0.95))
	_mod.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_mod)

	for i in range(5):
		var l := _lbl("", 16, false, Color(0.9, 0.87, 0.81, 0.9))
		add_child(l)
		_stat_names.append(l)
		var v := _lbl("", 16, true, Color(0.98, 0.95, 0.9))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(v)
		_stat_vals.append(v)

	for i in range(Game.CHARACTER_ORDER.size()):
		var c := Panel.new()
		c.add_theme_stylebox_override("panel", UiKit.paper_card_style(0.95))
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_child(c)
		_cards.append(c)
		var p := TextureRect.new()
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		p.name = "Portrait"
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.clip_contents = true
		c.add_child(p)
		var ch := Label.new()
		ch.name = "Name"
		ch.add_theme_font_override("font", Loc.font(true))
		ch.add_theme_font_size_override("font_size", 24)
		ch.add_theme_color_override("font_color", Color(0.09, 0.09, 0.1))
		ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ch)
		var tag := Label.new()
		tag.name = "Tag"
		tag.add_theme_font_override("font", Loc.font(true))
		tag.add_theme_font_size_override("font_size", 15)
		tag.add_theme_color_override("font_color", Color("b51220"))
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(tag)

	_confirm = Button.new()
	_confirm.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_confirm, true, 24)
	_confirm.pressed.connect(_on_confirm)
	add_child(_confirm)
	_back = Button.new()
	_back.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_back, false, 21)
	_back.pressed.connect(_on_back)
	add_child(_back)

	for dir in [-1, 1]:
		var ab := Button.new()
		ab.text = "‹" if dir < 0 else "›"
		ab.focus_mode = Control.FOCUS_NONE
		ab.add_theme_font_override("font", Loc.font(true))
		ab.add_theme_font_size_override("font_size", 42)
		ab.add_theme_color_override("font_color", Color(0.95, 0.91, 0.85))
		ab.add_theme_color_override("font_hover_color", Color(1, 0.85, 0.8))
		for st in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.05, 0.05, 0.055, 0.55 if st == "normal" else 0.9)
			sb.border_color = Color(0.91, 0.87, 0.81, 0.4)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(27)
			ab.add_theme_stylebox_override(st, sb)
		ab.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		ab.pressed.connect(_step.bind(dir))
		add_child(ab)
		_arrows.append(ab)


func _lbl(text: String, size: int, bold: bool, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Loc.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_outline_size", 5)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _refresh() -> void:
	if _title == null:
		return
	_title.text = Loc.t("char_title")
	_sub.text = Loc.t("char_sub")
	_back.text = Loc.t("btn_back")
	_layout()
	_sync()


func _layout() -> void:
	var vp := size
	if vp.x < 8.0:
		return
	var rtl := Loc.is_rtl()
	var k: float = clampf(vp.y / 720.0, 0.64, 1.2)
	_title.position = Vector2(vp.x * 0.055, vp.y * 0.045)
	_title.size = Vector2(vp.x * 0.6, 64.0 * k)
	_sub.position = Vector2(vp.x * 0.055, vp.y * 0.045 + 58.0 * k)
	_sub.size = Vector2(vp.x * 0.7, 30.0 * k)

	# left: portrait card
	var pw: float = minf(vp.x * 0.27, vp.y * 0.36)
	var ph: float = pw * 1.49
	var px: float = (vp.x - pw - vp.x * 0.055) if rtl else vp.x * 0.055
	var py: float = vp.y * 0.185
	_portrait_frame.position = Vector2(px, py)
	_portrait_frame.size = Vector2(pw, ph)
	_portrait.position = Vector2(10, 10)
	_portrait.size = Vector2(pw - 20.0, ph - 20.0)

	# middle column: name, title, bio, persona, trait, stats
	var mx: float = vp.x * 0.375
	var mw: float = vp.x * 0.305
	_name.position = Vector2(mx, py + 2.0)
	_name.size = Vector2(mw, 54.0 * k)
	_ctitle.position = Vector2(mx, py + 56.0 * k)
	_ctitle.size = Vector2(mw, 30.0 * k)
	_bio.position = Vector2(mx, py + 100.0 * k)
	_bio.size = Vector2(mw, 128.0 * k)
	_persona.position = Vector2(mx, py + 232.0 * k)
	_persona.size = Vector2(mw, 76.0 * k)
	_mod.position = Vector2(mx, py + 312.0 * k)
	_mod.size = Vector2(mw, 58.0 * k)
	# stats block under trait
	var sy: float = py + 384.0 * k
	for i in range(5):
		_stat_names[i].position = Vector2(mx, sy + i * 27.0 * k)
		_stat_names[i].size = Vector2(mw * 0.42, 24.0)
		_stat_vals[i].position = Vector2(mx + mw * 0.5, sy + i * 27.0 * k)
		_stat_vals[i].size = Vector2(mw * 0.5, 24.0)

	# right: three roster cards
	var area_x: float = vp.x * 0.71
	var area_w: float = vp.x * 0.25
	var cw: float = (area_w - 20.0) / 3.0
	var ch: float = minf(vp.y * 0.455, 330.0)
	var cy: float = vp.y * 0.20
	for i in range(3):
		var c: Panel = _cards[i]
		c.position = Vector2(area_x + i * (cw + 10.0), cy)
		c.size = Vector2(cw, ch)
		var p: TextureRect = c.get_node("Portrait")
		p.position = Vector2(6, 6)
		p.size = Vector2(cw - 12.0, ch - 58.0)
		var nm: Label = c.get_node("Name")
		nm.position = Vector2(4, ch - 52.0)
		nm.size = Vector2(cw - 8.0, 32.0)
		var tg: Label = c.get_node("Tag")
		tg.position = Vector2(4, ch - 24.0)
		tg.size = Vector2(cw - 8.0, 20.0)

	_confirm.position = Vector2(mx, py + 540.0 * k)
	_confirm.size = Vector2(minf(360.0, vw_guard(mx, vp.x)), 58.0)
	_back.position = Vector2(vp.x * 0.055, vp.y - 78.0)
	_back.size = Vector2(180, 52)
	_arrows[0].position = Vector2(_portrait_frame.position.x - 26.0, py + ph * 0.5 - 26.0)
	_arrows[0].size = Vector2(52, 52)
	_arrows[1].position = Vector2(px + pw - 26.0 if not rtl else px - 26.0, py + ph * 0.5 - 26.0)
	_arrows[1].size = Vector2(52, 52)


func vw_guard(x: float, total: float) -> float:
	return maxf(160.0, total * 0.32 - x if x < total * 0.4 else 360.0)


func _sync() -> void:
	var id: String = Game.CHARACTER_ORDER[_index]
	var d: Dictionary = Game.char_data(id)
	var rtl := Loc.is_rtl()
	_portrait.texture = load(str(d["portrait"]))
	_name.text = Loc.t(str(d["name_key"]))
	_ctitle.text = "— " + Loc.t(str(d["title_key"])) + " —"
	_bio.text = Loc.t(str(d["bio_key"]))
	_persona.text = Loc.t("char_persona") + ": " + Loc.t(str(d["persona_key"]))
	_mod.text = Loc.t("char_mod") + ": " + Loc.t(str(d["mod_key"]))
	for l in [_name, _ctitle, _bio, _persona, _mod]:
		l.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	var stat_keys := ["vitality", "stamina", "speed", "power", "spirit"]
	for i in range(5):
		var key: String = stat_keys[i]
		_stat_names[i].text = Loc.t("stat_" + key)
		var val: float = float(d.get(key, 0.5))
		var bars: int = int(round(val * 10.0))
		_stat_vals[i].text = "▮".repeat(bars) + "▯".repeat(maxi(0, 10 - bars)) + "  " + str(int(round(val * 100.0)))
		_stat_names[i].layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		_stat_vals[i].layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		_stat_names[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
		_stat_vals[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if rtl else HORIZONTAL_ALIGNMENT_RIGHT

	for i in range(3):
		var cid: String = Game.CHARACTER_ORDER[i]
		var cd: Dictionary = Game.char_data(cid)
		var card: Panel = _cards[i]
		var p: TextureRect = card.get_node("Portrait")
		p.texture = load(str(cd["portrait"]))
		var nm: Label = card.get_node("Name")
		nm.text = Loc.t(str(cd["name_key"]))
		var tg: Label = card.get_node("Tag")
		tg.text = Loc.t("char_chosen") if i == _index else ""
		var sb := UiKit.paper_card_style(0.98 if i == _index else 0.86)
		sb.border_color = Color("b51220") if i == _index else Color(0.09, 0.09, 0.1, 0.8)
		sb.set_border_width_all(4 if i == _index else 2)
		card.add_theme_stylebox_override("panel", sb)
		card.modulate = Color(1, 1, 1, 1.0 if i == _index else 0.72)
		if not card.has_meta("wired"):
			card.set_meta("wired", true)
			card.gui_input.connect(_on_card_input.bind(i))
			card.mouse_entered.connect(func() -> void: Audio.ui_move())

	_confirm.text = Loc.t("char_choose")
	_confirm.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_back.text = Loc.t("btn_back")
	_back.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_title.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_sub.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR


func _on_card_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select(i)
	elif event is InputEventScreenTouch and event.pressed:
		_select(i)


func _select(i: int) -> void:
	if i == _index:
		return
	_index = posmod(i, Game.CHARACTER_ORDER.size())
	Audio.ui_move()
	_sync()


func _step(dir: int) -> void:
	_select(_index + dir)


func _on_confirm() -> void:
	Audio.ui_confirm()
	Game.selected_character = Game.CHARACTER_ORDER[_index]
	SaveSys.settings["character"] = Game.selected_character
	SaveSys.save_all()
	var s: Dictionary = Game.slot()
	if not s.is_empty():
		s["character"] = Game.selected_character
		SaveSys.write_slot(Game.slot_index, s)
	if Game.pending_params.has("after") and str(Game.pending_params.get("after", "")) == "intro":
		Router.goto("menu", {"show_intro": true})
	else:
		Router.goto("menu")


func _on_back() -> void:
	Audio.ui_back()
	Game.selected_character = Game.CHARACTER_ORDER[_index]
	SaveSys.settings["character"] = Game.selected_character
	SaveSys.save_all()
	if Game.pending_params.has("from") and str(Game.pending_params.get("from", "")) == "settings":
		Router.goto("settings")
	else:
		Router.goto("menu")


func _process(delta: float) -> void:
	_t += delta
	if _portrait != null:
		_portrait.pivot_offset = _portrait.size * Vector2(0.5, 0.6)
		var s := 1.0 + 0.008 * sin(_t * 0.9)
		_portrait.scale = Vector2(s, s)
