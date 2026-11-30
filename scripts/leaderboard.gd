class_name LeaderboardPopup
extends ModalPopup
## Popup Papan Skor: peringkat + progres bintang, kartu tiap wilayah, dan statistik jawaban.
## Dibuka dari menu utama tanpa pindah halaman (lihat main_menu.gd).


func _init() -> void:
	popup_title = "Papan Skor"
	popup_glyph = "trophy"
	popup_top = Color("b58cff")
	popup_bottom = Color("6c47e6")
	card_width = 800.0


func _build_body(body: VBoxContainer) -> void:
	body.add_theme_constant_override("separation", 12)
	body.add_child(_hero())
	body.add_child(_regions())
	body.add_child(_stats())


# ---------- Peringkat ----------
func _hero() -> Control:
	var stars := GameState.total_stars()
	var max_s := maxi(GameState.max_stars(), 1)

	var pc := card_panel(Color("f3edff"), 30, 22, 14)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	pc.add_child(h)

	var trophy := Art.rect("trophy", 88.0)
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(trophy)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(lbl("PERINGKATMU", 14, Color("8e7bc4")))
	v.add_child(lbl(GameState.rank_title(), 32, Color("6c47e6")))

	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = float(max_s)
	bar.value = 0.0
	bar.custom_minimum_size = Vector2(0, 16)
	bar.add_theme_stylebox_override("background", flat_box(Color("e2d8fa"), 8))
	bar.add_theme_stylebox_override("fill", flat_box(Color("a97cff"), 8, 2, Color("7e52e0")))
	v.add_child(bar)
	create_tween().tween_property(bar, "value", float(stars), 0.9).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# jumlah bintang
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(r)
	var st := Icon.new()
	st.custom_minimum_size = Vector2(58, 58)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(st)
	var cnt := lbl("%d/%d" % [stars, GameState.max_stars()], 40, Color("e08e00"))
	cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(cnt)
	return pc


# ---------- Wilayah ----------
func _regions() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	for i in GameState.regions.size():
		g.add_child(_region_card(i))
	return g


func _region_card(i: int) -> Control:
	var r: Dictionary = GameState.regions[i]
	var accent: Color = r["accent"]
	var unlocked := GameState.is_unlocked(i)
	var done := GameState.is_done(i)
	var got := GameState.stars_in_region(i)

	var pc := card_panel(accent.lightened(0.88), 26, 14, 10)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := pc.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_border_width_all(3)
	sb.border_color = accent.lightened(0.45)
	if not unlocked:
		pc.modulate = Color(1, 1, 1, 0.62)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)

	# gambar wilayah (atau gembok jika belum terbuka)
	if unlocked:
		var ic := Art.rect(str(r["icon"]), 64.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	else:
		var lk := Icon.new()
		lk.kind = "lock"
		lk.custom_minimum_size = Vector2(64, 64)
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(lk)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(lbl(str(r["name"]), 20, accent.darkened(0.4)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	v.add_child(row)
	for k in GameState.CHALLENGES_PER_REGION:
		var s := Icon.new()
		s.custom_minimum_size = Vector2(28, 28)
		s.filled = k < got
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(s)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	row.add_child(gap)

	var status := "Selesai"
	var chip_col := Color("2fc57a")
	if not unlocked:
		status = "Terkunci"
		chip_col = Color("a3adc2")
	elif not done:
		status = "Berjalan"
		chip_col = Color("3a8fe8")
	var chip := PanelContainer.new()
	var csb := flat_box(chip_col, 14)
	csb.content_margin_left = 10
	csb.content_margin_right = 10
	csb.content_margin_top = 1
	csb.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", csb)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(lbl(status, 13, Color.WHITE))
	row.add_child(chip)
	return pc


# ---------- Statistik ----------
func _stats() -> Control:
	var total := GameState.total_correct + GameState.total_wrong
	var acc := 0 if total == 0 else roundi(100.0 * float(GameState.total_correct) / float(total))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_stat(str(GameState.total_correct), "Jawaban benar", Color("2fc57a")))
	row.add_child(_stat(str(GameState.total_wrong), "Jawaban salah", Color("f0555a")))
	row.add_child(_stat("%d%%" % acc, "Ketepatan", Color("3a8fe8")))
	row.add_child(_stat(str(GameState.total_coins_earned()), "Koin terkumpul", Color("e08e00")))
	return row


func _stat(value: String, caption: String, color: Color) -> Control:
	var pc := card_panel(color.lightened(0.86), 22, 8, 10)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	pc.add_child(v)
	var a := lbl(value, 30, color.darkened(0.12))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := lbl(caption, 14, Color("6b7691"))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	return pc
