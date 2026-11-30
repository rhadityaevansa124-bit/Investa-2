shader_type canvas_item;
// Kilau yang menyapu logo (hanya pada piksel logo, bukan transparan).

uniform float progress = -0.5;
uniform float band_width = 0.16;
uniform float strength = 0.65;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float d = (UV.x + UV.y * 0.35) - progress;
	float band = smoothstep(band_width, 0.0, abs(d));
	c.rgb += vec3(1.0, 0.97, 0.85) * band * strength * c.a;
	COLOR = c;
}
