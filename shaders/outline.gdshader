shader_type spatial;
// E32 描边(主人方案: 活体默认+场景白名单): Inverted Hull法线外扩——同mesh克隆壳沿法线外推, 只画背面, 纯黑
// 学术/业界: cel-shading标准描边(back-face growth/inverted hull, Arc System Works渲染栈同款); 正交投影下外推量=世界米/PPU恒定1屏幕像素
// cull_front=剔前面只画背面=外扩壳的内壁即轮廓环(GLSL注释必须//, #是GDScript的——三禁再犯第4次, 入档)
render_mode unshaded, cull_front;

uniform float width_m = 0.055;  // 外扩米数(引擎按视野喂: cam.size/270=1屏幕像素)
uniform vec4 line_color = vec4(0.04, 0.04, 0.06, 1.0);

void vertex() {
	VERTEX += NORMAL * width_m;
}

void fragment() {
	ALBEDO = line_color.rgb;
}
