shader_type canvas_item;
// Panel kaca buram (frosted glass): memburamkan apa yang ada di belakangnya.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 rect_size = vec2(420.0, 354.0);
uniform float radius = 40.0;
uniform vec4 tint : source_color = vec4(0.08, 0.28, 0.62, 0.42);
uniform float blur = 3.0;

float sd_round_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	float m = COLOR.a;
	vec2 p = UV * rect_size - rect_size * 0.5;
	float d = sd_round_box(p, rect_size * 0.5, radius);
	float a = 1.0 - smoothstep(-1.0, 1.0, d);
	vec3 bg = textureLod(screen_tex, SCREEN_UV, blur).rgb;
	vec3 col = mix(bg, tint.rgb, tint.a);
	col += vec3(0.12) * (1.0 - UV.y);                       // kilau lembut di bagian atas
	float rim = smoothstep(-4.0, -1.5, d) * (1.0 - smoothstep(-1.5, 0.5, d));
	col += vec3(rim * 0.45);                                // garis tepi terang
	COLOR = vec4(col, a * m);
}
