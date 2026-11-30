extends Node
## Autoload: musik latar dan efek suara dibuat secara prosedural (tanpa file audio).
##
## Efek suara (panggil: AudioManager.play_sfx("nama")):
##   click, hover, tick, back, open, close, whoosh, start, toggle_on, toggle_off,
##   talk, coin, correct, wrong, star, win, pop, catch, drop, step
## Musik: tema petualangan 12 birama (D mixolydian/mayor, 132 BPM): fanfare terompet, bass berlari,
## drum berbaris + gulungan, pad megah, dan arpeggio lonceng di bagian tengah.
## Dibuat di thread terpisah agar game tidak tersendat.
## Suara pemandu: speak("kalimat") memakai suara bahasa Indonesia bawaan perangkat (DisplayServer.tts).

const POOL_SIZE := 8
const MUSIC_BPM := 132.0
const MUSIC_SR := 16000

## Saklar pengaman suara pemandu (TTS). Dimatikan (false) secara bawaan karena TTS bawaan Godot
## dapat menutup game tanpa pesan error di sebagian perangkat. Ubah ke true untuk mencoba,
## lalu lihat log "[TTS] ..." di panel Output untuk mengetahui langkah mana yang bermasalah.
const ENABLE_VOICE := false

# Jeda minimal antar pemutaran (ms) agar suara tidak menumpuk/berisik
const MIN_GAP := {"hover": 70, "step": 120, "tick": 40, "catch": 30, "pop": 30}

var _music := AudioStreamPlayer.new()
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _streams := {}
var _pending := {}  # diisi oleh thread, dipindah ke _streams setelah selesai
var _last := {}
var _thread: Thread
var _voice_id := ""
var _voice_checked := false
var _speech_until := 0.0
var _duck_db := 0.0
var _duck_tw: Tween
var _said := {}
var _vo := AudioStreamPlayer.new()  # pemutar rekaman suara pemandu (file mp3/ogg)


## Penyintesis kecil: menumpuk "suara" (nada/noise) ke dalam satu buffer lalu diubah jadi WAV.
class Synth extends RefCounted:
	var sr := 22050
	var buf := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()

	func _init(seconds: float, rate: int = 22050) -> void:
		sr = rate
		buf.resize(int(seconds * sr))
		rng.seed = 4242

	## Tambahkan isi Synth lain ke buffer ini mulai detik `at` (sample rate harus sama).
	func mix(other: Synth, at: float, gain: float = 1.0) -> void:
		var off := int(at * sr)
		for i in other.buf.size():
			var idx := off + i
			if idx >= buf.size():
				break
			buf[idx] += other.buf[i] * gain

	## wave: 0 sinus, 1 segitiga, 2 kotak lembut, 4 lonceng,
	##       3 noise, 5 noise lembut (f0/f1 = koefisien low-pass 0..1), 6 noise tajam (hi-hat)
	func voice(start: float, dur: float, f0: float, f1: float, wave: int, vol: float, atk: float = 0.004, curve: float = 2.0) -> void:
		var i0 := int(start * sr)
		var n := int(dur * sr)
		var atk_n := maxf(1.0, atk * float(sr))
		var phase := 0.0
		var prev := 0.0
		for i in n:
			var idx := i0 + i
			if idx >= buf.size():
				break
			var k := float(i) / float(n)
			phase += TAU * lerpf(f0, f1, k) / float(sr)
			var env := minf(1.0, float(i) / atk_n) * pow(1.0 - k, curve)
			var s := 0.0
			match wave:
				0:
					s = sin(phase)
				1:
					var x := phase / TAU
					s = 2.0 * absf(2.0 * (x - floorf(x + 0.5))) - 1.0
				2:
					s = (sin(phase) + sin(phase * 3.0) / 3.0 + sin(phase * 5.0) / 5.0) * 0.8
				4:
					s = sin(phase) + 0.4 * sin(phase * 2.0) + 0.18 * sin(phase * 3.0)
				3:
					s = rng.randf() * 2.0 - 1.0
				5:
					var nz := rng.randf() * 2.0 - 1.0
					prev += (nz - prev) * lerpf(f0, f1, k)
					s = prev * 2.0
				6:
					var nz2 := rng.randf() * 2.0 - 1.0
					s = nz2 - prev
					prev = nz2
			buf[idx] += s * env * vol

	func to_wav(gain: float = 1.0, loop: bool = false, normalize: bool = false) -> AudioStreamWAV:
		var peak := 0.0001
		for i in buf.size():
			peak = maxf(peak, absf(buf[i]))
		var sc := gain * (0.92 / peak if normalize else minf(1.0, 0.92 / peak))
		var data := PackedByteArray()
		data.resize(buf.size() * 2)
		for i in buf.size():
			data.encode_s16(i * 2, int(clampf(buf[i] * sc, -1.0, 1.0) * 32767.0))
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = sr
		w.stereo = false
		w.data = data
		if loop:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = buf.size()
		return w


