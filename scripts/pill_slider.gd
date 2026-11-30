class_name PillSlider
extends Control
## Slider modern berbentuk pil: jalur membulat, bagian terisi berwarna, tombol geser bulat.
## Dapat diklik / diseret. Nilai 0..1 dibulatkan ke kelipatan `step`.

signal value_changed(v: float)

var value := 0.7:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
var step := 0.05
var fill_color := Color("ffb02e")

var _drag := false
var _hover := false


func _ready() -> void:
	custom_minimum_size = Vector2(220, 44)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		queue_redraw())


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		_drag = mb.pressed
		if mb.pressed:
			_set_from(mb.position.x)
		accept_event()
	elif event is InputEventMouseMotion and _drag:
		_set_from((event as InputEventMouseMotion).position.x)
		accept_event()


func _set_from(x: float) -> void:
	var pad := size.y / 2.0
	var k := clampf((x - pad) / maxf(size.x - 2.0 * pad, 1.0), 0.0, 1.0)
	var v := snappedf(k, step)
	if not is_equal_approx(v, value):
		value = v
		value_changed.emit(v)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var pad := h / 2.0
	var th := 14.0
	var ty := (h - th) / 2.0
	var kx := pad + (w - 2.0 * pad) * value
	# jalur
	var back := UIKit.box(Color("dfe5f1"), int(th / 2.0))
	draw_style_box(back, Rect2(pad - 4.0, ty, w - 2.0 * pad + 8.0, th))
	# bagian terisi
	var fw := kx - (pad - 4.0)
	if fw > 2.0:
		var sb := UIKit.box(fill_color, int(th / 2.0))
		sb.border_width_bottom = 2
		sb.border_color = fill_color.darkened(0.2)
		draw_style_box(sb, Rect2(pad - 4.0, ty, fw, th))
	# tombol geser
	var r := 15.0 + (2.0 if (_hover or _drag) else 0.0)
	var c := Vector2(kx, h / 2.0)
	draw_circle(c + Vector2(0, 3), r + 1.0, Color(0, 0, 0, 0.2))
	draw_circle(c, r, Color.WHITE)
	draw_circle(c, r - 4.5, fill_color)
	draw_circle(c + Vector2(-2.0, -2.5), 3.2, Color(1, 1, 1, 0.55))
