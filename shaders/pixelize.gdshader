shader_type spatial;
// E33 3D→2D像素化(主人方案: 活体默认/场景白名单)
// 原理=屏幕像素格量化: 顶点级阶梯化(模型空间格=1屏幕像素世界宽)+片元级UV吸附采样
// 直接替换本体材质(不克隆壳——同体双mesh深度Z-fighting是档3首版无差别的真身)
render_mode unshaded;

uniform sampler2D char_tex : filter_nearest;
uniform float grid_m = 0.055;  // 顶点量化格(世界米, 引擎按视野喂=1屏幕像素)
uniform float uv_cells = 64.0;  // UV量化格数(2048贴图→64格≈每格32源像素, 匹配角色屏宽)

void vertex() {
	VERTEX = floor(VERTEX / grid_m + vec3(0.5)) * grid_m;
}

void fragment() {
	vec2 uvq = (floor(UV * uv_cells) + vec2(0.5)) / uv_cells;
	vec4 t = texture(char_tex, uvq);
	ALBEDO = t.rgb;
}
