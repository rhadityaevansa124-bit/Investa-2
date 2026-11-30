class_name QuizGenerator
extends RefCounted
## Generator soal yang dipakai ulang di semua wilayah dan side quest.
##
## kind:
##   "count"      hitung benda
##   "op"         operasi wilayah (+ - x :)
##   "missing"    angka yang hilang (a + ? = c)
##   "truefalse"  hitungan benar atau salah?
##   "pattern"    lanjutkan pola bilangan
##   "compare"    pilih hasil paling besar / paling kecil
##   "word"       soal cerita (ada tema koin & tabungan)
##
## level 0..4 menaikkan rentang angka (0 paling mudah, 4 paling sulit). Level dasar = nomor teman,
## lalu disesuaikan kemampuan anak (GameState.level_bonus).
##
## Format soal (Dictionary), dipakai QuizPanel dan SideQuestPanel:
##   op, display, kind, a, b, answer, text, story, options
##   labels (opsional)  teks tombol untuk tiap options[i]; jika kosong tombol memakai angkanya.
##                      Dipakai soal "truefalse" (Benar/Salah) dan "compare" (ekspresi).
## hint() = petunjuk cara berpikir (tanpa membocorkan jawaban); explain() = pembahasan lengkap.
##
## Pengecoh (pilihan salah) dibuat dari kesalahan khas anak: salah operasi (+ bukannya -),
## salah satu langkah, salah puluhan, atau meleset 1-2. Jadi anak tidak bisa menjawab dengan
## sekadar menebak angka yang "kelihatan paling dekat".

const MAX_DIV_ITEMS := 20
const KINDS := ["count", "op", "missing", "truefalse", "pattern", "compare", "word"]


static func make(op: String, item: String, level: int = 0, kind: String = "op") -> Dictionary:
	level = clampi(level, 0, 4)
	match kind:
		"count":
			return _count(item, level)
		"missing":
			return _missing(op, item, level)
		"truefalse":
			return _truefalse(op, level)
		"pattern":
			return _pattern(op, level)
		"compare":
			return _compare(op, item, level)
		"word":
			return _word(op, item, level)
	return _basic(op, item, level)


# ---------- Pasangan angka per operasi ----------
## Mengembalikan {a, b, ans} sesuai operasi dan level.
static func _pair(op: String, level: int) -> Dictionary:
	var a := 0
	var b := 0
	var ans := 0
	match op:
		"add":
			var hi := 8 + level * 2
			a = randi_range(1, hi)
			b = randi_range(1, hi)
			ans = a + b
		"sub":
			a = randi_range(4, 10 + level * 3)
			b = randi_range(1, a - 1)
			ans = a - b
		"mul":
			a = randi_range(2, mini(4 + level, 8))
			b = randi_range(2, mini(3 + level, 7))
			ans = a * b
		_:
			ans = randi_range(2, mini(5 + level, 9))
			var bmax := mini(4, MAX_DIV_ITEMS / ans)
			if level >= 3:
				bmax = mini(5, 36 / ans)
			b = randi_range(2, maxi(bmax, 2))
			a = b * ans
	return {"a": a, "b": b, "ans": ans}


## Ilustrasi benda hanya dipakai jika angkanya cukup kecil agar panel muat di layar 720 px.
static func _display_for(op: String, a: int, b: int) -> String:
	match op:
		"mul":
			return "mul" if (a <= 7 and b <= 6) else "none"
		"div":
			return "div" if a <= MAX_DIV_ITEMS else "none"
	return op


static func _count(item: String, level: int) -> Dictionary:
	var a := randi_range(3 + level, 7 + level * 2)
	return _finish("op", "count", a, 0, a, "Berapa banyak?",
		"Hitung semua %s di bawah ini dengan teliti!" % item, "count")


