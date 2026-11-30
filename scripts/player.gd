class_name Player
extends Node2D
## Karakter utama dengan animasi berbasis frame dari sprite sheet (anim_boy / anim_girl / anim_explorer):
## idle (berkedip), jalan, lari, loncat (naik - puncak - turun - mendarat), belok, tersandung, bersorak.
## Karakter Joni juga punya gerakan melambai (saat lama diam) dan interaksi.
## Jika atlas belum terimpor, otomatis memakai gambar lama (_draw_legacy).

const HEIGHT := 175.0
# Pembagian sprite lama (hanya untuk cadangan _draw_legacy), piksel pada gambar 183x320
const SRC_W := 183.0
const SRC_H := 320.0
const HIP_Y := 258.0
const SPLIT_X := 102.0
const HIP_L := 78.0
const HIP_R := 128.0

const AnimData := preload("res://scripts/anim_data.gd")
const CharArt := preload("res://scripts/character_art.gd")  # karakter & aksesoris Toko

# ---- Fisika (sama seperti sebelumnya) ----
var speed := 330.0              # kecepatan jalan
var min_x := 60.0
var max_x := 2340.0
var terrain: Callable           # x -> y permukaan tanah (diisi oleh region.gd)
var blockers: Array = []        # Rect2 rintangan; position.y = sisi atas rintangan
var vy := 0.0
var on_ground := true
const HALF_W := 24.0            # setengah lebar badan untuk tabrakan samping
const GRAVITY := 2300.0
const JUMP_V := 800.0           # tinggi lompat maks. sekitar 139 px
var frozen := false
var touch_left := false
var touch_right := false
var facing := 1.0
var moving := false
var _move_velocity := 0.0       # kecepatan horizontal aktual agar mulai/berhenti tidak mendadak

# ---- Pengaturan gerak ----
const RUN_AFTER := 0.5          # detik berjalan terus sebelum otomatis berlari
const RUN_MULT := 1.3           # kecepatan lari = speed x ini
const MOVE_ACCEL := 1500.0      # percepatan saat mulai bergerak
const MOVE_BRAKE := 2100.0      # perlambatan saat berhenti / berbalik arah
const MOVE_EPSILON := 8.0       # ambang berhenti agar animasi tidak bergetar
const WALK_FPS := 9.5           # siklus 5 frame jalan (sekitar 1,9 siklus/detik)
const RUN_CYCLES := 3.0         # siklus lari per detik
const IDLE_DUR := [1.0, 0.3, 0.16, 0.34]  # lama tiap frame idle (frame 3 = berkedip)
const TURN_TIME := 0.17
const LAND_TIME := 0.16
const WAVE_AFTER := 7.0         # diam selama ini -> Joni melambai
const JUMP_BUFFER := 0.12
const COYOTE := 0.08

# ---- Status animasi ----
var _anim := "idle"
var _idx := 0
var _flip := 1.0
var _clock := 0.0               # jam untuk idle/rayakan/aksi
var _cyc := 0.0                 # fase siklus langkah
var _move_t := 0.0
var _idle_time := 0.0
var _turn_t := 0.0
var _turn_from := 1.0
var _land_t := 0.0
var _jump_t := 0.0
var _cel_t := 0.0
var _hurt_t := -1.0
var _kb := 0.0
var _act_anim := ""
var _act_t := 0.0
var _jump_buf := 0.0
var _coyote := 0.0
var _hit_block := false
var _was_blocked := false      # frame sebelumnya menahan rintangan (agar tersandung hanya saat benturan pertama)
var _last_step := -1
var _squash := Vector2.ONE
var _dust: Array = []
var _walk_t := 0.0              # dipakai cadangan & ayunan aksesoris
var _idle_t := 0.0
var _hop := 0.0
var _blend := 0.0


func celebrate() -> void:
	_cel_t = 1.4
	_clock = 0.0
	_hurt_t = -1.0


## Tersandung (terpeleset) sebentar; dipanggil otomatis saat berlari menabrak rintangan.
func hurt() -> void:
	if _hurt_t >= 0.0 or not on_ground:
		return
	_hurt_t = 0.0
	_kb = -facing * 190.0
	_cel_t = 0.0
	AudioManager.play_sfx("wrong", 1.2, -9.0)
	_puff(3, 26.0)


