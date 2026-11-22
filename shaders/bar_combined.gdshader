shader_type spatial;
// E17b 单quad血条(黑框/填充/白闪全在shader内, 两quad错位结构性根除)
// E17b2: 原unshaded+COLOR写法无效(unshaded是光照模型, 输出必须ALBEDO; COLOR被引擎忽略=血条画成默认灰板)
// E25i根因案结: no_depth_test是2D渲染模式混进3D shader=编译失败=全部条退灰0.7
// (昨晚6轮试错的总根——一行SHADER ERROR从第一轮就在日志里, 我没看。shader注释必须//, #是GDScript的)
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float ratio = 1.0;
uniform float flash = 0.0;
uniform vec4 bar_color = vec4(0.85, 0.2, 0.2, 1.0);
uniform vec4 glow_color = vec4(0.0, 0.0, 0.0, 0.0);  // E25e: 非零时整条直接发此色(绕开uv/光照/色板三关, 韧性条高亮青)
uniform vec4 frame_color = vec4(0.08, 0.08, 0.1, 1.0);
void fragment() {
	// E25d: 纯发光档(不写深度不被遮罩压暗)——旧档光照+色板吸附双重压暗=韧性条"墨块"真身

	vec2 uv = UV;
	float edge = 0.07;
	vec4 c = frame_color;
	if (uv.x > edge && uv.x < edge + ratio * (1.0 - 2.0 * edge) && uv.y > edge && uv.y < 1.0 - edge) {
		c = bar_color;
	}
	c = mix(c, vec4(1.0, 1.0, 1.0, 1.0), clamp(flash, 0.0, 1.0));
	if (glow_color.a > 0.01 && uv.y < 0.5) {  // E25h: glow限下半带——glow_color经LUT被推成灰(0.7), 整条直涂=灰条真身; 半带保留可辨识度
		c = glow_color;
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
	EMISSION = c.rgb * 0.85;  // E25d: 自发光=青色在任何后处理后仍亮
}
