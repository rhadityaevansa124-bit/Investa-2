class_name BgLayer
extends Node2D
## Lapisan latar gambar milik Region. Gambar diulang dengan cermin bolak-balik dan bergeser
## pelan (parallax) mengikuti kamera. Dipasang dengan z_index -1 agar tergambar di belakang
## tanah, hiasan, dan karakter.
## Jika `params` berisi efek (goyangan pohon / riak air), gambar memakai shader bg_sway.

const SHADER := preload("res://shaders/bg_sway.gdshader")
const PARALLAX := 0.45

var tex: Texture2D = null
var camera: Camera2D = null


func setup(p_tex: Texture2D, p_camera: Camera2D, params: Dictionary, animated: bool) -> void:
	tex = p_tex
	camera = p_camera
	z_index = -1
	if animated and not params.is_empty():
		var m := ShaderMaterial.new()
		m.shader = SHADER
		for k in params:
			m.set_shader_parameter(k, params[k])
		material = m
	queue_redraw()


func _process(_delta: float) -> void:
	# Digambar ulang tiap frame agar selalu cocok dengan posisi kamera terbaru.
	queue_redraw()


func _draw() -> void:
	if tex == null or camera == null:
		return
	var cx := camera.get_screen_center_position().x
	var left := cx - 640.0
	var shift := cx * PARALLAX
	var first := floori((left + shift) / 1280.0)
	for k in range(first, first + 3):
		var x := k * 1280.0 - shift
		if posmod(k, 2) == 0:
			draw_texture_rect(tex, Rect2(x, 0, 1280, 720), false)
		else:
			draw_set_transform(Vector2(x + 1280.0, 0), 0.0, Vector2(-1, 1))
			draw_texture_rect(tex, Rect2(0, 0, 1280, 720), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
