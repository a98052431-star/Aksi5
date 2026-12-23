extends Control
## Credits scroll with painted background and localized body.

const UiFx := preload("res://scripts/ui/UiFx.gd")
const UiKit := preload("res://scripts/ui/UiKit.gd")

var _bg: TextureRect
var _title: Label
var _body: Label
var _seal: TextureRect
var _back: Button
var _foot: Label
var _t: float = 0.0


func _ready() -> void:
	_build()
	if not Loc.language_changed.is_connected(_refresh):
		Loc.language_changed.connect(_refresh)
	if not Router.back_pressed.is_connected(_on_back):
		Router.back_pressed.connect(_on_back)
	Audio.play_music("music_menu", 1.0)
	_refresh()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = TextureRect.new()
	_bg.texture = load("res://assets/backgrounds/menu_bg.png")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.modulate = Color(0.20, 0.19, 0.20)
	add_child(_bg)
	add_child(UiFx.new())
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.035, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var card := Panel.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", UiKit.paper_card_style(0.95))
	add_child(card)

	_seal = TextureRect.new()
	_seal.texture = load("res://assets/ui/seal.png")
	_seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(_seal)

	_title = Label.new()
	_title.add_theme_font_override("font", Loc.font(true))
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", Color(0.09, 0.09, 0.10))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_title)

	var rule := TextureRect.new()
	rule.texture = load("res://assets/ui/brush_line.png")
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.stretch_mode = TextureRect.STRETCH_SCALE
	rule.modulate = Color(0.71, 0.07, 0.125, 0.9)
	rule.name = "Rule"
	card.add_child(rule)

	_body = Label.new()
	_body.add_theme_font_override("font", Loc.font(false))
	_body.add_theme_font_size_override("font_size", 18)
	_body.add_theme_color_override("font_color", Color(0.13, 0.13, 0.14))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	card.add_child(_body)

	_foot = Label.new()
	_foot.add_theme_font_override("font", Loc.font(false))
	_foot.add_theme_font_size_override("font_size", 14)
	_foot.add_theme_color_override("font_color", Color(0.4, 0.37, 0.34))
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_foot)

	_back = Button.new()
	_back.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_back, true, 22)
	_back.pressed.connect(_on_back)
	add_child(_back)


func _refresh() -> void:
	if _title == null:
		return
	var vp := size
	if vp.x < 8.0:
		vp = Vector2(1280, 720)
	var rtl := Loc.is_rtl()
	var card: Panel = get_node("Card")
	var cw: float = minf(vp.x * 0.72, 860.0)
	var ch: float = minf(vp.y * 0.76, 560.0)
	card.position = Vector2((vp.x - cw) * 0.5, vp.y * 0.07)
	card.size = Vector2(cw, ch)
	_seal.position = Vector2(cw - 86.0, 22.0)
	_seal.size = Vector2(58, 58)
	_title.text = Loc.t("credits_title")
	_title.add_theme_font_override("font", Loc.font(true))
	_title.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_title.position = Vector2(40, 26)
	_title.size = Vector2(cw - 130.0, 56)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	var rule: TextureRect = card.get_node("Rule")
	rule.position = Vector2(40, 88)
	rule.size = Vector2(cw - 80.0, 12)
	_body.text = Loc.t("credits_body")
	_body.add_theme_font_override("font", Loc.font(false))
	_body.add_theme_font_size_override("font_size", 18 if not rtl else 17)
	_body.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_body.position = Vector2(46, 114)
	_body.size = Vector2(cw - 92.0, ch - 190.0)
	_foot.text = Loc.t("credits_license")
	_foot.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_foot.position = Vector2(40, ch - 56.0)
	_foot.size = Vector2(cw - 80.0, 26)
	_back.text = Loc.t("btn_back")
	_back.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_back.position = Vector2(vp.x * 0.06, vp.y - 78.0)
	_back.size = Vector2(190, 52)


func _on_back() -> void:
	Audio.ui_back()
	Router.goto("menu")


func _process(delta: float) -> void:
	_t += delta
	if _bg != null:
		_bg.pivot_offset = size * 0.5
		var z := 1.03 + 0.01 * sin(_t * 0.2)
		_bg.scale = Vector2(z, z)
		_bg.position = Vector2(-size.x * 0.015, -size.y * 0.01)
