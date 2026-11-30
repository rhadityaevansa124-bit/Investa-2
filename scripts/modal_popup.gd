class_name ModalPopup
extends Control
## Dasar popup modern: latar redup, kartu membulat dengan bayangan lembut, header berwarna
## dengan hiasan gelembung + tombol tutup bulat, animasi muncul / hilang.
## Tidak pindah halaman: popup ditambahkan sebagai anak scene yang sedang tampil, lalu
## menghapus dirinya sendiri saat ditutup (tombol X, klik di luar kartu, atau Esc).
##
## Turunan (settings.gd, leaderboard.gd) mengisi `popup_*` di _init() dan menimpa `_build_body()`.

signal closed

var popup_title := ""
var popup_glyph := ""                       # gear, trophy
var popup_top := Color("5db4ff")            # warna atas header
var popup_bottom := Color("2f6fe4")         # warna bawah header
var card_width := 640.0

var _dim: ColorRect
var _card: PanelContainer
var _closing := false

static var _font_cache: Font = null


# ================= Helper gaya (dipakai turunan) =================
static func ui_font() -> Font:
	if _font_cache == null:
		var fp := "res://assets/fonts/Poppins-Bold.ttf"
		_font_cache = load(fp) if ResourceLoader.exists(fp) else UIKit.bold_font()
	return _font_cache


static func lbl(text: String, fs: int, color: Color = Color("1d2b64")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", ui_font())
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func flat_box(color: Color, radius: int, depth: int = 0, depth_color: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if depth > 0:
		sb.border_width_bottom = depth
		sb.border_color = depth_color
	return sb


## Kartu isian (PanelContainer) dengan margin dalam yang seragam.
static func card_panel(color: Color, radius: int, pad_x: int = 16, pad_y: int = 12) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := flat_box(color, radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_PASS
	return pc


## Tombol datar modern (timbul tipis) dengan suara hover.
static func make_button(text: String, bg: Color, fg: Color, min_size: Vector2, fs: int = 24) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", ui_font())
	b.add_theme_font_size_override("font_size", fs)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	set_button_colors(b, bg)
	b.mouse_entered.connect(func() -> void: AudioManager.play_sfx("hover"))
	return b


static func set_button_colors(b: Button, bg: Color) -> void:
	var normal := flat_box(bg, 26, 5, bg.darkened(0.22))
	var hover := flat_box(bg.lightened(0.08), 26, 5, bg.darkened(0.15))
	var pressed := flat_box(bg.darkened(0.06), 26, 1, bg.darkened(0.22))
	for sb in [normal, hover, pressed]:
		(sb as StyleBoxFlat).content_margin_left = 22
		(sb as StyleBoxFlat).content_margin_right = 22
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# ================= Pembangunan =================
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	UIKit.fill(self)

	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.08, 0.22, 0.62)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)
	UIKit.fill(_dim)
	_dim.gui_input.connect(_on_dim_input)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	UIKit.fill(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(card_width, 0)
	var sb := flat_box(Color("fffdf8"), 40)
	sb.shadow_color = Color(0.02, 0.06, 0.2, 0.38)
	sb.shadow_size = 36
	sb.shadow_offset = Vector2(0, 14)
	_card.add_theme_stylebox_override("panel", sb)
	center.add_child(_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	_card.add_child(col)
	col.add_child(_build_header())

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 26)
	m.add_theme_constant_override("margin_right", 26)
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 26)
	col.add_child(m)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	m.add_child(body)
	_build_body(body)

	# mulai tersembunyi, animasi dimulai setelah tata letak selesai
	_dim.modulate.a = 0.0
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.86, 0.86)
	await get_tree().process_frame
	if not is_inside_tree() or _closing:
		return
	_play_open()


## Diisi turunan: tambahkan isi popup ke `body`.
func _build_body(_body: VBoxContainer) -> void:
	pass


