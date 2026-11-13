shader_type canvas_item;
uniform vec3 top_color : source_color = vec3(0.21, 0.17, 0.35);
uniform vec3 mid_color : source_color = vec3(0.51, 0.31, 0.40);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.96, 0.75);
uniform int bands : hint_range(1, 24) = 6;
void fragment() {
	// 竖直分色带渐变(取证自隔离区夕阳: 紫→金)
	float y = clamp(UV.y, 0.0, 0.999);
	float b = floor(y * float(bands)) / float(bands);
	vec3 c;
	if (b < 0.5) { c = mix(top_color, mid_color, b * 2.0); }
	else { c = mix(mid_color, horizon_color, (b - 0.5) * 2.0); }
	COLOR = vec4(c, 1.0);
}