## Gerakan interaksi (hanya Joni punya sprite khusus). Dipanggil saat mengajak bicara.
func interact() -> void:
	if _act_t <= 0.0 and _frames("interact").size() > 0:
		_act_anim = "interact"
		_act_t = 0.42
		_clock = 0.0
		_idle_time = 0.0


## Loncat (Spasi atau tombol LONCAT). Ada sedikit kelonggaran waktu agar terasa responsif.
func jump() -> void:
	if frozen:
		return
	_jump_buf = JUMP_BUFFER


## Permukaan tertinggi di posisi x: tanah, atau puncak rintangan jika berada di atasnya.
func _surface(x: float) -> float:
	var y := position.y
	if terrain.is_valid():
		y = float(terrain.call(x))
	for r in blockers:
		var rr: Rect2 = r
		if x > rr.position.x - HALF_W and x < rr.end.x + HALF_W:
			y = minf(y, rr.position.y)
	return y


## Gerak horizontal; rintangan menahan pemain jika kaki berada di bawah puncaknya.
func _move_x(dx: float) -> float:
	var nx := clampf(position.x + dx, min_x, max_x)
	for r in blockers:
		var rr: Rect2 = r
		if position.y <= rr.position.y + 4.0:
			continue
		var l := rr.position.x - HALF_W
		var rt := rr.end.x + HALF_W
		if position.x <= l and nx > l:
			nx = l
			_hit_block = true
		elif position.x >= rt and nx < rt:
			nx = rt
			_hit_block = true
	return nx


func _update_vertical(delta: float) -> void:
	var sy := _surface(position.x)
	if on_ground:
		if sy > position.y + 10.0:
			on_ground = false  # berjalan melewati tepi rintangan -> jatuh
			vy = 0.0
		else:
			position.y = sy
			return
	vy += GRAVITY * delta
	position.y += vy * delta
	sy = _surface(position.x)
	if vy >= 0.0 and position.y >= sy:
		position.y = sy
		var fall := vy
		vy = 0.0
		on_ground = true
		_on_land(fall)


func _on_land(fall: float) -> void:
	_jump_t = 0.0
	if fall > 380.0:
		_land_t = LAND_TIME
		_squash = Vector2(1.13, 0.84)
		_puff(3, 30.0)
		AudioManager.play_sfx("step", 0.7, -3.0)  # bunyi mendarat


func _frames(anim: String) -> Array:
	var ch: Dictionary = AnimData.CHARS.get(GameState.shop_skin, {})
	if ch.is_empty():
		return []
	return ch["anims"].get(anim, [])


