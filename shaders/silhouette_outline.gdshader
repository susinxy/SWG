shader_type canvas_item;
// E35剪影描边(主人v176七版反思的路线切换): 遮罩外扩检测——只在与身体相邻的外部像素画黑
// 输入: mask=角色层单独渲染的alpha遮罩(层分离=白名单语义); 主画面正常合成
// 数学保证: 黑只出现在"剪影外1px环", 体内/接缝物理不可能有线(那是alpha内部)
uniform sampler2D mask_tex : filter_nearest;
uniform vec2 mask_size = vec2(480.0, 270.0);
uniform vec4 line_color = vec4(0.04, 0.04, 0.06, 1.0);

void fragment() {
	vec2 px = vec2(1.0 / mask_size.x, 1.0 / mask_size.y);
	// 自身剪影: 直接画主画面
	float a_self = texture(mask_tex, UV).a;
	// 外环检测: 我透明但4邻(十字)有实体=剪影外缘1px
	if (a_self < 0.5) {
		float n := max(max(texture(mask_tex, UV + vec2(px.x, 0.0)).a, texture(mask_tex, UV - vec2(px.x, 0.0)).a),
			max(texture(mask_tex, UV + vec2(0.0, px.y)).a, texture(mask_tex, UV - vec2(0.0, px.y)).a))
		if (n > 0.5) {
			COLOR = line_color;
			return;
		}
		COLOR = texture(TEXTURE, UV);
		return;
	}
	COLOR = texture(TEXTURE, UV);
}