func _ready() -> void:
	add_child(_music)
	add_child(_vo)
	_vo.finished.connect(func(): _set_duck(false))
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	apply_settings()
	# Efek suara + musik dibuat di thread lain (prioritas rendah) agar layar tidak membeku,
	# lalu otomatis dipakai begitu selesai.
	if OS.has_feature("web"):
		# Export Web (tanpa thread): susun suara di frame berikutnya. Layar bisa diam 2-5 detik sekali saja.
		_audio_thread.call_deferred()
	else:
		_thread = Thread.new()
		_thread.start(_audio_thread, Thread.PRIORITY_LOW)


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


# ================= Efek suara =================
func _build_sfx() -> void:
	var s: Synth

	# Klik tombol: "pop" lembut
	s = Synth.new(0.12)
	s.voice(0.0, 0.08, 1100.0, 650.0, 0, 0.7, 0.002, 2.2)
	s.voice(0.0, 0.03, 0.6, 0.6, 5, 0.18, 0.001, 2.0)
	_pending["click"] = s.to_wav(0.8)

	# Hover: "tik" halus
	s = Synth.new(0.06)
	s.voice(0.0, 0.045, 1500.0, 1900.0, 1, 0.35, 0.002, 1.6)
	_pending["hover"] = s.to_wav(0.35)

	# Tick: penyesuaian volume, pilih item
	s = Synth.new(0.08)
	s.voice(0.0, 0.06, 880.0, 880.0, 4, 0.5, 0.002, 2.0)
	_pending["tick"] = s.to_wav(0.6)

	# Kembali: dua nada turun
	s = Synth.new(0.3)
	s.voice(0.0, 0.1, 784.0, 660.0, 1, 0.6, 0.004, 1.6)
	s.voice(0.08, 0.14, 587.0, 440.0, 1, 0.6, 0.004, 1.8)
	_pending["back"] = s.to_wav(0.8)

	# Buka panel: sapuan naik + kilau
	s = Synth.new(0.4)
	s.voice(0.0, 0.2, 380.0, 900.0, 2, 0.35, 0.01, 1.4)
	s.voice(0.0, 0.18, 0.1, 0.5, 5, 0.12, 0.03, 1.5)
	s.voice(0.12, 0.2, 1320.0, 1320.0, 4, 0.3, 0.004, 2.2)
	_pending["open"] = s.to_wav(0.8)

	# Tutup / keluar: sapuan turun
	s = Synth.new(0.35)
	s.voice(0.0, 0.2, 900.0, 330.0, 2, 0.35, 0.006, 1.6)
	s.voice(0.0, 0.2, 0.5, 0.1, 5, 0.1, 0.01, 1.6)
	_pending["close"] = s.to_wav(0.8)

	# Whoosh: pindah layar
	s = Synth.new(0.5)
	s.voice(0.0, 0.42, 0.06, 0.5, 5, 0.55, 0.12, 1.2)
	s.voice(0.0, 0.4, 300.0, 1300.0, 0, 0.12, 0.1, 1.4)
	_pending["whoosh"] = s.to_wav(0.8)

	# Mulai: arpeggio ceria naik + whoosh
	s = Synth.new(0.9)
	var arp := [523.25, 659.25, 783.99, 1046.5, 1318.5]
	for i in arp.size():
		s.voice(i * 0.07, 0.22, float(arp[i]), float(arp[i]), 4, 0.35, 0.003, 2.0)
	s.voice(0.05, 0.5, 0.08, 0.45, 5, 0.25, 0.15, 1.3)
	s.voice(0.35, 0.5, 1568.0, 1568.0, 0, 0.15, 0.004, 2.5)
	_pending["start"] = s.to_wav(0.85)

	# Saklar nyala / mati
	s = Synth.new(0.25)
	s.voice(0.0, 0.08, 660.0, 660.0, 4, 0.5, 0.003, 2.0)
	s.voice(0.07, 0.14, 990.0, 990.0, 4, 0.5, 0.003, 2.0)
	_pending["toggle_on"] = s.to_wav(0.7)
	s = Synth.new(0.25)
	s.voice(0.0, 0.08, 990.0, 990.0, 4, 0.5, 0.003, 2.0)
	s.voice(0.07, 0.14, 560.0, 560.0, 4, 0.5, 0.003, 2.0)
	_pending["toggle_off"] = s.to_wav(0.7)

	# Menyapa teman (NPC): kicau dua nada
	s = Synth.new(0.3)
	s.voice(0.0, 0.08, 660.0, 760.0, 1, 0.55, 0.004, 1.5)
	s.voice(0.09, 0.14, 880.0, 1040.0, 1, 0.55, 0.004, 1.8)
	_pending["talk"] = s.to_wav(0.8)

	# Koin: "ting-ting" klasik
	s = Synth.new(0.45)
	s.voice(0.0, 0.07, 988.0, 988.0, 2, 0.4, 0.002, 1.5)
	s.voice(0.065, 0.35, 1319.0, 1319.0, 2, 0.4, 0.002, 2.4)
	s.voice(0.065, 0.3, 2638.0, 2638.0, 0, 0.1, 0.002, 2.5)
	_pending["coin"] = s.to_wav(0.8)

	# Benar: tiga nada naik ceria + kilau
	s = Synth.new(0.7)
	s.voice(0.0, 0.12, 659.25, 659.25, 4, 0.45, 0.003, 1.8)
	s.voice(0.09, 0.12, 783.99, 783.99, 4, 0.45, 0.003, 1.8)
	s.voice(0.18, 0.4, 1046.5, 1046.5, 4, 0.5, 0.003, 2.2)
	s.voice(0.18, 0.4, 1318.5, 1318.5, 0, 0.18, 0.003, 2.5)
	_pending["correct"] = s.to_wav(0.85)

	# Salah: "uh-oh" yang ramah (tidak menakutkan untuk anak)
	s = Synth.new(0.5)
	s.voice(0.0, 0.14, 392.0, 370.0, 1, 0.6, 0.006, 1.4)
	s.voice(0.14, 0.26, 311.0, 262.0, 1, 0.6, 0.006, 1.6)
	_pending["wrong"] = s.to_wav(0.8)

	# Bintang: kilau menaik
	s = Synth.new(0.8)
	var sp := [1046.5, 1318.5, 1568.0, 2093.0]
	for i in sp.size():
		s.voice(i * 0.075, 0.3, float(sp[i]), float(sp[i]), 4, 0.35, 0.002, 2.2)
	s.voice(0.3, 0.45, 3136.0, 3136.0, 0, 0.1, 0.002, 2.5)
	_pending["star"] = s.to_wav(0.85)

	# Menang: fanfare pendek
	s = Synth.new(1.5)
	var fan := [523.25, 659.25, 783.99, 1046.5]
	for i in fan.size():
		s.voice(i * 0.12, 0.2, float(fan[i]), float(fan[i]), 2, 0.4, 0.004, 1.5)
	for f in [1046.5, 1318.5, 1568.0]:
		s.voice(0.5, 0.9, float(f), float(f), 2, 0.28, 0.01, 1.3)
		s.voice(0.5, 0.9, float(f) * 2.0, float(f) * 2.0, 0, 0.06, 0.01, 1.6)
	s.voice(0.5, 0.9, 261.6, 261.6, 1, 0.4, 0.01, 1.2)
	s.voice(0.5, 0.35, 0.3, 0.9, 6, 0.12, 0.01, 1.0)
	_pending["win"] = s.to_wav(0.9)

	# Balon pecah: letupan
	s = Synth.new(0.2)
	s.voice(0.0, 0.1, 0.9, 0.3, 5, 0.9, 0.001, 2.5)
	s.voice(0.0, 0.08, 700.0, 180.0, 0, 0.5, 0.001, 2.5)
	_pending["pop"] = s.to_wav(0.85)

	# Menangkap buah: "blip" naik
	s = Synth.new(0.2)
	s.voice(0.0, 0.1, 520.0, 920.0, 0, 0.55, 0.003, 1.8)
	s.voice(0.05, 0.1, 1380.0, 1380.0, 4, 0.25, 0.003, 2.0)
	_pending["catch"] = s.to_wav(0.8)

	# Menaruh benda: "plop"
	s = Synth.new(0.18)
	s.voice(0.0, 0.12, 330.0, 150.0, 0, 0.8, 0.002, 2.2)
	s.voice(0.0, 0.03, 0.5, 0.5, 5, 0.2, 0.001, 2.0)
	_pending["drop"] = s.to_wav(0.8)

	# Langkah kaki: ketukan lembut
	s = Synth.new(0.1)
	s.voice(0.0, 0.06, 150.0, 80.0, 0, 0.7, 0.002, 2.0)
	s.voice(0.0, 0.035, 0.35, 0.15, 5, 0.3, 0.001, 2.0)
	_pending["step"] = s.to_wav(0.4)


