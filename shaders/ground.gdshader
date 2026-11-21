shader_type spatial;
// E19g 地面相位钉格: 相机连续(零judder)+地面纹理相位量化到屏幕像素网格(零沸腾)
// E20修正(主人v129"地面跟角色一起动"实锤): 相位计算必须在vertex阶段——VERTEX在fragment阶段无效, 曾致wq=常量=纹理钉死在屏幕上不流=无相对运动
render_mode cull_disabled;
uniform sampler2D tex : filter_nearest, repeat_enable;
uniform float tiles = 24.75;
uniform vec2 ppu = vec2(18.0, 15.438);
varying vec2 wq;
void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wq = (floor(wpos.xz * ppu) + vec2(0.5, 0.5)) / ppu;  // 顶点级钉格: 每顶点的世界位量化到屏幕像素中心
}
void fragment() {
	vec2 uv = wq * tiles / 44.0;
	vec3 c = texture(tex, uv).rgb;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
