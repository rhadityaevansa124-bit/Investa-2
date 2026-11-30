extends Control
## Layar ending (tamat). Tampilan dasar: assets/ending_screen.png, dipecah menjadi lapisan
## (lihat tools/make_ending_assets.py) agar bisa dianimasikan:
##   bg_clean.png  latar tanpa anak utama      hero.png      anak utama + piala
##   girl_l/exp_l/girl_r/exp_r.png  teman-teman  btn_again/btn_menu.png  tombol
## Semua lapisan menempel persis di atas gambar asli (koordinat gambar 1672x941 dikonversi
## ke layar 1280x720 lewat K), jadi saat diam hasilnya sama dengan gambar aslinya.
##
## Isi: tirai bulat + kilat saat masuk, kamera bernapas + parallax mouse, sinar cahaya,
## meriam confetti, kembang api, kilau di banner/piala, anak utama melompat, teman bersorak,
## kartu statistik (hitung naik), tombol Main Lagi (dengan konfirmasi) & Menu Utama,
## tombol musik/suara, klik di mana saja = confetti. Enter = Main Lagi, Esc = Menu Utama.

const VIEW := Vector2(1280.0, 720.0)
const K := 1280.0 / 1672.0      # skala gambar 1672x941 -> layar 1280x720
const DIR := "res://assets/ending/"
const BG_FULL := "res://assets/ending_screen.png"   # cadangan bila lapisan belum terimpor
const IRIS_SHADER := "res://shaders/iris.gdshader"
const SHINE_SHADER := "res://shaders/btn_shine.gdshader"
const NEXT_AGAIN := "res://scenes/region_select.tscn"
const NEXT_MENU := "res://scenes/main_menu.tscn"

# Posisi lapisan pada gambar (piksel gambar 1672x941).
const HERO_RECT := Rect2(616, 346, 402, 451)
const BTN_AGAIN_RECT := Rect2(477, 797, 350, 122)
const BTN_MENU_RECT := Rect2(846, 797, 348, 122)
# [nama berkas, kotak, fase gerak, besar gerak]
const FRIENDS := [
	["girl_l", Rect2(0, 455, 285, 380), 0.0, 0.028],
	["exp_l", Rect2(225, 520, 260, 300), 0.9, 0.024],
	["girl_r", Rect2(1228, 545, 217, 270), 1.7, 0.028],
	["exp_r", Rect2(1420, 500, 252, 315), 2.5, 0.024],
]

const REST_ZOOM := 1.03          # sedikit diperbesar agar tepi tidak terlihat saat kamera bergeser
const FIREWORK_COLORS: Array[Color] = [
	Color("ffd447"), Color("ff6b6b"), Color("65d6ff"), Color("9be564"), Color("c58bff"), Color("ff9fcb"),
]

var _world: Control
var _bg: TextureRect
var _rays: EndingFX.Rays
var _fx: EndingFX
var _hero: TextureRect
var _friends: Array[Dictionary] = []
var _chips: Array[StatChip] = []
var _btn_again: PopButton
var _btn_menu: PopButton
var _music_btn: Button
var _sfx_btn: Button
var _iris: ColorRect
var _iris_mat: ShaderMaterial
var _flash: ColorRect
var _fw_timer: Timer
var _trophy_glints: Array[Dictionary] = []

var _t := 0.0
var _zoom := 1.24
var _cheer := 0.0
var _parallax := Vector2.ZERO
var _fx_on := true
var _input_ready := false
var _busy := false
var _popup_open := false
var _last_click := -1.0

var _hero_bottom := (346.0 + 451.0) * K
var _hero_cx := (616.0 + 201.0) * K


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_on = GameState.fx_on
	var nth := GameState.register_ending()
	_build_world()
	_build_stats(nth)
	_build_buttons()
	_build_effects()
	_build_top_controls()
	_build_overlays()
	_play_intro()
	AudioManager.speak("Selamat! Petualangan matematika selesai. Kamu adalah Master Matematika!")


# ====================================================================
# Pembangunan tampilan
# ====================================================================
func _tex(file: String) -> Texture2D:
	var p := DIR + file
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


func _ir(r: Rect2) -> Rect2:
	return Rect2(r.position * K, r.size * K)


