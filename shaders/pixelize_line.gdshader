shader_type spatial;
// E33 档3描边壳: 法线外扩+只画背面=黑环
render_mode unshaded, cull_front;

uniform float grid_m = 0.055;
uniform vec4 line_color = vec4(0.04, 0.04, 0.06, 1.0);

void vertex() {
	VERTEX += NORMAL * grid_m * 1.6;
	POSITION.z += 0.0002 * POSITION.w;  // E34e: 同深度后推(接缝黑线消除)
}

void fragment() {
	ALBEDO = line_color.rgb;
}
