extends Control
## Minimal premium HUD: health / stamina ink bars, objective, location name,
## mini-map ribbon, interaction prompt, horse status. Text uses Labels for
## proper Persian RTL shaping; bars & ornaments are hand-drawn.

signal pause_requested

var player: Node2D = null
var horse: Node2D = null
var mission: Dictionary = {}
var objective_text: String = ""
var mission_progress: float = 0.0
var prompt_text: String = ""
var horse_hint: String = ""
var location_key: String = "loc_village"
var show_prompt: bool = false
var _time: float = 0.0
var _hp_shown: float = 1.0
var _st_shown: float = 1.0
var _hp_lag: float = 1.0
var _toast: String = ""
var _toast_t: float = 0.0

# dynamic labels (created in code; localized via refresh_text)
var _lbl_mission: Label
var _lbl_objective: Label
var _lbl_location: Label
var _lbl_prompt: Label
var _lbl_horse: Label
var _lbl_toast: Label
var _btn_pause: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not Loc.language_changed.is_connected(_refresh_text):
		Loc.language_changed.connect(_refresh_text)
	if not Game.settings_changed.is_connected(_refresh_text):
		Game.settings_changed.connect(_refresh_text)
	_build_labels()


func _make_label(font: Font, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 4)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _mirror(l: Label) -> void:
	# In RTL, headings and left rails mirror to the right side automatically.
	l.layout_direction = Control.LAYOUT_DIRECTION_RTL if Loc.is_rtl() else Control.LAYOUT_DIRECTION_LTR