static func _basic(op: String, item: String, level: int) -> Dictionary:
	var p := _pair(op, level)
	var a: int = p["a"]
	var b: int = p["b"]
	var ans: int = p["ans"]
	var text := "%d %s %d = ?" % [a, _sym(op), b]
	var story := ""
	match op:
		"add":
			story = "Ada %d %s, lalu datang %d %s lagi. Berapa semuanya?" % [a, item, b, item]
		"sub":
			story = "Ada %d %s, lalu %d %s diambil. Berapa sisanya?" % [a, item, b, item]
		"mul":
			story = "Ada %d kelompok, tiap kelompok %d %s. Berapa semuanya?" % [a, b, item]
		_:
			story = "%d %s dibagi rata ke %d kotak. Tiap kotak dapat berapa?" % [a, item, b]
	return _finish(op, _display_for(op, a, b), a, b, ans, text, story, "op")


static func _missing(op: String, item: String, level: int) -> Dictionary:
	var p := _pair(op, level)
	var a: int = p["a"]
	var b: int = p["b"]
	var c: int = p["ans"]
	var text := ""
	var story := ""
	var display := "none"
	match op:
		"add":
			text = "%d + ? = %d" % [a, c]
			story = "Ada %d %s. Setelah ditambah lagi, jadi %d. Berapa yang ditambahkan?" % [a, item, c]
			display = "missing_add"
		"sub":
			text = "%d - ? = %d" % [a, c]
			story = "Ada %d %s. Setelah diambil beberapa, tersisa %d. Berapa yang diambil?" % [a, item, c]
			display = "count"
		"mul":
			text = "%d × ? = %d" % [a, c]
			story = "Ada %d kelompok sama banyak, jumlahnya %d %s. Tiap kelompok berisi berapa?" % [a, c, item]
		_:
			text = "%d ÷ ? = %d" % [a, c]
			story = "%d %s dibagi rata, tiap kotak dapat %d. Ada berapa kotak?" % [a, item, c]
			display = "count"
	return _finish(op, display, a, b, b, text, story, "missing")


# ---------- Tipe soal baru ----------
## Benar atau salah? Pernyataan salah dibuat dari kesalahan khas, bukan angka acak.
static func _truefalse(op: String, level: int) -> Dictionary:
	var p := _pair(op, level)
	var a: int = p["a"]
	var b: int = p["b"]
	var ans: int = p["ans"]
	var is_true := randf() < 0.5
	var shown := ans
	if not is_true:
		var wrong: Array = _distractors("op", op, a, b, ans, [])
		shown = int(wrong[0])
	var opts: Array = [1, 0]
	var labels: Array = ["Benar", "Salah"]
	if randf() < 0.5:
		opts = [0, 1]
		labels = ["Salah", "Benar"]
	return {
		"op": op, "display": "none", "kind": "truefalse", "a": a, "b": b,
		"answer": 1 if is_true else 0, "shown": shown, "true_result": ans,
		"text": "%d %s %d = %d" % [a, _sym(op), b, shown],
		"story": "%d %s %d hasilnya %d. Benar atau salah?" % [a, _word_op(op), b, shown],
		"options": opts, "labels": labels,
	}


## Lanjutkan pola bilangan: 3 angka ditampilkan, anak mencari angka ke-4.
static func _pattern(op: String, level: int) -> Dictionary:
	var terms: Array = []
	var step := 0
	var extra: Array = []
	match op:
		"add":
			step = randi_range(2, 3 + level)
			var s := randi_range(1, 10)
			for i in 4:
				terms.append(s + step * i)
		"sub":
			step = randi_range(2, 3 + level)
			var top := step * 3 + randi_range(2, 10)
			for i in 4:
				terms.append(top - step * i)
		"mul":
			step = randi_range(2, mini(3 + level, 9))
			var m := randi_range(1, 3)
			for i in 4:
				terms.append(step * (m + i))
		_:
			step = 2 if level < 2 else randi_range(2, 3)
			var last := randi_range(2, 5 if step == 2 else 3)
			terms = [last * step * step * step, last * step * step, last * step, last]
	var ans: int = terms[3]
	if op == "div":
		extra = [terms[2], ans * 2, ans + 1]
	else:
		extra = [terms[2], ans + step, ans - step]
	var shown: Array = []
	for i in 3:
		shown.append(str(terms[i]))
	var q := _finish(op, "none", int(terms[0]), step, ans, ", ".join(shown) + ", ?",
		"Perhatikan pola angkanya. Angka berikutnya berapa?", "pattern", extra)
	q["terms"] = terms
	return q