func _puff(n: int, spread: float) -> void:
	for i in n:
		_dust.append({"x": position.x + randf_range(-spread, spread), "y": position.y - 2.0,
			"vx": randf_range(-40.0, 40.0), "t": 0.0, "life": randf_range(0.32, 0.5)})


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var locked := _hurt_t >= 0.0
	var input := 0.0
	if not frozen and not locked:
		input = Input.get_axis("move_left", "move_right")
		if touch_left:
			input -= 1.0
		if touch_right:
			input += 1.0
		input = clampf(input, -1.0, 1.0)
	moving = absf(input) > 0.01
	var idle_ok := not moving and absf(_move_velocity) <= MOVE_EPSILON and on_ground and not frozen

	# --- arah hadap & belok ---
	if moving:
		var nf := 1.0 if input > 0.0 else -1.0
		if nf != facing:
			if on_ground and not locked:
				_turn_t = TURN_TIME
				_turn_from = facing
			facing = nf
			_move_t = 0.0
		_move_t += delta
		_cel_t = 0.0
		_act_t = 0.0
	else:
		_move_t = 0.0
	var running := moving and _move_t > RUN_AFTER
	var target_speed := speed * (RUN_MULT if running else 1.0) * input
	var same_direction := signf(target_speed) == signf(_move_velocity)
	var rate := MOVE_ACCEL if absf(target_speed) > absf(_move_velocity) and same_direction else MOVE_BRAKE
	if absf(target_speed) < 0.01:
		rate = MOVE_BRAKE
	_move_velocity = move_toward(_move_velocity, target_speed, rate * delta)
	if absf(_move_velocity) < MOVE_EPSILON and not moving:
		_move_velocity = 0.0

	# --- gerak horizontal dengan akselerasi/perlambatan halus ---
	var dx := _move_velocity * delta
	if locked:
		dx = _kb * delta
		_kb = move_toward(_kb, 0.0, 700.0 * delta)
	_hit_block = false
	var blocked := false
	if absf(dx) > 0.0:
		var want := position.x + dx
		position.x = _move_x(dx)
		blocked = absf(position.x - want) > 0.01
		if blocked:
			_move_velocity = 0.0
	# menabrak rintangan saat berlari -> tersandung; saat berjalan -> berhenti (diam)
	if blocked and _hit_block and running and on_ground and not locked and not _was_blocked:
		hurt()
	_was_blocked = blocked and _hit_block
	var walking := absf(_move_velocity) > MOVE_EPSILON and not (blocked and _hit_block) and not locked

	# --- lompat (dengan buffer & coyote) ---
	if on_ground:
		_coyote = COYOTE
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if _jump_buf > 0.0:
		_jump_buf -= delta
		if (on_ground or _coyote > 0.0) and not frozen and not locked:
			vy = -JUMP_V
			on_ground = false
			_coyote = 0.0
			_jump_buf = 0.0
			_jump_t = 0.0
			_land_t = 0.0
			_cel_t = 0.0
			_squash = Vector2(0.88, 1.14)
			_puff(2, 18.0)
			AudioManager.play_sfx("whoosh", randf_range(1.1, 1.3), -6.0)
	_update_vertical(delta)
	if not on_ground:
		_jump_t += delta
		walking = false

	# --- timer ---
	_turn_t = maxf(0.0, _turn_t - delta)
	_land_t = maxf(0.0, _land_t - delta)
	_cel_t = maxf(0.0, _cel_t - delta)
	_act_t = maxf(0.0, _act_t - delta)
	if walking:
		_land_t = minf(_land_t, 0.05)  # langsung lanjut berjalan setelah mendarat
	_clock += delta
	if idle_ok and _cel_t <= 0.0 and _act_t <= 0.0 and _hurt_t < 0.0:
		_idle_time += delta
		if _idle_time > WAVE_AFTER and _frames("wave").size() > 0:
			_act_anim = "wave"
			_act_t = 0.75
			_clock = 0.0
			_idle_time = 0.0
	else:
		_idle_time = 0.0
	if _hurt_t >= 0.0:
		_hurt_t += delta
	# untuk ayunan aksesoris & cadangan
	_blend = move_toward(_blend, 1.0 if walking else 0.0, delta * (7.0 if walking else 5.5))
	var speed_ratio := clampf(absf(_move_velocity) / maxf(speed * RUN_MULT, 1.0), 0.0, 1.0)
	_walk_t += delta * lerpf(7.5, 13.5, speed_ratio) * (1.0 if walking else 0.0)
	_idle_t += delta * 2.5

	# --- pilih animasi ---
	_flip = facing
	_select_animation(walking, running, delta)
	# kembalikan bentuk badan (squash) perlahan; saat di udara sedikit memanjang
	var target := Vector2.ONE
	if not on_ground:
		var st := clampf(absf(vy) / 9000.0, 0.0, 0.08)
		target = Vector2(1.0 - st, 1.0 + st)
	_squash = _squash.lerp(target, clampf(delta * 14.0, 0.0, 1.0))
	# debu
	for d in _dust:
		d["t"] += delta
		d["x"] += float(d["vx"]) * delta
	_dust = _dust.filter(func(d): return float(d["t"]) < float(d["life"]))
	queue_redraw()


