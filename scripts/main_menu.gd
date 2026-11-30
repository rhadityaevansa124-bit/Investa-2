extends Control
## Halaman start modern: latar berlapis dengan parallax, logo dan karakter beranimasi,
## tombol bergaya kartun (tanpa panel buram), simbol matematika melayang, serta transisi halus.
## Semua lapisan gambar ada di assets/start/ (dipisah dari ilustrasi asli).

const SettingsScript := preload("res://scripts/settings.gd")
const LeaderboardScript := preload("res://scripts/leaderboard.gd")

const K := 1280.0 / 1672.0  # skala ilustrasi asli (1672x941) ke layar 1280x720
const LOGO_RECT := Rect2(392.0 * K, 27.0 * K, 891.0 * K, 372.0 * K)
const KIDS_RECT := Rect2(0.0, 400.0 * K, 700.0 * K, 518.0 * K)
const KIDS_FG_RECT := Rect2(0.0, 770.0 * K, 760.0 * K, 171.0 * K)
const PANEL_RECT := Rect2(485.0, 316.0, 420.0, 356.0)  # hanya acuan posisi tombol (tanpa panel latar)

var _t := 0.0
var _busy := false
var _mouse := Vector2.ZERO
var _kids_live := false
var _backdrop: Control
var _logo_holder: Control
var _logo: TextureRect
var _kids_holder: Control
var _kids: TextureRect
var _kids_fg: TextureRect
var _overlay: ColorRect
var _buttons: Array = []
var _top_items: Array = []
var _sfx_btn: StartButton
var _music_btn: StartButton
var _sfx_icon: Icon
var _music_icon: Icon
var _star_label: Label
var _coin_label: Label
var _popup: ModalPopup = null  # popup Pengaturan / Papan Skor yang sedang terbuka


func _ready() -> void:
	clip_contents = true
	_build_backdrop()
	_build_fx("back")
	_build_fx("symbols")
	_build_logo()
	_build_kids()
	_build_panel()
	_build_top_bar()
	_build_fx("sparkles")
	_build_overlay()
	_refresh_toggles()
	_play_intro()


# ================= Pembangunan UI =================
func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	push_warning("Gambar belum terimpor: " + path)
	return null