## Pilih ekspresi dengan hasil paling besar / paling kecil. options = nomor ekspresi, labels = ekspresinya.
static func _compare(op: String, item: String, level: int) -> Dictionary:
	var exprs: Array = []
	var vals: Array = []
	var tries := 0
	while exprs.size() < 3 and tries < 80:
		tries += 1
		var p := _pair(op, level)
		var v: int = p["ans"]
		if vals.has(v):
			continue
		vals.append(v)
		exprs.append("%d %s %d" % [int(p["a"]), _sym(op), int(p["b"])])
	if exprs.size() < 3:
		return _basic(op, item, level)
	var want_big := randf() < 0.5
	var best := 0
	for i in 3:
		if (want_big and vals[i] > vals[best]) or ((not want_big) and vals[i] < vals[best]):
			best = i
	var order: Array = [0, 1, 2]
	order.shuffle()
	var labels: Array = []
	for i in order:
		labels.append(exprs[i])
	return {
		"op": op, "display": "none", "kind": "compare", "a": 0, "b": 0,
		"answer": best, "exprs": exprs, "values": vals, "want_big": want_big,
		"text": "Paling besar?" if want_big else "Paling kecil?",
		"story": "Hitung dulu, lalu pilih yang hasilnya paling %s!" % ("besar" if want_big else "kecil"),
		"options": order, "labels": labels,
	}


## Soal cerita dengan konteks beragam, termasuk menabung dan belanja dengan koin.
static func _word(op: String, item: String, level: int) -> Dictionary:
	var p := _pair(op, level)
	var a: int = p["a"]
	var b: int = p["b"]
	var ans: int = p["ans"]
	var story := ""
	match op:
		"add":
			match randi() % 4:
				0:
					story = "Bobi menabung %d koin hari ini dan %d koin besok. Berapa koin tabungannya?" % [a, b]
				1:
					story = "Cici punya %d %s. Joni memberinya %d %s lagi. Berapa %s Cici sekarang?" % [a, item, b, item, item]
				2:
					story = "Di dalam celengan ada %d koin. Lalu dimasukkan %d koin lagi. Berapa isi celengan sekarang?" % [a, b]
				_:
					story = "Di pasar ada %d penjual buah dan %d penjual sayur. Berapa penjual semuanya?" % [a, b]
		"sub":
			match randi() % 4:
				0:
					story = "Cici punya %d koin. Ia membeli stiker seharga %d koin. Berapa sisa koinnya?" % [a, b]
				1:
					story = "Ada %d %s di keranjang. %d %s diambil teman. Berapa sisa %s?" % [a, item, b, item, item]
				2:
					story = "Bobi punya %d balon. %d balon terbang lepas. Berapa balon yang tersisa?" % [a, b]
				_:
					story = "Uang saku Bobi %d koin. Ia jajan %d koin. Berapa koin yang ia simpan?" % [a, b]
		"mul":
			match randi() % 4:
				0:
					story = "Satu stiker harganya %d koin. Cici membeli %d stiker. Berapa koin yang harus dibayar?" % [b, a]
				1:
					story = "Ada %d kantong, tiap kantong berisi %d %s. Berapa %s semuanya?" % [a, b, item, item]
				2:
					story = "Bobi menabung %d koin tiap hari selama %d hari. Berapa koin tabungannya?" % [b, a]
				_:
					story = "Ada %d piring, tiap piring berisi %d kue. Berapa kue semuanya?" % [a, b]
		_:
			match randi() % 4:
				0:
					story = "%d koin dibagi rata ke %d celengan. Tiap celengan berisi berapa koin?" % [a, b]
				1:
					story = "%d %s dibagi rata untuk %d teman. Tiap teman dapat berapa?" % [a, item, b]
				2:
					story = "Ada %d permen dibagi sama banyak ke %d anak. Tiap anak mendapat berapa permen?" % [a, b]
				_:
					story = "Bu guru punya %d buku untuk %d kelompok sama banyak. Tiap kelompok dapat berapa buku?" % [a, b]
	return _finish(op, "none", a, b, ans, "Berapa?", story, "word")


