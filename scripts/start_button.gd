class_name StartButton
extends Control
## Tombol modern bergaya kartun: gradasi, kilau, bayangan lembut, ikon gambar-kode,
## animasi hover / tekan, dan denyut cahaya untuk tombol utama.

signal pressed

var text := ""
var icon_kind := ""
var top_color := Color("ffd54a")
var bottom_color := Color("ff9f1c")
var font_size := 30
var primary := false
var enabled := false  # baru bisa diklik setelah animasi masuk selesai

var hover := 0.0:
	set(v):
		hover = v
		queue_redraw()
var _t := 0.0
var _down := false
var _scale_tw: Tween
var _hover_tw: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	pivot_offset = size / 2.0
	resized.connect(func(): pivot_offset = size / 2.0)
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	set_process(primary)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_enter() -> void:
	if not enabled:
		return
	AudioManager.play_sfx("hover")
	_tween_scale(Vector2(1.06, 1.06), 0.2, true)
	_tween_hover(1.0)


func _on_exit() -> void:
	_down = false
	_tween_scale(Vector2.ONE, 0.18, false)
	_tween_hover(0.0)


func _tween_scale(to: Vector2, dur: float, bounce: bool) -> void:
	if _scale_tw != null and _scale_tw.is_valid():
		_scale_tw.kill()
	_scale_tw = create_tween()
	var tr := _scale_tw.tween_property(self, "scale", to, dur)
	tr.set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _tween_hover(to: float) -> void:
	if _hover_tw != null and _hover_tw.is_valid():
		_hover_tw.kill()
	_hover_tw = create_tween()
	_hover_tw.tween_property(self, "hover", to, 0.15)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not enabled:
		return
	if mb.pressed:
		_down = true
		_tween_scale(Vector2(0.94, 0.94), 0.08, false)
		accept_event()
	elif _down:
		_down = false
		var inside := Rect2(Vector2.ZERO, size).has_point(mb.position)
		_tween_scale(Vector2(1.06, 1.06) if inside else Vector2.ONE, 0.22, true)
		if inside:
			pressed.emit()
		accept_event()


# ---------- Menggambar ----------
func _rr(rect: Rect2, radius: float) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	var pts := PackedVector2Array()
	var centers := [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r),
	]
	for ci in 4:
		var ctr: Vector2 = centers[ci]
		var a0: float = -PI / 2.0 + ci * PI / 2.0
		for i in 9:
			var a: float = a0 + float(i) / 8.0 * PI / 2.0
			pts.append(ctr + Vector2(cos(a), sin(a)) * r)
	return pts


func _poly(rect: Rect2, radius: float, col: Color) -> void:
	draw_colored_polygon(_rr(rect, radius), col)


func _poly_grad(rect: Rect2, radius: float, top: Color, bottom: Color) -> void:
	var pts := _rr(rect, radius)
	var cols := PackedColorArray()
	for p in pts:
		var k := clampf((p.y - rect.position.y) / rect.size.y, 0.0, 1.0)
		cols.append(top.lerp(bottom, k))
	draw_polygon(pts, cols)


