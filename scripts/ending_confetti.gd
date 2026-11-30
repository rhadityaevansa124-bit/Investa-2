extends Node2D
## Partikel confetti sederhana, tidak membutuhkan tekstur tambahan.

var pieces: Array[Dictionary] = []
var palette := [
	Color("ffd447"), Color("ff6b6b"), Color("65d6ff"),
	Color("9be564"), Color("c58bff"), Color("ff9fcb")
]

func _ready() -> void:
	for i in 95:
		pieces.append({
			"pos": Vector2(randf_range(0.0, 1280.0), randf_range(-760.0, 720.0)),
			"speed": randf_range(90.0, 230.0),
			"size": Vector2(randf_range(5.0, 10.0), randf_range(8.0, 15.0)),
			"phase": randf_range(0.0, TAU),
			"color": palette[randi_range(0, palette.size() - 1)]
		})

func _process(delta: float) -> void:
	for piece in pieces:
		var p: Vector2 = piece["pos"]
		p.y += float(piece["speed"]) * delta
		p.x += sin(Time.get_ticks_msec() / 500.0 + float(piece["phase"])) * 24.0 * delta
		if p.y > 740.0:
			p.y = randf_range(-100.0, -20.0)
			p.x = randf_range(0.0, 1280.0)
		piece["pos"] = p
	queue_redraw()

func _draw() -> void:
	for piece in pieces:
		var p: Vector2 = piece["pos"]
		var sz: Vector2 = piece["size"]
		var angle := sin(Time.get_ticks_msec() / 300.0 + float(piece["phase"])) * 0.7
		draw_set_transform(p, angle, Vector2.ONE)
		draw_rect(Rect2(-sz.x * 0.5, -sz.y * 0.5, sz.x, sz.y), piece["color"])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
