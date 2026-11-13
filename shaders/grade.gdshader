shader_type canvas_item;
uniform float dark_sat : hint_range(0.0, 2.0) = 1.0;
uniform float danger_boost : hint_range(0.0, 3.0) = 1.0;
uniform float quantize : hint_range(0.0, 64.0) = 0.0;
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
	if (quantize > 0.5) { c = floor(c * quantize) / quantize; }
	COLOR = vec4(c, t.a);
}
