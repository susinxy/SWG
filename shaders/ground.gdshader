shader_type spatial;
// E19g 地面相位钉格(Retro Bar思路, 相机回连续后的沸腾接管者): 世界像素网格(18/15.438)内量化采样相位
// 纹理密度配成屏幕x密度整数倍(36=2×18px/m): 水平方向纹理相位严格整数; z方向斜俯视无理数压缩, 量化误差<1纹理px
// 光照保留(光池要打在地上): 只钉采样相位, 不钉ALBEDO亮度
render_mode cull_disabled;
uniform sampler2D tex : filter_nearest, repeat_enable;
uniform float tiles = 24.75;
uniform vec2 ppu = vec2(18.0, 15.438);
void fragment() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 snapped = floor(wpos.xz * ppu) + vec2(0.5, 0.5);  // 钉到屏幕像素中心
	vec2 uv = (snapped / ppu) * tiles / 44.0;               // 回米制→UV(44m/tiles块=36px/m纹理)
	vec3 c = texture(tex, uv).rgb;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
