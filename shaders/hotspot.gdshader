shader_type canvas_item;
// Potongan tombol dari ilustrasi: dipotong berbentuk pil/lingkaran, bisa menyala saat hover,
// disapu kilau, dan dibuat abu-abu saat nonaktif.

uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float hover : hint_range(0.0, 1.0) = 0.0;
uniform float shine = -1.0;
uniform float gray : hint_range(0.0, 1.0) = 0.0;
uniform float glow : hint_range(0.0, 1.0) = 0.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = UV * rect_size - rect_size * 0.5;
	float r = min(rect_size.x, rect_size.y) * 0.5;
	float d = sd_round_box(p, rect_size * 0.5, r);
	float a = 1.0 - smoothstep(-1.0, 0.5, d);

	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l * 0.9 + 0.08), gray);
	c.rgb *= 1.0 + 0.10 * hover + 0.06 * glow;
	c.rgb += vec3(1.0, 0.96, 0.8) * 0.10 * hover * (1.0 - UV.y);

	float band = smoothstep(0.13, 0.0, abs((UV.x + UV.y * 0.25) - shine));
	c.rgb += vec3(1.0, 0.98, 0.9) * band * 0.55;

	COLOR = vec4(c.rgb, a);
}
