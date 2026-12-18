extends RefCounted
## Shared look for buttons and panels: dark glass with gold edges.

const GOLD := Color(0.95, 0.78, 0.4)


static func _box(bg: Color, border: Color, bw: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(22)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 30
	t.set_stylebox("normal", "Button", _box(Color(0.08, 0.07, 0.1, 0.82), GOLD))
	t.set_stylebox("hover", "Button", _box(Color(0.16, 0.13, 0.1, 0.9), GOLD))
	t.set_stylebox("pressed", "Button", _box(Color(0.45, 0.34, 0.12, 0.95), GOLD))
	t.set_stylebox("disabled", "Button", _box(Color(0.1, 0.1, 0.1, 0.6), Color(0.4, 0.4, 0.4)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(1, 0.95, 0.85))
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.55, 0.55))
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.05, 0.04, 0.07, 0.78), GOLD, 2))
	t.set_color("font_color", "Label", Color(1, 0.96, 0.88))
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "Label", 4)
	return t