func _select_animation(walking: bool, running: bool, delta: float) -> void:
	# 1) tersandung + bangun
	if _hurt_t >= 0.0:
		var hf := _frames("hurt")
		var n := hf.size()
		var up := _frames("climb")
		var t_stand: Array = [0.10, 0.14, 0.16] if n <= 3 else [0.10, 0.12, 0.16, 0.14]
		var acc := 0.0
		for i in n:
			acc += float(t_stand[i])
			if _hurt_t < acc:
				_anim = "hurt"
				_idx = i
				return
		# bangun: Joni memakai "climb", lainnya memutar balik frame tersandung
		var tt := _hurt_t - acc
		if up.size() > 0:
			var per := 0.06
			var ui := int(tt / per)
			if ui < up.size():
				_anim = "climb"
				_idx = ui
				return
		else:
			var per2 := 0.08
			var ri := int(tt / per2)
			if ri < n - 1:
				_anim = "hurt"
				_idx = n - 2 - ri
				return
		_hurt_t = -1.0
	# 2) di udara
	if not on_ground:
		var jn := _frames("jump").size()
		_anim = "jump"
		if _jump_t < 0.05:
			_idx = 0
		elif vy < -260.0:
			_idx = 1
		elif vy < 140.0:
			_idx = mini(2, jn - 1)
		else:
			_idx = mini(3, jn - 2) if jn >= 5 else mini(2, jn - 1)
		return
	# 3) mendarat
	if _land_t > 0.0:
		_anim = "jump"
		_idx = _frames("jump").size() - 1
		return
	# 4) belok (lewat posisi menghadap depan)
	if _turn_t > 0.0:
		_anim = "turn"
		var turn_frames := _frames("turn").size()
		var p := clampf(1.0 - _turn_t / TURN_TIME, 0.0, 0.999)
		# Gunakan seluruh frame putaran; arah sprite baru dibalik di tengah gerakan.
		_idx = mini(int(p * turn_frames), turn_frames - 1)
		_flip = _turn_from if p < 0.5 else facing
		return
	# 5) bersorak
	if _cel_t > 0.0:
		_anim = "celebrate"
		var cn := _frames("celebrate").size()
		if cn <= 2:
			_idx = int(_clock / 0.16) % maxi(cn, 1)
		else:
			var ci := int(_clock / 0.12)
			_idx = ci if ci < cn - 2 else (cn - 2) + (ci - (cn - 2)) % 2
		return
	# 6) interaksi / melambai
	if _act_t > 0.0 and _act_anim != "":
		var af := _frames(_act_anim)
		if af.size() > 0:
			_anim = _act_anim
			var total := 0.42 if _act_anim == "interact" else 0.75
			_idx = mini(int((1.0 - _act_t / total) * af.size()), af.size() - 1)
			return
	# 7) berjalan / berlari
	if walking:
		var rn := _frames("run").size()
		if running and rn > 0:
			_anim = "run"
			var run_ratio := clampf(absf(_move_velocity) / maxf(speed * RUN_MULT, 1.0), 0.0, 1.0)
			_cyc += delta * lerpf(1.8, RUN_CYCLES, run_ratio) * rn
			_idx = int(_cyc) % rn
			var si := _idx == 0 or _idx == int(ceil(rn / 2.0))
			if si and _last_step != _idx:
				AudioManager.play_sfx("step", randf_range(0.95, 1.2), -5.0)
				if randf() < 0.5:
					_puff(1, 10.0)
			_last_step = _idx
		else:
			var wn := _frames("walk").size()
			_anim = "walk"
			var walk_ratio := clampf(absf(_move_velocity) / maxf(speed, 1.0), 0.0, 1.0)
			_cyc += delta * WALK_FPS * lerpf(0.72, 1.0, walk_ratio)
			_idx = int(_cyc) % maxi(wn, 1)
			var si2 := _idx == 0 or _idx == int(ceil(wn / 2.0))
			if si2 and _last_step != _idx:
				AudioManager.play_sfx("step", randf_range(0.85, 1.15), -4.0)
			_last_step = _idx
		return
	# 8) diam: bernapas & berkedip
	_anim = "idle"
	_last_step = -1
	var total_d := 0.0
	for d in IDLE_DUR:
		total_d += float(d)
	var tcl := fposmod(_clock, total_d)
	var acc2 := 0.0
	_idx = 0
	for i in IDLE_DUR.size():
		acc2 += float(IDLE_DUR[i])
		if tcl < acc2:
			_idx = i
			break


