shader_type spatial;
// E33 3D→2D像素化(主人方案: 活体默认/场景白名单)
// 原理=UV吸附采样: 每格取一个色=大色块平涂; 描边由pixelize_line壳负责
// E33g10教训: 顶点量化/蒙皮声明全是弯路——ShaderMaterial用于蒙皮mesh引擎自动处理骨骼, 塌团真身另有他因(见m0_main E33g10注)
render_mode unshaded;

uniform sampler2D char_tex : filter_nearest;
uniform float grid_m = 0.055;
uniform float uv_cells = 48.0;

void fragment() {
	vec2 uvq = (floor(UV * uv_cells) + vec2(0.5)) / uv_cells;
	vec4 t = texture(char_tex, uvq);
	ALBEDO = t.rgb;
}
