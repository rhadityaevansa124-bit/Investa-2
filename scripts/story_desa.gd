extends "res://scripts/story_mission.gd"
## Desa Pengurangan: CARI ANAK AYAM (pengurangan).
##  1. Bu Tani (dekat awal) bercerita: 9 anak ayam kabur dan bersembunyi di semak-semak.
##  2. Pemain menjelajah, mendekati semak yang ada anak ayamnya, lalu tekan TANGKAP. Tiap ketemu muncul "sisa - 1 = sisa baru".
##  3. Bicara dengan Bu Tani kapan saja untuk soal "9 - ditemukan = ?".
##  4. Semua ketemu -> antar ke kandang di ujung jalan: jawab soal pengurangan, pagar kandang terbuka (+5 koin, petunjuk kristal).
## Pagar kandang menghalangi jalan ke teman terakhir dan gerbang sampai misi selesai.

const FLAT_ZONES := [[4340.0, 220.0, 30.0]]
const GIVER_X := 340.0
const GATE_X := 4300.0
const HUT_X := 4450.0
const TOTAL := 9
const CHICK_X := [560.0, 1130.0, 1320.0, 2090.0, 2290.0, 3110.0, 3230.0, 3600.0, 4150.0]
const REWARD := 5
const CATCH_RANGE := 60.0


func _rid() -> String:
	return "desa"

func _ridx() -> int:
	return 1

func _block_x() -> float:
	return GATE_X

func _block_hint() -> String:
	return "Pagar kandang terkunci! Temukan semua anak ayam dulu."

func _intro_title() -> String:
	return "Bu Tani"

func _intro_pages() -> Array:
	return [
		"Selamat datang di Desa Pengurangan! Kristal desa ini juga kehilangan kekuatannya.",
		"Ada yang bisa membantu? Anak-anak ayamku kabur dan bersembunyi! Temui Bu Tani di dekat gerbang desa ya.",
	]

func _found() -> Array:
	return st.get("found", [])

func _left() -> int:
	return TOTAL - _found().size()

func _quest() -> bool:
	return bool(st.get("quest", false))

func _hud_text() -> String:
	return "Anak ayam: %d / %d" % [_found().size(), TOTAL] if _quest() else ""


func _spots() -> Array:
	var a: Array = []
	a.append({"x": GIVER_X, "range": 90.0, "button": "BICARA", "prompt": "Tekan E untuk bicara dengan Bu Tani", "call": _talk_tani})
	if _quest() and not is_done():
		for i in CHICK_X.size():
			if not _found().has(i):
				a.append({"x": float(CHICK_X[i]), "range": CATCH_RANGE, "button": "TANGKAP", "prompt": "Tekan E untuk menangkap anak ayam", "call": _catch.bind(i)})
		a.append({"x": GATE_X - 40.0, "range": 80.0, "button": "MASUKKAN", "prompt": "Tekan E untuk memasukkan anak ayam ke kandang", "call": _coop})
	return a


func _talk_tani() -> void:
	AudioManager.play_sfx("talk")
	if is_done():
		dialog.say("Bu Tani", ["Terima kasih! Semua anak ayamku sudah pulang ke kandang. Kamu pandai berhitung!"])
		return
	if not _quest():
		st["quest"] = true
		_save()
		_update_hud()
		dialog.say("Bu Tani", [
			"Halo! Aku Bu Tani. Ada %d anak ayamku yang kabur dan bersembunyi di semak-semak!" % TOTAL,
			"Jelajahi desa. Dekati semak yang bergoyang, lalu tekan TANGKAP. Tiap ketemu, jumlah yang tersisa berkurang satu!",
			"Kalau semuanya sudah ketemu, antarkan ke kandang di ujung jalan ya.",
		])
		return
	var k := _found().size()
	if k == 0:
		dialog.say("Bu Tani", ["Belum ada yang ketemu? Cari di semak-semak sepanjang jalan desa ya!"])
	elif k >= TOTAL:
		dialog.say("Bu Tani", ["Semuanya sudah ketemu! Ayo antar ke kandang di ujung jalan."])
	else:
		_ask_number("Bu Tani", "Ada %d anak ayam yang kabur. Kamu sudah menemukan %d.\nMasih ada berapa yang bersembunyi?\n%d - %d = ?" % [TOTAL, k, TOTAL, k], TOTAL - k,
			"Benar! %d - %d = %d. Cari %d ekor lagi ya!" % [TOTAL, k, TOTAL - k, TOTAL - k])


