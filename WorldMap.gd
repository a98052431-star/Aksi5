extends Control
## Interactive world map painted on an antique ink scroll. Six location nodes,
## mission panel, chapter states (locked / available / current / complete).

const UiFx := preload("res://scripts/ui/UiFx.gd")
const UiKit := preload("res://scripts/ui/UiKit.gd")

var _bg: TextureRect
var _dim: ColorRect
var _title: Label
var _sub: Label
var _progress: Label
var _panel: Panel
var _panel_chapter: Label
var _panel_title: Label
var _panel_desc: Label
var _panel_obj: Label
var _panel_state: Label
var _panel_reward: Label
var _play: Button
var _back: Button
var _nodes: Array = []
var _node_keys: Array = []
var _selected: String = ""
var _t: float = 0.0
var _toast: Label


func _ready() -> void:
	if not Loc.language_changed.is_connected(_refresh):
		Loc.language_changed.connect(_refresh)
	if not Router.back_pressed.is_connected(_on_back):
		Router.back_pressed.connect(_on_back)
	if SaveSys.last_slot < 0 or not SaveSys.has_any_save():
		toast_key = "map_locked"
	_build()
	Audio.play_music("music_map", 1.0)
	Audio.play_ambience("amb_wind", 1.2)
	_select_default()
	_refresh()


var toast_key: String = ""
var _toast_t: float = 0.0


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_bg = TextureRect.new()
	_bg.texture = load("res://assets/backgrounds/world_map.png")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	add_child(UiFx.new())

	# soft dark edges (but keep the paper bright in the middle)
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.03, 0.035, 0.18)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_title = _lbl("", 44, true, Color(0.10, 0.09, 0.09))
	_title.add_theme_color_override("font_shadow_color", Color(0.96, 0.93, 0.87, 0.9))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 2)
	_title.add_theme_constant_override("shadow_outline_size", 5)
	add_child(_title)
	_sub = _lbl("", 20, false, Color(0.20, 0.18, 0.17, 0.9))
	add_child(_sub)
	_progress = _lbl("", 18, true, Color(0.45, 0.06, 0.09))
	add_child(_progress)

	# mission panel (right)
	_panel = Panel.new()
	_panel.add_theme_stylebox_override("panel", UiKit.paper_card_style(0.97))
	add_child(_panel)
	_panel_chapter = _mk_panel_label(16, true, Color("b51220"))
	_panel_title = _mk_panel_label(27, true, Color(0.09, 0.09, 0.10))
	_panel_desc = _mk_panel_label(17, false, Color(0.2, 0.19, 0.18))
	_panel_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_obj = _mk_panel_label(16, true, Color(0.12, 0.12, 0.13))
	_panel_obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_state = _mk_panel_label(15, true, Color("b51220"))
	_panel_reward = _mk_panel_label(15, false, Color(0.3, 0.28, 0.26))
	_panel_reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_play = Button.new()
	_play.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_play, true, 22)
	_play.pressed.connect(_on_play)
	_panel.add_child(_play)
	_back = Button.new()
	_back.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_back, false, 20)
	_back.pressed.connect(_on_back)
	add_child(_back)
	_toast = _lbl("", 22, true, Color(0.98, 0.94, 0.88))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_toast)
	_toast.modulate.a = 0.0

	# location nodes
	for key in Game.MissionDB.LOCATION_NODES.keys():
		_node_keys.append(key)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.flat = false
		b.text = ""
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(_on_node.bind(key))
		b.mouse_entered.connect(func() -> void: Audio.ui_move())
		add_child(b)
		b.draw.connect(_draw_node.bind(b))
		_nodes.append(b)