func _tex_rect(tex: Texture2D, r: Rect2) -> TextureRect:
	var t := TextureRect.new()
	# expand_mode HARUS diatur sebelum texture/size, kalau tidak ukuran dipaksa sebesar tekstur asli.
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.texture = tex
	t.position = r.position
	t.size = r.size
	return t


func _build_world() -> void:
	_world = Control.new()
	_world.size = VIEW
	_world.pivot_offset = VIEW / 2.0
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)

	# Latar. Bila lapisan belum terimpor, pakai gambar utuh (anak utama sudah ada di dalamnya).
	var bg_tex := _tex("bg_clean.png")
	var hero_tex := _tex("hero.png")
	if bg_tex == null or hero_tex == null:
		bg_tex = load(BG_FULL) as Texture2D
		hero_tex = null
	_bg = _tex_rect(bg_tex, Rect2(Vector2.ZERO, VIEW))
	_world.add_child(_bg)

	# Sinar cahaya di belakang karakter.
	_rays = EndingFX.Rays.new()
	_world.add_child(_rays)

	# Teman-teman (potongan dengan tepi memudar).
	for f in FRIENDS:
		var tex := _tex(str(f[0]) + ".png")
		if tex == null:
			continue
		var node := _tex_rect(tex, _ir(f[1] as Rect2))
		node.pivot_offset = Vector2(node.size.x / 2.0, node.size.y)   # tumpuan di kaki
		_world.add_child(node)
		_friends.append({"node": node, "phase": float(f[2]), "amp": float(f[3])})

	# Anak utama + piala.
	if hero_tex != null:
		_hero = _tex_rect(hero_tex, _ir(HERO_RECT))
		_hero.pivot_offset = Vector2(_hero.size.x / 2.0, _hero.size.y)
		_world.add_child(_hero)


func _build_stats(nth: int) -> void:
	var defs := [
		["star", "Bintang", GameState.total_stars(), "/%d" % GameState.max_stars(), Vector2(24.0, 244.0), -1.0],
		["coin", "Koin Terkumpul", GameState.total_coins_earned(), "", Vector2(24.0, 298.0), -1.0],
		["check", "Jawaban Benar", GameState.accuracy_percent(), "%", Vector2(1044.0, 244.0), 1.0],
		["crown", "Petualangan Tamat", nth, " kali", Vector2(1044.0, 298.0), 1.0],
	]
	for d in defs:
		var chip := StatChip.new(str(d[0]), str(d[1]), int(d[2]), str(d[3]))
		chip.position = d[4] as Vector2
		chip.set_meta("slide", float(d[5]))
		chip.scale = Vector2.ZERO
		chip.modulate.a = 0.0
		_world.add_child(chip)
		_chips.append(chip)


func _build_buttons() -> void:
	var shine := load(SHINE_SHADER) as Shader
	_btn_again = _make_button("btn_again.png", BTN_AGAIN_RECT, 0.0, shine)
	_btn_again.pressed.connect(_on_again)
	_btn_menu = _make_button("btn_menu.png", BTN_MENU_RECT, 1.7, shine)
	_btn_menu.pressed.connect(_on_menu)


func _make_button(file: String, img_rect: Rect2, phase: float, shine: Shader) -> PopButton:
	var b := PopButton.new(shine)
	var r := _ir(img_rect)
	b.position = r.position
	b.size = r.size
	b.phase = phase
	b.texture_normal = _tex(file)   # bila null: tetap jadi area tekan di atas tombol bawaan gambar
	_world.add_child(b)
	return b


func _build_effects() -> void:
	_fx = EndingFX.new()
	_fx.full_fx = _fx_on
	_world.add_child(_fx)
	_rays.origin = Vector2(640.0, 330.0)

	var white := Color(1.0, 1.0, 0.92)
	# Banner judul (posisi layar 1280x720).
	_add_glint(Vector2(323, 125), 22.0, 3.3, 0.00, white)
	_add_glint(Vector2(958, 125), 22.0, 3.3, 0.50, white)
	_add_glint(Vector2(640, 24), 18.0, 4.0, 0.25, white)
	_add_glint(Vector2(444, 227), 14.0, 3.7, 0.30, white)
	_add_glint(Vector2(839, 227), 14.0, 3.7, 0.80, white)
	_add_glint(Vector2(520, 150), 12.0, 4.4, 0.60, white)
	_add_glint(Vector2(770, 136), 12.0, 4.1, 0.10, white)
	# Piala: ikut bergerak mengikuti lompatan anak utama.
	_add_glint(Vector2(697, 321), 20.0, 2.6, 0.00, white, true)
	_add_glint(Vector2(631, 306), 13.0, 3.1, 0.40, white, true)
	_add_glint(Vector2(760, 338), 13.0, 3.4, 0.70, white, true)
	_add_glint(Vector2(690, 277), 11.0, 2.9, 0.20, white, true)

	_fw_timer = Timer.new()
	_fw_timer.wait_time = 1.7
	_fw_timer.one_shot = false
	_fw_timer.timeout.connect(_fire_random_firework)
	add_child(_fw_timer)


func _add_glint(p: Vector2, r: float, period: float, phase: float, col: Color, follow: bool = false) -> void:
	var g := {"p": p, "r": r, "period": period, "phase": phase, "col": col}
	_fx.glints.append(g)
	if follow:
		_trophy_glints.append({"g": g, "base": p})


func _build_top_controls() -> void:
	_music_btn = UIKit.icon_button("music", Color("5db4ff"), Vector2(54.0, 54.0))
	_music_btn.position = Vector2(1140.0, 14.0)
	_music_btn.pressed.connect(_toggle_music)
	add_child(_music_btn)
	_sfx_btn = UIKit.icon_button("speaker", Color("5db4ff"), Vector2(54.0, 54.0))
	_sfx_btn.position = Vector2(1204.0, 14.0)
	_sfx_btn.pressed.connect(_toggle_sfx)
	add_child(_sfx_btn)
	_refresh_toggles()


func _build_overlays() -> void:
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.97, 0.85, 1.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	UIKit.fill(_flash)
	add_child(_flash)

	_iris = ColorRect.new()
	_iris.color = Color.WHITE
	_iris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.fill(_iris)
	_iris_mat = ShaderMaterial.new()
	_iris_mat.shader = load(IRIS_SHADER) as Shader
	_iris_mat.set_shader_parameter("radius", 0.0)
	_iris_mat.set_shader_parameter("center", Vector2(0.5, 0.55))
	_iris.material = _iris_mat
	add_child(_iris)


