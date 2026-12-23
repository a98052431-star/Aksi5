extends Control
## Save-slot chooser: used for New Game and for loading a chronicle.

const UiFx := preload("res://scripts/ui/UiFx.gd")
const UiKit := preload("res://scripts/ui/UiKit.gd")
signal _dummy

var mode: String = "new"        # new | load
var _bg: TextureRect
var _title: Label
var _sub: Label
var _cards: Array = []
var _back: Button
var _t: float = 0.0
var _confirm: Control
var _pending_index: int = -1
var _pending_action: String = ""
var _confirm_text: Label
var _confirm_yes: Button
var _confirm_no: Button
var _toast: Label


func _ready() -> void:
	mode = str(Game.pending_params.get("mode", "new"))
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
	_bg.modulate = Color(0.30, 0.29, 0.30)
	add_child(_bg)
	add_child(UiFx.new())
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.035, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_title = _lbl("", 56, true, Color(0.96, 0.93, 0.88))
	add_child(_title)
	_sub = _lbl("", 22, false, Color(0.88, 0.84, 0.78, 0.88))
	add_child(_sub)
	var rule := TextureRect.new()
	rule.name = "Rule"
	rule.texture = load("res://assets/ui/brush_line.png")
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.modulate = Color(0.71, 0.07, 0.125, 0.95)
	add_child(rule)

	for i in range(SaveSys.SLOT_COUNT):
		var card := _make_card(i)
		add_child(card)
		_cards.append(card)

	_back = Button.new()
	_back.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_back, false, 22)
	_back.pressed.connect(_on_back)
	add_child(_back)

	_toast = _lbl("", 22, true, Color(0.96, 0.9, 0.84))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_toast)
	_toast.modulate.a = 0.0

	_confirm = _build_confirm()
	add_child(_confirm)


func _build_confirm() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.025, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(dim)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", UiKit.paper_card_style(0.98))
	card.size = Vector2(560, 260)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-280, -130)
	c.add_child(card)
	_confirm_text = Label.new()
	_confirm_text.add_theme_font_override("font", Loc.font(true))
	_confirm_text.add_theme_font_size_override("font_size", 26)
	_confirm_text.add_theme_color_override("font_color", Color(0.09, 0.09, 0.1))
	_confirm_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_text.position = Vector2(36, 34)
	_confirm_text.size = Vector2(488, 82)
	card.add_child(_confirm_text)
	var body := Label.new()
	body.name = "Body"
	body.add_theme_font_override("font", Loc.font(false))
	body.add_theme_font_size_override("font_size", 19)
	body.add_theme_color_override("font_color", Color(0.25, 0.24, 0.23))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.position = Vector2(44, 108)
	body.size = Vector2(472, 52)
	card.add_child(body)
	_confirm_yes = Button.new()
	_confirm_yes.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_confirm_yes, true, 22)
	_confirm_yes.position = Vector2(60, 178)
	_confirm_yes.size = Vector2(200, 54)
	_confirm_yes.pressed.connect(_confirm_do)
	card.add_child(_confirm_yes)
	_confirm_no = Button.new()
	_confirm_no.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_confirm_no, false, 22)
	_confirm_no.position = Vector2(300, 178)
	_confirm_no.size = Vector2(200, 54)
	_confirm_no.pressed.connect(func() -> void:
		Audio.ui_back()
		_confirm.visible = false)
	card.add_child(_confirm_no)
	return c


func _make_card(_i: int) -> Panel:
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", UiKit.paper_card_style(0.95))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return card


