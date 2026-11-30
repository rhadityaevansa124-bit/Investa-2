class_name Logo
extends Control
## Logo INVESTAKIDZ. Letakkan gambar logo asli di res://assets/logo.png untuk menggantikan logo gambar-kode ini.

const LOGO_PATH := "res://assets/logo.png"
var _t := 0.0
var _use_texture := false


func _ready() -> void:
	custom_minimum_size = Vector2(760, 230)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(LOGO_PATH):
		var tr := TextureRect.new()
		tr.texture = load(LOGO_PATH)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(tr)
		UIKit.fill(tr)
		_use_texture = true
		set_process(false)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if _use_texture:
		return
	var font := ThemeDB.fallback_font
	var colors := [Color("ff5d5d"), Color("ff9f1c"), Color("ffd23f"), Color("3ddc84"), Color("3aa6ff"), Color("8e6bff"), Color("ff6bd6")]
	var text := "INVESTAKIDZ"
	var fs := 100
	var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := (size.x - total) / 2.0
	for i in text.length():
		var ch := text.substr(i, 1)
		var pos := Vector2(x, 112.0 + sin(_t * 3.0 + i * 0.6) * 6.0)
		draw_string_outline(font, pos + Vector2(0, 7), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Color(0.1, 0.15, 0.4, 0.5))
		draw_string_outline(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, UIKit.INK)
		draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, colors[i % colors.size()])
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ribbon := Rect2(size.x / 2.0 - 250, 140, 500, 70)
	draw_style_box(UIKit.box(Color("ff5d5d"), 30, UIKit.INK, 6), ribbon)
	draw_string_outline(font, Vector2(ribbon.position.x, ribbon.position.y + 50), "MATH ADVENTURE", HORIZONTAL_ALIGNMENT_CENTER, ribbon.size.x, 40, 8, UIKit.INK)
	draw_string(font, Vector2(ribbon.position.x, ribbon.position.y + 50), "MATH ADVENTURE", HORIZONTAL_ALIGNMENT_CENTER, ribbon.size.x, 40, Color.WHITE)
	var wob := sin(_t * 4.0) * 0.1
	UIKit.draw_star(self, Vector2(ribbon.position.x - 40, 175 + wob * 40), 32.0 + wob * 20, UIKit.GOLD)
	UIKit.draw_star(self, Vector2(ribbon.end.x + 40, 175 - wob * 40), 32.0 - wob * 20, UIKit.GOLD)
