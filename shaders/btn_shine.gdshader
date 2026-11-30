shader_type canvas_item;
// Kilau yang menyapu tombol (hanya pada piksel tombol). COLOR sudah berisi tekstur x modulate.

uniform float progress = -0.5;
uniform float band_width = 0.14;
uniform float strength = 0.55;

void fragment() {
	vec4 c = COLOR;
	float d = (UV.x + UV.y * 0.35) - progress;
	float band = smoothstep(band_width, 0.0, abs(d));
	c.rgb += vec3(1.0, 0.97, 0.85) * band * strength * c.a;
	COLOR = c;
}
