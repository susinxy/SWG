shader_type spatial;
// E35z12b(主人Intel实机+容器二跑都逮到): 真凶=spatial shader写COLOR(那是canvas_item的输出)——"Constants cannot be modified"; spatial正确输出=ALBEDO+ALPHA
// 结构化面着色: 明暗=法线朝向(顶1.00/东西侧0.72/南北端0.62), 与太阳**方向**解耦(E35z10主人判决)
// 12-26影子案终案: 旧版无light()环=不受光也不投影(unshaded同罪)——楼与地面双双"影聋"30天。
// 现加自定义light(): 面色×(日光×影衰减ATTENUATION+环境光)——立体感仍由面权重定, 但太阳投影在地面上真实落下。
uniform vec3 base_color = vec3(0.5);
uniform float top_k = 1.0;
uniform float side_k = 0.72;
uniform float cap_k = 0.62;
varying vec3 facet;
void fragment() {
	// E35z12d: NORMAL=视空间, 回世界须乘INV_VIEW_MATRIX(乘MODEL_MATRIX无效=仍0.000); 视→世界一步到位
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float up = step(0.7, n.y);                 // 1=顶面
	float ns = step(abs(n.x), abs(n.z));       // 1=南北向(端面)
	float k = mix(mix(side_k, cap_k, ns), top_k, up);
	facet = base_color * k;
	ALBEDO = facet;
	ALPHA = 1.0;
}
void light() {
	// ATTENUATION 含方向光阴影图采样=太阳影真身; AMBIENT=环境光(夜间档自动变暗, 光影档联动天然保持)
	// 12-26追案(主人v310/v311两次报"墙面无火影"): Godot规则=方向光影已并入ATTENUATION, 但点光/聚光阴影在独立变量SHADOW里——
	// 旧版不乘SHADOW=墙面结构上对篝火影全聋(地面ground.gdshader无自定义light()故地面火影一直正常, 现象完全吻合)。方向光时SHADOW=1.0, 乘之无副作用。
	// E66(12-28鬼影终案): 撤出*SHADOW——墙面不再消费点光阴影图(Intel真机接收端滞留=鬼影载体);
	// 墙上的篝火影改由CPU假影quad承担(fire_shadow_blob.gdshader), 太阳影仍在ATTENUATION里不受影响。
	DIFFUSE_LIGHT += facet * LIGHT * ATTENUATION;
	AMBIENT_LIGHT += facet * AMBIENT;
}