func _draw() -> void:
	var skin := GameState.shop_skin
	var ch: Dictionary = AnimData.CHARS.get(skin, {})
	var tex: Texture2D = Art.tex(str(ch["tex"])) if not ch.is_empty() else null
	var frames := _frames(_anim)
	if tex == null or frames.is_empty():
		_draw_legacy(skin)
		return
	var fr: Dictionary = frames[clampi(_idx, 0, frames.size() - 1)]
	var k: float = ch["k"]
	var ka: float = ch["ka"]
	var old_h: float = ch["old_h"]
	# gerak naik saat bersorak
	var hop := 0.0
	if _cel_t > 0.0:
		hop = absf(sin(_clock * 7.5)) * 22.0 * clampf(_cel_t / 0.4, 0.0, 1.0)

	# Bayangan di tanah (mengecil saat melompat)
	var gap := maxf(0.0, _surface(position.x) - position.y)
	var sh := clampf(1.0 - (hop + gap) / 220.0, 0.35, 1.0)
	draw_set_transform(Vector2(0.0, gap), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 50.0 * sh, Color(0, 0, 0, 0.14))
	draw_circle(Vector2.ZERO, 38.0 * sh, Color(0, 0, 0, 0.18))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Debu langkah / mendarat
	for d in _dust:
		var u: float = float(d["t"]) / float(d["life"])
		var pp := Vector2(float(d["x"]) - position.x, float(d["y"]) - position.y - u * 14.0)
		draw_circle(pp, 5.0 + u * 9.0, Color(0.96, 0.93, 0.85, 0.55 * (1.0 - u)))

	# Aksesoris Toko mengikuti titik kepala/leher/dada pada frame yang sedang tampil
	var eq: Dictionary = GameState.shop_equipped
	var bt := Time.get_ticks_msec() / 1000.0
	var sway := -18.0 * _blend + sin(_walk_t * 0.9) * 8.0 * _blend
	var f := k / ka
	var meta := {
		"w": 0.0, "h": old_h,
		"eye": (fr["eye"] as Vector2) * f + Vector2(0.0, old_h),
		"gap": float(fr["gap"]) * f,
		"head_top": (fr["ht"] as Vector2) * f + Vector2(0.0, old_h),
		"head_w": float(CharArt.SKINS[skin]["head_w"]),
		"neck": (fr["neck"] as Vector2) * f + Vector2(0.0, old_h),
		"chest": (fr["chest"] as Vector2) * f + Vector2(0.0, old_h),
		"face": fr["face"], "acc": fr["acc"],
	}
	var org := Vector2(0.0, -hop)
	if not eq.is_empty():
		draw_set_transform(org, 0.0, Vector2(_flip * _squash.x * ka, _squash.y * ka))
		CharArt.draw_acc(self, skin, eq, old_h, bt, sway, "back", meta)
	# Gambar karakter (titik pijak = tengah-bawah kaki)
	var r: Rect2 = fr["r"]
	draw_set_transform(org, 0.0, Vector2(_flip * _squash.x * k, _squash.y * k))
	draw_texture_rect_region(tex, Rect2(fr["o"], r.size), r)
	if not eq.is_empty():
		draw_set_transform(org, 0.0, Vector2(_flip * _squash.x * ka, _squash.y * ka))
		CharArt.draw_acc(self, skin, eq, old_h, bt, sway, "front", meta)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ======================= Cadangan: gambar lama (bila atlas belum terimpor) =======================
func _draw_legacy(skin: String) -> void:
	if skin != "boy" and CharArt.SKINS.has(skin):
		_draw_static_skin(skin)
		return
	var t := Art.tex("boy_idle")
	if t == null:
		return
	var k := HEIGHT / SRC_H  # skala piksel sprite -> layar
	var hop_off := 0.0
	if _hop > 0.0:
		hop_off = sin((1.0 - _hop) * PI) * 46.0

	# Bayangan di tanah (mengecil saat melompat)
	var gap := maxf(0.0, _surface(position.x) - position.y)  # jarak ke tanah saat melompat
	var sh := clampf(1.0 - (hop_off + gap) / 220.0, 0.35, 1.0)
	draw_set_transform(Vector2(0.0, gap), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 50.0 * sh, Color(0, 0, 0, 0.14))
	draw_circle(Vector2.ZERO, 38.0 * sh, Color(0, 0, 0, 0.18))

	# Siklus langkah: dua kaki berlawanan fase
	var s := sin(_walk_t)
	var c := cos(_walk_t)
	var body_bob := absf(c) * 5.0 * _blend
	var breathe := sin(_idle_t) * 1.2 * (1.0 - _blend)
	var lean := 0.05 * _blend  # badan sedikit condong ke depan

	# Titik asal gambar: tengah-bawah sprite, dibalik sesuai arah hadap
	var origin := Vector2(0, -hop_off)
	var w := SRC_W * k
	var half := w / 2.0
	# Aksesoris Toko: jubah di belakang badan (aksesoris lain digambar setelah badan)
	var eq: Dictionary = GameState.shop_equipped
	var bt := Time.get_ticks_msec() / 1000.0
	var sway := -18.0 * _blend + sin(_walk_t * 0.9) * 8.0 * _blend
	if eq.has("back"):
		var hs0 := origin + Vector2(0, (HIP_Y - SRC_H) * k - body_bob - breathe)
		draw_set_transform(hs0, lean * facing, Vector2(facing * k, k))
		CharArt.draw_acc(self, "boy", eq, HIP_Y, bt, sway, "back")
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# --- Kaki (digambar dulu, di belakang badan) ---
	_draw_leg(t, k, origin, 0, HIP_L, s, c)       # kaki kiri
	_draw_leg(t, k, origin, 1, HIP_R, -s, -c)     # kaki kanan

	# --- Badan (kepala, tubuh, tas, tangan) ---
	# Titik putar badan = pinggul di tengah sprite
	var hip_screen := origin + Vector2(0, (HIP_Y - SRC_H) * k - body_bob - breathe)
	draw_set_transform(hip_screen, lean * facing, Vector2(facing, 1.0))
	var body_h := HIP_Y + 4.0  # sedikit tumpang tindih dengan kaki agar tak ada celah
	draw_texture_rect_region(
		t,
		Rect2(-half, -HIP_Y * k, w, body_h * k),
		Rect2(0, 0, SRC_W, body_h),
	)
	if not eq.is_empty():
		draw_set_transform(hip_screen, lean * facing, Vector2(facing * k, k))
		CharArt.draw_acc(self, "boy", eq, HIP_Y, bt, sway, "front")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Karakter lain dari Toko (sprite utuh): bergerak dengan memantul dan miring saat berjalan.