func _build_labels() -> void:
	_lbl_location = _make_label(Loc.font(false), 20, Color(0.91, 0.87, 0.81, 0.86))
	add_child(_lbl_location)

	_lbl_mission = _make_label(Loc.font(true), 23, Color(0.96, 0.93, 0.88, 0.96))
	add_child(_lbl_mission)

	_lbl_objective = _make_label(Loc.font(false), 18, Color(0.91, 0.87, 0.81, 0.9))
	add_child(_lbl_objective)

	_lbl_prompt = _make_label(Loc.font(true), 21, Color(0.98, 0.95, 0.9, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_lbl_prompt)

	_lbl_horse = _make_label(Loc.font(false), 17, Color(0.91, 0.87, 0.81, 0.9))
	add_child(_lbl_horse)

	_lbl_toast = _make_label(Loc.font(true), 25, Color(0.99, 0.95, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_toast.modulate.a = 0.0
	add_child(_lbl_toast)

	_btn_pause = Button.new()
	_btn_pause.flat = true
	_btn_pause.focus_mode = Control.FOCUS_NONE
	_btn_pause.text = ""
	_btn_pause.tooltip_text = Loc.t("pause_title")
	_btn_pause.custom_minimum_size = Vector2(62, 62)
	_btn_pause.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn_pause.pressed.connect(func() -> void:
		Audio.ui_confirm()
		pause_requested.emit())
	add_child(_btn_pause)

	_refresh_text()
	_layout()


func attach(p: Node2D, h: Node2D) -> void:
	player = p
	horse = h


func set_mission(m: Dictionary) -> void:
	mission = m
	_refresh_text()


func set_objective(text: String, progress: float) -> void:
	if text != objective_text:
		objective_text = text
		_refresh_text()
	mission_progress = clampf(progress, 0.0, 1.0)


func set_location(key: String) -> void:
	if key == location_key:
		return
	location_key = key
	_refresh_text()


func toast(text: String, seconds := 2.6) -> void:
	_toast = text
	_toast_t = seconds
	_refresh_text()


func _refresh_text() -> void:
	if _lbl_mission == null:
		return
	_lbl_location.text = Loc.t(location_key).to_upper() if Loc.lang != "ja" else Loc.t(location_key)
	_lbl_mission.text = Loc.t(str(mission.get("title_key", "m1_title")))
	_lbl_objective.text = objective_text
	_lbl_toast.text = _toast
	_lbl_prompt.text = prompt_text
	_lbl_horse.text = horse_hint
	for l in [_lbl_mission, _lbl_objective, _lbl_location, _lbl_prompt, _lbl_horse, _lbl_toast]:
		l.add_theme_font_override("font", Loc.font(l == _lbl_mission or l == _lbl_toast or l == _lbl_prompt))
		l.layout_direction = Control.LAYOUT_DIRECTION_RTL if Loc.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	_layout()


func _layout() -> void:
	if _lbl_mission == null:
		return
	var s: float = float(SaveSys.settings.get("ui_scale", 1.0))
	var m: float = 26.0 * s
	var vp := size
	var rtl := Loc.is_rtl()

	# location + mission + objective: top-left (or top-right in RTL)
	var col_w: float = minf(vp.x * 0.42, 560.0)
	var x0: float = (vp.x - col_w - m) if rtl else m
	_lbl_location.position = Vector2(x0, m - 4.0 + 30.0 * s)
	_lbl_location.size = Vector2(col_w, 28.0 * s)
	_lbl_mission.position = Vector2(x0, m + 26.0 * s)
	_lbl_mission.size = Vector2(col_w, 34.0 * s)
	_lbl_objective.position = Vector2(x0, m + 63.0 * s)
	_lbl_objective.size = Vector2(col_w, 56.0 * s)
	for l in [_lbl_location, _lbl_mission, _lbl_objective]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT

	# pause button: opposite top corner
	_btn_pause.position = Vector2(m - 8.0 if rtl else vp.x - m - 54.0, m - 8.0)
	_btn_pause.size = Vector2(62, 62)

	# interaction prompt: bottom-centre above the control area
	_lbl_prompt.size = Vector2(vp.x * 0.5, 38.0)
	_lbl_prompt.position = Vector2(vp.x * 0.25, vp.y - 214.0 * s)
	_lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_prompt.visible = show_prompt and prompt_text != ""

	# horse hint: left column above the joystick, or right side in RTL
	var hw: float = minf(vp.x * 0.4, 420.0)
	_lbl_horse.position = Vector2((vp.x - hw - m) if rtl else m, vp.y - 118.0 * s)
	_lbl_horse.size = Vector2(hw, 52.0 * s)
	_lbl_horse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT

	# toast: upper-centre under the mission block
	_lbl_toast.size = Vector2(vp.x * 0.7, 44.0)
	_lbl_toast.position = Vector2(vp.x * 0.15, vp.y * 0.15)


func _process(delta: float) -> void:
	_time += delta
	if _toast_t > 0.0:
		_toast_t -= delta
		_lbl_toast.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
	else:
		_lbl_toast.modulate.a = 0.0

	if player != null and is_instance_valid(player):
		var target_hp: float = player.hp_frac()
		var target_st: float = player.stamina_frac()
		_hp_shown = lerpf(_hp_shown, target_hp, 1.0 - exp(-delta * 12.0))
		_hp_lag = lerpf(_hp_lag, target_hp, 1.0 - exp(-delta * 2.2))
		_st_shown = lerpf(_st_shown, target_st, 1.0 - exp(-delta * 14.0))
	var s: float = float(SaveSys.settings.get("ui_scale", 1.0))
	if absf(_last_scale - s) > 0.001:
		_last_scale = s
		_layout()
	_layout_prompt()
	queue_redraw()


var _last_scale: float = 1.0


func _layout_prompt() -> void:
	if _lbl_prompt == null:
		return
	# keep the prompt visibly present by shifting the label up with the joystick
	_lbl_prompt.visible = show_prompt and prompt_text != ""


func _draw() -> void:
	var vp := size
	if vp.x < 8.0:
		return
	var s: float = float(SaveSys.settings.get("ui_scale", 1.0))
	var m: float = 26.0 * s
	var rtl := Loc.is_rtl()
	var ivory := Color(0.91, 0.87, 0.81)
	var red := Color(0.71, 0.07, 0.125)

	# ---------- soft top gradient so HUD text always reads over the painting
	var top_h: float = 150.0 * s
	for i in range(10):
		var a: float = 0.30 * (1.0 - float(i) / 10.0) ** 1.6
		draw_rect(Rect2(0, float(i) * top_h / 10.0, vp.x, top_h / 10.0 + 1.0), Color(0.03, 0.03, 0.035, a))
	# bottom shade behind controls
	for i in range(8):
		var a2: float = 0.28 * (float(i) / 8.0) ** 1.5
		draw_rect(Rect2(0, vp.y - (8 - i) * 34.0 * s, vp.x, 34.0 * s + 1.0), Color(0.03, 0.03, 0.035, a2))

	# ---------- health & stamina bars (under the location block)
	var bar_x: float = (vp.x - 340.0 * s - m) if rtl else m
	var bar_y: float = (m + 124.0 * s)
	var bw: float = 300.0 * s
	var bh: float = 11.0 * s
	# health
	_ink_bar(Rect2(bar_x, bar_y, bw, bh), _hp_shown, _hp_lag, red, Color(0.71, 0.07, 0.125), false, s)
	# stamina
	_ink_bar(Rect2(bar_x, bar_y + 20.0 * s, bw * 0.82, bh * 0.72), _st_shown, _st_shown, Color(0.86, 0.82, 0.72), Color(0.86, 0.82, 0.72), true, s)

	# decorative brush divider under the top block
	draw_line(Vector2(bar_x + (bw - 8.0 * s if rtl else 0.0), bar_y + 39.0 * s), Vector2(bar_x + (bw if rtl else 8.0 * s), bar_y + 40.0 * s), Color(0.91, 0.87, 0.81, 0.22), 1.5, true)

	# ---------- pause glyph (three ink strokes)
	var pb := _btn_pause.position + Vector2(31, 31)
	for k in [-1.0, 1.0]:
		draw_line(pb + Vector2(k * 7.0, -11.0), pb + Vector2(k * 7.0, 11.0), Color(0.94, 0.9, 0.84, 0.82), 3.0, true)
	draw_arc(pb, 27.0, 0.0, TAU, 40, Color(0.91, 0.87, 0.81, 0.32), 1.6, true)

	# ---------- minimap ribbon (top-right, small painted strip; mirrored in RTL)
	var mw: float = 232.0 * s
	var mh: float = 46.0 * s
	var mx: float = (m - 8.0) if rtl else (vp.x - m - mw)
	var my: float = m + 6.0 * s
	draw_rect(Rect2(mx, my, mw, mh), Color(0.05, 0.05, 0.055, 0.58))
	draw_rect(Rect2(mx, my, mw, mh), Color(0.91, 0.87, 0.81, 0.38), false, 1.6)
	var total: float = Game.WORLD_WIDTH
	# tiny mountain ticks along the ribbon for a hand-inked feel
	for i in range(9):
		var tx: float = mx + mw * (float(i) + 0.5) / 9.0
		var th: float = (6.0 + 5.0 * sin(float(i) * 1.7)) * s
		draw_line(Vector2(tx - 6.0 * s, my + mh - 7.0 * s), Vector2(tx, my + mh - 7.0 * s - th), Color(0.91, 0.87, 0.81, 0.28), 1.4, true)
		draw_line(Vector2(tx, my + mh - 7.0 * s - th), Vector2(tx + 6.0 * s, my + mh - 7.0 * s), Color(0.91, 0.87, 0.81, 0.28), 1.4, true)
	if player != null and is_instance_valid(player):
		var px: float = clampf(player.position.x / total, 0.0, 1.0)
		var cx: float = mx + px * (mw - 10.0 * s) + 5.0 * s
		var cy: float = my + mh * 0.52
		draw_circle(Vector2(cx, cy), 5.2 * s, Color(0.03, 0.03, 0.035, 0.9))
		draw_circle(Vector2(cx, cy), 4.0 * s, red)
		draw_circle(Vector2(cx - 1.2 * s, cy - 1.2 * s), 1.3 * s, Color(1, 0.9, 0.86, 0.85))
	if horse != null and is_instance_valid(horse):
		var hx: float = mx + clampf(horse.position.x / total, 0.0, 1.0) * (mw - 10.0 * s) + 5.0 * s
		var hy: float = my + mh * 0.74
		draw_circle(Vector2(hx, hy), 3.0 * s, ivory)

	# ---------- horse status gauge + interaction prompt panel
	if horse != null and is_instance_valid(horse):
		var riding: bool = player != null and player.is_mounted()
		if riding:
			# gallop / tempo ribbon above the mount button
			var gx: float = (m + 8.0 * s) if rtl else (vp.x - m - 150.0 * s)
			var gy: float = vp.y - 128.0 * s
			draw_rect(Rect2(gx, gy, 142.0 * s, 8.0 * s), Color(0.04, 0.04, 0.045, 0.62))
			var frac: float = clampf(absf(horse.speed) / 470.0, 0.0, 1.0)
			draw_rect(Rect2(gx, gy, 142.0 * s * frac, 8.0 * s), red if frac > 0.7 else Color(0.86, 0.82, 0.72))
			draw_rect(Rect2(gx, gy, 142.0 * s, 8.0 * s), Color(0.91, 0.87, 0.81, 0.34), false, 1.4)

	if show_prompt and prompt_text != "":
		var pw: float = clampf(_lbl_prompt.get_minimum_size().x + 84.0 * s, 240.0 * s, vp.x * 0.62)
		var ph: float = 48.0 * s
		var px0: float = (vp.x - pw) * 0.5
		var py0: float = vp.y - 218.0 * s
		# ink panel with red seal dot
		draw_style_box(_pill_box(), Rect2(px0, py0, pw, ph))
		draw_circle(Vector2(px0 + (pw - 24.0 * s if rtl else 24.0 * s), py0 + ph * 0.5), 5.0 * s, red)


func _ink_bar(rect: Rect2, value: float, lag: float, col: Color, lag_col: Color, thin: bool, s: float) -> void:
	var rtl := Loc.is_rtl()
	var bg := Color(0.04, 0.04, 0.045, 0.66)
	draw_rect(rect, bg)
	var v: float = clampf(value, 0.0, 1.0)
	var lg: float = clampf(lag, 0.0, 1.0)
	# trailing lag (damage echo)
	if lg > v + 0.001:
		var lw: float = rect.size.x * lg
		var lx: float = rect.position.x + (rect.size.x - lw if rtl else 0.0)
		draw_rect(Rect2(lx, rect.position.y, lw, rect.size.y), Color(0.95, 0.9, 0.82, 0.5))
	var fw: float = rect.size.x * v
	var fx: float = rect.position.x + (rect.size.x - fw if rtl else 0.0)
	draw_rect(Rect2(fx, rect.position.y, fw, rect.size.y), col)
	# highlight & ink border
	draw_rect(Rect2(fx, rect.position.y, fw, maxf(1.0, rect.size.y * 0.28)), Color(1, 1, 1, 0.14))
	draw_rect(rect, Color(0.91, 0.87, 0.81, 0.42), false, 1.6)
	# brush-stroke end cap
	if v > 0.012:
		var cap_x: float = fx + (0.0 if rtl else fw)
		draw_circle(Vector2(cap_x, rect.position.y + rect.size.y * 0.5), rect.size.y * 0.62, Color(lag_col.r, lag_col.g, lag_col.b, 0.95))


func _pill_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.045, 0.05, 0.86)
	sb.border_color = Color(0.91, 0.87, 0.81, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 3)
	return sb
