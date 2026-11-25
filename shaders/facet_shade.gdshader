shader_type spatial;
render_mode unshaded;
// E35z12b(主人Intel实机+容器二跑都逮到): 真凶=spatial shader写COLOR(那是canvas_item的输出)——"Constants cannot be modified"; spatial正确输出=ALBEDO+ALPHA
// 结构化面着色: 明暗=法线朝向(顶1.00/东西侧0.72/南北端0.62), 与光源解耦
uniform vec3 base_color = vec3(0.5);
uniform float top_k = 1.0;
uniform float side_k = 0.72;
uniform float cap_k = 0.62;
void fragment() {
	// E35z12d: NORMAL=视空间, 回世界须乘INV_VIEW_MATRIX(乘MODEL_MATRIX无效=仍0.000); 视→世界一步到位
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float up = step(0.7, n.y);                 // 1=顶面
	float ns = step(abs(n.x), abs(n.z));       // 1=南北向(端面)
	float k = mix(mix(side_k, cap_k, ns), top_k, up);
	ALBEDO = base_color * k;
	ALPHA = 1.0;
}
