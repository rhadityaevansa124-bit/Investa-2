class_name ItemsDisplay
extends Control
## Menggambar ilustrasi benda (apel, kue, kerang, permata) untuk membantu anak memahami soal.

const S := 32.0
var item_color := Color("ff4d4d")
var _rows: Array = []


func _blk(count: int, cols: int, boxed: bool = false, cross: int = 0) -> Dictionary:
	return {"count": count, "cols": cols, "boxed": boxed, "cross": cross}


func setup(op: String, a: int, b: int) -> void:
	_rows = []
	match op:
		"add":
			_rows.append({"blocks": [_blk(a, 5), _blk(b, 5)], "sep": "+"})
		"count":
			_rows.append({"blocks": [_blk(a, 6 if a <= 14 else 10)], "sep": ""})
		"missing_add":
			_rows.append({"blocks": [_blk(a, 5), _blk(0, 3, true)], "sep": "+"})
		"none":
			pass
		"sub":
			_rows.append({"blocks": [_blk(a, 6, false, b)], "sep": ""})
		"mul":
			var bl: Array = []
			for i in a:
				bl.append(_blk(b, 2, true))
			_rows.append({"blocks": bl, "sep": ""})
		_:
			_rows.append({"blocks": [_blk(a, 10)], "sep": ""})
			var boxes: Array = []
			for i in b:
				boxes.append(_blk(0, 3, true))
			_rows.append({"blocks": boxes, "sep": ""})
	custom_minimum_size = Vector2(800, _total_height())
	queue_redraw()


func _block_size(blk: Dictionary) -> Vector2:
	var cnt: int = blk["count"]
	var cols: int = blk["cols"]
	var sz := Vector2(110, 60)
	if cnt > 0:
		sz = Vector2(mini(cnt, cols) * S, ceili(float(cnt) / cols) * S)
	if blk["boxed"]:
		sz += Vector2(24, 24)
	return sz


func _row_height(row: Dictionary) -> float:
	var h := 0.0
	for blk in row["blocks"]:
		h = maxf(h, _block_size(blk).y)
	return h


func _total_height() -> float:
	var t := 0.0
	for row in _rows:
		t += _row_height(row) + 16.0
	return maxf(t - 16.0, 40.0)


func _draw() -> void:
	var y := (size.y - _total_height()) / 2.0
	for row in _rows:
		var blocks: Array = row["blocks"]
		var sep: String = row["sep"]
		var gap := 70.0 if sep != "" else 18.0
		var h := _row_height(row)
		var w := gap * (blocks.size() - 1)
		for blk in blocks:
			w += _block_size(blk).x
		var x := (size.x - w) / 2.0
		for j in blocks.size():
			var sz := _block_size(blocks[j])
			_draw_block(blocks[j], Vector2(x, y + (h - sz.y) / 2.0))
			if sep != "" and j < blocks.size() - 1:
				draw_string(ThemeDB.fallback_font, Vector2(x + sz.x, y + h / 2.0 + 20.0), sep, HORIZONTAL_ALIGNMENT_CENTER, gap, 56, UIKit.INK)
			x += sz.x + gap
		y += h + 16.0


func _draw_block(blk: Dictionary, pos: Vector2) -> void:
	var sz := _block_size(blk)
	var pad := 0.0
	if blk["boxed"]:
		draw_style_box(UIKit.box(Color(1, 1, 1, 0.7), 14, Color("ffb703"), 4), Rect2(pos, sz))
		pad = 12.0
	var cnt: int = blk["count"]
	var cols: int = blk["cols"]
	var cross: int = blk["cross"]
	for i in cnt:
		var ctr := pos + Vector2(pad + (i % cols) * S + S / 2.0, pad + floorf(float(i) / cols) * S + S / 2.0)
		draw_circle(ctr, S * 0.4, item_color)
		draw_circle(ctr + Vector2(-S * 0.12, -S * 0.12), S * 0.1, Color(1, 1, 1, 0.7))
		draw_rect(Rect2(ctr + Vector2(-2, -S * 0.5), Vector2(4, 8)), Color("6d4c41"))
		if i >= cnt - cross:
			draw_line(ctr + Vector2(-S * 0.4, -S * 0.4), ctr + Vector2(S * 0.4, S * 0.4), Color("e53935"), 5.0)
			draw_line(ctr + Vector2(S * 0.4, -S * 0.4), ctr + Vector2(-S * 0.4, S * 0.4), Color("e53935"), 5.0)