# ================= Musik latar ceria =================
func _audio_thread() -> void:
	_build_sfx()
	_on_sfx_ready.call_deferred()
	var stream := _compose_music()
	_on_music_ready.call_deferred(stream)


func _on_sfx_ready() -> void:
	_streams = _pending
	print("[Audio] efek suara siap: ", _streams.size())


func _on_music_ready(stream: AudioStreamWAV) -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	_music.stream = stream
	print("[Audio] musik siap, mulai diputar")
	apply_settings()
	print("[Audio] musik berjalan: ", _music.playing)


func _compose_music() -> AudioStreamWAV:
	var beat := 60.0 / MUSIC_BPM
	var bar := beat * 4.0
	var bars := 12
	var s := Synth.new(bar * float(bars), MUSIC_SR)

	# Akor: [nada bass akar, nada bass kelima, [nada akor]]  (angka = nomor MIDI)
	var chords := {
		"D": [50, 57, [62, 66, 69]],
		"C": [48, 55, [60, 64, 67]],
		"G": [43, 50, [55, 59, 62]],
		"Bm": [47, 54, [59, 62, 66]],
		"A": [45, 52, [57, 61, 64]],
		"Em": [40, 47, [59, 64, 67]],
	}
	# Bagian A (gagah): D C G D | Bagian B (tenang, mengembara): Bm G D A | Bagian C (naik): Em G D A
	var prog := ["D", "C", "G", "D", "Bm", "G", "D", "A", "Em", "G", "D", "A"]
	# Melodi: [mulai (ketuk), panjang (ketuk), nada MIDI]
	var mel := [
		[[0, 1.5, 74], [1.5, 0.5, 78], [2, 1, 81], [3, 1, 78]],
		[[0, 1.5, 76], [1.5, 0.5, 79], [2, 1, 84], [3, 1, 79]],
		[[0, 1.5, 79], [1.5, 0.5, 83], [2, 1, 86], [3, 1, 83]],
		[[0, 1, 81], [1, 0.5, 78], [1.5, 0.5, 81], [2, 2, 86]],
		[[0, 1, 83], [1, 0.5, 81], [1.5, 0.5, 78], [2, 1, 81], [3, 1, 83]],
		[[0, 1, 86], [1, 0.5, 83], [1.5, 0.5, 79], [2, 1, 83], [3, 1, 86]],
		[[0, 0.5, 81], [0.5, 0.5, 83], [1, 0.5, 85], [1.5, 0.5, 86], [2, 1, 88], [3, 1, 86]],
		[[0, 1, 85], [1, 1, 81], [2, 2, 85]],
		[[0, 0.5, 83], [0.5, 0.5, 86], [1, 0.5, 83], [1.5, 0.5, 79], [2, 0.5, 83], [2.5, 0.5, 86], [3, 1, 88]],
		[[0, 0.5, 86], [0.5, 0.5, 83], [1, 0.5, 79], [1.5, 0.5, 83], [2, 0.5, 86], [2.5, 0.5, 88], [3, 1, 91]],
		[[0, 0.5, 90], [0.5, 0.5, 88], [1, 0.5, 86], [1.5, 0.5, 81], [2, 1, 86], [3, 1, 81]],
		[[0, 0.5, 85], [0.5, 0.5, 88], [1, 0.5, 85], [1.5, 0.5, 81], [2, 1, 83], [3, 1, 85]]]

	# Iringan tiap akor dibuat sekali lalu dipakai ulang (hemat waktu)
	var comp := {}
	for cn in chords:
		comp[cn] = _accompaniment(cn, chords[cn], beat)

	for b in bars:
		var t0 := float(b) * bar
		s.mix(comp[prog[b]], t0)
		_drums(s, t0, beat, b)
		# Arpeggio lonceng "mengembara" di bagian B
		if b >= 4 and b < 8:
			var tri: Array = chords[prog[b]][2]
			var order := [0, 1, 2, 1, 0, 1, 2, 1]
			for sl in 8:
				var an := _hz(float(tri[order[sl]]) + 12.0)
				s.voice(t0 + float(sl) * beat * 0.5, beat * 0.45, an, an, 4, 0.05, 0.003, 2.0)
		# Melodi terompet + kilau lonceng satu oktaf di atas
		for note in mel[b]:
			var st: float = float(note[0])
			var ln: float = float(note[1])
			var hz := _hz(float(note[2]))
			s.voice(t0 + st * beat, ln * beat * 0.95, hz, hz, 2, 0.26, 0.008, 1.0)
			s.voice(t0 + st * beat, ln * beat * 0.7, hz * 2.0, hz * 2.0, 4, 0.045, 0.003, 2.0)
	return s.to_wav(0.8, true, true)


## Bass berlari + pad megah + hentakan terompet untuk satu akor (satu birama).
func _accompaniment(_name: String, ch: Array, beat: float) -> Synth:
	var s := Synth.new(beat * 4.0 + 0.6, MUSIC_SR)
	var root: float = float(ch[0])
	var fifth: float = float(ch[1])
	var tri: Array = ch[2]
	# Bass delapanan "berlari": akar-akar-kelima-akar
	for sl in 8:
		var n: float = fifth if sl % 4 == 2 else root
		var hz := _hz(n)
		s.voice(float(sl) * beat * 0.5, beat * 0.42, hz, hz, 1, 0.40 if sl % 2 == 0 else 0.28, 0.004, 1.2)
	# Pad panjang
	for n in tri:
		var hz := _hz(float(n))
		s.voice(0.0, beat * 4.0, hz, hz, 1, 0.035, 0.2, 0.6)
	# Hentakan terompet di ketukan 1 dan "dan" ketukan 2
	for n in tri:
		var hz := _hz(float(n))
		s.voice(0.0, beat * 1.3, hz, hz, 2, 0.06, 0.01, 1.4)
		s.voice(beat * 1.5, beat * 0.4, hz, hz, 2, 0.06, 0.006, 1.6)
	return s


## Drum berbaris: kick 1 & 3, snare 2 & 4, hi-hat, gulungan di akhir tiap 4 birama, simbal di awal bagian.
func _drums(s: Synth, t0: float, beat: float, b: int) -> void:
	var fill := (b % 4 == 3)
	for q in 4:
		var tq := t0 + float(q) * beat
		if q % 2 == 0:
			s.voice(tq, 0.16, 130.0, 45.0, 0, 0.55, 0.002, 2.5)
		elif not (fill and q == 3):
			s.voice(tq, 0.11, 0.5, 0.5, 5, 0.24, 0.002, 2.0)
			s.voice(tq, 0.07, 200.0, 170.0, 1, 0.14, 0.002, 2.0)
		s.voice(tq, 0.03, 0.0, 0.0, 6, 0.06, 0.001, 2.0)
		s.voice(tq + beat * 0.5, 0.03, 0.0, 0.0, 6, 0.09, 0.001, 2.0)
	if fill:
		# Gulungan snare (16-an) lalu tom turun
		var tf := t0 + beat * 3.0
		for k in 4:
			s.voice(tf + float(k) * beat * 0.25, 0.07, 0.5, 0.5, 5, 0.18 + 0.05 * float(k), 0.002, 2.0)
		s.voice(t0 + beat * 3.5, 0.14, 220.0, 110.0, 0, 0.4, 0.002, 2.0)
		s.voice(t0 + beat * 3.75, 0.16, 170.0, 80.0, 0, 0.45, 0.002, 2.0)
	if b % 4 == 0:
		s.voice(t0, 0.9, 0.0, 0.0, 6, 0.09, 0.002, 3.0)  # simbal


