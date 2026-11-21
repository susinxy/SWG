shader_type spatial;
// E17b 单quad血条(黑框/填充/白闪全在shader内, 两quad错位结构性根除)
// E17b2: 原unshaded+COLOR写法无效(unshaded是光照模型, 输出必须ALBEDO; COLOR被引擎忽略=血条画成默认灰板)
render_mode unshaded, cull_disabled;
uniform float ratio = 1.0;
uniform float flash = 0.0;
uniform vec4 bar_color = vec4(0.85, 0.2, 0.2, 1.0);
uniform vec4 frame_color = vec4(0.08, 0.08, 0.1, 1.0);
void fragment() {
	vec2 uv = UV;
	float edge = 0.07;
	vec4 c = frame_color;
	if (uv.x > edge && uv.x < edge + ratio * (1.0 - 2.0 * edge) && uv.y > edge && uv.y < 1.0 - edge) {
		c = bar_color;
	}
	c = mix(c, vec4(1.0, 1.0, 1.0, 1.0), clamp(flash, 0.0, 1.0));
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