func _draw_static_skin(skin: String) -> void:
	var m: Dictionary = CharArt.SKINS[skin]
	var tx := Art.tex(str(m["tex"]))
	if tx == null:
		return
	var sw: float = m["w"]
	var piv: float = m["h"]
	var k: float = float(m["draw_h"]) / piv
	var hop_off := 0.0
	if _hop > 0.0:
		hop_off = sin((1.0 - _hop) * PI) * 46.0
	var gap := maxf(0.0, _surface(position.x) - position.y)
	var sh := clampf(1.0 - (hop_off + gap) / 220.0, 0.35, 1.0)
	draw_set_transform(Vector2(0.0, gap), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 50.0 * sh, Color(0, 0, 0, 0.14))
	draw_circle(Vector2.ZERO, 38.0 * sh, Color(0, 0, 0, 0.18))
	var bob := absf(cos(_walk_t)) * 7.0 * _blend + sin(_idle_t) * 1.2 * (1.0 - _blend)
	var tilt := sin(_walk_t) * 0.06 * _blend * facing
	var sway := -18.0 * _blend + sin(_walk_t * 0.9) * 8.0 * _blend
	var bt := Time.get_ticks_msec() / 1000.0
	var eq: Dictionary = GameState.shop_equipped
	draw_set_transform(Vector2(0.0, -hop_off - bob), tilt, Vector2(facing * k, k))
	CharArt.draw_acc(self, skin, eq, piv, bt, sway, "back")
	draw_texture_rect(tx, Rect2(-sw * 0.5, -piv, sw, piv), false)
	CharArt.draw_acc(self, skin, eq, piv, bt, sway, "front")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Gambar satu kaki. `swing` = ayunan depan/belakang (-1..1), `lift` = angkat kaki.
func _draw_leg(t: Texture2D, k: float, origin: Vector2, side: int, hip_x: float, swing: float, lift: float) -> void:
	var src_x := 0.0 if side == 0 else SPLIT_X
	var src_w := SPLIT_X if side == 0 else SRC_W - SPLIT_X
	var leg_h := SRC_H - HIP_Y + 2.0
	# Titik putar (pinggul) dalam koordinat layar
	var pivot := origin + Vector2((hip_x - SRC_W / 2.0) * k * facing, (HIP_Y - SRC_H) * k)
	var ang := swing * 0.55 * _blend * facing
	var raise := maxf(0.0, lift) * 9.0 * _blend
	var fwd := swing * 7.0 * _blend * facing
	draw_set_transform(pivot + Vector2(fwd, -raise), ang, Vector2(facing, 1.0))
	draw_texture_rect_region(
		t,
		Rect2((src_x - hip_x) * k, -2.0 * k, src_w * k, leg_h * k),
		Rect2(src_x, HIP_Y - 2.0, src_w, leg_h),
	)