func _mk_panel_label(size: int, bold: bool, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", Loc.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(l)
	return l


func _lbl(text: String, size: int, bold: bool, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Loc.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _select_default() -> void:
	# Prefer the player's current mission location, else the first node.
	var cur: Dictionary = Game.current_mission()
	var loc: String = str(cur.get("location", "loc_village"))
	if Game.MissionDB.LOCATION_NODES.has(loc):
		_selected = loc
	else:
		_selected = "loc_village"


func _node_for_loc(loc: String) -> String:
	var n: Dictionary = Game.MissionDB.LOCATION_NODES.get(loc, {})
	return str(n.get("mission", ""))


func _refresh() -> void:
	if _title == null:
		return
	var rtl := Loc.is_rtl()
	_title.text = Loc.t("map_title")
	_sub.text = Loc.t("map_sub")
	var completed: Dictionary = Game.completed()
	var comp_count: int = 0
	for k in ["m1", "m2", "m3"]:
		if completed.has(k):
			comp_count += 1
	_progress.text = Loc.t("map_progress", [comp_count, 3])
	_back.text = Loc.t("map_close")
	_layout()
	for i in range(_nodes.size()):
		var b: Button = _nodes[i]
		b.text = ""
		b.tooltip_text = Loc.t(_node_keys[i])
	_layout_panel()
	_sync_panel()


func _layout() -> void:
	var vp := size
	if vp.x < 8.0:
		return
	var rtl := Loc.is_rtl()
	_title.position = Vector2(vp.x * 0.038, vp.y * 0.045)
	_title.size = Vector2(vp.x * 0.6, 54)
	_sub.position = Vector2(vp.x * 0.038, vp.y * 0.045 + 50.0)
	_sub.size = Vector2(vp.x * 0.6, 28)
	_progress.position = Vector2(vp.x * 0.038, vp.y * 0.045 + 80.0)
	_progress.size = Vector2(vp.x * 0.5, 26)
	for l in [_title, _sub, _progress]:
		l.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_back.position = Vector2(vp.x * 0.038, vp.y - 76.0)
	_back.size = Vector2(210, 52)
	_back.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_toast.position = Vector2(vp.x * 0.5 - 260, vp.y - 72.0)
	_toast.size = Vector2(520, 40)
	# nodes
	for i in range(_nodes.size()):
		var key: String = _node_keys[i]
		var mp: Vector2 = Game.MissionDB.LOCATION_NODES[key]["map_pos"]
		var b: Button = _nodes[i]
		b.position = Vector2(vp.x * mp.x - 34.0, vp.y * mp.y - 34.0)
		b.size = Vector2(68, 68)


func _layout_panel() -> void:
	var vp := size
	if vp.x < 8.0:
		return
	var rtl := Loc.is_rtl()
	var pw: float = minf(vp.x * 0.30, 400.0)
	var ph: float = minf(vp.y * 0.66, 470.0)
	var px: float = (vp.x * 0.038) if rtl else (vp.x - pw - vp.x * 0.038)
	var py: float = vp.y * 0.17
	_panel.position = Vector2(px, py)
	_panel.size = Vector2(pw, ph)
	var pad: float = 22.0
	var y: float = 22.0
	_panel_chapter.position = Vector2(pad, y)
	_panel_chapter.size = Vector2(pw - pad * 2, 24)
	y += 26.0
	_panel_title.position = Vector2(pad, y)
	_panel_title.size = Vector2(pw - pad * 2, 40)
	y += 46.0
	_panel_desc.position = Vector2(pad, y)
	_panel_desc.size = Vector2(pw - pad * 2, 78)
	y += 86.0
	_panel_obj.position = Vector2(pad, y)
	_panel_obj.size = Vector2(pw - pad * 2, 44)
	y += 52.0
	_panel_state.position = Vector2(pad, y)
	_panel_state.size = Vector2(pw - pad * 2, 24)
	y += 30.0
	_panel_reward.position = Vector2(pad, y)
	_panel_reward.size = Vector2(pw - pad * 2, 54)
	_play.position = Vector2(pad, ph - 76.0)
	_play.size = Vector2(pw - pad * 2, 56)
	_play.visible = true
	for l in [_panel_chapter, _panel_title, _panel_desc, _panel_obj, _panel_state, _panel_reward]:
		l.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_play.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR


func _mission_for_selected() -> String:
	return _node_for_loc(_selected)


func _sync_panel() -> void:
	var mid: String = _mission_for_selected()
	if mid == "" or not Game.MissionDB.MISSIONS.has(mid):
		return
	var m: Dictionary = Game.MissionDB.MISSIONS[mid]
	var idx: int = Game.MissionDB.ORDER.find(mid) + 1
	var playable: bool = bool(m.get("playable", true))
	var unlocked: bool = Game.is_mission_unlocked(mid)
	var done: bool = Game.is_mission_completed(mid)
	_panel_chapter.text = Loc.t("map_mission", [idx])
	_panel_title.text = Loc.t(str(m["title_key"]))
	_panel_desc.text = Loc.t(str(m["desc_key"]))
	_panel_obj.text = Loc.t("char_info") + ": " + Loc.t(str(m["objective_key"]))
	var state_text := ""
	if not playable:
		state_text = Loc.t("map_locked")
	elif done:
		state_text = "✓ " + Loc.t("map_completed")
	elif unlocked:
		state_text = Loc.t("map_available")
	else:
		state_text = Loc.t("map_locked")
	_panel_state.text = state_text
	_panel_state.add_theme_color_override("font_color", Color("b51220") if (unlocked or done) else Color(0.45, 0.34, 0.3))
	var reward_key: String = str(m.get("rewards", {}).get("key", "reward_soon"))
	_panel_reward.text = (Loc.t("map_available") + ": " + Loc.t(reward_key)) if unlocked else ""
	if playable and unlocked:
		_play.disabled = false
		_play.text = Loc.t("map_play")
		_play.add_theme_font_override("font", Loc.font(true))
	else:
		_play.disabled = true
		_play.text = Loc.t("map_locked")
		_play.add_theme_font_override("font", Loc.font(false))


func _on_node(key: String) -> void:
	Audio.ui_move()
	_selected = key
	_sync_panel()


func _on_play() -> void:
	if _play.disabled:
		Audio.ui_back()
		_flash(Loc.t("map_locked"))
		return
	Audio.ui_confirm()
	var mid: String = _mission_for_selected()
	if mid == "":
		return
	Game.mission_id = mid
	Router.goto("gameplay", {"mission": mid})


func _flash(text: String) -> void:
	_toast.text = text
	_toast_t = 1.8
	_toast.modulate.a = 1.0


func _on_back() -> void:
	Audio.ui_back()
	Router.goto("menu")


func _process(delta: float) -> void:
	_t += delta
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
	if _bg != null:
		_bg.pivot_offset = size * 0.35
		var z := 1.02 + 0.008 * sin(_t * 0.25)
		_bg.scale = Vector2(z, z)
		_bg.position = Vector2(-size.x * 0.012, -size.y * 0.008)
	# redraw node seals so their state colours stay in sync
	for b in _nodes:
		b.queue_redraw()


func _draw_node(b: Button, _arg = null) -> void:
	if _node_keys.is_empty():
		return
	var i: int = _nodes.find(b)
	if i < 0:
		return
	var key: String = _node_keys[i]
	var mid: String = _node_for_loc(key)
	var done: bool = Game.is_mission_completed(mid)
	var unlocked: bool = Game.is_mission_unlocked(mid)
	var sel: bool = key == _selected
	var c: Vector2 = Vector2(34, 34)
	var col: Color = Color(0.71, 0.07, 0.125) if unlocked else Color(0.23, 0.22, 0.21)
	if done:
		col = Color(0.36, 0.30, 0.24)
	if sel:
		var pr: float = 30.0 + 4.0 * sin(_t * 3.2)
		b.draw_arc(c, pr, 0.0, TAU, 40, Color(1, 0.97, 0.92, 0.95), 3.5, true)
		b.draw_arc(c, pr + 6.0, 0.0, TAU, 40, Color(0.71, 0.07, 0.125, 0.55), 2.0, true)
	b.draw_circle(c, 25.0, Color(0.04, 0.04, 0.045, 0.75))
	b.draw_circle(c, 21.0, col)
	b.draw_arc(c, 21.0, 0.0, TAU, 32, Color(0.97, 0.93, 0.87, 0.9), 2.2, true)
	if not unlocked:
		b.draw_line(Vector2(25, 25), Vector2(43, 43), Color(0.95, 0.91, 0.85, 0.8), 3.0, true)
		b.draw_line(Vector2(43, 25), Vector2(25, 43), Color(0.95, 0.91, 0.85, 0.8), 3.0, true)
	elif done:
		b.draw_line(Vector2(25, 35), Vector2(32, 42), Color(1, 0.96, 0.9, 0.95), 3.5, true)
		b.draw_line(Vector2(32, 42), Vector2(44, 27), Color(1, 0.96, 0.9, 0.95), 3.5, true)
	else:
		b.draw_circle(c, 7.0, Color(1, 0.96, 0.9, 0.95))
	var label: String = Loc.t(key)
	var f: Font = Loc.font(true)
	var fs: int = 16
	var tw: float = f.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var rect := Rect2(c.x - tw * 0.5 - 12.0, c.y + 30.0, tw + 24.0, 26.0)
	b.draw_style_box(_tag_box(sel), rect)
	var tcol: Color = Color(0.98, 0.95, 0.9) if sel else (Color(0.16, 0.15, 0.14) if unlocked else Color(0.4, 0.38, 0.35))
	b.draw_string(f, Vector2(rect.position.x + 12.0, rect.position.y + 19.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tcol)


func _tag_box(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.60, 0.06, 0.105, 0.95) if selected else Color(0.94, 0.91, 0.855, 0.92)
	sb.border_color = Color(0.08, 0.08, 0.09, 0.8) if not selected else Color(0.98, 0.94, 0.88, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	return sb
