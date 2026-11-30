class_name Art
extends RefCounted
## Memuat dan menggambar sprite dari res://assets/sprites/.

static var _cache := {}


static func tex(n: String) -> Texture2D:
	if not _cache.has(n):
		var p := "res://assets/sprites/%s.png" % n
		_cache[n] = load(p) if ResourceLoader.exists(p) else null
	return _cache[n]


static func aspect(n: String) -> float:
	var t := tex(n)
	if t == null:
		return 1.0
	return float(t.get_width()) / float(t.get_height())


## Gambar sprite dengan titik tengah-bawah di `bottom_center`.
static func draw_fit(c: CanvasItem, n: String, bottom_center: Vector2, height: float, mod: Color = Color.WHITE) -> void:
	var t := tex(n)
	if t == null:
		return
	var w := height * aspect(n)
	c.draw_texture_rect(t, Rect2(bottom_center.x - w / 2.0, bottom_center.y - height, w, height), false, mod)


## Buat TextureRect berisi sprite (untuk UI).
static func rect(n: String, height: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex(n)
	tr.custom_minimum_size = Vector2(height * aspect(n), height)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr
