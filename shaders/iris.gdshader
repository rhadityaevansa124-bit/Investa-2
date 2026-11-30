shader_type canvas_item;
// Tirai bulat: gelap di luar lingkaran, transparan di dalam (untuk buka/tutup layar).
// radius dalam satuan tinggi layar; 0 = tertutup penuh, >= 1.2 = terbuka penuh.

uniform float radius = 0.0;
uniform float softness = 0.10;
uniform vec2 center = vec2(0.5, 0.5);
uniform float aspect = 1.7778;
uniform vec4 tint : source_color = vec4(0.07, 0.04, 0.16, 1.0);

void fragment() {
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	float a = smoothstep(radius, radius + softness, length(d));
	COLOR = vec4(tint.rgb, a * tint.a);
}
