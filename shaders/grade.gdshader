shader_type canvas_item;
uniform float dark_sat : hint_range(0.0, 2.0) = 1.0;
uniform float danger_boost : hint_range(0.0, 3.0) = 1.0;
uniform float quantize : hint_range(0.0, 64.0) = 0.0;
uniform float dither : hint_range(0.0, 1.0) = 0.0;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
float bayer4(vec2 pc) {
	int x = int(mod(pc.x, 4.0));
	int y = int(mod(pc.y, 4.0));
	return BAYER[y * 4 + x] / 16.0;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec3 c = t.rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float dark = 1.0 - clamp(lum * 2.5, 0.0, 1.0);
	c = mix(c, vec3(lum), dark * (1.0 - clamp(dark_sat, 0.0, 1.0)));
	float redness = clamp(c.r - max(c.g, c.b), 0.0, 1.0);
	c.r *= 1.0 + redness * (danger_boost - 1.0);
	c.g *= 1.0 - redness * (danger_boost - 1.0) * 0.25;
	c.b *= 1.0 - redness * (danger_boost - 1.0) * 0.25;
	if (quantize > 0.5) {
		vec2 pc = floor(UV / TEXTURE_PIXEL_SIZE);
		if (dither > 0.01) { c += (bayer4(pc) - 0.5) / quantize * dither; }
		c = floor(c * quantize) / quantize;
	}
	COLOR = vec4(c, t.a);
}
