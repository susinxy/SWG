shader_type spatial;
render_mode unshaded;
// E35z10(主人设计判决: 立体感不得依赖太阳方向): 面级结构化着色——明暗层次由法线朝向决定, 与光源彻底解耦
// 顶面(法线y>0.7)=1.00 | 竖面=0.72 | 端面与侧面同属竖面, 靠长轴方向再分层: 沿墙长轴端面0.62, 侧面0.72
uniform vec3 base_color = vec3(0.5);
uniform float top_k = 1.0;
uniform float side_k = 0.72;
uniform float cap_k = 0.62;
void fragment() {
	vec3 n = NORMAL;  // 世界法线
	float k;
	if (n.y > 0.7) {
		k = top_k;
	} else if (abs(n.x) > abs(n.z)) {
		k = side_k;  // 东西向面
	} else {
		k = cap_k;   // 南北向面(端面)
	}
	COLOR = vec4(base_color * k, 1.0);
}