func _catch(i: int) -> void:
	var f: Array = _found()
	if f.has(i):
		return
	var before := _left()
	f.append(i)
	st["found"] = f
	_save()
	AudioManager.play_sfx("coin", randf_range(1.1, 1.3))
	_pop(float(CHICK_X[i]), _ty(float(CHICK_X[i])) - 30.0)
	_say_toast("Ketemu! %d - 1 = %d ekor lagi" % [before, before - 1] if before > 1 else "Semua anak ayam sudah ketemu! Antar ke kandang.")
	_update_hud()


func _coop() -> void:
	AudioManager.play_sfx("talk")
	if _left() > 0:
		dialog.say("Kandang", ["Anak ayamnya belum lengkap. Masih ada %d yang bersembunyi!" % _left()])
		return
	_ask_number("Bu Tani", "Ada %d anak ayam. Kandang kiri sudah diisi 4 ekor.\nBerapa ekor yang masuk ke kandang kanan?\n%d - 4 = ?" % [TOTAL, TOTAL], TOTAL - 4,
		"Benar! %d - 4 = %d. Semua anak ayam sudah di kandang!" % [TOTAL, TOTAL - 4])
	await dialog.finished
	finish(REWARD, "Bu Tani", [
		"Hebat! Pagar kandang terbuka dan kamu mendapat %d koin." % REWARD,
		"Lihat, ada serpihan kristal berwarna ungu di bawah kandang. Ada sesuatu yang membuat kristal kehilangan kekuatannya...",
		"Sekarang kamu bisa lewat. Bantu teman-teman yang lain ya!",
	])


# ---------- Gambar ----------
func _draw_scene() -> void:
	var done := is_done()
	var px := _px()
	# kandang & pagar
	var gy := _ty(GATE_X)
	Art.draw_fit(self, "hut", Vector2(HUT_X, _ty(HUT_X)), 175.0)
	_draw_gate(gy, done)
	if done:
		for i in TOTAL:
			var cx := HUT_X - 90.0 + (i % 5) * 46.0 + (i / 5) * 20.0
			_chick(Vector2(cx, _ty(cx) - (i / 5) * 6.0), 1.0, 1.0 if i % 2 == 0 else -1.0, absf(sin(_t * 4.0 + i)) * -4.0)
	# Bu Tani
	_person("girl", GIVER_X, 170.0, Color(1.0, 0.88, 0.92))
	if absf(px - GIVER_X) < 140.0:
		_ring(GIVER_X)
	if not _quest() and not done:
		_bang(GIVER_X, 170.0)
	# semak + anak ayam yang mengintip
	if _quest() and not done:
		for i in CHICK_X.size():
			if _found().has(i):
				continue
			var x := float(CHICK_X[i])
			var y := _ty(x)
			var wob := sin(_t * 5.0 + i) * 3.0
			_chick(Vector2(x + wob, y - 24.0), 0.8, 1.0 if i % 2 == 0 else -1.0)
			for c in [[-26.0, 0.0, 22.0], [0.0, -8.0, 28.0], [26.0, 0.0, 22.0]]:
				draw_circle(Vector2(x + float(c[0]) + wob * 0.6, y - 16.0 + float(c[1])), float(c[2]), Color("3f9a3a"))
				draw_circle(Vector2(x + float(c[0]) + wob * 0.6 - 5.0, y - 22.0 + float(c[1])), float(c[2]) * 0.55, Color("5cc24f"))
			if absf(px - x) < CATCH_RANGE:
				_ring(x, 52.0)


func _draw_gate(gy: float, open: bool) -> void:
	var wood := Color("b5793d")
	var dark := Color("6b4423")
	for dx in [-34.0, 34.0]:
		draw_rect(Rect2(GATE_X + dx - 7.0, gy - 110.0, 14.0, 116.0), wood)
		draw_rect(Rect2(GATE_X + dx - 7.0, gy - 110.0, 14.0, 116.0), dark, false, 2.0)
	if open:
		for k in 2:
			draw_set_transform(Vector2(GATE_X + (-34.0 if k == 0 else 34.0), gy - 70.0), (-1.25 if k == 0 else 1.25), Vector2.ONE)
			draw_rect(Rect2(0.0 if k == 1 else -44.0, -6.0, 44.0, 12.0), wood)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		for ry in [-92.0, -50.0, -14.0]:
			draw_rect(Rect2(GATE_X - 40.0, gy + ry, 80.0, 14.0), wood)
			draw_rect(Rect2(GATE_X - 40.0, gy + ry, 80.0, 14.0), dark, false, 2.0)
		draw_line(Vector2(GATE_X - 40.0, gy - 85.0), Vector2(GATE_X - 90.0, gy - 85.0), Color("e53935"), 5.0)