func _sparkle(c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := float(i) * PI / 4.0
		var r := s if i % 2 == 0 else s * 0.28
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var depth := 7.0
	var bh := h - depth
	var rad := bh / 2.0
	var top := top_color.lightened(0.10 * hover)
	var bot := bottom_color.lightened(0.10 * hover)
	if primary:
		var pulse := 0.5 + 0.5 * sin(_t * 3.0)
		for i in 3:
			var g := 6.0 + i * 7.0
			_poly(Rect2(-g, -g, w + g * 2.0, bh + g * 2.0), rad + g, Color(1.0, 0.85, 0.3, (0.17 - i * 0.045) * (0.45 + pulse)))
	_poly(Rect2(2, depth + 8.0, w - 4.0, bh), rad, Color(0.05, 0.1, 0.3, 0.28))
	_poly(Rect2(0, depth, w, bh), rad, bot.darkened(0.38))
	_poly_grad(Rect2(0, 0, w, bh), rad, top, bot)
	_poly(Rect2(8, 5, w - 16.0, bh * 0.46), rad * 0.8, Color(1, 1, 1, 0.22 + 0.10 * hover))
	var font := UIKit.bold_font()
	var asc := font.get_ascent(font_size)
	var desc := font.get_descent(font_size)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var icon_r := bh * 0.30
	var has_icon := icon_kind != ""
	var icon_w := icon_r * 2.0 if has_icon else 0.0
	var gap := 12.0 if (has_icon and text != "") else 0.0
	var x0 := (w - (icon_w + gap + tw)) / 2.0
	if has_icon:
		_draw_icon(icon_kind, Vector2(x0 + icon_r, bh / 2.0), icon_r, bot)
	if text != "":
		var tx := x0 + icon_w + gap
		var ty := (bh - (asc + desc)) / 2.0 + asc
		draw_string_outline(font, Vector2(tx, ty + 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, bot.darkened(0.45))
		draw_string(font, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
	if primary:
		var sp := 0.5 + 0.5 * sin(_t * 4.0 + 1.0)
		_sparkle(Vector2(w - 36.0, 16.0), 9.0 + 7.0 * sp, Color(1, 1, 1, 0.9))
		_sparkle(Vector2(40.0, bh - 14.0), 5.0 + 5.0 * (1.0 - sp), Color(1, 1, 1, 0.8))


func _draw_icon(kind: String, c: Vector2, r: float, body: Color) -> void:
	var dark := body.darkened(0.5)
	match kind:
		"play":
			var tri := PackedVector2Array([c + Vector2(-0.45, -0.85) * r, c + Vector2(-0.45, 0.85) * r, c + Vector2(0.9, 0.0) * r])
			var closed := tri.duplicate()
			closed.append(tri[0])
			draw_colored_polygon(tri, Color.WHITE)
			draw_polyline(closed, dark, 3.0, true)
		"gear":
			var pts := PackedVector2Array()
			for t in 8:
				var base := float(t) * TAU / 8.0
				for pr in [[-0.17, 0.78], [-0.11, 1.0], [0.11, 1.0], [0.17, 0.78]]:
					var a: float = base + float(pr[0])
					pts.append(c + Vector2(cos(a), sin(a)) * r * float(pr[1]))
			draw_colored_polygon(pts, Color.WHITE)
			draw_circle(c, r * 0.34, body.lerp(Color.WHITE, 0.15))
		"trophy":
			var gold := Color("ffe066")
			var cup := PackedVector2Array([
				c + Vector2(-0.6, -0.75) * r, c + Vector2(0.6, -0.75) * r, c + Vector2(0.5, 0.0) * r,
				c + Vector2(0.22, 0.32) * r, c + Vector2(-0.22, 0.32) * r, c + Vector2(-0.5, 0.0) * r])
			draw_arc(c + Vector2(-0.62, -0.38) * r, r * 0.3, PI / 2.0, PI * 1.5, 10, gold, r * 0.15)
			draw_arc(c + Vector2(0.62, -0.38) * r, r * 0.3, -PI / 2.0, PI / 2.0, 10, gold, r * 0.15)
			draw_colored_polygon(cup, gold)
			draw_rect(Rect2(c.x - 0.11 * r, c.y + 0.3 * r, 0.22 * r, 0.32 * r), gold)
			draw_rect(Rect2(c.x - 0.45 * r, c.y + 0.6 * r, 0.9 * r, 0.22 * r), gold)
		"exit":
			var br := PackedVector2Array([c + Vector2(0.1, -0.85) * r, c + Vector2(-0.75, -0.85) * r, c + Vector2(-0.75, 0.85) * r, c + Vector2(0.1, 0.85) * r])
			draw_polyline(br, Color.WHITE, r * 0.2, true)
			draw_line(c + Vector2(-0.3, 0.0) * r, c + Vector2(0.6, 0.0) * r, Color.WHITE, r * 0.2, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0.95, 0.0) * r, c + Vector2(0.45, -0.42) * r, c + Vector2(0.45, 0.42) * r]), Color.WHITE)
