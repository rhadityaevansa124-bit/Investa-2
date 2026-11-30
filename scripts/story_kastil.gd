extends "res://scripts/story_mission.gd"
## Kastil Pembagian: PESTA ROTI PENJAGA (pembagian).
##  1. Koki Kastil menjelaskan: penjaga di 3 pos lapar. Roti harus dibagi SAMA RATA.
##  2. Di tiap pos, pemain menekan BAGI: muncul puzzle "Bagi Roti" (share_panel.gd) - menaruh roti
##     ke piring sampai semua sama banyak (6:2, 8:4, 12:3).
##  3. Setelah ketiga pos kenyang, penjaga membuka GERBANG MENARA (+5 koin, petunjuk kristal).
## Gerbang menara menghalangi jalan ke teman terakhir dan gerbang wilayah sampai misi selesai.

const ShareScript := preload("res://scripts/share_panel.gd")

const FLAT_ZONES := [[4650.0, 230.0, 30.0]]
const GIVER_X := 1200.0
const GATE_X := 4650.0
const POSTS := [2150.0, 3150.0, 4350.0]
const ROUNDS := [[6, 2], [8, 4], [12, 3]]   # [roti, penjaga]
const REWARD := 5

var share = null     # share_panel.gd
var _cur_post := -1
var _gate := 0.0     # 0 = tertutup, 1 = terbuka


func _rid() -> String:
	return "kastil"

func _ridx() -> int:
	return 3

func _block_x() -> float:
	return GATE_X

func _block_hint() -> String:
	return "Gerbang Menara tertutup! Beri makan penjaga di 3 pos dulu."

func _intro_title() -> String:
	return "Koki Kastil"

func _intro_pages() -> Array:
	return [
		"Selamat datang di Kastil Pembagian! Kristal kastil ini juga kehilangan kekuatannya.",
		"Para penjaga kelaparan dan gerbang menara tertutup. Temui Koki Kastil untuk membantu mereka.",
	]

func _fed() -> Array:
	return st.get("fed", [])

func _quest() -> bool:
	return bool(st.get("quest", false))

func _extra_busy() -> bool:
	return share != null and share.visible

func _hud_text() -> String:
	return "Penjaga kenyang: %d / %d" % [_fed().size(), POSTS.size()] if _quest() else ""


func _setup(layer: CanvasLayer) -> void:
	share = ShareScript.new()
	layer.add_child(share)
	share.completed.connect(_on_shared)
	_gate = 1.0 if is_done() else 0.0


func _tick(delta: float) -> void:
	_gate = move_toward(_gate, 1.0 if is_done() else 0.0, delta * 0.8)


func _spots() -> Array:
	var a: Array = []
	a.append({"x": GIVER_X, "range": 90.0, "button": "BICARA", "prompt": "Tekan E untuk bicara dengan Koki Kastil", "call": _talk_koki})
	if _quest() and not is_done():
		for i in POSTS.size():
			if not _fed().has(i):
				a.append({"x": float(POSTS[i]), "range": 110.0, "button": "BAGI", "prompt": "Tekan E untuk membagi roti untuk penjaga", "call": _open_post.bind(i)})
	return a


func _talk_koki() -> void:
	AudioManager.play_sfx("talk")
	if is_done():
		dialog.say("Koki Kastil", ["Semua penjaga kenyang dan gerbang menara sudah terbuka. Kamu jago membagi!"])
		return
	if not _quest():
		st["quest"] = true
		_save()
		_update_hud()
		dialog.say("Koki Kastil", [
			"Halo! Aku Koki Kastil. Para penjaga di 3 pos kelaparan, dan mereka tidak mau membuka gerbang menara sebelum kenyang!",
			"Rotinya harus dibagi SAMA RATA. Itulah pembagian: 12 roti dibagi 3 penjaga, tiap orang dapat berapa?",
			"Pergilah ke pos penjaga di sepanjang jalan, tekan BAGI, lalu taruh roti ke piring sampai jumlahnya sama!",
		])
		return
	var k := _fed().size()
	dialog.say("Koki Kastil", ["Sudah %d dari %d pos kenyang. Ayo ke pos berikutnya di sepanjang jalan, bagi roti sama rata ya!" % [k, POSTS.size()]])


func _open_post(i: int) -> void:
	_cur_post = i
	AudioManager.play_sfx("talk")
	var r: Array = ROUNDS[i]
	dialog.say("Penjaga", ["Perutku keroncongan! Kami ada %d penjaga di pos ini." % int(r[1]), "Tolong bagi %d roti sama rata untuk kami ya!" % int(r[0])])
	await dialog.finished
	share.open(int(r[0]), int(r[1]))


