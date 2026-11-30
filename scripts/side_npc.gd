extends Node2D
## NPC misi sampingan. Digambar di dalam dunia wilayah (seperti Npc), tetapi tidak dihitung
## sebagai teman utama: tidak memberi bintang dan tidak ada hubungannya dengan gerbang.
## Penanda di atas kepala: "!" = misi baru, gelembung = sedang dikerjakan, centang = selesai.

const SQDB := preload("res://scripts/side_quest_db.gd")

var quest: Dictionary = {}
var state := 0:
	set(v):
		state = v
		queue_redraw()
var near := false:
	set(v):
		if v != near:
			near = v
			queue_redraw()
var face := 1.0:
	set(v):
		if v != face:
			face = v
			queue_redraw()
var _t := 0.0


func setup(q: Dictionary) -> void:
	quest = q
	state = GameState.side_state(str(q["id"]))
	queue_redraw()


func _process(delta: float) -> void:
	# penanda naik-turun pelan (diam jika Animasi Latar dimatikan atau misi sudah selesai)
	if GameState.fx_on and state != GameState.SQ_DONE:
		_t += delta
		queue_redraw()


func _draw_tex(n: String, bottom_center: Vector2, height: float) -> void:
	var t := SQDB.tex(n)
	if t == null:
		return
	var w := height * float(t.get_width()) / float(t.get_height())
	draw_texture_rect(t, Rect2(bottom_center.x - w / 2.0, bottom_center.y - height, w, height), false)


func _draw() -> void:
	if quest.is_empty():
		return
	var h: float = float(quest.get("h", 170.0))
	# Bayangan lembut + cincin penanda saat pemain dekat (gaya sama dengan Npc, cincin biru muda)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 58.0, Color(0, 0, 0, 0.10))
	draw_circle(Vector2.ZERO, 46.0, Color(0, 0, 0, 0.16))
	if near:
		draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 48, Color(0.35, 0.82, 1.0, 0.95), 6.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Hiasan di sekitar NPC (pohon apel, gerai roti, peti, ...)
	var props: Array = quest.get("props", [])
	for p in props:
		var pd: Dictionary = p
		_draw_tex(str(pd["tex"]), Vector2(float(pd["dx"]), 4.0), float(pd["h"]))
	# NPC (menghadap pemain)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(face, 1.0))
	_draw_tex(str(quest["tex"]), Vector2.ZERO, h)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Penanda status di atas kepala
	var top := -h - 10.0
	var bob := 0.0
	if GameState.fx_on and state != GameState.SQ_DONE:
		bob = sin(_t * 3.0) * 4.0
	if state == GameState.SQ_NEW:
		_draw_tex("exclaim", Vector2(0, top + bob), 66.0)
	elif state == GameState.SQ_ACTIVE:
		_draw_tex("bubble", Vector2(0, top + bob), 56.0)
	else:
		var c := Vector2(0, top - 24.0)
		draw_circle(c, 25.0, Color("2e9e4f"))
		draw_circle(c, 21.0, Color("5fd36f"))
		draw_polyline(PackedVector2Array([c + Vector2(-10, 1), c + Vector2(-3, 9), c + Vector2(11, -9)]), Color.WHITE, 5.0, true)
	# Papan nama kecil di tanah
	var f := ModalPopup.ui_font()
	var nm := str(quest["npc_name"])
	var sz := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	draw_style_box(UIKit.box(Color(0.42, 0.27, 0.13, 0.92), 15), Rect2(-sz.x / 2.0 - 12.0, 14.0, sz.x + 24.0, 30.0))
	draw_string(f, Vector2(-sz.x / 2.0, 36.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("fff3d0"))