# ====================================================================
# Animasi masuk
# ====================================================================
func _play_intro() -> void:
	_world.scale = Vector2.ONE * _zoom
	AudioManager.play_sfx("whoosh")

	# Kamera menjauh + tirai bulat terbuka.
	var cam := create_tween().set_parallel(true)
	cam.tween_property(self, "_zoom", REST_ZOOM, 1.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	cam.tween_property(_iris_mat, "shader_parameter/radius", 1.4, 1.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var seq := create_tween()
	seq.tween_interval(0.35)
	seq.tween_callback(_intro_boom)
	seq.tween_interval(0.2)
	seq.tween_callback(_intro_cannons)
	seq.tween_interval(0.15)
	seq.tween_callback(_intro_cheer)
	seq.tween_interval(0.5)
	seq.tween_callback(_show_chips)
	seq.tween_interval(1.5)
	seq.tween_callback(_intro_done)


func _intro_boom() -> void:
	AudioManager.play_sfx("win")
	_flash.modulate.a = 0.8
	create_tween().tween_property(_flash, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _fx_on:
		create_tween().tween_property(_rays, "strength", 1.0, 1.6)


func _intro_cannons() -> void:
	AudioManager.play_sfx("pop")
	var n := 70 if _fx_on else 34
	_fx.emit_confetti(Vector2(-10.0, 700.0), n, deg_to_rad(-62.0), 0.35, 650.0, 1050.0)
	_fx.emit_confetti(Vector2(1290.0, 700.0), n, deg_to_rad(-118.0), 0.35, 650.0, 1050.0)
	_fx.emit_confetti(Vector2(640.0, -20.0), 50 if _fx_on else 20, PI / 2.0, 1.2, 80.0, 220.0)
	var echo := create_tween()
	echo.tween_interval(0.18)
	echo.tween_callback(func() -> void: AudioManager.play_sfx("pop", 1.25, -2.0))


func _intro_cheer() -> void:
	create_tween().tween_property(self, "_cheer", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	if _fx_on:
		_fire_random_firework()


func _show_chips() -> void:
	for i in _chips.size():
		var chip := _chips[i]
		var slide: float = chip.get_meta("slide")
		var target_x := chip.position.x
		var tw := create_tween()
		tw.tween_interval(0.3 * float(i))
		tw.tween_callback(func() -> void:
			AudioManager.play_sfx("coin" if i % 2 == 0 else "star", 1.0 + 0.07 * float(i), -3.0))
		tw.tween_property(chip, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(chip, "modulate:a", 1.0, 0.15)
		tw.parallel().tween_property(chip, "position:x", target_x, 0.5).from(target_x + slide * 50.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(chip.set_shown, 0.0, float(chip.value), 1.0).set_delay(0.15)


func _intro_done() -> void:
	_input_ready = true
	_iris.visible = false
	if _fx_on:
		_fx.rain = true
		_fw_timer.start()


# ====================================================================
# Per frame
# ====================================================================
func _process(delta: float) -> void:
	_t += delta

	# Kamera: bernapas pelan + sedikit mengikuti mouse.
	var breath := sin(_t * 0.7) * 0.008 if _fx_on else 0.0
	_world.scale = Vector2.ONE * (_zoom + breath)
	if _fx_on:
		var m := get_viewport().get_mouse_position() / VIEW - Vector2(0.5, 0.5)
		m = m.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
		_parallax = _parallax.lerp(-m * 10.0, minf(1.0, delta * 3.0))
		_world.position = _parallax

	# Anak utama melompat kecil (membesar dari kaki, latar di bawahnya sudah dibersihkan).
	if _hero != null:
		var k := absf(sin(_t * PI / 1.05))
		_hero.scale = Vector2(1.0 + 0.010 * k * _cheer, 1.0 + 0.030 * k * _cheer)
		for tg in _trophy_glints:
			var base: Vector2 = tg["base"]
			var dy := -(_hero_bottom - base.y) * (_hero.scale.y - 1.0)
			var dx := (base.x - _hero_cx) * (_hero.scale.x - 1.0)
			(tg["g"] as Dictionary)["p"] = base + Vector2(dx, dy)

	# Teman-teman bersorak bergantian.
	for f in _friends:
		var kk := absf(sin(_t * PI / 1.25 + float(f["phase"])))
		var amp: float = f["amp"]
		(f["node"] as TextureRect).scale = Vector2(1.0 + amp * 0.3 * kk * _cheer, 1.0 + amp * kk * _cheer)


# ====================================================================
# Efek acak
# ====================================================================
func _fire_random_firework() -> void:
	var left := randf() < 0.5
	var p := Vector2(randf_range(70.0, 230.0) if left else randf_range(1050.0, 1210.0), randf_range(80.0, 250.0))
	_fx.launch_firework(p, FIREWORK_COLORS[randi() % FIREWORK_COLORS.size()])
	AudioManager.play_sfx("pop", randf_range(0.8, 1.3), -8.0)


func _celebrate_at(p: Vector2) -> void:
	if _t - _last_click < 0.25:
		return
	_last_click = _t
	_fx.emit_confetti(p, 26, -PI / 2.0, 0.9, 260.0, 560.0)
	if _fx_on:
		_fx.launch_firework(p, FIREWORK_COLORS[randi() % FIREWORK_COLORS.size()])
	AudioManager.play_sfx("pop", randf_range(0.9, 1.3), -4.0)


# ====================================================================
# Input & tombol
# ====================================================================
func _can_act() -> bool:
	return _input_ready and not _busy and not _popup_open


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		if _can_act():
			get_viewport().set_input_as_handled()
			_on_again()
	elif event.is_action_pressed("ui_cancel"):
		if _can_act():
			get_viewport().set_input_as_handled()
			_on_menu()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _can_act():
			_celebrate_at(_world.get_local_mouse_position())


func _on_again() -> void:
	if not _can_act():
		return
	AudioManager.play_sfx("click")
	_popup_open = true
	var pop := ReplayPopup.new()
	pop.closed.connect(func() -> void:
		_popup_open = false
		if pop.accepted:
			_start_replay())
	add_child(pop)


func _start_replay() -> void:
	GameState.start_new_adventure()
	AudioManager.play_sfx("start")
	AudioManager.speak("Ayo mulai petualangan lagi!", false)
	_go(NEXT_AGAIN)


func _on_menu() -> void:
	if not _can_act():
		return
	AudioManager.play_sfx("click")
	_go(NEXT_MENU)


## Pindah scene dengan tirai bulat menutup ke arah tombol.
func _go(path: String) -> void:
	if _busy:
		return
	_busy = true
	_fw_timer.stop()
	_iris.visible = true
	_iris_mat.set_shader_parameter("center", Vector2(0.5, 0.9))
	AudioManager.play_sfx("whoosh")
	var tw := create_tween()
	tw.tween_property(_iris_mat, "shader_parameter/radius", 0.0, 0.5).from(1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(path))


func _toggle_music() -> void:
	GameState.music_on = not GameState.music_on
	GameState.save_game()
	AudioManager.apply_settings()
	AudioManager.play_sfx("toggle_on" if GameState.music_on else "toggle_off")
	_refresh_toggles()


func _toggle_sfx() -> void:
	if GameState.sfx_on:
		AudioManager.play_sfx("toggle_off")   # dibunyikan dulu sebelum efek suara dimatikan
	GameState.sfx_on = not GameState.sfx_on
	GameState.save_game()
	if GameState.sfx_on:
		AudioManager.play_sfx("toggle_on")
	_refresh_toggles()


func _refresh_toggles() -> void:
	_style_toggle(_music_btn, GameState.music_on, "music")
	_style_toggle(_sfx_btn, GameState.sfx_on, "speaker")


func _style_toggle(b: Button, on: bool, kind: String) -> void:
	var ic := b.get_meta("icon") as Icon
	ic.kind = kind if on else kind + "_off"
	UIKit.style_button(b, Color("5db4ff") if on else Color("9aa3b5"))


# ====================================================================
# Kelas bantu
# ====================================================================

## Tombol bergambar: berdenyut pelan, membesar + terang saat disorot, mengecil sedikit saat ditekan,
## dan kilau menyapu berkala. Hanya membesar (>= 0.97) agar tombol bawaan gambar di belakangnya
## tidak pernah terlihat sebagai bayangan ganda.
class PopButton extends TextureButton:
	var phase := 0.0
	var hovered := false
	var held := false
	var _hv := 0.0
	var _pr := 0.0
	var _t := 0.0
	var _mat: ShaderMaterial

	func _init(shine: Shader) -> void:
		ignore_texture_size = true
		stretch_mode = TextureButton.STRETCH_SCALE
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if shine != null:
			_mat = ShaderMaterial.new()
			_mat.shader = shine
			material = _mat

	func _ready() -> void:
		pivot_offset = size / 2.0
		mouse_entered.connect(func() -> void:
			hovered = true
			AudioManager.play_sfx("hover"))
		mouse_exited.connect(func() -> void:
			hovered = false
			held = false)
		button_down.connect(func() -> void: held = true)
		button_up.connect(func() -> void: held = false)

	func _process(delta: float) -> void:
		_t += delta
		_hv = move_toward(_hv, 1.0 if hovered else 0.0, delta * 8.0)
		_pr = move_toward(_pr, 1.0 if held else 0.0, delta * 14.0)
		var idle := 0.5 + 0.5 * sin(_t * 3.2 + phase)
		var s := 1.0 + 0.022 * idle * (1.0 - _hv) + 0.065 * _hv - 0.04 * _pr
		scale = Vector2(s, s)
		modulate = Color.WHITE.lerp(Color(1.14, 1.10, 1.0), _hv)
		if _mat != null:
			var cyc := fposmod(_t * 0.33 + phase * 0.2, 1.0)
			_mat.set_shader_parameter("progress", lerpf(-0.4, 1.4, clampf(cyc / 0.45, 0.0, 1.0)))


## Kartu statistik kecil: ikon + nama + angka yang menghitung naik.
class StatChip extends Control:
	var icon := "star"
	var label_text := ""
	var value := 0
	var suffix := ""
	var shown := 0.0
	var _sb: StyleBoxFlat

	func _init(p_icon: String, p_label: String, p_value: int, p_suffix: String) -> void:
		icon = p_icon
		label_text = p_label
		value = p_value
		suffix = p_suffix
		size = Vector2(212.0, 50.0)
		pivot_offset = size / 2.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb = StyleBoxFlat.new()
		_sb.bg_color = Color("fff3d1")
		_sb.border_color = Color("e0a030")
		_sb.set_border_width_all(3)
		_sb.set_corner_radius_all(25)
		_sb.shadow_color = Color(0.1, 0.04, 0.16, 0.35)
		_sb.shadow_size = 6
		_sb.shadow_offset = Vector2(0.0, 3.0)

	func set_shown(v: float) -> void:
		shown = v
		queue_redraw()

	func _draw() -> void:
		draw_style_box(_sb, Rect2(Vector2.ZERO, size))
		var c := Vector2(29.0, 25.0)
		match icon:
			"star":
				UIKit.draw_star(self, c, 16.0, UIKit.GOLD)
			"coin":
				draw_circle(c, 16.0, UIKit.GOLD_DARK)
				draw_circle(c, 12.5, UIKit.GOLD)
				draw_arc(c, 7.5, 0.0, TAU, 20, UIKit.GOLD_DARK, 2.0)
				draw_circle(c + Vector2(-4.0, -4.0), 3.2, Color(1, 1, 1, 0.7))
			"check":
				draw_circle(c, 16.0, Color("2fb866"))
				draw_polyline(PackedVector2Array([c + Vector2(-7.0, 0.5), c + Vector2(-2.0, 6.0), c + Vector2(8.0, -6.0)]), Color.WHITE, 3.6, true)
			"crown":
				var pts := PackedVector2Array([
					c + Vector2(-14.0, 10.0), c + Vector2(-14.0, -7.0), c + Vector2(-7.0, 1.0), c + Vector2(0.0, -11.0),
					c + Vector2(7.0, 1.0), c + Vector2(14.0, -7.0), c + Vector2(14.0, 10.0)])
				draw_colored_polygon(pts, UIKit.GOLD)
				draw_polyline(pts + PackedVector2Array([pts[0]]), UIKit.GOLD_DARK, 2.0, true)
		var font := ModalPopup.ui_font()
		draw_string(font, Vector2(56.0, 20.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, 150.0, 12, Color("9a6a2c"))
		draw_string(font, Vector2(56.0, 42.0), "%d%s" % [int(round(shown)), suffix], HORIZONTAL_ALIGNMENT_LEFT, 150.0, 22, Color("7a3d0e"))


## Konfirmasi sebelum mengulang petualangan (agar anak tidak menghapus bintang tanpa sengaja).
class ReplayPopup extends ModalPopup:
	var accepted := false

	func _init() -> void:
		popup_title = "Main Lagi?"
		popup_glyph = "trophy"
		popup_top = Color("ffcf4a")
		popup_bottom = Color("f09a10")
		card_width = 620.0

	func _build_body(body: VBoxContainer) -> void:
		var msg := lbl("Mulai petualangan dari Hutan Angka lagi?", 24)
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.custom_minimum_size = Vector2(560.0, 0.0)
		body.add_child(msg)
		var note := lbl("Bintang dan gerbang dimulai dari awal. Koin dan statistik jawabanmu tetap tersimpan.", 17, Color("5a6b8f"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(560.0, 0.0)
		body.add_child(note)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		body.add_child(row)
		var no := make_button("Nanti Dulu", Color("e8eefc"), Color("1d2b64"), Vector2(220.0, 60.0), 22)
		no.pressed.connect(close)
		row.add_child(no)
		var yes := make_button("Ya, Ayo!", Color("3ddc84"), Color.WHITE, Vector2(220.0, 60.0), 22)
		yes.pressed.connect(func() -> void:
			AudioManager.play_sfx("click")
			accepted = true
			close())
		row.add_child(yes)