func _picture(path: String, rect: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _tex(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = rect.position
	tr.size = rect.size
	return tr


func _build_backdrop() -> void:
	var tr := _picture("res://assets/start/backdrop.png", Rect2(0, 0, 1280, 720))
	if tr.texture == null:
		var cr := ColorRect.new()
		cr.color = Color("5bb8ed")
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.size = Vector2(1280, 720)
		_backdrop = cr
	else:
		_backdrop = tr
	_backdrop.pivot_offset = Vector2(300, 360)
	add_child(_backdrop)


func _build_fx(mode: String) -> void:
	var fx := StartFX.new()
	fx.mode = mode
	add_child(fx)


func _build_logo() -> void:
	_logo_holder = Control.new()
	_logo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_holder.position = LOGO_RECT.position
	_logo_holder.size = LOGO_RECT.size
	_logo_holder.pivot_offset = LOGO_RECT.size / 2.0
	add_child(_logo_holder)
	_logo = _picture("res://assets/start/logo.png", Rect2(Vector2.ZERO, LOGO_RECT.size))
	_logo.pivot_offset = LOGO_RECT.size / 2.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/shine.gdshader")
	mat.set_shader_parameter("progress", -0.5)
	_logo.material = mat
	_logo_holder.add_child(_logo)


func _build_kids() -> void:
	_kids_holder = Control.new()
	_kids_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kids_holder.size = Vector2(1280, 720)
	add_child(_kids_holder)
	_kids = _picture("res://assets/start/kids.png", KIDS_RECT)
	_kids.pivot_offset = Vector2(KIDS_RECT.size.x / 2.0, KIDS_RECT.size.y)
	_kids_holder.add_child(_kids)
	_kids_fg = _picture("res://assets/start/kids_fg.png", KIDS_FG_RECT)
	_kids_holder.add_child(_kids_fg)


func _build_panel() -> void:
	var px := PANEL_RECT.position.x + 30.0
	var py := PANEL_RECT.position.y + 20.0
	var play := _make_btn("Mulai", "play", Color("ffd54a"), Color("ff9f1c"), Rect2(px, py, 360, 92), 46, true)
	play.pressed.connect(func(): _go("res://scenes/region_select.tscn"))
	var sx := px + 10.0
	var sw := 340.0
	var cfg := _make_btn("Pengaturan", "gear", Color("5db4ff"), Color("2f6fe4"), Rect2(sx, py + 112.0, sw, 66), 30, false)
	cfg.pressed.connect(func(): _show_popup(SettingsScript.new()))
	var lb := _make_btn("Papan Skor", "trophy", Color("b58cff"), Color("6c47e6"), Rect2(sx, py + 190.0, sw, 66), 30, false)
	lb.pressed.connect(func(): _show_popup(LeaderboardScript.new()))
	var quit := _make_btn("Keluar", "exit", Color("ff8585"), Color("e0475a"), Rect2(sx, py + 268.0, sw, 66), 30, false)
	quit.pressed.connect(func(): _go(""))


func _make_btn(text: String, icon: String, top: Color, bottom: Color, rect: Rect2, fs: int, primary: bool) -> StartButton:
	var b := StartButton.new()
	b.text = text
	b.icon_kind = icon
	b.top_color = top
	b.bottom_color = bottom
	b.font_size = fs
	b.primary = primary
	b.position = rect.position
	b.size = rect.size
	add_child(b)
	_buttons.append(b)
	return b


func _build_top_bar() -> void:
	_sfx_btn = _make_round(Vector2(24, 18))
	_sfx_icon = _attach_icon(_sfx_btn)
	_sfx_btn.pressed.connect(_toggle_sfx)
	_music_btn = _make_round(Vector2(102, 18))
	_music_icon = _attach_icon(_music_btn)
	_music_btn.pressed.connect(_toggle_music)

	var pill := PanelContainer.new()
	var sb := UIKit.box(Color(0.05, 0.2, 0.5, 0.45), 30, Color(1, 1, 1, 0.55), 3)
	sb.content_margin_left = 16
	sb.content_margin_right = 20
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.2)
	sb.shadow_size = 6
	pill.add_theme_stylebox_override("panel", sb)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	pill.add_child(hb)
	var star := Icon.new()
	star.kind = "star"
	star.custom_minimum_size = Vector2(44, 44)
	hb.add_child(star)
	_star_label = UIKit.label("0/0", 30, Color.WHITE, true)
	_star_label.add_theme_font_override("font", UIKit.bold_font())
	_star_label.custom_minimum_size = Vector2(86, 0)
	hb.add_child(_star_label)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(34, 44)
	coin.draw.connect(func():
		coin.draw_circle(Vector2(17, 22), 15.0, UIKit.GOLD_DARK)
		coin.draw_circle(Vector2(17, 22), 12.0, UIKit.GOLD)
		coin.draw_circle(Vector2(13, 17), 3.5, Color(1, 1, 1, 0.75)))
	hb.add_child(coin)
	_coin_label = UIKit.label("0", 30, Color.WHITE, true)
	_coin_label.add_theme_font_override("font", UIKit.bold_font())
	_coin_label.custom_minimum_size = Vector2(56, 0)
	hb.add_child(_coin_label)
	add_child(pill)
	pill.position = Vector2(1280.0 - 24.0 - 292.0, 14.0)
	_top_items = [_sfx_btn, _music_btn, pill]


func _make_round(pos: Vector2) -> StartButton:
	var b := StartButton.new()
	b.position = pos
	b.size = Vector2(66, 66)
	b.font_size = 20
	add_child(b)
	return b


func _attach_icon(b: StartButton) -> Icon:
	var ic := Icon.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	ic.position = Vector2(14, 10)
	ic.size = Vector2(38, 38)
	return ic


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color.WHITE
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ================= Animasi masuk =================
func _play_intro() -> void:
	create_tween().tween_property(_overlay, "modulate:a", 0.0, 0.7)

	# Logo jatuh dan membal
	_logo.modulate.a = 0.0
	_logo.scale = Vector2(0.4, 0.4)
	_logo.position.y = -180.0
	var tl := create_tween().set_parallel(true)
	tl.tween_property(_logo, "modulate:a", 1.0, 0.3).set_delay(0.25)
	tl.tween_property(_logo, "scale", Vector2.ONE, 0.9).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tl.tween_property(_logo, "position:y", 0.0, 0.9).set_delay(0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tl.chain().tween_callback(_start_logo_shine)

	# Karakter masuk dari kiri
	_kids.position.x = KIDS_RECT.position.x - 420.0
	_kids.modulate.a = 0.0
	_kids_fg.modulate.a = 0.0
	var tk := create_tween().set_parallel(true)
	tk.tween_property(_kids, "position:x", KIDS_RECT.position.x - 8.0, 0.9).set_delay(0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tk.tween_property(_kids, "modulate:a", 1.0, 0.35).set_delay(0.45)
	tk.tween_property(_kids_fg, "modulate:a", 1.0, 0.5).set_delay(0.6)
	tk.chain().tween_callback(func(): _kids_live = true)

	# Tombol masuk satu per satu dari kanan
	var last := 0.0
	for i in _buttons.size():
		var b: StartButton = _buttons[i]
		var target_x := b.position.x
		b.position.x = target_x + 110.0
		b.modulate.a = 0.0
		var d := 1.0 + i * 0.12
		var tb := create_tween().set_parallel(true)
		tb.tween_property(b, "position:x", target_x, 0.55).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tb.tween_property(b, "modulate:a", 1.0, 0.3).set_delay(d)
		last = d + 0.6

	# Bar atas turun dari atas
	for i in _top_items.size():
		var it: Control = _top_items[i]
		var target_y := it.position.y
		it.position.y = target_y - 110.0
		var td := create_tween()
		td.tween_property(it, "position:y", target_y, 0.55).set_delay(1.2 + i * 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Sambutan lisan (sekali per sesi permainan)
	get_tree().create_timer(2.5).timeout.connect(func():
		AudioManager.speak_once("greet", "Selamat datang di Investakidz! Ayo mulai petualangan matematika!"))

	var ready_tw := create_tween()
	ready_tw.tween_interval(last)
	ready_tw.tween_callback(_enable_input)
	_count_up()


func _enable_input() -> void:
	for b in _buttons:
		(b as StartButton).enabled = true
	_sfx_btn.enabled = true
	_music_btn.enabled = true


func _start_logo_shine() -> void:
	AudioManager.play_sfx("star")
	var mat := _logo.material as ShaderMaterial
	var tw := create_tween().set_loops()
	tw.tween_method(func(v: float): mat.set_shader_parameter("progress", v), -0.3, 1.4, 1.1)
	tw.tween_interval(2.6)


func _count_up() -> void:
	var stars := GameState.total_stars()
	var mx := GameState.max_stars()
	var coins := GameState.coins
	_star_label.text = "0/%d" % mx
	_coin_label.text = "0"
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float): _star_label.text = "%d/%d" % [int(round(v)), mx], 0.0, float(stars), 0.9).set_delay(1.4)
	tw.tween_method(func(v: float): _coin_label.text = "%d" % int(round(v)), 0.0, float(coins), 0.9).set_delay(1.4)


# ================= Pergerakan tiap frame =================
func _process(delta: float) -> void:
	_t += delta
	var vp := get_viewport_rect().size
	var target := (get_viewport().get_mouse_position() / vp - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	_mouse = _mouse.lerp(target, 1.0 - exp(-4.0 * delta))
	if not _busy:
		var z := 1.035 + 0.01 * sin(_t * 0.5)
		_backdrop.scale = Vector2(z, z)
		_backdrop.position = -_mouse * 12.0
	_logo_holder.position = LOGO_RECT.position - _mouse * 10.0 + Vector2(0.0, sin(_t * 1.6) * 6.0)
	_logo_holder.rotation = sin(_t * 1.1) * 0.012
	_kids_holder.position = -_mouse * 16.0
	if _kids_live:
		var br := sin(_t * 2.0)
		_kids.scale = Vector2(1.0 + 0.008 * br, 1.0 + 0.016 * br)
		_kids.rotation = sin(_t * 1.3) * 0.006


# ================= Aksi =================
func _unhandled_input(event: InputEvent) -> void:
	if _popup != null:
		return
	if event.is_action_pressed("ui_accept") and not _busy and (_buttons[0] as StartButton).enabled:
		_go("res://scenes/region_select.tscn")


## Tampilkan popup di atas menu (tanpa pindah halaman).
func _show_popup(p: ModalPopup) -> void:
	if _busy or _popup != null:
		p.free()
		return
	_popup = p
	p.closed.connect(_on_popup_closed)
	add_child(p)


func _on_popup_closed() -> void:
	_popup = null
	_refresh_toggles()
	_refresh_counters()


## Perbarui angka bintang & koin di bilah atas (mis. setelah progres dihapus).
func _refresh_counters() -> void:
	_star_label.text = "%d/%d" % [GameState.total_stars(), GameState.max_stars()]
	_coin_label.text = "%d" % GameState.coins


func _go(path: String) -> void:
	if _busy:
		return
	_busy = true
	if path == "":
		AudioManager.play_sfx("close")
	elif path.ends_with("region_select.tscn"):
		AudioManager.play_sfx("start")
	else:
		AudioManager.play_sfx("open")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_backdrop, "scale", Vector2(1.3, 1.3), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_overlay, "modulate:a", 1.0, 0.4).set_delay(0.1)
	tw.chain().tween_callback(func():
		if path == "":
			get_tree().quit()
		else:
			get_tree().change_scene_to_file(path))


func _toggle_music() -> void:
	GameState.music_on = not GameState.music_on
	GameState.save_game()
	AudioManager.apply_settings()
	AudioManager.play_sfx("toggle_on" if GameState.music_on else "toggle_off")
	_refresh_toggles()


func _toggle_sfx() -> void:
	if GameState.sfx_on:
		AudioManager.play_sfx("toggle_off")  # dibunyikan dulu sebelum efek suara dimatikan
	GameState.sfx_on = not GameState.sfx_on
	GameState.save_game()
	if GameState.sfx_on:
		AudioManager.play_sfx("toggle_on")
	_refresh_toggles()


func _refresh_toggles() -> void:
	_style_toggle(_sfx_btn, _sfx_icon, GameState.sfx_on, "speaker")
	_style_toggle(_music_btn, _music_icon, GameState.music_on, "music")


func _style_toggle(b: StartButton, ic: Icon, on: bool, kind: String) -> void:
	ic.kind = kind if on else kind + "_off"
	b.top_color = Color("5db4ff") if on else Color("b4bccb")
	b.bottom_color = Color("2f6fe4") if on else Color("8a93a6")
	b.queue_redraw()
