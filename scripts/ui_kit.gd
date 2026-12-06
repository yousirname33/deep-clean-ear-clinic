class_name UiKit
extends RefCounted
## Small helpers for a consistent, clean UI style.

const ACCENT := Color(1.0, 0.64, 0.24)

static func flat(col: Color, radius := 20, border := Color(0, 0, 0, 0), bw := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 16
	s.content_margin_bottom = 16
	s.anti_aliasing = true
	return s

static func label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, size := 40, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	var base := ACCENT if primary else Color(0.17, 0.17, 0.21, 0.95)
	b.add_theme_stylebox_override("normal", flat(base, 28))
	b.add_theme_stylebox_override("hover", flat(base.lightened(0.08), 28))
	b.add_theme_stylebox_override("pressed", flat(base.darkened(0.2), 28))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var fc := Color(0.16, 0.08, 0.02) if primary else Color.WHITE
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)
	return b

static func menu_panel(title: String, entries: Array) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(640, 0)
	box.position = Vector2(-320, -300)
	box.add_theme_constant_override("separation", 30)
	shade.add_child(box)
	var t := label(title, 80, Color.WHITE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var first := true
	for e in entries:
		var b := button(e[0], 46, first)
		b.custom_minimum_size = Vector2(640, 130)
		b.pressed.connect(e[1])
		box.add_child(b)
		first = false
	return shade
