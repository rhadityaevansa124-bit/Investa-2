extends "res://scripts/story_mission.gd"
## Pulau Perkalian: BERBURU HARTA KARUN (perkalian).
##  1. Kapten Layar memberi peta: ada 3 peti harta karun terkubur di pasir (tanda X merah).
##  2. Pemain berdiri di tanda X lalu tekan GALI. Peti muncul; gembok dibuka dengan soal perkalian
##     "kantong x permata". Tiap peti memberi 1 kunci kerang + permata.
##  3. Tiga kunci terkumpul -> buka PINTU KARANG di ujung pantai (+5 koin, petunjuk kristal).
## Pintu karang menghalangi jalan ke teman terakhir dan gerbang sampai misi selesai.

const FLAT_ZONES := [[4300.0, 200.0, 30.0]]
const GIVER_X := 520.0
const DOOR_X := 4300.0
const CHEST_X := [1200.0, 2200.0, 3150.0]
const RECIPES := [[2, 5], [3, 4], [4, 3]]   # [kantong, permata per kantong]
const REWARD := 5

var _dig_t := 0.0
var _digging := false   # sedang menggali / menjawab soal peti
var _dig_x := 0.0
var _door := 0.0   # 0 = tertutup, 1 = terbuka (animasi)


func _rid() -> String:
	return "pulau"

func _ridx() -> int:
	return 2

func _block_x() -> float:
	return DOOR_X

func _block_hint() -> String:
	return "Pintu Karang terkunci! Cari 3 kunci kerang dari peti harta karun."

func _intro_title() -> String:
	return "Kapten Layar"

func _intro_pages() -> Array:
	return [
		"Ahoy! Selamat datang di Pulau Perkalian. Kristal pulau ini juga kehilangan cahayanya!",
		"Temui Kapten Layar di dekat pantai. Katanya ia menyimpan peta harta karun.",
	]

func _opened() -> Array:
	return st.get("opened", [])

func _quest() -> bool:
	return bool(st.get("quest", false))

func _extra_busy() -> bool:
	return _digging

func _hud_text() -> String:
	if not _quest():
		return ""
	return "Kunci kerang: %d / %d   Permata: %d" % [_opened().size(), CHEST_X.size(), int(st.get("gems", 0))]


func _setup(_layer: CanvasLayer) -> void:
	_door = 1.0 if is_done() else 0.0


func _tick(delta: float) -> void:
	_door = move_toward(_door, 1.0 if is_done() else 0.0, delta * 0.9)
	if _dig_t > 0.0:
		_dig_t = maxf(0.0, _dig_t - delta)


func _spots() -> Array:
	var a: Array = []
	a.append({"x": GIVER_X, "range": 90.0, "button": "BICARA", "prompt": "Tekan E untuk bicara dengan Kapten Layar", "call": _talk_kapten})
	if _quest() and not is_done():
		for i in CHEST_X.size():
			if not _opened().has(i):
				a.append({"x": float(CHEST_X[i]), "range": 55.0, "button": "GALI", "prompt": "Tekan E untuk menggali di tanda X", "call": _dig.bind(i)})
		a.append({"x": DOOR_X - 45.0, "range": 80.0, "button": "BUKA", "prompt": "Tekan E untuk membuka Pintu Karang", "call": _door_try})
	return a


func _talk_kapten() -> void:
	AudioManager.play_sfx("talk")
	if is_done():
		dialog.say("Kapten Layar", ["Harta karunnya sudah ditemukan! Kamu pelaut yang hebat berhitung."])
		return
	if not _quest():
		st["quest"] = true
		_save()
		_update_hud()
		dialog.say("Kapten Layar", [
			"Ahoy! Aku Kapten Layar. Ini peta harta karun bajak laut yang terkubur di pantai!",
			"Cari tanda X merah di pasir, berdiri di atasnya, lalu tekan GALI.",
			"Gembok peti dibuka dengan perkalian: jumlah kantong x permata tiap kantong. Setiap peti menyimpan 1 kunci kerang.",
			"Dengan 3 kunci kerang, kamu bisa membuka Pintu Karang di ujung pantai!",
		])
		return
	var k := _opened().size()
	if k >= CHEST_X.size():
		dialog.say("Kapten Layar", ["Tiga kunci kerang sudah ada! Pergi ke Pintu Karang di ujung pantai."])
	else:
		dialog.say("Kapten Layar", ["Sudah %d peti terbuka. Cari tanda X merah di pasir, masih ada %d peti lagi!" % [k, CHEST_X.size() - k]])


func _dig(i: int) -> void:
	if _opened().has(i):
		return
	_digging = true
	_dig_x = float(CHEST_X[i])
	_dig_t = 1.0
	AudioManager.play_sfx("step", 0.6, -2.0)
	await get_tree().create_timer(1.0).timeout
	_pop(_dig_x, _ty(_dig_x) - 20.0)
	AudioManager.play_sfx("star")
	var r: Array = RECIPES[i]
	var kantong := int(r[0])
	var permata := int(r[1])
	_ask_number("Peti Harta", "Peti ditemukan! Gemboknya meminta jawaban:\nAda %d kantong, tiap kantong berisi %d permata.\nSemuanya berapa permata?  %d x %d = ?" % [kantong, permata, kantong, permata],
		kantong * permata, "Benar! %d x %d = %d permata. Kamu mendapat 1 kunci kerang!" % [kantong, permata, kantong * permata])
	await dialog.finished
	_digging = false
	var o: Array = _opened()
	o.append(i)
	st["opened"] = o
	st["gems"] = int(st.get("gems", 0)) + kantong * permata
	_save()
	_update_hud()
	AudioManager.play_sfx("coin")
	if o.size() >= CHEST_X.size():
		_say_toast("Tiga kunci kerang terkumpul! Pergi ke Pintu Karang.")
	else:
		_say_toast("Kunci kerang %d / %d" % [o.size(), CHEST_X.size()])


