shader_type canvas_item;
uniform sampler2D lut : filter_linear;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform int slices = 32;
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
	COLOR = vec4(mix(c, graded, intensity), t.a);
}
