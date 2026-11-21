shader_type canvas_item;
// E21 像素化升级研究(主人22:26指令): 固定美术色板+OKLab感知空间最近色量化 — Celeste/Eastward业界标准
// 路线: 原3D渲染 → (LUT调色在前) → Bayer有序抖动 → 色板最近色量化(最后一步, 输出色必落板内)
// 开关: palette_on=0 走旧通用quantize档; =1 走色板档(主人拍板后定装)

uniform float dark_sat : range(0.0, 2.0) = 1.0;
uniform float danger_boost : range(0.0, 3.0) = 1.0;
uniform float quantize : range(0.0, 64.0) = 0.0;
uniform float dither : range(0.0, 1.0) = 0.0;
uniform bool palette_on = false;
uniform vec4 pal[24]; // 江湖24色板(表驱动, 换板=换风格)

const float BAYER[16] = float([0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0]);

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), step(vec3(0.04045), c));
}
vec3 linear_to_srgb(vec3 c) {
	return mix(c * 12.92, vec3(1.055) * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - vec3(0.055), step(vec3(0.0031308), c));
}
// OKLab: 感知均匀色空间, 最近色匹配符合人眼
vec3 to_oklab(vec3 srgb) {
	vec3 l = srgb_to_linear(srgb);
	float l_ = 0.4122214708 * l.r + 0.5363325363 * l.g + 0.0514459929 * l.b;
	float m_ = 0.2119034982 * l.r + 0.6806995451 * l.g + 0.1073969566 * l.b;
	float s_ = 0.0883024619 * l.r + 0.2817188376 * l.g + 0.6299787005 * l.b;
	l_ = cbrt(l_); m_ = cbrt(m_); s_ = cbrt(s_);
	return vec3(
		0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
		1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
		0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_);
}
vec3 from_oklab(vec3 lab) {
	float l_ = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z;
	float m_ = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z;
	float s_ = lab.x - 0.0894843775 * lab.y - 1.2914855480 * lab.z;
	l_ = l_ * l_ * l_; m_ = m_ * m_ * m_; s_ = s_ * s_ * s_;
	vec3 l = vec3(
		4.0767416621 * l_ - 3.3077115913 * m_ + 0.2305045240 * s_,
		-1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
		-0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_);
	return clamp(linear_to_srgb(l), vec3(0.0), vec3(1.0));
}

float bayer4(vec2 pc) {
	int x = int(mod(pc.x, 4.0));
	int y = int(mod(pc.y, 4.0));
	return BAYER[y * 4 + x] / 16.0;
}

vec3 nearest_in_palette(vec3 c) {
	vec3 lab = to_oklab(c);
	float best = 1e9;
	vec3 out = pal[0].rgb;
	for (int i = 0; i < 24; i++) {
		vec3 pl = to_oklab(pal[i].rgb);
		float d = distance_squared(lab, pl) + 0.12 * absf(lab.x - pl.x); // 亮度差加权(业界做法: 优先保明度)
		if (d < best) { best = d; out = pal[i].rgb; }
	}
	return out;
}

void fragment() {
	vec2 pc = floor(UV / TEXTURE_PIXEL_SIZE);
	vec3 c = texture(TEXTURE, pc * TEXTURE_PIXEL_SIZE + TEXTURE_PIXEL_SIZE * 0.5).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	// 危险增强(低血泛红)
	float redness = clamp(c.r - max(c.g, c.b), 0.0, 1.0);
	c.g -= redness * (danger_boost - 1.0) * 0.25;
	c.b -= redness * (danger_boost - 1.0) * 0.25;
	// 暗部去饱和
	c = mix(c, vec3(lum), (1.0 - clamp(lum * 2.5, 0.0, 1.0)) * (1.0 - clamp(dark_sat, 0.0, 1.0)));
	// Bayer有序抖动(量化前加偏)
	float db = (bayer4(pc) - 0.5);
	if (palette_on) {
		// 色板档: 抖动强度映射到明度微扰后最近色匹配
		float dl = db * dither * 0.06;
		c = clamp(c + vec3(dl), vec3(0.0), vec3(1.0));
		c = nearest_in_palette(c);
	} else if (quantize > 0.0) {
		c += db * dither / quantize;
		c = floor(c * quantize + vec3(0.5)) / quantize;
	}
	COLOR = vec4(c, texture(TEXTURE, UV).a);
}
