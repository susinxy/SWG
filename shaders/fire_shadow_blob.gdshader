shader_type spatial;
// E66(12-28鬼影案终案): 篝火墙面假影——CPU沿光线投影到墙的四边形剪影, 零驱动依赖。
// 人形blob=头圆+躯干椭形, 硬边(step)=像素味; strength由代码按距离衰减喂。
render_mode unshaded, blend_mix, cull_disabled;
uniform float strength : hint_range(0.0, 1.0) = 0.55;
void fragment() {
	vec2 p = UV - vec2(0.5);
	// 头: 圆心(0, 0.30), 半径0.115 (UV域 y向上)
	float head = step(length(vec2(p.x * 1.0, (p.y - 0.30) * 1.0)), 0.115);
	// 躯干: 上窄下宽梯形+圆肩 (近似人形剪影)
	float body_w = mix(0.10, 0.16, smoothstep(0.2, -0.45, p.y));
	float body = step(abs(p.x), body_w) * step(-0.46, p.y) * step(p.y, 0.19);
	// 腿: 两条, 中间开缝
	float leg_w = step(0.035, abs(p.x));
	float legs = step(abs(p.x), 0.10) * step(-0.50, p.y) * step(p.y, -0.20) * leg_w;
	float m = max(head, max(body, legs));
	// 手臂斜摆(简单一条)
	float arm = step(abs(p.x * 1.1 + (p.y - 0.05) * 0.55), 0.055) * step(0.05, abs(p.x)) * step(abs(p.x), 0.24) * step(-0.05, p.y) * step(p.y, 0.16);
	m = max(m, arm);
	if (m < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = strength;
}
