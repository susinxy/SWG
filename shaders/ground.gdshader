shader_type spatial;
// E13v7: 像素地表——repeat/nearest 焊死在采样提示, 不赌导入参数; ALBEDO 吃光照=光池自然打在草地上
uniform sampler2D tex : filter_nearest, repeat_enable;
uniform float tiles = 22.0;
void fragment() {
	ALBEDO = texture(tex, UV * tiles).rgb;
	ROUGHNESS = 1.0;
}
