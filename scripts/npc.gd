class_name Npc
extends Node2D
## Teman atau objek yang membutuhkan bantuan. Berinteraksi dengannya membuka soal matematika.
## Semua objek diam di tempat (tidak ada animasi bergerak).

const TYPES := [
	{"tex": "girl", "h": 170.0, "flip": true},
	{"tex": "explorer", "h": 175.0, "flip": true},
	{"tex": "chest_big", "h": 120.0, "flip": false},
	{"tex": "crate", "h": 120.0, "flip": false},
	{"tex": "signpost", "h": 160.0, "flip": false},
]

var region_index := 0
var npc_index := 0
var solved := false:
	set(v):
		solved = v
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
var body_color := Color.WHITE


func setup(p_region: int, p_index: int, col: Color) -> void:
	region_index = p_region
	npc_index = p_index
	body_color = col
	solved = GameState.is_solved(p_region, p_index)
	queue_redraw()


func _draw() -> void:
	var info: Dictionary = TYPES[npc_index % TYPES.size()]
	var h: float = info["h"]
	var fx := face if info["flip"] else 1.0
	# Bayangan lembut di tanah
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 58.0, Color(0, 0, 0, 0.10))
	draw_circle(Vector2.ZERO, 46.0, Color(0, 0, 0, 0.16))
	# Cincin penanda statis saat pemain di dekatnya
	if near and not solved:
		draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 48, Color(1, 0.85, 0.3, 0.9), 6.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(fx, 1.0))
	Art.draw_fit(self, info["tex"], Vector2.ZERO, h)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var top := -h - 14.0
	if solved:
		Art.draw_fit(self, "star", Vector2(0, top + 6.0), 60.0)
	else:
		draw_style_box(UIKit.box(Color.WHITE, 20, UIKit.GOLD, 4), Rect2(-26, top - 52.0, 52, 52))
		draw_string(ThemeDB.fallback_font, Vector2(-26, top - 12.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 52, 42, Color("e53935"))
