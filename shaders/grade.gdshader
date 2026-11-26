shader_type canvas_item;
uniform float dark_sat : hint_range(0.0, 2.0) = 1.0;
uniform float danger_boost : hint_range(0.0, 3.0) = 1.0;
uniform float quantize : hint_range(0.0, 64.0) = 0.0;
uniform float dither : hint_range(0.0, 1.0) = 0.0;
// E21(主人22:36批准·纯加法): 美术色板档——palette_mode=0逐字节走旧路径(验收态保护), =1走OKLab最近色
uniform sampler2D mask_tex : filter_nearest, source_color;  // E35z19b: 遮罩是数据纹理(哨兵色不参与sRGB转换)——source_color按raw读取, 三渲染器色彩管理下判据一致(自动sRGB转换正是品红被搬动的通路)
uniform vec2 mask_size = vec2(480.0, 270.0);
uniform int outline_on = 1;  // E35剪影描边开关
uniform int palette_mode = 0;
uniform int toon_bands = 0;
uniform vec2 cam_grid = vec2(0.0, 0.0);  // E28: 世界像素相位(m0每帧喂 相机世界位×PPU), 抖动锚世界用  // E27i(主人批准小步①): 光照两档硬切(0=关, 2=亮/暗平涂, 像素画明暗分明)
uniform vec4 pal_rgb[24];   // 板原色(输出用)
uniform vec4 pal_lab[24];   // E21 P0修: 板色OKLab加载时CPU预计算(旧版每像素重算24次=150pow/片元, 4x窗口必掉帧)
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
float bayer4(vec2 pc) {
	int x = int(mod(pc.x, 4.0));
	int y = int(mod(pc.y, 4.0));
	return BAYER[y * 4 + x] / 16.0;
}
vec3 srgb2lin(vec3 c) {
	return mix(c / 12.92, pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), step(vec3(0.04045), c));
}
vec3 to_oklab(vec3 srgb) {
	vec3 l = srgb2lin(srgb);
	vec3 m = vec3(0.4122214708 * l.r + 0.5363325363 * l.g + 0.0514459929 * l.b,
		0.2119034982 * l.r + 0.6806995451 * l.g + 0.1073969566 * l.b,
		0.0883024619 * l.r + 0.2817188376 * l.g + 0.6299787005 * l.b);
	m = vec3(sign(m.x) * pow(abs(m.x), 1.0 / 3.0), sign(m.y) * pow(abs(m.y), 1.0 / 3.0), sign(m.z) * pow(abs(m.z), 1.0 / 3.0));  // Godot4着色器无cbrt(编译失败静默回退=色板失效真身), 用sign+pow立方根
	return vec3(0.2104542553 * m.x + 0.7936177850 * m.y - 0.0040720468 * m.z,
		1.9779984951 * m.x - 2.4285922050 * m.y + 0.4505937099 * m.z,
		0.0259040371 * m.x + 0.7827717662 * m.y - 0.8086757660 * m.z);
}
vec3 nearest_pal(vec3 c) {
	vec3 lab = to_oklab(c);  // 每片元仅此一次(6 pow)
	float bd = 1e20;
	int bi = 0;
	for (int i = 0; i < pal_lab.length(); i++) {  // P1-2: 上界用length()不硬编码
		vec3 dd = lab - pal_lab[i].xyz;
		float d = dot(dd, dd) + 0.35 * dd.x * dd.x;  // P2-1修: 纯平方加权(量纲一致)
		if (d < bd) {
			bd = d;
			bi = i;
		}
	}
	return pal_rgb[bi].rgb;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec3 c = t.rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float dark = 1.0 - clamp(lum * 2.5, 0.0, 1.0);
	c = mix(c, vec3(lum), dark * (1.0 - clamp(dark_sat, 0.0, 1.0)));
	float redness = clamp(c.r - max(c.g, c.b), 0.0, 1.0);
	c.r *= 1.0 + redness * (danger_boost - 1.0);
	c.g *= 1.0 - redness * (danger_boost - 1.0) * 0.25;
	c.b *= 1.0 - redness * (danger_boost - 1.0) * 0.25;
	if (toon_bands >= 2) {
		// E27i2: 只切"中间调"(0.30-0.62)成两档——暗角(夜景氛围)与亮面(篝火/光池)不动, 渐变带不再被切出噪点云
		float tl = dot(c, vec3(0.299, 0.587, 0.114));
		if (tl > 0.30 && tl < 0.62) {
			c = c * mix(0.58, 1.0, step(0.42, tl));  // E31修: GLSL无python式三元(我又一次把别的语言语法当它的——编译炸静默回退灰屏)
		}
	}
	bool is_ring = false;
	if (outline_on == 1) {
		// E35h哨兵法(主人v179"高配有描边低配没有"定案): 遮罩弃alpha依赖——GL兼容渲染器离屏帧缓冲alpha通道在不同Windows驱动不可靠(Vulkan总保留/我的容器Mesa有alpha故测不出), RGB全渲染器保真
		// 实体=与品红哨兵色距离>0.15; 环=我非实体且4邻有实体(1px外轮廓, 体内物理无线)
		vec3 SENT = vec3(1.0, 0.0, 1.0);  // 哨兵回品红(端点色, 配source_color raw读取=三渲染器一致)
		vec2 mpx = vec2(1.0 / mask_size.x, 1.0 / mask_size.y);
		float d_self = distance(texture(mask_tex, UV).rgb, SENT);
		if (d_self < 0.15) {
			float dp = distance(texture(mask_tex, UV + vec2(mpx.x, 0.0)).rgb, SENT);
			float dn = distance(texture(mask_tex, UV - vec2(mpx.x, 0.0)).rgb, SENT);
			float du = distance(texture(mask_tex, UV + vec2(0.0, mpx.y)).rgb, SENT);
			float dd = distance(texture(mask_tex, UV - vec2(0.0, mpx.y)).rgb, SENT);
			is_ring = max(max(dp, dn), max(du, dd)) > 0.15;
		}
	}
	// E35b: Godot fragment()不许return(第78行实锤)——is_ring延后到末尾COLOR赋值处分支
	if (palette_mode == 1) {
		// E28沸腾根治(主人v147"不敢让你优化"之问的正解): 抖动图案锚世界网格——相机移动时图案随地 rigid 流走, 不再屏幕钉死爬相位
		// 前提: 相机x/z网格吸附(m0_main E20)使 屏幕像素↔世界像素 一一对应, 此式即v122验收态的机制本尊
		vec2 pc = floor((UV / TEXTURE_PIXEL_SIZE) + vec2(cam_grid.x, cam_grid.y));
		vec3 L = vec3(0.299, 0.587, 0.114);
		vec2 tp = TEXTURE_PIXEL_SIZE;
		float l0 = dot(c, L);
		float spread = max(max(max(l0, dot(texture(TEXTURE, UV + vec2(tp.x, 0.0)).rgb, L)), dot(texture(TEXTURE, UV - vec2(tp.x, 0.0)).rgb, L)), max(dot(texture(TEXTURE, UV + vec2(0.0, tp.y)).rgb, L), dot(texture(TEXTURE, UV - vec2(0.0, tp.y)).rgb, L))) - min(min(min(l0, dot(texture(TEXTURE, UV + vec2(tp.x, 0.0)).rgb, L)), dot(texture(TEXTURE, UV - vec2(tp.x, 0.0)).rgb, L)), min(dot(texture(TEXTURE, UV + vec2(0.0, tp.y)).rgb, L), dot(texture(TEXTURE, UV - vec2(0.0, tp.y)).rgb, L)));
		float gw = clamp((spread - 0.015) * 30.0, 0.0, 1.0);
		c += (bayer4(pc) - 0.5) * 0.06 * dither * gw;
		c = nearest_pal(clamp(c, vec3(0.0), vec3(1.0)));
	} else if (quantize > 0.5) {
		vec2 pc = floor(UV / TEXTURE_PIXEL_SIZE);
		if (dither > 0.01) { c += (bayer4(pc) - 0.5) / quantize * dither; }
		c = floor(c * quantize) / quantize;
	}
	if (is_ring) {
		// E35z17: 环色压到全黑(0.04在亮橙地面上被色板搬走=近火"无描边"真身); 全黑+色板首档#0d1117吸附稳定
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		COLOR = vec4(c, t.a);
	}
}
