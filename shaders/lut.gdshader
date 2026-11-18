shader_type canvas_item;
uniform sampler2D lut : filter_linear;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform int slices = 32;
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
	// 3D LUT 条带采样: x=红(片内横轴), y=绿, 片序=蓝; 双片线性插值
	float s = c.b * float(slices - 1);
	float s0 = floor(s);
	float s1 = min(s0 + 1.0, float(slices - 1));
	float fw = s - s0;
	vec2 uv0 = vec2((s0 * float(slices) + c.r * (float(slices)-1.0) + 0.5) / float(slices * slices), (c.g * (float(slices)-1.0) + 0.5) / float(slices));
	vec2 uv1 = vec2((s1 * float(slices) + c.r * (float(slices)-1.0) + 0.5) / float(slices * slices), (c.g * (float(slices)-1.0) + 0.5) / float(slices));
	vec3 g0 = texture(lut, uv0).rgb;
	vec3 g1 = texture(lut, uv1).rgb;
	vec3 graded = mix(g0, g1, fw);
	vec3 outc = mix(c, graded, intensity);
	if (quantize > 0.5) {
		vec2 pc = floor(UV / TEXTURE_PIXEL_SIZE);
		if (dither > 0.01) { outc += (bayer4(pc) - 0.5) / quantize * dither; }
		outc = floor(outc * quantize) / quantize;
	}
	COLOR = vec4(outc, t.a);
}
