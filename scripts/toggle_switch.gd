class_name ToggleSwitch
extends Control
## Saklar modern (gaya iOS): jalur berwarna + tombol bulat yang meluncur halus.
## `on` bisa diubah lewat kode (dianimasikan); `switched` hanya dikirim saat pemain mengetuknya.

signal switched(is_on: bool)

var on := false:
	set(v):
		on = v
		_slide()
var enabled := true:
	set(v):
		enabled = v
		queue_redraw()
var on_color := Color("3ddc84")
var off_color := Color("c3cad8")

var _k := 0.0       # posisi tombol: 0 = mati, 1 = nyala
var _instant := false
var _hover := false
var _tw: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(88, 48)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	_k = 1.0 if on else 0.0
	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		queue_redraw())


## Ubah status; `animate = false` langsung memindahkan tombol tanpa meluncur.
func set_state(v: bool, animate: bool = true) -> void:
	_instant = not animate
	on = v
	_instant = false


func _slide() -> void:
	if _instant or not is_inside_tree():
		_k = 1.0 if on else 0.0
		queue_redraw()
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(_set_k, _k, 1.0 if on else 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_k(v: float) -> void:
	_k = v
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and enabled:
		on = not on
		switched.emit(on)
		accept_event()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var track := off_color.lerp(on_color, clampf(_k, 0.0, 1.0))
	if not enabled:
		track = Color("dde1ea")
	elif _hover:
		track = track.lightened(0.06)
	var sb := StyleBoxFlat.new()
	sb.bg_color = track
	sb.set_corner_radius_all(int(h / 2.0))
	sb.border_width_bottom = 3
	sb.border_color = track.darkened(0.18)
	draw_style_box(sb, Rect2(0, 0, w, h))
	# kilau tipis di jalur
	draw_style_box(UIKit.box(Color(1, 1, 1, 0.16), int(h / 4.0)), Rect2(h * 0.3, 4, w - h * 0.6, h * 0.3))
	# tombol bulat
	var r := h / 2.0 - 6.0
	var x := lerpf(h / 2.0, w - h / 2.0, _k)
	var c := Vector2(x, h / 2.0 - 1.0)
	draw_circle(c + Vector2(0, 3), r + 1.0, Color(0, 0, 0, 0.18))
	draw_circle(c, r, Color.WHITE if enabled else Color("f4f5f8"))
	draw_circle(c, r * 0.55, track.lightened(0.25) if _k > 0.5 else Color("e6e9f0"))
