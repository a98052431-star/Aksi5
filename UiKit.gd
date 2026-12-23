extends RefCounted
## Shared hand-painted UI styling helpers (ivory paper card + red ink button).


static func paper_card_style(alpha := 0.96) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.945, 0.918, 0.863, alpha)
	sb.border_color = Color(0.09, 0.09, 0.10, 0.92)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 24
	sb.shadow_offset = Vector2(0, 8)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb


static func style_button(b: Button, primary := false, size := 24) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Loc.font(true))
	b.add_theme_font_size_override("font_size", size)
	var dark := Color(0.10, 0.10, 0.11, 0.94)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("b51220") if primary else dark
	normal.border_color = Color(0.09, 0.09, 0.10, 0.9) if primary else Color(0.91, 0.87, 0.81, 0.35)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("c91b2a") if primary else Color(0.18, 0.17, 0.18, 0.98)
	hover.border_color = Color(1, 0.96, 0.9, 0.85)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("8e0f1a") if primary else Color(0.07, 0.07, 0.08, 1.0)
	if primary:
		pressed.bg_color = Color("8e0f1a")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.98, 0.95, 0.9) if primary else Color(0.93, 0.89, 0.83))
	b.add_theme_color_override("font_hover_color", Color(1, 0.98, 0.94))
	b.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.86))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