# ---------- Pilihan jawaban & pengecoh ----------
static func _finish(op: String, display: String, a: int, b: int, ans: int, text: String, story: String, kind: String, extra_errs: Array = []) -> Dictionary:
	var opts: Array = [ans]
	for d in _distractors(kind, op, a, b, ans, extra_errs):
		opts.append(d)
	opts.shuffle()
	return {"op": op, "display": display, "kind": kind, "a": a, "b": b, "answer": ans,
		"text": text, "story": story, "options": opts}


static func _ok(v: int, ans: int, out: Array) -> bool:
	return v >= 0 and v != ans and not out.has(v)


## Dua pengecoh: satu dari kesalahan khas (jika ada) dan satu "nyaris benar" (meleset 1-2).
static func _distractors(kind: String, op: String, a: int, b: int, ans: int, extra_errs: Array) -> Array:
	var near: Array = [ans + 1, ans - 1, ans + 2, ans - 2]
	var errs: Array = _error_pool(kind, op, a, b, ans)
	errs.append_array(extra_errs)
	errs.shuffle()
	near.shuffle()
	var out: Array = []
	for pool in [errs, near, errs, near]:
		for v in pool:
			if out.size() >= 2:
				break
			if _ok(int(v), ans, out):
				out.append(int(v))
				break
	var tries := 0
	while out.size() < 2 and tries < 60:
		tries += 1
		var w := ans + randi_range(-4, 4)
		if _ok(w, ans, out):
			out.append(w)
	var k := 1
	while out.size() < 2:
		if _ok(ans + 4 + k, ans, out):
			out.append(ans + 4 + k)
		k += 1
	return out


## Kesalahan yang sering dilakukan anak untuk jenis soal dan operasi tertentu.
static func _error_pool(kind: String, op: String, a: int, b: int, ans: int) -> Array:
	if kind == "missing":
		var c := _result(op, a, b)
		match op:
			"add":
				return [c + a, c, a]        # menjumlahkan, bukan mencari selisih
			"sub":
				return [a + c, c, a]
			"mul":
				return [c - a, c, a]
		return [a - c, c, a]
	if kind == "op" or kind == "word":
		match op:
			"add":
				return [absi(a - b), maxi(a, b), ans + 10, ans - 10]   # dikurangi / lupa menjumlah / salah puluhan
			"sub":
				return [a + b, b, ans + 10, ans - 10]                  # dijumlah / salah puluhan
			"mul":
				return [a + b, ans + a, ans - a, ans + b, ans - b]     # dijumlah / kelebihan atau kurang satu kelompok
		return [a - b, b, ans + 1]                                     # dikurangi, bukan dibagi
	return []


# ---------- Petunjuk & pembahasan ----------
static func _result(op: String, a: int, b: int) -> int:
	match op:
		"add":
			return a + b
		"sub":
			return a - b
		"mul":
			return a * b
	return a / maxi(b, 1)


static func _sym(op: String) -> String:
	match op:
		"add":
			return "+"
		"sub":
			return "-"
		"mul":
			return "×"
	return "÷"


## Kata operasi untuk dibacakan suara pemandu.
static func _word_op(op: String) -> String:
	match op:
		"add":
			return "ditambah"
		"sub":
			return "dikurangi"
		"mul":
			return "dikali"
	return "dibagi"