func _door_try() -> void:
	AudioManager.play_sfx("talk")
	var k := _opened().size()
	if k < CHEST_X.size():
		dialog.say("Pintu Karang", ["Pintu terkunci rapat. Butuh %d kunci kerang, kamu baru punya %d. Gali peti harta karun dulu!" % [CHEST_X.size(), k]])
		return
	dialog.say("Pintu Karang", ["Tiga kunci kerang dimasukkan ke lubang kunci... klik, klik, klik!"])
	await dialog.finished
	finish(REWARD, "Kapten Layar", [
		"Pintu Karang terbuka! Kamu mendapat %d koin dan %d permata untuk dipamerkan." % [REWARD, int(st.get("gems", 0))],
		"Lihat, ada serpihan kristal berwarna ungu di balik pintu. Ada sesuatu yang membuat kristal kehilangan kekuatannya...",
		"Sekarang kamu bisa lewat. Bantu teman-teman yang lain ya!",
	])


# ---------- Gambar ----------
func _draw_scene() -> void:
	var done := is_done()
	var px := _px()
	_draw_door()
	# Kapten
	_person("explorer", GIVER_X, 175.0, Color(0.78, 0.9, 1.0))
	var hy := _ty(GIVER_X) - 178.0   # topi kapten
	draw_rect(Rect2(GIVER_X - 30.0, hy - 6.0, 60.0, 14.0), Color("1565c0"))
	draw_circle(Vector2(GIVER_X, hy - 6.0), 24.0, Color("1565c0"))
	draw_circle(Vector2(GIVER_X, hy - 10.0), 6.0, Color("ffd54f"))
	if absf(px - GIVER_X) < 140.0:
		_ring(GIVER_X)
	if not _quest() and not done:
		_bang(GIVER_X, 195.0)
	# tanda X & peti
	if _quest():
		for i in CHEST_X.size():
			var x := float(CHEST_X[i])
			var y := _ty(x)
			if _opened().has(i):
				draw_set_transform(Vector2(x, y + 4.0), 0.0, Vector2(1.0, 0.3))
				draw_circle(Vector2.ZERO, 40.0, Color(0.25, 0.17, 0.1, 0.8))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				Art.draw_fit(self, "chest_small", Vector2(x, y + 2.0), 70.0, Color(1, 1, 1, 0.55))
				continue
			if _dig_t > 0.0 and absf(_dig_x - x) < 1.0:
				var shake := sin(_t * 60.0) * 4.0 * _dig_t
				for k in 6:
					var a := _t * 8.0 + k * 1.05
					draw_circle(Vector2(x + cos(a) * 26.0 * (1.0 - _dig_t * 0.4), y - 8.0 - absf(sin(a * 1.3)) * 40.0), 5.0, Color("e8c98a"))
				Art.draw_fit(self, "chest_small", Vector2(x + shake, y + 18.0 - (1.0 - _dig_t) * 18.0), 70.0)
				continue
			var xc := Color("e53935")
			draw_line(Vector2(x - 20.0, y - 4.0), Vector2(x + 20.0, y + 4.0), xc, 9.0, true)
			draw_line(Vector2(x - 20.0, y + 4.0), Vector2(x + 20.0, y - 4.0), xc, 9.0, true)
			if absf(px - x) < 55.0:
				_ring(x, 48.0)


func _draw_door() -> void:
	var gy := _ty(DOOR_X)
	var stone := Color("8d99ae")
	var dark := Color("4a5568")
	# tiang batu karang
	for dx in [-48.0, 48.0]:
		draw_rect(Rect2(DOOR_X + dx - 14.0, gy - 190.0, 28.0, 196.0), stone)
		draw_rect(Rect2(DOOR_X + dx - 14.0, gy - 190.0, 28.0, 196.0), dark, false, 3.0)
	draw_rect(Rect2(DOOR_X - 66.0, gy - 206.0, 132.0, 26.0), stone)
	draw_rect(Rect2(DOOR_X - 66.0, gy - 206.0, 132.0, 26.0), dark, false, 3.0)
	# daun pintu naik saat terbuka
	var top := gy - 180.0 - _door * 170.0
	var y0 := maxf(top, gy - 180.0)
	var hh := minf(top + 180.0, gy) - y0
	if hh > 6.0:
		draw_rect(Rect2(DOOR_X - 34.0, y0, 68.0, hh), Color("a0aec0"))
		draw_rect(Rect2(DOOR_X - 34.0, y0, 68.0, hh), dark, false, 3.0)
		if top + 90.0 > gy - 180.0:
			draw_circle(Vector2(DOOR_X, top + 90.0), 14.0, Color("ffb7c5"))   # kerang gembok
			draw_circle(Vector2(DOOR_X, top + 90.0), 6.0, Color("ff7aa2"))
