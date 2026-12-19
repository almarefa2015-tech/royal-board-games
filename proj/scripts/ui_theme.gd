extends RefCounted
## Shared look: dark glass panels with glowing neon edges (matches the icon set).

const GOLD := Color(0.95, 0.78, 0.4)
const NEON := Color(0.42, 0.45, 1.0)
const NEON_GLOW := Color(0.45, 0.3, 1.0, 0.75)


static func box(bg: Color, border: Color, glow: Color, glow_size: int = 10, bw: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(26)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.shadow_color = glow
	s.shadow_size = glow_size
	s.anti_aliasing = true
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 30
	var bg := Color(0.04, 0.06, 0.16, 0.88)
	t.set_stylebox("normal", "Button", box(bg, NEON, NEON_GLOW, 10))
	t.set_stylebox("hover", "Button", box(Color(0.07, 0.09, 0.25, 0.92), NEON.lightened(0.2), NEON_GLOW, 14))
	t.set_stylebox("pressed", "Button", box(Color(0.16, 0.12, 0.45, 0.95), Color(0.75, 0.8, 1.0), Color(0.55, 0.4, 1.0, 0.95), 18))
	t.set_stylebox("disabled", "Button", box(Color(0.05, 0.05, 0.08, 0.6), Color(0.3, 0.3, 0.4), Color(0, 0, 0, 0), 0))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.88, 0.92, 1.0))
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.55))
	t.set_stylebox("panel", "PanelContainer", box(Color(0.03, 0.04, 0.12, 0.86), NEON, NEON_GLOW, 10, 2))
	t.set_color("font_color", "Label", Color(0.92, 0.95, 1.0))
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "Label", 4)
	t.set_stylebox("normal", "LineEdit", box(Color(0.02, 0.03, 0.1, 0.95), NEON, NEON_GLOW, 8))
	t.set_stylebox("focus", "LineEdit", box(Color(0.04, 0.05, 0.16, 0.95), Color(0.75, 0.8, 1.0), Color(0.55, 0.4, 1.0, 0.9), 12))
	t.set_color("font_color", "LineEdit", Color(0.9, 0.95, 1.0))
	t.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.55, 0.75))
	var groove := box(Color(0.08, 0.1, 0.25, 0.9), NEON, NEON_GLOW, 4, 2)
	groove.content_margin_top = 6
	groove.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", groove)
	var filled := box(Color(0.45, 0.4, 1.0, 0.95), NEON, NEON_GLOW, 6, 2)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	return t
