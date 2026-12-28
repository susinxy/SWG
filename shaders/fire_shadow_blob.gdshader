shader_type spatial;
// E66(12-28鬼影案终案): 篝火假影——CPU沿光线投影的剪影quad, 零驱动依赖。
// 墙面模式=人形blob(头圆+躯干+腿+臂); 地面模式=脚锚定椭圆拖尾(近端宽远端窄, 尾端渐淡)。
// 硬边(step)=像素味; strength由代码按距离衰减喂。单出口结构(v1的return写法在compat下有白块疑云, 12-28)。
render_mode unshaded, blend_mix, cull_disabled;
uniform float strength : hint_range(0.0, 1.0) = 0.55;
uniform float ground_mode : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 p = UV - vec2(0.5);
	float m = 0.0;
	float a = strength;
	if (ground_mode > 0.5) {
		float ty = p.y + 0.5;
		float taper = mix(0.42, 0.16, ty);
		m = step(length(vec2(p.x / max(taper, 0.02), (ty - 0.45) / 0.55)), 1.0);
		a = strength * (1.0 - ty * 0.45);
	} else {
		// 头
		float head = step(length(vec2(p.x, p.y - 0.30)), 0.115);
		// 躯干
		float body_w = mix(0.10, 0.16, smoothstep(0.2, -0.45, p.y));
		float body = step(abs(p.x), body_w) * step(-0.46, p.y) * step(p.y, 0.19);
		// 腿
		float leg_w = step(0.035, abs(p.x));
		float legs = step(abs(p.x), 0.10) * step(-0.50, p.y) * step(p.y, -0.20) * leg_w;
		// 手臂
		float arm = step(abs(p.x * 1.1 + (p.y - 0.05) * 0.55), 0.055) * step(0.05, abs(p.x)) * step(abs(p.x), 0.24) * step(-0.05, p.y) * step(p.y, 0.16);
		m = max(head, max(body, max(legs, arm)));
	}
	if (m < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = a;
}
