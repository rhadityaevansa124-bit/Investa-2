shader_type canvas_item;
// Kilau yang menyapu tombol "Main" pada kartu wilayah.
// Hanya piksel hijau (badan tombol) yang berkilau, sehingga sudut krem di sekitarnya tidak ikut menyala.

// Wilayah atlas pada tekstur induk (x, y, lebar, tinggi dalam satuan UV). Pada AtlasTexture,
// UV mengikuti seluruh gambar induk, jadi harus dinormalkan dulu ke 0..1 pada tombol.
uniform vec4 uv_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float progress = -0.5;
uniform float band_width = 0.16;
uniform float strength = 0.75;

void fragment() {
	vec4 c = COLOR;
	float green_mask = smoothstep(0.08, 0.22, c.g - c.r);
	vec2 local_uv = (UV - uv_region.xy) / uv_region.zw;
	float d = (local_uv.x + local_uv.y * 0.35) - progress;
	float band = 1.0 - smoothstep(0.0, band_width, abs(d));
	c.rgb += vec3(1.0, 0.98, 0.85) * band * strength * green_mask;
	COLOR = c;
}