## Petunjuk singkat (satu baris) tentang CARA berpikir, tanpa menyebut jawabannya.
static func hint(q: Dictionary) -> String:
	var a := int(q["a"])
	var b := int(q["b"])
	var op := String(q["op"])
	match String(q["kind"]):
		"count":
			return "Hitung satu per satu sambil menunjuk ya!"
		"truefalse":
			return "Hitung dulu %d %s %d, lalu bandingkan dengan %d." % [a, _sym(op), b, int(q["shown"])]
		"compare":
			return "Hitung hasil tiap pilihan dulu, lalu bandingkan."
		"pattern":
			match op:
				"add":
					return "Tiap angka bertambah berapa dari angka sebelumnya?"
				"sub":
					return "Tiap angka berkurang berapa dari angka sebelumnya?"
				"mul":
					return "Lihat lompatan dari satu angka ke angka berikutnya. Berapa?"
			return "Angka sebelumnya dibagi berapa supaya jadi angka berikutnya?"
		"missing":
			var c := _result(op, a, b)
			match op:
				"add":
					return "Berapa yang perlu ditambah dari %d agar jadi %d?" % [a, c]
				"sub":
					return "Dari %d, berapa yang diambil sampai sisa %d?" % [a, c]
				"mul":
					return "%d dibagi rata ke %d kelompok. Tiap kelompok berapa?" % [c, a]
			return "%d dibagi rata, tiap kotak dapat %d. Ada berapa kotak?" % [a, c]
	match op:
		"add":
			return "Mulai dari %d, lalu hitung maju %d kali." % [a, b]
		"sub":
			return "Mulai dari %d, lalu hitung mundur %d kali." % [a, b]
		"mul":
			return "Jumlahkan %d sebanyak %d kali." % [b, a]
	return "Bagi %d benda ke %d kotak, satu per satu." % [a, b]


## Pembahasan lengkap (satu baris) yang ditampilkan setelah anak salah lalu menjawab benar.
static func explain(q: Dictionary) -> String:
	var a := int(q["a"])
	var b := int(q["b"])
	var op := String(q["op"])
	match String(q["kind"]):
		"count":
			return "Ada %d. Hitung satu per satu ya!" % int(q["answer"])
		"truefalse":
			var real := int(q["true_result"])
			if int(q["answer"]) == 1:
				return "%d %s %d = %d, jadi benar." % [a, _sym(op), b, real]
			return "%d %s %d = %d, bukan %d. Jadi salah." % [a, _sym(op), b, real, int(q["shown"])]
		"compare":
			var exprs: Array = q["exprs"]
			var vals: Array = q["values"]
			var parts: Array = []
			for i in exprs.size():
				parts.append("%s = %d" % [exprs[i], int(vals[i])])
			return ", ".join(parts) + ". Paling %s: %d." % ["besar" if bool(q["want_big"]) else "kecil", int(vals[int(q["answer"])])]
		"pattern":
			var t: Array = q["terms"]
			var ans := int(q["answer"])
			match op:
				"add":
					return "Polanya ditambah %d. Setelah %d adalah %d." % [b, int(t[2]), ans]
				"sub":
					return "Polanya dikurangi %d. Setelah %d adalah %d." % [b, int(t[2]), ans]
				"mul":
					return "Polanya naik %d tiap langkah. Setelah %d adalah %d." % [b, int(t[2]), ans]
			return "Polanya dibagi %d. Setelah %d adalah %d." % [b, int(t[2]), ans]
		"missing":
			var c := _result(op, a, b)
			return "%d %s %d = %d. Yang hilang adalah %d." % [a, _sym(op), b, c, b]
	var res := int(q["answer"])
	match op:
		"mul":
			var parts2: Array = []
			for i in a:
				parts2.append(str(b))
			return "%d × %d = %s = %d" % [a, b, " + ".join(parts2), res]
		"div":
			return "%d ÷ %d = %d, karena %d × %d = %d" % [a, b, res, b, res, a]
	return "%d %s %d = %d" % [a, _sym(op), b, res]
