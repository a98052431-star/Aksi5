extends CanvasLayer
## Pause overlay: resume, restart mission, settings, save & return to shrines.
## Pauses the tree while keeping itself responsive (PROCESS_MODE_ALWAYS).

signal resume_requested
signal restart_requested
signal settings_requested
signal quit_to_map_requested
signal quit_to_menu_requested

var _root: Control
var _panel: Control
var _title: Label
var _buttons: Array = []
var _open: bool = false
var _last_focus: int = 0


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false
	if not Loc.language_changed.is_connected(_refresh):
		Loc.language_changed.connect(_refresh)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.035, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_panel)

	_title = _label(Loc.t("pause_title"), 54, true, Color(0.96, 0.93, 0.88))
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, 74)
	_title.size = Vector2(1280, 70)
	_panel.add_child(_title)

	var seal := TextureRect.new()
	seal.texture = load("res://assets/ui/seal.png")
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	seal.position = Vector2(604, 34)
	seal.size = Vector2(72, 72)
	seal.modulate.a = 0.0
	_panel.add_child(seal)

	var col := VBoxContainer.new()
	col.name = "Buttons"
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	_panel.add_child(col)
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.custom_minimum_size = Vector2(420, 0)
	col.position = Vector2(430, 190)
	col.size = Vector2(420, 420)

	var defs := [
		["resume_requested", "pause_resume"], ["restart_requested", "pause_restart"],
		["settings_requested", "pause_settings"], ["quit_to_map_requested", "pause_map"],
		["quit_to_menu_requested", "pause_menu"],
	]
	for d in defs:
		var b := _make_button(d[0])
		col.add_child(b)
		_buttons.append(b)
	_refresh()


func _label(text: String, size: int, bold: bool, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Loc.font(bold))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_button(id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(420, 62)
	b.add_theme_font_override("font", Loc.font(true))
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", Color(0.93, 0.89, 0.83))
	b.add_theme_color_override("font_hover_color", Color(1, 0.96, 0.9))
	b.add_theme_color_override("font_pressed_color", Color(1, 0.86, 0.8))
	add_button_style(b)
	b.pressed.connect(_on_button.bind(id))
	return b


func add_button_style(b: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.09, 0.09, 0.10, 0.72)
	normal.border_color = Color(0.91, 0.87, 0.81, 0.22)
	normal.set_border_width_all(1)
	normal.border_width_left = 4
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 28
	normal.content_margin_right = 28
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.71, 0.07, 0.125, 0.82)
	hover.border_color = Color(0.96, 0.9, 0.84, 0.75)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.55, 0.045, 0.09, 0.95)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _on_button(id: String) -> void:
	Audio.ui_confirm()
	match id:
		"resume_requested": resume_requested.emit()
		"restart_requested": restart_requested.emit()
		"settings_requested": settings_requested.emit()
		"quit_to_map_requested": quit_to_map_requested.emit()
		"quit_to_menu_requested": quit_to_menu_requested.emit()


func _refresh() -> void:
	if _title == null:
		return
	_title.text = Loc.t("pause_title")
	_title.add_theme_font_override("font", Loc.font(true))
	for b in _buttons:
		b.text = Loc.t(str(b.name))
		b.add_theme_font_override("font", Loc.font(true))
		b.layout_direction = Control.LAYOUT_DIRECTION_RTL if Loc.is_rtl() else Control.LAYOUT_DIRECTION_LTR
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT if Loc.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT


func open() -> void:
	_open = true
	visible = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true


func close() -> void:
	_open = false
	visible = false
	get_tree().paused = false


func is_open() -> bool:
	return _open
