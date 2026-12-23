extends Control
## Multi-touch virtual controls: left analog stick, right action cluster and a
## contextual horse-riding cluster. Every button has real gameplay behaviour and
## drives the same actions the keyboard/gamepad use.

signal move_changed(v: Vector2)
signal action_pressed(action: String)
signal action_released(action: String)

const DEADZONE := 0.16
const STYLE_BUTTONS := [
	{"id": "jump", "label": "touch_jump", "glyph": "跳", "center": Vector2(0.862, 0.66), "r": 50.0, "color": "ivory"},
	{"id": "attack", "label": "touch_attack", "glyph": "斬", "center": Vector2(0.775, 0.775), "r": 62.0, "color": "red"},
	{"id": "dodge", "label": "touch_dodge", "glyph": "避", "center": Vector2(0.935, 0.845), "r": 46.0, "color": "ivory"},
	{"id": "interact", "label": "touch_interact", "glyph": "触", "center": Vector2(0.86, 0.905), "r": 42.0, "color": "ivory"},
]
const RIDE_BUTTONS := [
	{"id": "mount", "label": "touch_mount", "glyph": "乗", "center": Vector2(0.60, 0.83), "r": 52.0, "color": "red"},
	{"id": "attack", "label": "touch_strike", "glyph": "斬", "center": Vector2(0.775, 0.775), "r": 58.0, "color": "red"},
	{"id": "run", "label": "touch_gallop", "glyph": "疾", "center": Vector2(0.935, 0.845), "r": 46.0, "color": "ivory"},
	{"id": "jump", "label": "touch_rear", "glyph": "跳", "center": Vector2(0.862, 0.66), "r": 46.0, "color": "ivory"},
]

var enabled: bool = true
var riding: bool = false
var scale_factor: float = 1.0

var _stick_touch: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_vector: Vector2 = Vector2.ZERO
var _stick_active: bool = false
var _button_touch: Dictionary = {}       # touch index -> button id
var _pressed: Dictionary = {}            # button id -> true
var _draw_buttons: Array = []
var _stick_center: Vector2 = Vector2(0.15, 0.78)
var _stick_radius: float = 128.0
var _knot: Vector2 = Vector2.ZERO
var _stick_tween: Tween
var _hover_id: String = ""
var _font: Font
var _time: float = 0.0
var _fade: float = 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	_font = Loc.font(true)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func set_enabled(v: bool) -> void:
	enabled = v
	if not enabled:
		_release_all()
	visible = v


func set_riding(v: bool) -> void:
	if riding == v:
		return
	riding = v
	_release_all()


func set_ui_scale(s: float) -> void:
	scale_factor = clampf(s, 0.8, 1.25)


func _release_all() -> void:
	for id in _pressed.keys():
		_pressed.erase(id)
		action_released.emit(id)
	_stick_touch = -1
	_stick_active = false
	_stick_vector = Vector2.ZERO
	_button_touch.clear()
	move_changed.emit(Vector2.ZERO)


func _stick_pos() -> Vector2:
	return Vector2(size.x * _stick_center.x, size.y * _stick_center.y)


func _buttons() -> Array:
	return RIDE_BUTTONS if riding else STYLE_BUTTONS


func _button_rect(b: Dictionary) -> Rect2:
	var c: Vector2 = Vector2(size.x * float(b["center"].x), size.y * float(b["center"].y))
	var r: float = float(b["r"]) * scale_factor * (1.18 if b["id"] == "attack" else 1.0)
	return Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)


func _input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_on_touch_down(st.index, st.position)
		else:
			_on_touch_up(st.index)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_on_touch_drag(sd.index, sd.position)


func _on_touch_down(index: int, pos: Vector2) -> void:
	# Stick: anywhere in the left ~46% of the screen spawns a floating stick.
	if pos.x < size.x * 0.46 and pos.y > size.y * 0.30 and not _stick_active:
		_stick_touch = index
		_stick_active = true
		_stick_origin = pos
		_knot = Vector2.ZERO
		_stick_vector = Vector2.ZERO
		get_viewport().set_input_as_handled()
		return
	# Buttons (top-most first, attack is biggest)
	for b in _buttons():
		if _button_rect(b).has_point(pos):
			_button_touch[index] = b["id"]
			_pressed[b["id"]] = true
			var touch_label = "attack" if b["id"] == "attack" else b["id"]
			if b["id"] == "mount":
				touch_label = "mount"
			action_pressed.emit(touch_label)
			get_viewport().set_input_as_handled()
			return


func _on_touch_drag(index: int, pos: Vector2) -> void:
	if index == _stick_touch and _stick_active:
		var delta := pos - _stick_origin
		var r := _stick_radius * scale_factor
		if delta.length() > r:
			delta = delta.normalized() * r
		_knot = delta
		var nv := delta / r
		if nv.length() < DEADZONE:
			nv = Vector2.ZERO
		_stick_vector = nv
		move_changed.emit(_stick_vector)
		get_viewport().set_input_as_handled()


