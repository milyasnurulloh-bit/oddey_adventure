extends RefCounted
## Membuat Theme UI dari aset ui/ (tombol, panel, input teks).

const UI := "res://assets/ui/"


static func _tex_box(path: String, margin: int, content: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(path)
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = content
	sb.content_margin_right = content
	sb.content_margin_top = content
	sb.content_margin_bottom = content
	return sb


static func _flat(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(10)
	return sb


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20

	t.set_stylebox("normal", "Button", _tex_box(UI + "button_normal.png", 14, 10))
	t.set_stylebox("hover", "Button", _tex_box(UI + "button_hover.png", 14, 10))
	t.set_stylebox("pressed", "Button", _tex_box(UI + "button_pressed.png", 14, 10))
	t.set_stylebox("disabled", "Button", _tex_box(UI + "button_disabled.png", 14, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.95, 0.92, 1.0))
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", Color(1, 0.9, 0.6))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.62))

	t.set_stylebox("panel", "PanelContainer", _tex_box(UI + "panel.png", 24, 16))

	t.set_color("font_color", "Label", Color(1, 1, 1))

	var le_n := _flat(Color(0.12, 0.08, 0.2, 0.95), Color(0.62, 0.42, 0.82))
	var le_f := _flat(Color(0.16, 0.1, 0.26, 0.95), Color(1.0, 0.65, 0.3))
	t.set_stylebox("normal", "LineEdit", le_n)
	t.set_stylebox("focus", "LineEdit", le_f)
	t.set_color("font_color", "LineEdit", Color(1, 1, 1))
	t.set_color("font_placeholder_color", "LineEdit", Color(0.65, 0.6, 0.75))
	t.set_color("caret_color", "LineEdit", Color(1, 0.8, 0.4))
	return t