func _build_header() -> Control:
	var hp := PanelContainer.new()
	var sb := flat_box(popup_top.lerp(popup_bottom, 0.3), 0)
	sb.corner_radius_top_left = 40
	sb.corner_radius_top_right = 40
	sb.content_margin_left = 22
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	hp.add_theme_stylebox_override("panel", sb)
	hp.clip_contents = true
	hp.mouse_filter = Control.MOUSE_FILTER_PASS

	# hiasan: pita warna bawah + gelembung samar (digambar di belakang isi header)
	var deco := Control.new()
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(func() -> void:
		var w := deco.size.x
		var h := deco.size.y
		deco.draw_rect(Rect2(0, h * 0.5, w, h * 0.5), Color(popup_bottom.r, popup_bottom.g, popup_bottom.b, 0.5))
		deco.draw_circle(Vector2(w - 96.0, h * 0.15), 66.0, Color(1, 1, 1, 0.11))
		deco.draw_circle(Vector2(w - 168.0, h * 0.95), 40.0, Color(1, 1, 1, 0.08))
		deco.draw_circle(Vector2(w * 0.46, h * 1.05), 52.0, Color(1, 1, 1, 0.07)))
	hp.add_child(deco)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp.add_child(hb)

	# lencana ikon
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", flat_box(Color(1, 1, 1, 0.22), 28))
	badge.custom_minimum_size = Vector2(56, 56)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := _glyph(popup_glyph, 38.0, popup_bottom)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_child(g)
	hb.add_child(badge)

	var title := lbl(popup_title, 36, Color.WHITE)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(title)

	# tombol tutup bulat
	var x := Button.new()
	x.custom_minimum_size = Vector2(52, 52)
	x.focus_mode = Control.FOCUS_NONE
	x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x.add_theme_stylebox_override("normal", flat_box(Color(1, 1, 1, 0.24), 26))
	x.add_theme_stylebox_override("hover", flat_box(Color(1, 1, 1, 0.42), 26))
	x.add_theme_stylebox_override("pressed", flat_box(Color(1, 1, 1, 0.55), 26))
	x.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var xg := _glyph("close", 24.0, Color.WHITE)
	x.add_child(xg)
	UIKit.fill(xg)
	x.mouse_entered.connect(func() -> void: AudioManager.play_sfx("hover"))
	x.pressed.connect(close)
	hb.add_child(x)
	return hp


## Ikon sederhana (gear, trophy, close) berupa Control yang menggambar dirinya sendiri.
func _glyph(kind: String, px: float, col: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		_draw_glyph(c, kind, c.size / 2.0, minf(c.size.x, c.size.y) / 2.0, col))
	return c


func _draw_glyph(c: Control, kind: String, ctr: Vector2, r: float, col: Color) -> void:
	match kind:
		"close":
			var a := Vector2(0.52, 0.52) * r
			var b := Vector2(0.52, -0.52) * r
			c.draw_line(ctr - a, ctr + a, col, r * 0.3, true)
			c.draw_line(ctr - b, ctr + b, col, r * 0.3, true)
			for p in [ctr - a, ctr + a, ctr - b, ctr + b]:
				c.draw_circle(p as Vector2, r * 0.15, col)
		"gear":
			var pts := PackedVector2Array()
			for k in 8:
				var base := float(k) * TAU / 8.0
				for pr in [[-0.17, 0.78], [-0.11, 1.0], [0.11, 1.0], [0.17, 0.78]]:
					var ang: float = base + float(pr[0])
					pts.append(ctr + Vector2(cos(ang), sin(ang)) * r * float(pr[1]))
			c.draw_colored_polygon(pts, Color.WHITE)
			c.draw_circle(ctr, r * 0.36, col)
		"trophy":
			var gold := Color("ffe066")
			var cup := PackedVector2Array([
				ctr + Vector2(-0.6, -0.75) * r, ctr + Vector2(0.6, -0.75) * r, ctr + Vector2(0.5, 0.0) * r,
				ctr + Vector2(0.22, 0.32) * r, ctr + Vector2(-0.22, 0.32) * r, ctr + Vector2(-0.5, 0.0) * r])
			c.draw_arc(ctr + Vector2(-0.62, -0.38) * r, r * 0.3, PI / 2.0, PI * 1.5, 10, gold, r * 0.15)
			c.draw_arc(ctr + Vector2(0.62, -0.38) * r, r * 0.3, -PI / 2.0, PI / 2.0, 10, gold, r * 0.15)
			c.draw_colored_polygon(cup, gold)
			c.draw_rect(Rect2(ctr.x - 0.11 * r, ctr.y + 0.3 * r, 0.22 * r, 0.32 * r), gold)
			c.draw_rect(Rect2(ctr.x - 0.45 * r, ctr.y + 0.6 * r, 0.9 * r, 0.22 * r), gold)


# ================= Animasi & penutupan =================
func _play_open() -> void:
	AudioManager.play_sfx("open")
	_card.pivot_offset = _card.size / 2.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.22)
	tw.tween_property(_card, "modulate:a", 1.0, 0.18)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if _closing:
		return
	_closing = true
	AudioManager.play_sfx("close")
	_card.pivot_offset = _card.size / 2.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 0.0, 0.18)
	tw.tween_property(_card, "modulate:a", 0.0, 0.16)
	tw.tween_property(_card, "scale", Vector2(0.9, 0.9), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _on_dim_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		close()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
