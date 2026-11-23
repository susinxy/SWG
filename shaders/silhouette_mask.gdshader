shader_type spatial;
// E35d: 遮罩专用——角色输出纯白alpha=1(不透明), 供剪影检测; 本体渲染仍走各自材质
render_mode unshaded;
void fragment() {
	ALBEDO = vec3(1.0);
	ALPHA = 1.0;
}