func _on_touch_up(index: int) -> void:
	if index == _stick_touch:
		_stick_touch = -1
		_stick_active = false
		_stick_vector = Vector2.ZERO
		move_changed.emit(Vector2.ZERO)
		get_viewport().set_input_as_handled()
		return
	if _button_touch.has(index):
		var id: String = _button_touch[index]
		_button_touch.erase(index)
		_pressed.erase(id)
		action_released.emit(id)
		get_viewport().set_input_as_handled()


func is_action_pressed(id: String) -> bool:
	return _pressed.has(id)


func move_vector() -> Vector2:
	return _stick_vector


# ------------------------------------------------------------------ painting
func _draw() -> void:
	if not visible:
		return
	var a := _fade if enabled else 0.0
	if a <= 0.01:
		return
	var brush: Texture2D = load("res://assets/ui/brush_line_2.png")
	var ivory := Color(0.91, 0.87, 0.81, a)
	var red := Color(0.71, 0.07, 0.125, a)

	# ----- stick base
	var sp := _stick_pos()
	if _stick_active:
		sp = _stick_origin
	var sr := _stick_radius * scale_factor
	_ring(sp, sr, Color(0.91, 0.87, 0.81, 0.30 * a), 3.0)
	_ring(sp, sr * 0.66, Color(0.91, 0.87, 0.81, 0.16 * a), 2.0)
	_ring(sp, sr * 0.14, Color(0.91, 0.87, 0.81, 0.25 * a), 2.0)
	# cardinal ticks
	for i in range(4):
		var ang := float(i) * PI * 0.5
		var d := Vector2(cos(ang), sin(ang)) * (sr - 8.0)
		draw_line(sp + d * 0.86, sp + d, Color(0.91, 0.87, 0.81, 0.45 * a), 3.0, true)
	# knot (handle)
	var kr := 42.0 * scale_factor
	var kp := sp + _knot
	draw_circle(kp, kr * 0.92, Color(0.035, 0.035, 0.04, 0.55 * a))
	draw_circle(kp, kr, Color(0.91, 0.87, 0.81, 0.22 * a))
	_ring(kp, kr, Color(0.71, 0.07, 0.125, 0.85 * a) if _stick_active else Color(0.91, 0.87, 0.81, 0.55 * a), 3.0)
	draw_circle(kp, kr * 0.28, red if _stick_active else Color(0.91, 0.87, 0.81, 0.6 * a))
	if not _stick_active:
		draw_string(_font, sp + Vector2(-sr, sr + 26.0), Loc.t("touch_move"), HORIZONTAL_ALIGNMENT_CENTER, sr * 2.0, 16, Color(0.91, 0.87, 0.81, 0.72 * a))

	# ----- action buttons
	for b in _buttons():
		var id: String = b["id"]
		var rect := _button_rect(b)
		var c := rect.get_center()
		var r := rect.size.x * 0.5
		var pressed := _pressed.has(id)
		var is_red: bool = b["color"] == "red"
		var base_col := red if is_red else Color(0.06, 0.06, 0.065, 0.62 * a)
		var rim := Color(0.95, 0.90, 0.84, 0.90 * a) if not is_red else Color(0.95, 0.90, 0.84, 0.70 * a)
		var rr := r * (0.93 if pressed else 1.0)
		draw_circle(c, rr, Color(base_col.r, base_col.g, base_col.b, (0.95 if pressed else 0.62) * a if not is_red else 0.88 * a))
		_ring(c, rr, rim, 3.5 if not pressed else 5.0)
		_ring(c, rr * 0.84, Color(0.95, 0.90, 0.84, 0.22 * a), 1.6)
		if is_red and not pressed:
			# faint pulsing halo on the primary action
			var pulse := 0.5 + 0.5 * sin(_time * 3.4)
			_ring(c, rr + 6.0 + pulse * 5.0, Color(0.88, 0.20, 0.24, 0.25 * (1.0 - pulse) * a), 2.5)
		# kanji glyph
		var f := _font
		var fsize: int = int(34.0 * scale_factor) if is_red else int(26.0 * scale_factor)
		var glyph: String = str(b["glyph"])
		if Loc.lang == "en":
			glyph = "J" if id == "jump" else ("K" if id == "attack" else ("L" if id == "dodge" else ("E" if id == "interact" else ("R" if id == "run" else "M"))))
		if id == "mount":
			glyph = "馬"
		var ts := f.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(f, c + Vector2(-ts.x * 0.5, fsize * 0.34), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.97, 0.94, 0.89, 0.96 * a))
		# caption
		var label := Loc.t(str(b["label"]))
		var lf := Loc.font(false)
		var lsize: int = 15
		var lw := lf.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, lsize).x
		draw_string(lf, c + Vector2(-lw * 0.5, rr + 22.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, lsize, Color(0.95, 0.91, 0.85, 0.86 * a))


func _ring(c: Vector2, r: float, col: Color, w: float) -> void:
	draw_arc(c, r, 0.0, TAU, 48, col, w, true)
