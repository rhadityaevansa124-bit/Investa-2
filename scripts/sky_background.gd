class_name SkyBackground
extends Control
## Latar langit animasi (awan, matahari, bukit, simbol matematika melayang).

@export var top_color := Color("7fd3ff")
@export var bottom_color := Color("e9fbff")
@export var hill_color := Color("7ed957")
@export var symbols := true
var _t := 0.0
var _syms := ["1", "2", "3", "+", "-", "×", "÷", "5", "8", "="]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.fill(self)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	UIKit.draw_gradient(self, Rect2(Vector2.ZERO, s), top_color, bottom_color)
	draw_circle(Vector2(s.x - 150, 120), 95, Color(1, 0.95, 0.5, 0.25))
	draw_circle(Vector2(s.x - 150, 120), 62, Color("ffe066"))
	var font := ThemeDB.fallback_font
	if symbols:
		for i in _syms.size():
			var p := Vector2(60.0 + i * 125.0, 220.0 + (i % 3) * 120.0 + sin(_t * 1.3 + i) * 18.0)
			draw_string(font, p, _syms[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 60 + (i % 3) * 14, Color(1, 1, 1, 0.5))
	for i in 4:
		var cx := fposmod(_t * 22.0 + i * 420.0, s.x + 300.0) - 150.0
		UIKit.draw_cloud(self, Vector2(cx, 80.0 + (i % 2) * 70.0 + i * 15.0), 1.0 + i * 0.12)
	draw_circle(Vector2(160, s.y + 40), 260, hill_color.darkened(0.12))
	draw_circle(Vector2(s.x * 0.55, s.y + 120), 330, hill_color)
	draw_circle(Vector2(s.x - 100, s.y + 60), 240, hill_color.darkened(0.12))
