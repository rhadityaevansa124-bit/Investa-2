class_name MenuHotspot
extends TextureRect
## Tombol interaktif yang memakai potongan gambar ilustrasi aslinya.
## Menyala + membesar saat hover/fokus, mengecil saat ditekan, kilau menyapu,
## dan (opsional) denyut cahaya untuk tombol utama. Bisa dipakai dengan mouse, sentuh, dan keyboard.

signal pressed

var enabled := false  # baru aktif setelah animasi masuk selesai
var pulse := false    # denyut cahaya (tombol utama)
var grayed := false:
	set(v):
		grayed = v
		_set_param("gray", 1.0 if v else 0.0)

var _hover := 0.0:
	set(v):
		_hover = v
		_set_param("hover", v)
var _t := 0.0
var _down := false
var _scale_tw: Tween
var _hover_tw: Tween
var _shine_tw: Tween
var _glow: Panel


func setup(atlas_src: Texture2D, region: Rect2, rect: Rect2) -> void:
	var at := AtlasTexture.new()
	at.atlas = atlas_src
	at.region = region
	texture = at
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	position = rect.position
	size = rect.size
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hotspot.gdshader")
	mat.set_shader_parameter("rect_size", rect.size)
	material = mat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	pivot_offset = size / 2.0
	resized.connect(func(): pivot_offset = size / 2.0)
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	focus_entered.connect(_on_enter)
	focus_exited.connect(_on_exit)
	set_process(pulse)
	if pulse:
		_build_glow()


func _build_glow() -> void:
	# Cahaya hangat di belakang tombol utama (bayangan berwarna yang berdenyut)
	_glow = Panel.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.8, 0.2, 0.0)
	sb.set_corner_radius_all(int(size.y / 2.0))
	sb.shadow_color = Color(1.0, 0.78, 0.15, 0.55)
	sb.shadow_size = 26
	_glow.add_theme_stylebox_override("panel", sb)
	_glow.position = position
	_glow.size = size
	_glow.pivot_offset = pivot_offset
	add_sibling.call_deferred(_glow)
	_glow.tree_entered.connect(func(): _glow.get_parent().move_child(_glow, get_index()))


func _process(delta: float) -> void:
	_t += delta
	var k := 0.5 + 0.5 * sin(_t * 2.6)
	_set_param("glow", k)
	if _glow != null:
		_glow.modulate.a = (0.35 + 0.65 * k) * modulate.a
		_glow.scale = scale


func _set_param(p: String, v: float) -> void:
	var m := material as ShaderMaterial
	if m != null:
		m.set_shader_parameter(p, v)


func sweep(delay := 0.0) -> void:
	if _shine_tw != null and _shine_tw.is_valid():
		_shine_tw.kill()
	_set_param("shine", -1.0)
	_shine_tw = create_tween()
	_shine_tw.tween_interval(delay)
	_shine_tw.tween_method(func(v: float): _set_param("shine", v), -0.25, 1.3, 0.7)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shine_tw.tween_callback(func(): _set_param("shine", -1.0))


func _on_enter() -> void:
	if not enabled:
		return
	AudioManager.play_sfx("hover")
	_tween_scale(Vector2(1.05, 1.05), 0.2, true)
	_tween_hover(1.0)
	sweep()


func _on_exit() -> void:
	_down = false
	_tween_scale(Vector2.ONE, 0.18, false)
	_tween_hover(0.0)


func _tween_scale(to: Vector2, dur: float, bounce: bool) -> void:
	if _scale_tw != null and _scale_tw.is_valid():
		_scale_tw.kill()
	_scale_tw = create_tween()
	_scale_tw.tween_property(self, "scale", to, dur)\
		.set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _tween_hover(to: float) -> void:
	if _hover_tw != null and _hover_tw.is_valid():
		_hover_tw.kill()
	_hover_tw = create_tween()
	_hover_tw.tween_property(self, "_hover", to, 0.15)


func _gui_input(event: InputEvent) -> void:
	if not enabled:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			release_focus()  # cincin fokus hanya untuk keyboard
			_down = true
			_tween_scale(Vector2(0.95, 0.95), 0.08, false)
		elif _down:
			_down = false
			var inside := Rect2(Vector2.ZERO, size).has_point(mb.position)
			_tween_scale(Vector2(1.05, 1.05) if inside else Vector2.ONE, 0.22, true)
			if inside:
				pressed.emit()
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		_tween_scale(Vector2(0.95, 0.95), 0.08, false)
		get_tree().create_timer(0.1).timeout.connect(func(): pressed.emit())
		accept_event()


func _draw() -> void:
	# Cincin fokus untuk navigasi keyboard
	if has_focus():
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_corner_radius_all(int(minf(size.x, size.y) / 2.0))
		sb.set_border_width_all(3)
		sb.border_color = Color(1, 1, 1, 0.95)
		sb.expand_margin_left = 4
		sb.expand_margin_right = 4
		sb.expand_margin_top = 4
		sb.expand_margin_bottom = 4
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