func _on_shared(total: int, plates: int) -> void:
	if _cur_post < 0:
		return
	var f: Array = _fed()
	if not f.has(_cur_post):
		f.append(_cur_post)
	st["fed"] = f
	_save()
	_update_hud()
	_pop(float(POSTS[_cur_post]), _ty(float(POSTS[_cur_post])) - 60.0)
	AudioManager.play_sfx("star")
	_cur_post = -1
	if f.size() >= POSTS.size():
		finish(REWARD, "Penjaga", [
			"Kenyang! Terima kasih! Kami akan membuka Gerbang Menara untukmu. Kamu mendapat %d koin." % REWARD,
			"Lihat, ada serpihan kristal berwarna ungu di bawah gerbang. Ada sesuatu yang membuat kristal kehilangan kekuatannya...",
			"Sekarang kamu bisa lewat. Bantu teman-teman yang lain ya!",
		])
	else:
		dialog.say("Penjaga", ["Enak sekali! %d : %d = %d roti untuk tiap penjaga. Terima kasih!" % [total, plates, total / plates]])


# ---------- Gambar ----------
func _draw_scene() -> void:
	var done := is_done()
	var px := _px()
	_draw_gate()
	# Koki (topi koki putih)
	_person("boy_idle", GIVER_X, 170.0, Color(1.0, 0.92, 0.8))
	var hy := _ty(GIVER_X) - 168.0
	draw_rect(Rect2(GIVER_X - 24.0, hy - 22.0, 48.0, 24.0), Color.WHITE)
	for dx in [-20.0, 0.0, 20.0]:
		draw_circle(Vector2(GIVER_X + dx, hy - 26.0), 16.0, Color.WHITE)
	draw_rect(Rect2(GIVER_X - 24.0, hy - 6.0, 48.0, 4.0), Color("cfd8dc"))
	if absf(px - GIVER_X) < 140.0:
		_ring(GIVER_X)
	if not _quest() and not done:
		_bang(GIVER_X, 205.0)
	# pos penjaga
	for i in POSTS.size():
		var x := float(POSTS[i])
		var n := int(ROUNDS[i][1])
		var fed := _fed().has(i) or done
		for k in n:
			var gx := x + (float(k) - (n - 1) * 0.5) * 62.0
			_person("boy_idle", gx, 125.0, Color(0.72, 0.78, 0.95))
			var ty := _ty(gx) - 123.0   # helm penjaga
			draw_circle(Vector2(gx, ty + 4.0), 26.0, Color("90a4ae"))
			draw_rect(Rect2(gx - 28.0, ty + 4.0, 56.0, 7.0), Color("78909c"))
		if not fed:
			_bang(x, 140.0, "?", Color("fb8c00"))
			if _quest() and absf(px - x) < 110.0:
				_ring(x, 90.0)
		else:
			draw_string(ThemeDB.fallback_font, Vector2(x - 26.0, _ty(x) - 190.0), "OK", HORIZONTAL_ALIGNMENT_CENTER, 52, 34, Color("2e9e5b"))


func _draw_gate() -> void:
	var gy := _ty(GATE_X)
	var stone := Color("9a97c4")
	var dark := Color("4a4568")
	for dx in [-56.0, 56.0]:
		draw_rect(Rect2(GATE_X + dx - 20.0, gy - 230.0, 40.0, 236.0), stone)
		draw_rect(Rect2(GATE_X + dx - 20.0, gy - 230.0, 40.0, 236.0), dark, false, 3.0)
		for k in 4:
			draw_rect(Rect2(GATE_X + dx - 20.0 + (k % 2) * 20.0, gy - 230.0 - 12.0, 20.0, 14.0), stone)
	draw_rect(Rect2(GATE_X - 76.0, gy - 246.0, 152.0, 28.0), stone)
	draw_rect(Rect2(GATE_X - 76.0, gy - 246.0, 152.0, 28.0), dark, false, 3.0)
	# jeruji gerbang naik saat terbuka
	var top := gy - 218.0 - _gate * 200.0
	var y0 := maxf(top, gy - 218.0)
	var hh := minf(top + 218.0, gy) - y0
	if hh > 6.0:
		for k in 5:
			draw_rect(Rect2(GATE_X - 44.0 + k * 22.0, y0, 8.0, hh), Color("607d8b"))
		draw_rect(Rect2(GATE_X - 48.0, y0, 96.0, 8.0), Color("607d8b"))
		if top + 110.0 > gy - 218.0:
			draw_rect(Rect2(GATE_X - 48.0, top + 110.0, 96.0, 8.0), Color("607d8b"))
