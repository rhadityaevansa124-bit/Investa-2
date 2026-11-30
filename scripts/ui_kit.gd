class_name UIKit
extends RefCounted
## Fungsi bantu untuk membuat UI bergaya kartun dan menggambar bentuk sederhana.

const INK := Color("1d2b64")
const GOLD := Color("ffc928")
const GOLD_DARK := Color("e08e00")


static var _bold: FontVariation


## Font bawaan yang ditebalkan (untuk judul, tombol, dan angka).
static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.65
	return _bold


static func fill(c: Control, margin: float = 0.0) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = margin
	c.offset_top = margin
	c.offset_right = -margin
	c.offset_bottom = -margin


static func box(color: Color, radius: int = 24, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	return sb


static func _btn_box(color: Color, depth: int) -> StyleBoxFlat:
	var sb := box(color, 28)
	sb.border_width_bottom = depth
	sb.border_color = color.darkened(0.35)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	return sb


static func style_button(b: Button, color: Color) -> void:
	b.add_theme_stylebox_override("normal", _btn_box(color, 8))
	b.add_theme_stylebox_override("hover", _btn_box(color.lightened(0.15), 8))
	b.add_theme_stylebox_override("pressed", _btn_box(color.darkened(0.1), 2))
	b.add_theme_stylebox_override("disabled", _btn_box(Color("9aa3b5"), 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func button(text: String, color: Color, min_size: Vector2 = Vector2(260, 80), font_size: int = 36) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.75))
	b.add_theme_color_override("font_outline_color", color.darkened(0.45))
	b.add_theme_constant_override("outline_size", 6)
	style_button(b, color)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			AudioManager.play_sfx("hover"))
	return b


static func icon_button(kind: String, color: Color, min_size: Vector2 = Vector2(90, 90)) -> Button:
	var b := button("", color, min_size, 24)
	var ic := Icon.new()
	ic.kind = kind
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	fill(ic, 16.0)
	b.set_meta("icon", ic)
	return b


static func label(text: String, font_size: int = 32, color: Color = INK, outline: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", INK)
	return l


# ---------- Menggambar (panggil dari dalam _draw) ----------
static func draw_gradient(c: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	var pts := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	c.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


static func draw_star(c: CanvasItem, center: Vector2, r: float, fill_col: Color, outline: Color = GOLD_DARK) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI / 2.0 + i * PI / 5.0
		var rad: float = r if i % 2 == 0 else r * 0.45
		pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	c.draw_colored_polygon(pts, fill_col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	c.draw_polyline(closed, outline, maxf(2.0, r * 0.12), true)


static func draw_cloud(c: CanvasItem, pos: Vector2, s: float, col: Color = Color("ffffff")) -> void:
	c.draw_circle(pos, 30.0 * s, col)
	c.draw_circle(pos + Vector2(38, -14) * s, 40.0 * s, col)
	c.draw_circle(pos + Vector2(80, 0) * s, 30.0 * s, col)
	c.draw_circle(pos + Vector2(40, 8) * s, 28.0 * s, col)