# ================= Pemutaran =================
## Putar efek suara. pitch > 1 = lebih tinggi; vol_db menambah/mengurangi volume.
func play_sfx(key: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	if not GameState.sfx_on or not _streams.has(key):
		return
	var gap: int = int(MIN_GAP.get(key, 0))
	if gap > 0:
		var now := Time.get_ticks_msec()
		if now - int(_last.get(key, -100000)) < gap:
			return
		_last[key] = now
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[key]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(maxf(GameState.volume, 0.001)) + vol_db
	p.play()


func apply_settings() -> void:
	_music.volume_db = linear_to_db(maxf(GameState.volume, 0.001)) - 5.0 + _duck_db
	if GameState.music_on:
		if _music.stream != null and not _music.playing:
			_music.play()
	else:
		_music.stop()


# ================= Suara pemandu (ucapan) =================
## Ucapkan kalimat bahasa Indonesia. interrupt=false: antre setelah ucapan yang sedang berjalan.
## Senyap jika dimatikan di Pengaturan atau perangkat tidak punya suara bahasa Indonesia.
func speak(text: String, interrupt: bool = true) -> void:
	if not ENABLE_VOICE or not GameState.voice_on or text.is_empty() or not has_voice():
		return
	if interrupt:
		DisplayServer.tts_stop()
	var vol := int(clampf(GameState.volume, 0.4, 1.0) * 100.0)
	print("[TTS] bicara: ", text)
	DisplayServer.tts_speak(text, _voice_id, vol, 1.12, 0.95, 0, interrupt)
	# Kecilkan musik selagi berbicara
	var now := Time.get_ticks_msec() / 1000.0
	var est := 0.8 + float(text.length()) * 0.075
	if interrupt or _speech_until < now:
		_speech_until = now + est
	else:
		_speech_until += est
	_set_duck(true)
	_unduck_later(_speech_until - now)


## Putar rekaman suara pemandu (mp3/ogg/wav). Jika file belum ada/terimpor, pakai TTS dari fallback_text.
func play_voice(path: String, fallback_text: String = "") -> void:
	if not GameState.voice_on:
		return
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		st = load(path) as AudioStream
	elif path.get_extension().to_lower() == "mp3" and FileAccess.file_exists(path):
		# Berkas belum terimpor oleh Godot (mis. baru ditambahkan): baca langsung agar tetap berbunyi.
		st = AudioStreamMP3.load_from_file(path)
	if st != null:
		stop_speech()
		_vo.stream = st
		_vo.volume_db = linear_to_db(maxf(GameState.volume, 0.001))
		_vo.play()
		_set_duck(true)  # musik mengecil saat pemandu berbicara
		return
	if fallback_text != "":
		speak(fallback_text, false)


## Ucapkan hanya sekali per sesi permainan (mis. sambutan).
func speak_once(key: String, text: String) -> void:
	if _said.has(key):
		return
	_said[key] = true
	speak(text)


func stop_speech() -> void:
	if _vo.playing:
		_vo.stop()
	if _voice_id != "":
		DisplayServer.tts_stop()
	_speech_until = 0.0
	_set_duck(false)


## Ada suara bahasa Indonesia di perangkat ini?
func has_voice() -> bool:
	if not ENABLE_VOICE:
		return false
	if not _voice_checked:
		_find_voice()
	return _voice_id != ""


func _find_voice() -> void:
	_voice_checked = true
	print("[TTS] cek dukungan fitur...")
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		push_warning("Perangkat ini tidak mendukung text-to-speech.")
		return
	for code in ["id", "in"]:
		print("[TTS] mencari suara bahasa: ", code)
		var voices := DisplayServer.tts_get_voices_for_language(code)
		if not voices.is_empty():
			_voice_id = voices[0]
			print("[Audio] suara pemandu: ", _voice_id)
			return
	push_warning("Suara bahasa Indonesia belum terpasang di perangkat ini; suara pemandu dinonaktifkan.")


func _set_duck(on: bool) -> void:
	if _duck_tw != null and _duck_tw.is_valid():
		_duck_tw.kill()
	_duck_tw = create_tween()
	_duck_tw.tween_method(_set_duck_db, _duck_db, -9.0 if on else 0.0, 0.25)


func _set_duck_db(v: float) -> void:
	_duck_db = v
	apply_settings()


func _unduck_later(sec: float) -> void:
	await get_tree().create_timer(sec + 0.3).timeout
	if Time.get_ticks_msec() / 1000.0 >= _speech_until:
		_set_duck(false)
