shader_type canvas_item;
// Animasi halus untuk gambar latar wilayah (tanpa mengubah gambarnya).
//  - sway      : pohon/dedaunan di bagian atas gambar bergoyang tertiup angin
//  - water_amp : pita air (laut) beriak ke samping
// Semua nilai dalam satuan UV (0..1 lebar/tinggi gambar). Nilai 0 = efek mati.

uniform float sway = 0.005;
uniform float sway_speed = 1.0;
uniform float water_amp = 0.0;
uniform float water_top = 0.56;
uniform float water_bottom = 0.84;
uniform float water_speed = 1.7;

void fragment() {
	vec2 uv = UV;

	// Dekat tepi kiri/kanan gambar goyangan dipudarkan, supaya sambungan
	// antar salinan latar (yang dicerminkan) tidak terlihat retak.
	float edge = smoothstep(0.0, 0.06, UV.x) * (1.0 - smoothstep(0.94, 1.0, UV.x));

	// Makin ke atas makin kuat (batang tetap, tajuk pohon yang bergoyang).
	float h = 1.0 - smoothstep(0.0, 0.7, UV.y);
	float wind = sin(TIME * sway_speed + UV.y * 5.0 + UV.x * 3.0)
			+ 0.5 * sin(TIME * sway_speed * 1.7 + UV.x * 9.0 + UV.y * 2.0);
	float flutter = sin(TIME * sway_speed * 3.3 + UV.x * 42.0 + UV.y * 31.0);
	uv.x += (wind + 0.25 * flutter) * sway * h * h * edge;
	uv.y += 0.35 * sin(TIME * sway_speed * 1.3 + UV.x * 7.0) * sway * h * h * edge;

	// Air: riak mendatar, makin dekat ke penonton makin besar.
	float span = max(water_bottom - water_top, 0.001);
	float depth = clamp((UV.y - water_top) / span, 0.0, 1.0);
	float mask = smoothstep(water_top, water_top + 0.03, UV.y)
			* (1.0 - smoothstep(water_bottom - 0.04, water_bottom, UV.y));
	float ripple = sin(UV.y * 230.0 + TIME * water_speed + UV.x * 14.0)
			+ 0.5 * sin(UV.y * 95.0 - TIME * water_speed * 0.7 + UV.x * 6.0);
	uv.x += ripple * water_amp * mask * (0.35 + 0.65 * depth);

	COLOR = texture(TEXTURE, uv);
}
