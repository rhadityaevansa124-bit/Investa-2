class_name SettingsPopup
extends ModalPopup
## Popup Pengaturan: musik, efek suara, suara pemandu, animasi latar, volume, dan hapus progres.
## Dibuka dari menu utama tanpa pindah halaman (lihat main_menu.gd).

const RESET_COLORS := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]

var _music_sw: ToggleSwitch
var _sfx_sw: ToggleSwitch
var _voice_sw: ToggleSwitch
var _fx_sw: ToggleSwitch
var _voice_sub: Label
var _slider: PillSlider
var _vol_label: Label
var _reset_btn: Button
var _confirm_reset := false
var _confirm_timer: Timer


func _init() -> void:
	popup_title = "Pengaturan"
	popup_glyph = "gear"
	popup_top = Color("62b8ff")
	popup_bottom = Color("2f6fe4")
	card_width = 640.0


func _build_body(body: VBoxContainer) -> void:
	body.add_theme_constant_override("separation", 10)

	_music_sw = ToggleSwitch.new()
	body.add_child(_row("music", Color("ff9f1c"), "Musik", "Lagu latar petualangan", _music_sw))
	_music_sw.switched.connect(func(_v: bool) -> void:
		GameState.music_on = _music_sw.on
		AudioManager.play_sfx("toggle_on" if GameState.music_on else "toggle_off")
		_apply())

	_sfx_sw = ToggleSwitch.new()
	body.add_child(_row("speaker", Color("3aa6ff"), "Efek Suara", "Bunyi klik, koin, dan jawaban", _sfx_sw))
	_sfx_sw.switched.connect(func(_v: bool) -> void:
		if GameState.sfx_on:
			AudioManager.play_sfx("toggle_off")  # dibunyikan dulu sebelum dimatikan
		GameState.sfx_on = _sfx_sw.on
		if GameState.sfx_on:
			AudioManager.play_sfx("toggle_on")
		_apply())

	_voice_sw = ToggleSwitch.new()
	var voice_row := _row("speaker", Color("a66bff"), "Suara Pemandu", "Teman membacakan petunjuk", _voice_sw)
	_voice_sub = voice_row.get_meta("sub") as Label
	body.add_child(voice_row)
	_voice_sw.switched.connect(func(_v: bool) -> void:
		GameState.voice_on = _voice_sw.on
		AudioManager.play_sfx("toggle_on" if GameState.voice_on else "toggle_off")
		_apply()
		if GameState.voice_on:
			AudioManager.speak("Halo! Ayo kita berpetualang bersama!")
		else:
			AudioManager.stop_speech())

	_fx_sw = ToggleSwitch.new()
	body.add_child(_row("star", Color("2fc57a"), "Animasi Latar", "Matikan jika perangkat terasa berat", _fx_sw))
	_fx_sw.switched.connect(func(_v: bool) -> void:
		GameState.fx_on = _fx_sw.on
		AudioManager.play_sfx("toggle_on" if GameState.fx_on else "toggle_off")
		_apply())

	# volume
	_slider = PillSlider.new()
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.value_changed.connect(_on_volume)
	_vol_label = lbl("", 22, Color("1d2b64"))
	_vol_label.custom_minimum_size = Vector2(64, 0)
	_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.add_child(_volume_row())

	# tombol bawah
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(foot)
	_reset_btn = make_button("Hapus Progres", Color("ffe9ec"), Color("d6364b"), Vector2(250, 56), 21)
	_reset_btn.pressed.connect(_on_reset)
	foot.add_child(_reset_btn)
	var done := make_button("Selesai", Color("3aa6ff"), Color.WHITE, Vector2(250, 56), 24)
	done.pressed.connect(func() -> void:
		AudioManager.play_sfx("back")
		close())
	foot.add_child(done)

	_confirm_timer = Timer.new()
	_confirm_timer.one_shot = true
	_confirm_timer.wait_time = 3.0
	_confirm_timer.timeout.connect(_end_confirm)
	add_child(_confirm_timer)

	_apply(false)


## Satu baris pengaturan: lencana ikon berwarna, judul + keterangan, kontrol di kanan.
func _row(icon_kind: String, color: Color, title: String, sub: String, control: Control) -> PanelContainer:
	var pc := card_panel(Color("f1f5fc"), 26, 14, 9)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	pc.add_child(h)
	h.add_child(_badge(icon_kind, color))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(lbl(title, 22, Color("1d2b64")))
	var s := lbl(sub, 14, Color("7a87a6"))
	v.add_child(s)
	pc.set_meta("sub", s)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(control)
	return pc


func _volume_row() -> PanelContainer:
	var pc := card_panel(Color("f1f5fc"), 26, 14, 9)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	pc.add_child(h)
	h.add_child(_badge("speaker", Color("ff6b8b")))
	var t := lbl("Volume", 22, Color("1d2b64"))
	t.custom_minimum_size = Vector2(100, 0)
	h.add_child(t)
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_slider)
	h.add_child(_vol_label)
	return pc


func _badge(kind: String, color: Color) -> PanelContainer:
	var b := PanelContainer.new()
	var sb := flat_box(color, 18, 4, color.darkened(0.25))
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	b.add_theme_stylebox_override("panel", sb)
	b.custom_minimum_size = Vector2(56, 56)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Icon.new()
	ic.kind = kind
	ic.custom_minimum_size = Vector2(32, 32)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	return b


func _on_volume(v: float) -> void:
	GameState.volume = clampf(v, 0.0, 1.0)
	_apply()
	AudioManager.play_sfx("tick", 0.7 + GameState.volume * 0.7)  # makin keras, nadanya makin tinggi


## Samakan tampilan dengan GameState. `save = false` dipakai saat popup baru dibuka (tanpa animasi).
func _apply(save: bool = true) -> void:
	if save:
		GameState.save_game()
	AudioManager.apply_settings()
	_music_sw.set_state(GameState.music_on, save)
	_sfx_sw.set_state(GameState.sfx_on, save)
	_fx_sw.set_state(GameState.fx_on, save)
	if AudioManager.has_voice():
		_voice_sw.enabled = true
		_voice_sw.set_state(GameState.voice_on, save)
		_voice_sub.text = "Teman membacakan petunjuk"
	else:
		# suara bahasa Indonesia belum terpasang di perangkat
		_voice_sw.enabled = false
		_voice_sw.set_state(false, false)
		_voice_sub.text = "Belum tersedia di perangkat ini"
	_slider.value = GameState.volume
	_vol_label.text = "%d%%" % roundi(GameState.volume * 100.0)


func _on_reset() -> void:
	AudioManager.play_sfx("click")
	if not _confirm_reset:
		_confirm_reset = true
		_reset_btn.text = "Yakin? Tekan lagi"
		set_button_colors(_reset_btn, Color("ff6b7d"))
		for c in RESET_COLORS:
			_reset_btn.add_theme_color_override(c, Color.WHITE)
		_confirm_timer.start()
	else:
		_confirm_timer.stop()
		GameState.reset_progress()
		_end_confirm()
		_reset_btn.text = "Progres dihapus"


func _end_confirm() -> void:
	_confirm_reset = false
	if _reset_btn.text != "Progres dihapus":
		_reset_btn.text = "Hapus Progres"
	set_button_colors(_reset_btn, Color("ffe9ec"))
	for c in RESET_COLORS:
		_reset_btn.add_theme_color_override(c, Color("d6364b"))
