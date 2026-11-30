class_name Icon
extends Control
## Ikon sederhana yang digambar lewat kode: star, lock, speaker, music, arrow_left, arrow_right.

var kind: String = "star":
	set(v):
		kind = v
		queue_redraw()
var filled: bool = true:
	set(v):
		filled = v
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	match kind:
		"star":
			var t := Art.tex("star")
			if t != null:
				var side := r * 2.0
				var mod := Color.WHITE if filled else Color(0.45, 0.45, 0.5, 0.55)
				draw_texture_rect(t, Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side)), false, mod)
			else:
				UIKit.draw_star(self, c, r * 0.95, UIKit.GOLD if filled else Color("c9cfdc"))
		"lock":
			draw_arc(c + Vector2(0, -r * 0.1), r * 0.4, PI, TAU, 16, Color("8d6e63"), r * 0.18)
			draw_line(c + Vector2(-r * 0.4, -r * 0.1), c + Vector2(-r * 0.4, r * 0.1), Color("8d6e63"), r * 0.18)
			draw_line(c + Vector2(r * 0.4, -r * 0.1), c + Vector2(r * 0.4, r * 0.1), Color("8d6e63"), r * 0.18)
			draw_rect(Rect2(c.x - r * 0.62, c.y - r * 0.1, r * 1.24, r * 0.95), Color("ffb703"))
			draw_circle(c + Vector2(0, r * 0.3), r * 0.14, Color("6d4c41"))
		"speaker", "speaker_off":
			var pts := PackedVector2Array([
				c + Vector2(-0.7, -0.25) * r, c + Vector2(-0.3, -0.25) * r, c + Vector2(0.15, -0.65) * r,
				c + Vector2(0.15, 0.65) * r, c + Vector2(-0.3, 0.25) * r, c + Vector2(-0.7, 0.25) * r])
			draw_colored_polygon(pts, Color.WHITE)
			if kind == "speaker":
				draw_arc(c + Vector2(0.15, 0) * r, r * 0.45, -0.9, 0.9, 10, Color.WHITE, r * 0.13)
				draw_arc(c + Vector2(0.15, 0) * r, r * 0.8, -0.9, 0.9, 12, Color.WHITE, r * 0.13)
			else:
				draw_line(c + Vector2(-0.8, -0.8) * r, c + Vector2(0.8, 0.8) * r, Color("ff4d4d"), r * 0.2)
		"music", "music_off":
			draw_circle(c + Vector2(-0.25, 0.5) * r, r * 0.3, Color.WHITE)
			draw_line(c + Vector2(0.05, 0.45) * r, c + Vector2(0.05, -0.7) * r, Color.WHITE, r * 0.15)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.05, -0.7) * r, c + Vector2(0.6, -0.4) * r,
				c + Vector2(0.6, -0.1) * r, c + Vector2(0.05, -0.4) * r]), Color.WHITE)
			if kind == "music_off":
				draw_line(c + Vector2(-0.8, -0.8) * r, c + Vector2(0.8, 0.8) * r, Color("ff4d4d"), r * 0.2)
		"arrow_left", "arrow_right":
			var d := -1.0 if kind == "arrow_left" else 1.0
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(d * 0.7, 0) * r, c + Vector2(-d * 0.5, -0.75) * r, c + Vector2(-d * 0.5, 0.75) * r]), Color.WHITE)