func _lbl(text: String, size: int, bold: bool, color: Color, shadow := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Loc.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("shadow_outline_size", 5)
		l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _refresh() -> void:
	if _title == null:
		return
	var rtl := Loc.is_rtl()
	_title.text = Loc.t("newgame_title") if mode == "new" else Loc.t("menu_continue")
	_sub.text = Loc.t("newgame_sub") if mode == "new" else Loc.t("newgame_sub")
	_title.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_sub.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_back.text = Loc.t("btn_back")
	_confirm_text.text = Loc.t("newgame_overwrite") if _pending_action == "overwrite" else Loc.t("newgame_delete")
	var body: Label = _confirm.get_child(1).get_node_or_null("Body")
	if body != null:
		body.text = Loc.t("newgame_confirm_body")
	_confirm_yes.text = Loc.t("btn_yes")
	_confirm_no.text = Loc.t("btn_no")
	_layout()
	_sync_cards()


func _layout() -> void:
	var vp := size
	if vp.x < 8.0:
		return
	var rtl := Loc.is_rtl()
	var k: float = clampf(vp.y / 720.0, 0.66, 1.2)
	_title.position = Vector2(vp.x * 0.06, vp.y * 0.07)
	_title.size = Vector2(vp.x * 0.8, 70.0 * k)
	_sub.position = Vector2(vp.x * 0.06, vp.y * 0.07 + 66.0 * k)
	_sub.size = Vector2(vp.x * 0.8, 32.0 * k)
	var rule: TextureRect = get_node_or_null("Rule")
	if rule != null:
		rule.position = Vector2(vp.x * 0.06, vp.y * 0.07 + 108.0 * k)
		rule.size = Vector2(340.0 * k, 14.0 * k)
	var gap: float = 22.0
	var cw: float = minf((vp.x * 0.88 - gap * 2.0) / 3.0, 390.0)
	var ch: float = minf(vp.y * 0.46, 308.0)
	var total_w: float = cw * 3.0 + gap * 2.0
	var x0: float = (vp.x - total_w) * 0.5
	var y0: float = vp.y * 0.28
	for i in range(_cards.size()):
		var card: Panel = _cards[i]
		card.position = Vector2(x0 + i * (cw + gap), y0)
		card.size = Vector2(cw, ch)
	_back.position = Vector2(vp.x * 0.06, vp.y - 86.0)
	_back.size = Vector2(190, 54)
	_toast.position = Vector2(vp.x * 0.5 - 200, vp.y - 82.0)
	_toast.size = Vector2(400, 40)
	for l in [_confirm_text, _confirm.get_child(1).get_node("Body"), _confirm_yes, _confirm_no]:
		l.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR


func _sync_cards() -> void:
	var rtl := Loc.is_rtl()
	for i in range(_cards.size()):
		var card: Panel = _cards[i]
		for c in card.get_children():
			c.queue_free()
		card.set_meta("slot", i)
		var s = SaveSys.slots[i] if i < SaveSys.slots.size() else null
		var exists: bool = typeof(s) == TYPE_DICTIONARY and bool(s.get("exists", false))
		var pad: float = 22.0
		var w: float = card.size.x
		var h: float = card.size.y

		var seal := TextureRect.new()
		seal.texture = load("res://assets/ui/seal.png")
		seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seal.position = Vector2((w - 64.0 - pad) if not rtl else pad, pad - 6.0)
		seal.size = Vector2(64, 64)
		seal.modulate = Color(1, 1, 1, 1.0 if exists else 0.28)
		card.add_child(seal)

		var num := Label.new()
		num.text = Loc.t("newgame_slot", [i + 1])
		num.add_theme_font_override("font", Loc.font(true))
		num.add_theme_font_size_override("font_size", 30)
		num.add_theme_color_override("font_color", Color(0.09, 0.09, 0.10))
		num.position = Vector2(pad, pad)
		num.size = Vector2(w - pad * 2 - 68.0, 44)
		num.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		card.add_child(num)

		var rule := TextureRect.new()
		rule.texture = load("res://assets/ui/brush_line_2.png")
		rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rule.stretch_mode = TextureRect.STRETCH_SCALE
		rule.modulate = Color(0.71, 0.07, 0.125, 0.9 if exists else 0.25)
		rule.position = Vector2(pad, pad + 54.0)
		rule.size = Vector2(w - pad * 2, 12)
		card.add_child(rule)

		var lines: Array = []
		if exists:
			var chd: Dictionary = Game.CHARACTERS.get(str(s.get("character", "akai")), Game.CHARACTERS["akai"])
			var mid: String = str(s.get("mission", "m1"))
			var m: Dictionary = Game.MissionDB.MISSIONS.get(mid, Game.MissionDB.MISSIONS["m1"])
			lines.append(Loc.t("slot_character", [Loc.t(str(chd["name_key"]))]))
			lines.append(Loc.t("slot_mission", [Loc.t(str(m["title_key"]))]))
			var comp: Dictionary = s.get("completed", {})
			lines.append(Loc.t("slot_time", [Game.format_time(float(s.get("playtime", 0.0)))]))
			lines.append(Loc.t("map_progress", [comp.size(), 3]))
		else:
			lines.append(Loc.t("newgame_empty"))
		var ly: float = pad + 80.0
		for text in lines:
			var l := Label.new()
			l.text = str(text)
			l.add_theme_font_override("font", Loc.font(false))
			l.add_theme_font_size_override("font_size", 21 if text == lines[0] else 18)
			l.add_theme_color_override("font_color", Color(0.13, 0.13, 0.14) if exists else Color(0.42, 0.40, 0.37))
			l.position = Vector2(pad, ly)
			l.size = Vector2(w - pad * 2, 34)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
			card.add_child(l)
			ly += 38.0

		# hint footer
		var hint := Label.new()
		hint.text = Loc.t("btn_start") if (mode == "new" and not exists) else (Loc.t("btn_continue") if exists else Loc.t("btn_cancel"))
		hint.add_theme_font_override("font", Loc.font(true))
		hint.add_theme_font_size_override("font_size", 19)
		hint.add_theme_color_override("font_color", Color("b51220") if (mode == "new" or exists) else Color(0.45, 0.43, 0.4))
		hint.position = Vector2(pad, h - 46.0)
		hint.size = Vector2(w - pad * 2, 30)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
		hint.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		card.add_child(hint)

		# delete button for existing slots in "new" mode
		if exists and mode == "new":
			var del := Button.new()
			del.text = Loc.t("btn_delete")
			del.focus_mode = Control.FOCUS_NONE
			del.add_theme_font_override("font", Loc.font(false))
			del.add_theme_font_size_override("font_size", 15)
			del.add_theme_color_override("font_color", Color(0.5, 0.12, 0.15))
			del.add_theme_color_override("font_hover_color", Color("b51220"))
			del.position = Vector2((pad if not rtl else w - pad - 78.0), h - 50.0)
			del.size = Vector2(78, 34)
			del.pressed.connect(_on_delete.bind(i))
			card.add_child(del)

		if not card.has_meta("wired"):
			card.set_meta("wired", true)
			card.gui_input.connect(_on_card_input.bind(i))
			card.mouse_entered.connect(_on_card_hover.bind(i))


func _on_card_hover(i: int) -> void:
	Audio.ui_move()
	for k in range(_cards.size()):
		var c: Panel = _cards[k]
		var sb := UiKit.paper_card_style(0.98 if k == i else 0.93)
		sb.border_color = Color("b51220") if k == i else Color(0.09, 0.09, 0.1, 0.85)
		sb.set_border_width_all(4 if k == i else 3)
		c.add_theme_stylebox_override("panel", sb)


func _on_card_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select_slot(i)
	elif event is InputEventScreenTouch and event.pressed:
		_select_slot(i)


func _on_delete(i: int) -> void:
	Audio.ui_back()
	_pending_index = i
	_pending_action = "delete"
	_confirm.visible = true
	_refresh()


func _select_slot(i: int) -> void:
	if _confirm.visible:
		return
	var s = SaveSys.slots[i] if i < SaveSys.slots.size() else null
	var exists: bool = typeof(s) == TYPE_DICTIONARY and bool(s.get("exists", false))
	if mode == "load":
		if exists:
			Audio.ui_confirm()
			if Game.load_slot(i):
				Router.goto("map")
		else:
			Audio.ui_back()
		return
	if exists:
		Audio.ui_move()
		_pending_index = i
		_pending_action = "overwrite"
		_confirm.visible = true
		_refresh()
	else:
		Audio.ui_confirm()
		Game.start_new_game(i, Game.selected_character)
		Audio.stop_music(0.4)
		Router.goto("characters", {"after": "intro"})


func _confirm_do() -> void:
	_confirm.visible = false
	Audio.ui_confirm()
	var i := _pending_index
	if _pending_action == "delete":
		SaveSys.delete_slot(i)
		_flash_toast(Loc.t("newgame_delete"))
		_refresh()
		return
	# overwrite → new game
	Game.start_new_game(i, Game.selected_character)
	Router.goto("characters", {"after": "intro"})


func _flash_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(1.4)
	t.tween_property(_toast, "modulate:a", 0.0, 0.4)


func _process(delta: float) -> void:
	_t += delta
	if _bg != null:
		_bg.modulate = Color(0.30 + 0.015 * sin(_t * 0.5), 0.29 + 0.015 * sin(_t * 0.5), 0.30)


func _on_back() -> void:
	if _confirm.visible:
		_confirm.visible = false
		Audio.ui_back()
		return
	Audio.ui_back()
	Router.goto("menu")
