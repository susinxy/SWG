extends Node
const URScript = preload("res://scripts/core/unit_runtime.gd")
# M0 试玩场景 v2（队列②打击反馈版）：点地走、点木桩追击连砍、命中微顿+震屏+血条+破韧僵直
# DEMO=hit：脚本化走向木桩连砍并录帧

var force_visual := ""
var force_scale := -1.0
var force_yaw := -999.0
static func style_cfg() -> Dictionary:
	return GameCfg.style_cfg()

var sv: SubViewport
var cam: Camera3D
var player = null
var dummy = null
var _demo := false
var _normal := false
var _frames := 0
var _shots := 0
var _shot_dir := "hit"
var shake_t := 0.0
var base_ts := 1.0
var hud: CanvasLayer
var _aim_pt := Vector3.ZERO
var _trail_t := 0.0
var _fire_lights: Array = []
const FIRE_SHADOW_TEX := preload("res://art/fx/fire_shadow_human.png")  # E66 v320: 假影改"贴图+标准材质"(主人v319真机判"影子没形状"=自定义shader在Intel mobile上又白块——血泪教训: 主人机跑mobile, 我闸跑compat, 验证环境错位; 贴图路径=血条同款多年稳)
var _wall_aabbs: Array = []  # E66(12-28鬼影终案): 世界墙AABB名单, 假影射线求交用
var _fake_shadows: Dictionary = {}  # unit -> 剪影Quad节点(墙面)
var _fake_shadows_g: Dictionary = {}  # unit -> 地面径向影Quad
var _fake_shadow_mat = null
var _rmb_held := false
var feedback_label: Label = null
var hover_ring: MeshInstance3D = null
var _fatal_assets: Array = []
var _combat := false  # 切磋开关(主人16:02提案): 默认敌人不主动出手, T全场激活/收回
var legend_label: Label = null
var _sun_ref: DirectionalLight3D = null
var _settings_menu: SettingsMenu = null
var _foe_hud: CanvasLayer = null  # E26名牌2D化: 敌人血/韧条=屏幕层ColorRect(夜煞glb半透明在透明队列盖死3D条=队列层机制死结, 2D层一步终结)
var _foe_bars: Array = []
var _cf_fire: OmniLight3D = null
var _grade_mat: ShaderMaterial = null
var _ground_mat: ShaderMaterial = null  # E28f
var _ground_mesh_size := Vector2(44, 44)  # E33b
var _scene_id := "training"  # E30: 当前场景(表驱动)
var _scene_shadow_dist := 200.0  # E35z3: 场景影距(每次applied light都要重设——_apply_light_stage会重置引擎默认)
var _diag_mode := 0  # E35诊断轮: F12循环 C基线/A无影/B俯角35
var _cmp_pid := -1  # E35z16: F4对比实例pid
var _scene_regions: Array = []
var _scene_half := Vector2(22.0, 22.0)
var _last_spawn_pos := Vector3.ZERO
var _wave_cfg: Array = []
var _wave_i := 0
var _wave_quiet := 0.0
var _cur_region := ""
var region_label = null
var _light_stage := 1  # E19c: 0原3D/1像素/2像素夜景(月光+篝火)/3夜景+引擎shadow map实机验证
var corner_hud: CanvasLayer = null
var exp_label: Label = null          # E36: 常驻等级/经验条(成长可感知=系统的一部分, 主人11-27拍板)
var exp_fill: ColorRect = null
var levelup_label: Label = null
var levelup_t := 0.0
var char_panel: ColorRect = null
var panel_labels: Array = []
var corner_fills: Array = []
var _ui_font: Font = null  # 中文字体子集(11-18主人"没看见HUD"案: 默认字体无CJK=汉字全豆腐块)
var fx: FxSpawner = null
var demos: DemoRunners = null
var ir: InputRouter = null
var _fb_t := 0.0
var _rmb_t := 0.0
var _mouse_pos := Vector2.ZERO
var _mob_in := false
var _aiming := ""
var _aim_mesh = null
var units_all: Array = []
var seg_a: ColorRect
var seg_b: ColorRect
var seg_c: ColorRect
var playhead: ColorRect
var hud_label: Label
var state_label: Label
var cap_every := 3
var cap_total := 120

func _build_lights() -> void:
	var st := style_cfg()
	var preset: Dictionary = st.get("light_presets", {}).get(String(st.get("time_of_day", "day")), {})
	var sun := DirectionalLight3D.new()
	# E35s(主人v190三态截图定案): 立面暗带=投影影边缘随相机滑过——Godot默认shadow mesh锚相机, 移动时影texel重铺→影边扫过立面("全影/光滑/一半"三态=影边三种位置); 业界标准解=STABLE_FIT影texel钉死世界不跟相机
	sun.directional_shadow_mode = 2  # E35s: 2=STABLE_FIT(Godot4.7枚举探针实测: 0=16SPLITS 1=4SPLITS 2=STABLE_FIT)——影texel钉世界, 暗带不再随相机滑
	_sun_ref = sun  # E19c: F8光影档需引用
	# E35z6(端盖案定案): 58°俯角下南端盖dot=-0.03(掠射零照明)→发病; 45°dot=+0.39端盖恒亮; 主人红圈图=唯一可信靶子, 容器端盖差实测35°=0.118/58°=0.004
	# E35z9(主人机器引擎自报终结手算): 光行进=(±0.54,-0.71,-0.45)含z分量→墙两端盖(+z/-z法线)受光必一反号(一端亮一端黑)=随玩家位置变脸物理必然; 方位改±90°(光纯从东/西来, 水平分量垂直墙长轴): 两端盖dot同=0(同暗), 长侧面一明一暗=立体感恒在, 与玩家位置无关
	sun.rotation_degrees = Vector3(-45, 90, 0)
	# E19: shadow map实机验证开关(style.shadow_map)——真投影影vs blob影, 主人Windows上开一测定B轨存废
	sun.shadow_enabled = bool(st.get("shadow_map", false))
	sun.shadow_caster_mask = 3  # 12-26主人追案修: 旧值1把角色/剑(层2=outline层)从太阳投影资格里杀了——篝火光池里"角色经过有影"记忆即死于这行; 遮罩层物件本来就该投影(血条OL壳各有cast_off守卫)
	# E35v(主人v192"问题依旧"否决影距假设后重诊): 病根嫌疑=我自己0.02的bias(默认0.1)——bias过低=自影噪点(acne), 且acne图案随影texel滑过立面="干净暗带随移动滑动"完美吻合; v186已用俯角把明暗立体感正解解决, bias无需再压低——回默认0.1(探针实测默认值, 禁猜)
	# E35t(四张F10 diff定案): 默认max_distance40m+fade0.7=28米外影子淡出——玩家走动楼进出淡出带→立面影覆盖0%↔69%跳变("三态暗带"真身); 训练场44m全图影距覆盖+淡出推到95%
	# E35u: 影距不再写死——_load_scene按场景表对角线推导(换场景自动重算, 地图多大都不破)
	sun.directional_shadow_fade_start = 0.95
	if sun.shadow_enabled:
		print("SHADOWMAP ON (实机验证模式)")
	sun.light_energy = float(preset.get("sun_energy", 0.9))
	var sc: Array = preset.get("sun_color", [1, 1, 0.95])
	sun.light_color = Color(float(sc[0]), float(sc[1]), float(sc[2]))
	sv.add_child(sun)
	var we: WorldEnvironment = null
	for c in sv.get_children():
		if c is WorldEnvironment:
			we = c
	if we != null:
		we.environment.ambient_light_energy = float(preset.get("ambient_energy", 0.7))
		var bg: Array = preset.get("bg", [0.55, 0.65, 0.72])
		we.environment.background_color = Color(float(bg[0]), float(bg[1]), float(bg[2]))
	# E19d(主人17:13"没见篝火"真身: 白天preset无fires, 夜景档只翻不存在的灯): 训练角固定篝火一座, 无条件建造
	# E30 G1d: 篝火已迁场景表(props kind=campfire), 此处不再硬编码
	var flick: bool = bool(preset.get("flicker", false))
	for fire in preset.get("fires", []):
		var ol := OmniLight3D.new()
		ol.add_to_group("campfire")  # E19c: F8夜景档开关点光
		var fp: Array = fire["pos"]
		ol.position = Vector3(float(fp[0]), float(fp[1]), float(fp[2]))
		var fc: Array = fire.get("color", [1, 0.5, 0.2])
		ol.light_color = Color(float(fc[0]), float(fc[1]), float(fc[2]))
		ol.light_energy = float(fire.get("energy", 2.0))
		ol.omni_range = float(fire.get("range", 5.0))
		ol.omni_attenuation = float(fire.get("attenuation", 5.0))
		sv.add_child(ol)
		# 火堆本体占位(发光小方块)
		var fm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.3, 0.3)
		fm.mesh = bm
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.6, 0.2)
		fm.material_override = fmat
		fm.position = ol.position
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # E29b同款
		sv.add_child(fm)
		if flick:
			_fire_lights.append({"light": ol, "mesh": fmat, "base": float(fire.get("energy", 2.0)), "base_pos": ol.position})

func _ready() -> void:
	AudioFx.ensure(self)  # E63: 音频引擎(全项目唯一发声入口)
	fx = FxSpawner.new()
	fx.m = self
	add_child(fx)
	demos = DemoRunners.new()
	demos.m = self
	add_child(demos)
	ir = InputRouter.new()
	ir.m = self
	add_child(ir)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--skin="):
			force_visual = arg.trim_prefix("--skin=")
		elif arg.begins_with("--sk_scale="):
			force_scale = float(arg.trim_prefix("--sk_scale="))
		elif arg.begins_with("--sk_yaw="):
			force_yaw = float(arg.trim_prefix("--sk_yaw="))
	var st := style_cfg()
	sv = SubViewport.new()
	# 画布尺寸 = 实际窗口 ÷ pixel_scale(风格旋钮): 1080P/4K 下像素块物理粗细一致
	var ps := int(st.get("pixel_scale", 3))
	if ps < 1:
		ps = 1
	# E28g整数缩放铁律(沸腾案终局拼图): sv=480×270, 窗口必须=sv×整数倍——blit是FULL_RECT拉伸, 窗口非整数倍(如640=1.33×)时网格错位, 一切"屏幕像素↔世界像素"换算(cam_grid/相位/断言)地基全塌
	var wsize := DisplayServer.window_get_size()
	if wsize.x % 480 != 0 or wsize.y % 270 != 0 or wsize.x < 480:
		DisplayServer.window_set_size(Vector2i(480, 270))
		wsize = Vector2i(480, 270)
	var cv: Array = st.get("canvas", [960, 540])
	# E13v2(主人13:01判"1/2/3无差异"剥出第三案): 旧分支窗口<960时 pixel_scale 轮空
	# ——验收容器640x360全数落此分支, 颗粒旋钮从未生效。改一律 窗口÷ps: 颗粒物理粗细全窗口一致
	# E13v11(主人14:53判v43视野随窗口缩水=体验崩): 内部分辨率焊死960x540(业界Pixel Perfect正解),
	# 窗口只做整数倍放大, 视野/PPU/角色大小与窗口彻底解耦
	# E13v12(主人判960画布无2D感): 内部480x270, 窗口4x放大=块粒4物理像素; 贴图64:画布32=2:1无shimmer
	sv.size = Vector2i(int(cv[0] / 2.0), int(cv[1] / 2.0))
	sv.transparent_bg = false
	# E33e事故自白(主人"别乱下结论"逼出的真凶): sort_to_previous不是SubViewport属性(那是CanvasItem的)——瞎猜API名→_ready运行时炸→场景初始化中断player=null→每帧死循环刷错误=渲染验证全部超时"Terminated"。**验证超时从来不是机器忙, 是我v167出厂货带病**。y-sort不依赖此属性(_update_depth_sort的sort_offset才是机制本体), 删。
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	# E35: 剪影遮罩视口——独立相机只渲outline层(角色), 透明底, 供后处理检测外缘
	_mask_sv = SubViewport.new()
	_mask_sv.size = sv.size
	# E35z14(DV绿=0定案): 遮罩纹理GPU采样=黑帧(CPU回读正常GPU死, 两路不同源=验尸全瞎原因); 4.7探针实锤无texture_format/hdr属性可设, 走"手动抓帧"路: 每帧把遮罩GPU纹理拷成独立ImageTexture喂shader(与3D渲染器解耦, 全渲染器一致)
	# (遮罩纹理喂给grade走手动抓帧路, 见_physics_process)
	# E35h(主人v179"高配有描边低配没有"): 遮罩弃透明底alpha——GL兼容渲染器的离屏帧缓冲alpha通道在不同驱动上不可靠(Vulkan总保留, 我的容器Mesa有alpha故测不出), 改颜色哨兵法: 纯品红清屏, "非品红=实体", RGB三渲染器全保真
	_mask_sv.transparent_bg = false
	# E35z17(两张F10对质定案): 环"该画没画"缺失全在玩家身上且火向侧先失——环像素落在火光照亮的亮地面上, 亮橙(≈1,0.6,0.2)距黑阈值(0.12)一步之遥→被色板/抖动搬离黑区, 肉眼即"无描边"; 修=环色加粗为2px带+纯黑阈值放宽(0.12→0.22)双保险
	var menv := Environment.new()
	menv.background_mode = Environment.BG_COLOR
	menv.background_color = Color(1.0, 0.0, 1.0)
	menv.glow_enabled = false
	menv.adjustment_enabled = false
	# E35z13(主人v217"低配下角色有些区域有描边有些没有"): Godot环境默认把背景色当环境光——遮罩里角色被品红光染紫, 紫部件离哨兵品红近→误判背景→环局部消失; 关环境光: 角色进遮罩=本色或黑, 与品红距离恒远, 环恒全
	menv.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	menv.ambient_light_energy = 0.0
	# E35w(v194真凶案): mwe曾挂遮罩viewport下——与主WorldEnvironment同世界争环境(遮罩viewport共享主world), 输赢随相机摆→立面变色pop(v182埋雷, v184主人首发症状, 六轮修影距/bias/俯角/高光全打偏)
	# 环境唯一权威=_mask_cam.environment(相机私有, 不污染世界); 世界内WorldEnvironment必须且只有一张(断言T27守)
	_mask_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_mask_sv)
	_mask_cam = Camera3D.new()
	# E35m(主人实机realmask.png铁证): 遮罩背景=主世界天空色非品红——viewport挂WorldEnvironment在mobile下不生效(继承主world), 全屏被判"实体"→外环永不可见; 正解=环境直挂相机(Camera3D.environment=该相机权威覆盖)
	_mask_cam.environment = menv
	_mask_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_mask_cam.size = 15.0
	_mask_cam.cull_mask = 2  # E35: visibility_layers=2=bit1(值2)→遮罩相机cull_mask=2只渲outline层
	_mask_sv.add_child(_mask_cam)
	var blit := TextureRect.new()
	blit.set_anchors_preset(Control.PRESET_FULL_RECT)
	blit.stretch_mode = TextureRect.STRETCH_SCALE
	blit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	blit.texture = sv.get_texture()  # E35z15回正: 裸奔实验基于错误假设(容器grade整体不执行是headless -s环境特性, 非blit问题), 恢复验收态
	var gm := ShaderMaterial.new()
	var lut_path := String(st.get("lut", ""))
	if int(st.get("palette_mode", 0)) == 1:
		# E21b(主人22:36批准色板档): 走grade.gdshader的OKLab最近色分支; LUT暂跳过(串接顺序=待代码检视议题, 不带病跑)
		gm.shader = load("res://shaders/grade.gdshader")
		gm.set_shader_parameter("palette_mode", 1)
		gm.set_shader_parameter("mask_tex", _mask_sv.get_texture())  # E35: 剪影遮罩进色板后处理
		gm.set_shader_parameter("mask_size", Vector2(_mask_sv.size))
		gm.set_shader_parameter("dither", float(st.get("grade", {}).get("dither", 0.6)))
		gm.set_shader_parameter("dark_sat", float(st.get("grade", {}).get("dark_sat", 0.85)))
		gm.set_shader_parameter("danger_boost", float(st.get("grade", {}).get("danger_boost", 1.2)))
		gm.set_shader_parameter("toon_bands", 2 if int(st.get("grade", {}).get("toon", 1)) == 1 else 0)  # E27i2接线补漏(主人v146"没差异"实锤: 此参数曾只喂回退分支, 默认色板档从未开启=广告先行功能缺席第四案)
		var parr := PackedColorArray()
		var labr := PackedColorArray()
		for hx in st.get("palette", []):
			var col := Color(String(hx))
			parr.append(col)
			labr.append(oklab_of(col))  # E21 P0: 板色OKLab加载时CPU算一次(shader循环零pow)
		if parr.size() != 24:
			push_error("PALETTE 板长=%d≠24契约, 色板档禁用回旧路径(零静默)" % parr.size())
			gm.set_shader_parameter("palette_mode", 0)
		else:
			gm.set_shader_parameter("pal_rgb", parr)
			gm.set_shader_parameter("pal_lab", labr)
	elif lut_path != "" and FileAccess.file_exists(lut_path):
		# LUT 路线(业界标准): 美术在调色软件出 .cube, 换表即换风格
		gm.shader = load("res://shaders/lut.gdshader")
		gm.set_shader_parameter("lut", preload("res://scripts/core/lut_loader.gd").load_cube(lut_path))
		gm.set_shader_parameter("intensity", float(st.get("lut_intensity", 1.0)))
		# E13v2(11-18主人判1-3档"无2D感"剥出): LUT与量化原为二选一, 量化轮空——改单链串接
		var gl: Dictionary = st.get("grade", {})
		gm.set_shader_parameter("quantize", float(gl.get("quantize", 0)))
		gm.set_shader_parameter("dither", float(gl.get("dither", 0)))
		gm.set_shader_parameter("noise", float(gl.get("noise", 0)))
	else:
		# 回退: 三参数简化档(中性默认)
		gm.shader = load("res://shaders/grade.gdshader")
		var g: Dictionary = st.get("grade", {})
		gm.set_shader_parameter("dark_sat", float(g.get("dark_sat", 1.0)))
		gm.set_shader_parameter("toon_bands", 2 if int(st.get("grade", {}).get("toon", 1)) == 1 else 0)  # E27i小步①: 默认开两档
		gm.set_shader_parameter("danger_boost", float(g.get("danger_boost", 1.0)))
		gm.set_shader_parameter("quantize", float(g.get("quantize", 0)))
		gm.set_shader_parameter("dither", float(g.get("dither", 0)))
	blit.material = gm
	add_child(blit)
	_grade_mat = gm  # E19c: F8光影档需要运行时改量化参数
	# D1 显示设置: user://settings.cfg (窗口尺寸/全屏), 与风格画布互不干扰
	var sc := {}
	if FileAccess.file_exists("user://settings.cfg"):
		sc = JSON.parse_string(FileAccess.open("user://settings.cfg", FileAccess.READ).get_as_text())
	# E13v13(主人判v45窗口超屏): 旧算法拿旧内部尺寸960xps=3840宽; 正解=内部480x倍数, 且不超过屏幕可用区
	# E27i小步②改正(自查抓出1.5x非整数缩放bug): 画布=美术像素预算480×270(sv.size, 设计常量); 倍率=屏幕推导(唯一公式); 窗口=画布×倍率(整数保证)
	var scr := DisplayServer.screen_get_size()
	var canvas_w: int = int(cv[0] / 2.0)
	var canvas_h: int = int(cv[1] / 2.0)
	var ps_max := clampi(int((scr.y - 60) / canvas_h), 1, 8)
	if ps_max < ps:
		ps = ps_max  # 屏幕容不下设计倍率时降倍(仍整数, 窗口=画布×ps恒整倍)
	var want_w := canvas_w * ps
	var want_h := canvas_h * ps
	var wsz: Array = sc.get("window", [want_w, want_h])
	DisplayServer.window_set_size(Vector2i(int(wsz[0]), int(wsz[1])))
	if bool(sc.get("fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# E30 G1: 地面/道具由场景表声明(原硬编码块迁表, 观感逐像素由T23闸守护)
	_scene_id = String(load_settings().get("scene", "training"))
	_load_scene(_scene_id)
	if OS.get_environment("DIAG_SCENE") != "":
		var so := 0
		for ndi in sv.get_children():
			if ndi.is_in_group("scene_obj"):
				so += 1
		print("DIAGS scene_id=", _scene_id, " scene_obj=", so, " ground_mat=", _ground_mat != null)
	# E30 G1c: 启动即按表应用色板(原_apply_light_stage在后, 首帧用错板——现每次加载都刷)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.65, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.6)
	env.ambient_light_energy = 0.45  # E35o(主人v185"立方体失去立体感"根因): 环境光0.7把明暗差洗平(顶/侧仅差0.03, 色板吸附后塌成同色)——降环境光拉方向光, 立体感=光比不是贴图
	we.environment = env
	sv.add_child(we)
	_build_lights()
	# E30 G1: 建筑/墙体已迁场景表(props), _static_box退役为工具函数
	var UD = preload("res://scripts/core/unit_data.gd")
	var dm := OS.get_environment("DEMO")
	var pd := Vector3.ZERO
	var dd := Vector3(1.8, 0, 0)
	match dm:
		"mob1":
			dd = Vector3(3.0, 0.0, 3.0)
		"mob2":
			pd = Vector3(3.0, 0.0, 0.0)
			dd = Vector3(4.75, 0.0, 0.0)
	player = _make_unit(UD, "res://data/units/zhujiao.json", Color(0.2, 0.35, 0.8), pd)
	ui_inv = UiInventory.new()
	ui_inv.name = "UiInventory"
	add_child(ui_inv)
	ui_inv.setup(self)
	equip_mgr = EquipMgr.new()
	equip_mgr.name = "EquipMgr"
	add_child(equip_mgr)
	equip_mgr.setup(self)
	equip_mgr.equip_changed.connect(func(sl, iid, on): Pres.on_equip_event(self, player, sl, iid, on))  # E48b: 装备槽实体生死→绑定视觉(已证载体)
	drop_rng.seed = 42  # W2: 默认可复现; 实机手感期后改randize
	player.leveled.connect(_on_player_leveled)  # E36: 升级弹窗
	dummy = _make_unit(UD, "res://data/units/muzhuang.json", Color(0.62, 0.42, 0.22), dd)
	if OS.get_environment("DEMO") == "e5":
		# 桩列在搭场景时就位(第一帧前), 演示期间零搬运零凭空
		dummy.position = Vector3(0, 0, 1.5)
		var cols := [Color(0.85, 0.65, 0.2), Color(0.3, 0.65, 0.35)]
		for i in 2:
			var r = _make_unit(UD, "res://data/units/muzhuang.json", cols[i], Vector3(0, 0, 3.0 + i * 1.5))
			r.scene_ref = sv
			units_all.append(r)
		var heavy = _make_unit(UD, "res://data/units/muzhuang_heavy.json", Color(0.7, 0.15, 0.5), Vector3(0, 0, 6.0))
		heavy.scene_ref = sv
		units_all.append(heavy)
	if not _equip_real_sword(player):
		_equip_sword(player)
	if style_cfg().get("debug_visuals", true):
		_equip_wedge(player)
	_equip_poise_bar(player)
	_equip_poise_bar(dummy)
	_equip_inner_bar(player)
	# E18(主人11-21终拍): 玩家头顶三槽隐形——3D条移动抖动顽疾交左下角2D HUD; 敌人保留头顶条
	for hn in ["HpBar", "Bar_poise", "Bar_inner"]:
		var hq = player.get_node_or_null(hn)
		if hq != null:
			hq.visible = false
	if style_cfg().get("debug_visuals", true):
		_equip_mob_box(player)
	player.scene_ref = sv
	dummy.scene_ref = sv
	player.hit_landed.connect(_on_hit_landed)
	player.bleed_tick.connect(_on_bleed)
	dummy.bleed_tick.connect(_on_bleed)
	_build_hud()
	# E36: 升级弹窗+P面板——必须在_build_hud之后(corner_hud在其内创建; 此前挪错位置挂null致_ready中断, 常驻条/面板双双没出生)
	levelup_label = Label.new()
	_ui(levelup_label)
	levelup_label.position = Vector2(140, 100)
	levelup_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	levelup_label.visible = false
	corner_hud.add_child(levelup_label)
	_build_char_panel()
	dmg_hud = CanvasLayer.new()
	dmg_hud.layer = 3  # 名牌(2)之上: 飘字永远浮在最前
	# E39m图例(子集字体病自纠): 图标+数字拼件——红星/灰箭复用飘字同套png, 数字走PressStart2P(ASCII全有), 零豆腐块
	var lg: Dictionary = _fxn_get().get("legend", {})
	if lg.has("parts"):
		var lrow := HBoxContainer.new()
		dmg_hud.add_child(lrow)
		_ui(lrow)
		lrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lcol: Array = lg.get("color", [0.92, 0.92, 0.95])
		lrow.add_theme_constant_override("separation", int(lg.get("gap", 10)))
		if not _fxn_font_loaded:
			_pix_font = load(String(_fxn_get().get("font", ""))) as Font
			_fxn_font_loaded = true
		for part in lg["parts"]:
			var pcell := HBoxContainer.new()
			pcell.add_theme_constant_override("separation", 2)
			lrow.add_child(pcell)
			var ptex := load(String(part.get("icon", ""))) as Texture2D
			if ptex != null:
				var pic := TextureRect.new()
				pic.texture = ptex
				pic.custom_minimum_size = Vector2(8, 8)
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				pcell.add_child(pic)
			var pl := Label.new()
			pl.text = String(part.get("text", ""))
			if _pix_font != null:
				pl.add_theme_font_override("font", _pix_font)
			pl.add_theme_font_size_override("font_size", int(lg.get("font_size", 8)))
			pl.add_theme_color_override("font_color", Color(float(lcol[0]), float(lcol[1]), float(lcol[2])))
			pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pcell.add_child(pl)
		lrow.modulate.a = float(lg.get("alpha", 0.6))
		dmg_legend = lrow
	add_child(dmg_hud)
	# E38: 性能浮窗(右上角, 默认关)
	perf_panel = ColorRect.new()
	perf_panel.color = Color(0.02, 0.02, 0.04, 0.78)
	# E38b: corner_hud在根视口坐标(960×540), 用锚点定右上(绝对坐标会随窗口尺寸错位——刚在容器实测压屏幕中间)
	perf_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	perf_panel.position = Vector2(-132, 6)
	perf_panel.size = Vector2(124, 142)  # E38b终: 实测文字底沿136+边距6(176留白过多)
	perf_panel.visible = false
	corner_hud.add_child(perf_panel)
	perf_label = Label.new()
	_ui(perf_label)
	perf_label.position = Vector2(6, 4)
	perf_label.add_theme_color_override("font_color", Color(0.7, 0.95, 0.7))
	perf_panel.add_child(perf_label)
	_settings_menu = SettingsMenu.new()
	_settings_menu.host = self
	add_child(_settings_menu)
	apply_settings_now(load_settings())  # E19f: 设置页的值是事实源(光影档/全屏)
	_settings_menu.start_confirm_watch()  # mobile首启10秒看门狗(Windows式自动回退保低配机)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	# E13v10(主人14:50判v42仍闪): 视野=画布px÷64 → 屏幕PPU=贴图PPU=64整数比, 根治crawling; 吸附网格同步变真实
	# E31c(主人提案: 调大人物=加像素预算): cam_view_m=垂直视野米数(默认15=验收态, PPU270/15=18与旧完全一致); 12→角色38px, 10→46px
	# E31d: settings优先(设置页视野档即时生效), style兜底
	cam.size = float(load_settings().get("cam_view_m", style_cfg().get("cam_view_m", 15.0)))
	sv.add_child(cam)
	cam.current = true
	var demomode := OS.get_environment("DEMO")
	if demomode == "":
		# ⑥可玩版: 演武场自由模式
		dummy.free()
		dummy = _spawn_foe("res://data/units/muzhuang.json", Color(0.62, 0.42, 0.22), Vector3(3.0, 0.0, 0.0))
		dummy.is_ai = false
		dummy.group = URScript.GRP_PROP
		units_all.erase(dummy)
		# v18主人验收通过(14:13), 三敌归队(山贼/铁塔汉/夜煞)
		_spawn_foe("res://data/units/shanzei.json", Color(0.75, 0.55, 0.25), Vector3(-4.0, 0.0, 3.0))
		_spawn_foe("res://data/units/tiezhang.json", Color(0.55, 0.45, 0.6), Vector3(4.5, 0.0, 4.0))
		_spawn_foe("res://data/units/yesha.json", Color(0.35, 0.35, 0.38), Vector3(0.0, 0.0, 6.5))
		for u0 in units_all:
			if "is_ai" in u0 and u0.is_ai:
				u0.ai_target = null  # 切磋开关默认关: 站桩陪练, F9激活
	_spawn_built = true  # E30 G1b: 单位已建, 场景重载不再重复spawn
	_harpen_models()
	if OS.get_environment("DIAG_SHARP") != "":
		var dbg := ""
		for nd in sv.get_children():
			if nd is UnitRuntime and nd != player:
				var stq: Array = [nd]
				var mc := 0
				while not stq.is_empty():
					var nq: Node = stq.pop_back()
					for cq in nq.get_children():
						stq.append(cq)
					if nq is MeshInstance3D and (nq as MeshInstance3D).visible:
						mc += 1
						var mi: MeshInstance3D = nq
						if mc == 1:
							dbg += "%s mesh0_mat=%s " % [String(nd.data.get("id","?")), str(mi.mesh.surface_get_material(0)) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else "无"]
				dbg += "%s:%d可见mesh; " % [String(nd.data.get("id","?")), mc]
			if nd == player:
				var stq2: Array = [nd]
				var mc2 := 0
				while not stq2.is_empty():
					var nq2: Node = stq2.pop_back()
					for cq2 in nq2.get_children():
						stq2.append(cq2)
					if nq2 is MeshInstance3D and (nq2 as MeshInstance3D).visible:
						mc2 += 1
				dbg += "player:%d可见mesh; " % mc2
		print("DIAG ", dbg)
	_build_foe_hud()  # E26b: 敌人名牌2D化——units_all齐后登记
	# E61: 启动自动读档(灰盒: 有档即续, 无主菜单); 退出钩子自动存档
	# E61.3(闸互染案): NO_SAVE=1 测试隔离——启动不自动读档(生产行为不变, 冒烟闸互不污染)
	var lr: int = SaveMgr.load_into(self, SaveMgr.latest_slot()) if SaveMgr.latest_slot() != "" and OS.get_environment("NO_SAVE") == "" else 0
	if lr == 1:
		ir.show_feedback("已读取存档, 继续冒险")
	elif lr == -1:
		pass  # SaveMgr已报错+保留.corrupt+feedback
	# E39a(主人11-28: 只有3怪没法测群怪): HORDE=n 环境变量=开局加刷n只山贼(环形布位, 切磋激活即群怪)——性能采集用, 正式遭遇归W4
	var horde_n := int(OS.get_environment("HORDE"))
	if horde_n > 0:
		for hi in mini(horde_n, 80):
			var hang := float(hi) * 2.399963  # 黄金角布位不扎堆
			var hr := 4.0 + float(hi % 4) * 1.8
			_spawn_foe("res://data/units/shanzei.json", Color(0.75, 0.55, 0.25), Vector3(cos(hang) * hr, 0, sin(hang) * hr))
		print("HORDE 加刷=", horde_n)
	# E35z22(主人"可能测错版本"案): 版本号进标题栏——同步盘6个exe不再靠文件名肉眼认
	if FileAccess.file_exists("res://data/config/version.json"):
		var vj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/version.json"))
		var vb := "jianghu v" + str(vj.get("build", "?"))
		DisplayServer.window_set_title(vb)
		if OS.get_cmdline_user_args().has("--compare"):
			DisplayServer.window_set_title(vb + " [对比实例]")
	if "--restart" not in " ".join(OS.get_cmdline_user_args()):
		await get_tree().create_timer(2.0).timeout
		_dump_diag()  # E35k: 启动2秒后自动回传三件套; --restart(渲染器重启)跳过提速
	if OS.get_environment("AI_DEBUG") != "" and player != null:
		await get_tree().create_timer(10.0).timeout
		print("DBG_PLAYER hp=", player.hp, " state=", player.state, " pos=", player.global_position)
		for u in units_all:
			print("DBG_FOE id=", u.data.get("id","?"), " hp=", u.hp, " state=", u.state, " pos=", u.global_position)
	if not _fatal_assets.is_empty() and OS.get_environment("DEMO") == "":
		var fl := Label.new()
		_ui(fl)
		fl.text = "FATAL: 资产缺失, 拒绝启动(发布版不回退占位):\n" + "\n".join(_fatal_assets)
		fl.add_theme_color_override("font_color", Color(1, 0.2, 0.2))
		fl.position = Vector2(20, 20)
		add_child(fl)
	if OS.get_environment("AI_DEBUG") != "" and player.body_mesh != null:
		await get_tree().process_frame
		var a: AABB = player.body_mesh.global_transform * player.body_mesh.get_aabb()
		print("DBG_AABB size=", a.size, " pos=", a.position)
	if demomode == "hit" or demomode == "hitn":
		_normal = (demomode == "hitn")
		_demo = true
		_shot_dir = "hit"
		DirAccess.make_dir_recursive_absolute("res://shots/hit")
		demos._run_demo()
	if demomode == "e7y":
		_shot_dir = "e7y"
		cap_every = 3
		cap_total = 420
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e7y")
		demos.run_e7y()
	if demomode == "mob" or demomode == "mobn":
		_normal = (demomode == "mobn")
		_demo = true
		_shot_dir = "mob"
		cap_every = 6
		cap_total = 260
		DirAccess.make_dir_recursive_absolute("res://shots/mob")
		demos._run_mob_demo()
	if demomode == "e5":
		_shot_dir = "e5"
		cap_every = 2
		cap_total = 130
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e5")
		demos._run_e5_demo()
	if demomode == "e7c":
		_shot_dir = "e7c"
		cap_every = 3
		cap_total = 600
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e7c")
		demos._run_e7c_demo()
	if demomode == "e7b":
		_shot_dir = "e7b"
		cap_every = 3
		cap_total = 420
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e7b")
		demos._run_e7b_demo()
	if demomode == "e7":
		_shot_dir = "e7"
		cap_every = 3
		cap_total = 420
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e7")
		demos._run_e7_demo()
	if demomode == "tour":
		_shot_dir = "tour"
		cap_every = 3
		cap_total = 420
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/tour")
		demos._run_tour_demo()
	if demomode == "mob1":
		_shot_dir = "mob1"
		cap_every = 3
		cap_total = 160
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/mob1")
		demos._run_mob1_demo()
	if demomode == "mob2":
		_shot_dir = "mob2"
		cap_every = 3
		cap_total = 160
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/mob2")
		demos._run_mob2_demo()


func _char_pixel_mode() -> int:
	# E31b: style.char_pixel 0=现状 1=平涂(去光照渐变) 2=平涂+轮廓硬化(裁半覆盖边)——主人三联图选档
	return int(style_cfg().get("char_pixel", 0))

func _apply_char_pixel(nd) -> void:
	var mode := _char_pixel_mode()
	if mode == 0:
		return
	var stq: Array = [nd]
	while not stq.is_empty():
		var nq: Node = stq.pop_back()
		for cq in nq.get_children():
			stq.append(cq)
		if nq is MeshInstance3D and nq.material_override is StandardMaterial3D:
			var sm: StandardMaterial3D = nq.material_override
			if mode >= 1:
				sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if mode >= 2:
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				sm.transparency_alpha_scissor_threshold = 0.5

func _pixelate_char_tex(nd) -> void:
	# E31 病根①: 角色纹理降采样128+nearest
	# E33g16b(诚实账): 磁盘b_char_0与override纹理同源(蓝灰甲)——"棕衣"是v135换装前旧山贼的记忆, 新barbarian资产本就蓝灰, 降采样不改变颜色
	# ⚠️但g16"原地改override纹理"是危险写法(override若与他处共享引用=一损全损)——回退g15的duplicate隔离路, 颜色真相不变
	var stq: Array = [nd]
	while not stq.is_empty():
		var nq: Node = stq.pop_back()
		for cq in nq.get_children():
			stq.append(cq)
		if nq is MeshInstance3D and nq.mesh != null:
			var cur = nq.material_override
			if cur == null and nq.mesh.get_surface_count() > 0:
				cur = nq.mesh.surface_get_material(0)
			if cur is StandardMaterial3D:
				var sm: StandardMaterial3D = cur
				var dup: StandardMaterial3D = sm.duplicate()
				if dup.albedo_texture != null and dup.albedo_texture.get_width() > 128:
					var img: Image = dup.albedo_texture.get_image()
					if img != null:
						img.convert(Image.FORMAT_RGBA8)
						img.resize(128, 128, Image.INTERPOLATE_LANCZOS)
						dup.albedo_texture = ImageTexture.create_from_image(img)
				dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				nq.material_override = dup

func _env_dir_atlas() -> int:
	# 12-26探针实锤(Godot4.7): 方向影 atlas 已迁项目设置; splits 1-3 在 Light3D(无 split_4)——取证按引擎真名册写, 禁凭记忆
	return int(ProjectSettings.get_setting("rendering/directional_shadows/atlases/size", 4096))

func _dump_diag() -> void:
	# E35k实机地面真相三件套(主人v181"货不对板依然存在"后升级): 截图+遮罩图+诊断txt, 启动自动一次+F10随时补, 同步盘飞回后远程直判"遮罩里有没有角色"
	if RenderingServer.get_current_rendering_method() == "dummy":
		return  # E37d: 无渲染后端(headless测试)整段跳过——server级报错在null检查前就打印, 只能源头绕
	var base := OS.get_executable_path().get_base_dir().path_join("diagnostics")
	DirAccess.make_dir_recursive_absolute(base)  # 止血令(主人12-02): 取证文件进diagnostics子夹, 不撒同步盘根
	# E35s取证修(主人按三次F10互相覆盖只剩最后一张): 文件名带时间戳, 多次按键全保留
	var ts := Time.get_time_string_from_system().replace(":", "-")
	var shot := get_viewport().get_texture().get_image()
	if shot != null and not shot.is_empty():
		shot.save_png(base + "/realshot_%s.png" % ts)  # headless无viewport(测试环境), 空图防崩(实机不受影响)
	if _mask_sv != null:
		var mimg = _mask_sv.get_texture().get_image()
		if mimg != null and mimg.get_width() > 0:
			mimg.save_png(base + "/realmask_%s.png" % ts)
	var diag := "renderer=%s\noutline_mode=%s\npalette_mode=%s\ncam_size=%s\nplayer_pos=%s\n" % [
		RenderingServer.get_current_rendering_method(),
		str(style_cfg().get("outline_mode", 1)),
		str(style_cfg().get("palette_mode", 0)),
		str(cam.size if cam != null else -1),
		str(player.global_position.round() if player != null else Vector3.ZERO)]
	# E35z8: 墙面光照真相并入自动回传(发病机器的引擎自报=唯一可信数据源, 容器判断此案十三连败作废)
	var sun_z8: Vector3 = -_sun_ref.global_transform.basis.z
	var cam_z8: Vector3 = -cam.global_transform.basis.z if cam != null else Vector3.ZERO
	var perf: Dictionary = _perf_snapshot()
	diag += "perf: fps=%.0f 单位=%d 物理帧p50=%.1fms p95=%.1fms draw=%d 原语=%d\n" % [perf["fps"], perf["units"], perf["phys_p50"] / 1000.0, perf["phys_p95"] / 1000.0, perf["draw_calls"], perf["primitives"]]
	diag += "光行进=%.2f/%.2f/%.2f 相机朝=%.2f/%.2f/%.2f\n" % [sun_z8.x, sun_z8.y, sun_z8.z, cam_z8.x, cam_z8.y, cam_z8.z]
	# E65r3影子取证(12-26公司机案: 火影活/日影死——发病机器引擎自报显卡+方向影全参数+楼实体层):
	diag += "GPU=%s | %s\n" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()]
	diag += "sun: enabled=%s atlas=%d mode=%d opacity=%.2f max_dist=%.0f fade_start=%.2f caster_mask=%d light_cull=%d\n" % [
		str(_sun_ref.shadow_enabled), _env_dir_atlas(), _sun_ref.directional_shadow_mode,
		_sun_ref.shadow_opacity, _sun_ref.directional_shadow_max_distance, _sun_ref.directional_shadow_fade_start,
		_sun_ref.shadow_caster_mask, _sun_ref.light_cull_mask]
	diag += "splits=%.2f/%.2f/%.2f\n" % [_sun_ref.directional_shadow_split_1, _sun_ref.directional_shadow_split_2, _sun_ref.directional_shadow_split_3]
	for ndsh in sv.get_children():
		if ndsh is MeshInstance3D and ndsh.position.x > 8 and ndsh.position.y > 1.0:
			diag += "楼: vis_layer=%d cast=%d pos=%s\n" % [ndsh.layers, ndsh.cast_shadow, str(ndsh.position)]  # 12-26修: 4.7改名layers, 旧名每次开机炸
			break
	for nd8 in sv.get_children():
		if nd8 is MeshInstance3D and nd8.position.x > 8 and nd8.position.y > 1.0:
			for n8 in [Vector3.FORWARD, -Vector3.FORWARD, Vector3.RIGHT, -Vector3.RIGHT, Vector3.UP]:
				var wn8: Vector3 = nd8.global_transform.basis * n8
				diag += "墙法线%.2f/%.2f/%.2f 受光=%.2f 朝机=%.2f\n" % [wn8.x, wn8.y, wn8.z, wn8.dot(-sun_z8), wn8.dot(-cam_z8)]
			break
	# E65鬼影下半场取证(12-28): 篝火全参数+光池内现役caster名单——定格瞬间按F10, 若名单里有"不该在那的东西"=影是它的; 名单干净=驱动级滞留
	if _cf_fire != null:
		var fdf := _cf_fire
		diag += "fire: en=%.2f range=%.1f att=%.2f shen=%s nbias=%.3f bias=%.3f cull=%d caster=%d dpm=%d rcf=%s\n" % [
			fdf.light_energy, fdf.omni_range, fdf.omni_attenuation, str(fdf.shadow_enabled),
			fdf.shadow_normal_bias, fdf.shadow_bias, fdf.light_cull_mask, fdf.shadow_caster_mask,
			fdf.omni_shadow_mode, str(fdf.shadow_reverse_cull_face)]
		var fpos: Vector3 = fdf.global_position
		var ncast := 0
		var cqdc: Array = [sv]
		if player != null:
			cqdc.append(player)  # 12-28修: 旧版只扫sv直子=角色层级全漏(名单永远没玩家)
		while not cqdc.is_empty():
			var nqdc: Node = cqdc.pop_back()
			for cdc in nqdc.get_children(): cqdc.append(cdc)
			var ndc: Node = nqdc
			if ndc is MeshInstance3D and ndc.visible and ndc.cast_shadow != 0 and (ndc.layers & fdf.shadow_caster_mask) != 0:
				var dcd: float = ndc.global_position.distance_to(fpos)
				if dcd <= fdf.omni_range:
					ncast += 1
					if ncast <= 10:
						diag += "caster: %s d=%.1f @%s\n" % [String(ndc.name), dcd, str(ndc.global_position)]
		diag += "caster_in_pool=%d\n" % ncast
	var df := FileAccess.open(base + "/realdiag_%s.txt" % ts, FileAccess.WRITE)
	df.store_string(diag)
	df.close()

func _harpen_models() -> void:
	# E31: 全部单位(含玩家)角色纹理像素化(2048→128+nearest)——正面诊断实锤的碎噪主源
	for nd in sv.get_children():
		if nd is UnitRuntime:
			_pixelate_char_tex(nd)
	if player != null:
		_pixelate_char_tex(player)
	# E31b: 选档应用(全部单位含玩家)
	for nd0 in sv.get_children():
		if nd0 is UnitRuntime:
			_apply_char_pixel(nd0)
	if player != null:
		_apply_char_pixel(player)
	# E27 模糊源②③治理: 纹理linear→nearest(glb默认线性过滤=糊的第二层); 光照连续渐变→2档硬切(像素画明暗分明)
	for nd in sv.get_children():
		if nd == player:
			continue
		var skins: Array = []
		var stq: Array = [nd]
		while not stq.is_empty():
			var nq: Node = stq.pop_back()
			for cq in nq.get_children():
				stq.append(cq)
			if nq is MeshInstance3D:
				skins.append(nq)
		for mi in skins:
			var mm: Mesh = mi.mesh
			if mm == null:
				continue
			for sidx in mm.get_surface_count():
				var matv = mm.surface_get_material(sidx)
				if matv is StandardMaterial3D:
					var sm: StandardMaterial3D = matv
					sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
					sm.roughness = 1.0
					sm.metallic = 0.0
	# 玩家同款
	if player != null:
		var stq2: Array = [player]
		while not stq2.is_empty():
			var nq2: Node = stq2.pop_back()
			for cq2 in nq2.get_children():
				stq2.append(cq2)
			if nq2 is MeshInstance3D:
				var mm2: Mesh = (nq2 as MeshInstance3D).mesh
				if mm2 != null:
					for sidx2 in mm2.get_surface_count():
						var matv2 = mm2.surface_get_material(sidx2)
						if matv2 is StandardMaterial3D:
							(matv2 as StandardMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS

func _make_unit(UD, path: String, col: Color, pos: Vector3):
	path = TableIO.resolve_path(path)  # E44: 单位表活表优先
	var f := FileAccess.open(path, FileAccess.READ)
	var raw = JSON.parse_string(f.get_as_text())
	assert(UD.validate(raw).get("ok", false))
	var u = preload("res://scripts/core/unit_runtime.gd").new()
	u.setup(raw)
	u.position = pos
	# A1 外观接入: JSON 有 visual(glb) → 用模型+自带材质; 无 → 回退方块人
	var vp: String = String(raw.get("visual", ""))
	if force_visual != "":
		print("SKIN_REQ force=", force_visual, " scale=", force_scale, " yaw=", force_yaw)
	if force_visual != "" and String(raw.get("id", "")) == "zhujiao":
		vp = force_visual
		if force_scale > 0.0:
			raw["visual_scale"] = force_scale
		if force_yaw > -99.0:
			raw["visual_yaw"] = force_yaw
	var used_glb := false
	if vp != "" and not ResourceLoader.exists(vp):
		if OS.get_environment("DEMO") != "":
			push_warning("ASSET_MISSING(开发模式回退占位): " + vp)
		else:
			_fatal_assets.append(vp)
	if vp != "" and ResourceLoader.exists(vp):
		var ps := load(vp) as PackedScene
		if ps == null and OS.get_environment("DEMO") == "":
			_fatal_assets.append(vp + " (加载失败)")
		if ps != null:
			var inst := ps.instantiate()
			var vs := float(raw.get("visual_scale", 1.0))
			inst.scale = Vector3(vs, vs, vs)
			# 资产前向校正: 游戏约定面朝=-Z, glTF/FBX资产各有习惯(±Z/-X), 用yaw补
			# 骨骼场景必须整体转(骨+皮+武器锚点同步), 只转mesh会骨肉分离; 由 _visual 每帧合成 yaw+offset
			u.visual_root = inst
			if not raw.has("visual_yaw"):
				push_warning("YAW_UNDECLARED: %s 缺 visual_yaw 声明(默认0)! 新真资产必须过E10朝向闸: 截正面图对移动方向" % vp)
			u.visual_yaw_offset = deg_to_rad(float(raw.get("visual_yaw", 0)))
			u.add_child(inst)
			# 播 idle 动画(不播会定格T-pose, 俯视下像"躺倒")
			var ap := _find_anim_player(inst)
			u.attach_anim(ap, raw.get("anim_map", {}))
			if ap != null:
				var names2 := ap.get_animation_list()
				var pick := ""
				for want in ["Idle", "idle", "Idle_0"]:
					if names2.has(want):
						pick = want
						break
				if pick == "" and names2.size() > 0:
					pick = names2[0]
				if pick != "":
					ap.play(pick)
				if OS.get_environment("AI_DEBUG") != "":
					print("DBG_ANIM ap_found=", ap != null, " list=", ap.get_animation_list() if ap != null else [], " pick=", pick, " playing=", ap.current_animation if ap != null else "-")
			var mesh := _find_mesh_instance(inst)
			if mesh != null:
				u.body_mesh = mesh
				u.base_color = Color(1, 1, 1)  # 贴图角色基色=乘法中性(11-17泛蓝案: 槽位调试色曾渗进贴图)
				used_glb = true
				# 11-17洞①深层修复: 真3D角色此前无material_override→受击闪从未生效("叠加表现"空话)。
				# 复制surface材质(保贴图)作override, 基色=白(乘算中性), 受击走emission脉冲(业界hit-flash)
				if mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
					var sm: Material = mesh.mesh.surface_get_material(0)
					if sm is StandardMaterial3D:
						var mo: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
						mo.emission_enabled = true
						mo.emission = Color(0, 0, 0)
						mesh.material_override = mo
						u.textured_hit = true
	if not used_glb:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 1.6, 0.5)
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mi.material_override = mat
		mi.position = Vector3(0, 0.8, 0)
		# E35z21(串位案根治): 占位盒出生即命名+层1——无名期被进层循环扫中=遮罩幽灵盒与真身错位并存(主人maskdbg实锤: 264px剪影x264宽=占位盒, 真身12px细)
		mi.name = "PlaceholderBody"
		mi.layers = 1
		u.add_child(mi)
		u.body_mesh = mi
		u.base_color = col
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(0.7, 1.6, 0.5)
	cs.shape = shp
	cs.position.y = 0.8  # 11-17跟手案伴生洞: 碰撞体原以脚底为中心, 上半身没有碰撞 → 点头/胸点不中; 抬到占位躯干
	u.add_child(cs)
	var bg := MeshInstance3D.new()
	var pm := QuadMesh.new()
	pm.size = Vector2(0.9, 0.10)  # E25k8c: 0.10m=屏幕2px(1px被LUT抖动吃色=整条变青的真凶, 2px红青各自稳定)
	bg.mesh = pm
	var bgm := StandardMaterial3D.new()
	bgm.albedo_color = Color(0.08, 0.08, 0.1)
	bgm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bgm
	bg.position = Vector3(0, 2.15, 0)  # E25k6: 血条中心2.15
	u.add_child(bg)
	# E23修复(主人11-22截图: 敌人血槽无框无红条): 旧代码只改名HpBar留黑框StandardMaterial——bar_combined材质从未挂上
	var barm: ShaderMaterial = ShaderMaterial.new()
	barm.shader = load("res://shaders/bar_combined.gdshader")
	barm.set_shader_parameter("bar_color", Color(0.85, 0.2, 0.2, 1.0))
	bg.material_override = barm
	bg.rotation_degrees = Vector3(-90, 0, 0)  # E25l: 同躺平
	# E35z20e定案: 血框bg在进层循环(名字设置行之后)才得名→被扫成layers=2糊进遮罩环; 名回HpBar(T19与隐藏表引用), 显式钉层1+循环排除名单双保险
	bg.name = "HpBar"
	bg.layers = 1
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	u.bar_mat = barm
	# E35: Inverted Hull壳停用(七版参数梯度=错路线内调参); 剪影描边接管, 壳保留代码供style.outline_mode=0回退
	if int(style_cfg().get("outline_mode", 1)) == 0:
		_attach_outline(u)
	# E35剪影描边: 活体mesh进outline层(2)——遮罩相机只渲该层=白名单语义(进层即描边)
	var stq35: Array = [u]
	while not stq35.is_empty():
		var nq35: Node = stq35.pop_back()
		for cq35 in nq35.get_children():
			stq35.append(cq35)
		if nq35 is GeometryInstance3D and not String(nq35.name).begins_with("OL_") and not String(nq35.name).begins_with("Bar_") and String(nq35.name) != "HpBar" and String(nq35.name) != "PlaceholderBody":
			(nq35 as GeometryInstance3D).layers = 2  # E35z20f(条糊环案终修): 血条/韧性条/内光条不进遮罩——环只围身体; 此前排除名单编辑从未真正落上(锚文本不符=grep验证又拦一次)
	var cp33: int = int(OS.get_environment("CHAR_PIXEL_OVERRIDE")) if OS.get_environment("CHAR_PIXEL_OVERRIDE") != "" else int(style_cfg().get("char_pixel", 1))
	if cp33 == 3:
		_pixelize_2d(u)  # E33: 活体默认3D→2D像素化(主人方案); env口=探针安全注入(禁动出厂文件规矩)
	sv.add_child(u)
	# E36-W1: 击杀经验归属(仅玩家作为受方以外的死者; 木桩0经验自然跳过)
	u.died.connect(_on_unit_died_for_exp)
	u.status_changed.connect(func(un, k, ap): Pres.on_status_event(self, un, k, ap))  # E47a: bound特效跟状态命
	u.damage_number.connect(_on_damage_number)  # E39.4
	return u

var _save_kill_n := 0  # E61: 累计击杀(存档字段)

func _save_kills() -> int:
	return _save_kill_n

func _load_kills(n: int) -> void:
	_save_kill_n = n

func _save_settings() -> Dictionary:
	return load_settings()

func _load_settings(d: Dictionary) -> void:
	if d.is_empty():
		return
	save_settings(d)
	# 重放设置(光影档/预览开关等即时生效项)
	if d.has("light_stage"):
		_light_stage = int(d["light_stage"])
		_apply_light_stage()

func _on_unit_died_for_exp(u) -> void:
	# E36-W1: 敌人被杀→击杀者(玩家)得经验; kills_exp表驱动, 无表项=0
	if u == player or u.last_attacker == null or u.last_attacker != player:
		return
	_save_kill_n += 1
	var kexp: Dictionary = URScript.growth_cfg.get("kills_exp", {})
	var n := int(kexp.get(String(u.data.get("id", "")), 0))
	if n > 0:
		player.add_exp(n)
		ir.show_feedback("击败%s +%d经验 (Lv%d, %d/%s)" % [String(u.data.get("display_name","?")), n, player.level, player.exp, str(URScript.growth_cfg.get("player",{}).get("exp_to_level",[0,3])[mini(player.level, 9)])])
	equip_mgr.roll_drop(u)  # W2: 掉落在击杀归属内(木桩无drop表=静默)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null

func _find_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		var r := _find_mesh_instance(c)
		if r != null:
			return r
	return null

func _equip_real_sword(u) -> bool:
	# 真剑上手: 骨架有mixamorig_RightHand且剑网格资源在 → BoneAttachment3D握进掌心
	var sk: Skeleton3D = null
	var st: Array = [u]
	while not st.is_empty() and sk == null:
		var c = st.pop_back()
		if c is Skeleton3D:
			sk = c as Skeleton3D
		for cc in c.get_children():
			st.append(cc)
	if sk == null or sk.find_bone("mixamorig_RightHand") < 0:
		return false
	if not ResourceLoader.exists("res://art/units/maria_sword.mesh.res"):
		return false
	var mesh := load("res://art/units/maria_sword.mesh.res") as ArrayMesh
	if mesh == null:
		return false
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var p0: Vector3 = verts[0]
	var p1: Vector3 = verts[0]
	for v in verts:
		if v.distance_to(p0) > p0.distance_to(p1):
			p1 = v
		if v.distance_to(p1) > p1.distance_to(p0):
			p0 = v
	# 柄端=离骨架原点更近的极端点; 剑身指向另一端
	var grip := p1
	var tip := p0
	if p0.length() < p1.length():
		grip = p0
		tip = p1
	var d: Vector3 = (tip - grip).normalized()
	var hand := sk.find_bone("mixamorig_RightHand")
	var hr: Transform3D = _bone_global_rest(sk, hand)
	var R := Basis(Quaternion(d, hr.basis.y))
	var T_sk := Transform3D(R, hr.origin - R * grip)
	var att := BoneAttachment3D.new()
	att.bone_name = "mixamorig_RightHand"
	sk.add_child(att)
	var sw := MeshInstance3D.new()
	sw.mesh = mesh
	att.add_child(sw)
	sw.layers = 2  # E35g(主人v178"女剑士没描边"): 剑mesh晚于进层循环出生=漏网layers=1→遮罩无剑→剑周围描边断开; 出生即进层, 不靠事后扫
	sw.transform = hr.affine_inverse() * T_sk
	var smc: Dictionary = style_cfg().get("sword_material", {})
	if not smc.is_empty():
		var mm := StandardMaterial3D.new()
		var cc: Array = smc.get("color", [0.72, 0.76, 0.84])
		mm.albedo_color = Color(cc[0], cc[1], cc[2])
		mm.metallic = float(smc.get("metallic", 1.0))
		mm.roughness = float(smc.get("roughness", 0.25))
		sw.material_override = mm
	u.weapon_anchor = att  # 判定锥实读真剑位置(anchor=weapon)
	print("REAL_SWORD on grip=", grip, " blade=", d, " hr_org=", hr.origin)
	return true

var _equip_weapon_mesh: MeshInstance3D = null

func _prog_weapon_mesh(kind: String) -> Mesh:
	# E59灰盒占形(主人批: 换武器换形, 美术期换glb路径零改动): 按武器族程序化刀形
	var bm := BoxMesh.new()
	var mt := StandardMaterial3D.new()
	match kind:
		"dao_fire":
			bm.size = Vector3(0.09, 0.95, 0.24)
			mt.albedo_color = Color(0.95, 0.35, 0.12)
		"qiang_ice":
			bm.size = Vector3(0.06, 1.7, 0.06)
			mt.albedo_color = Color(0.35, 0.65, 0.95)
		"jian_cyan":
			bm.size = Vector3(0.07, 0.8, 0.14)
			mt.albedo_color = Color(0.4, 0.85, 0.7)
		"gun_iron":
			bm.size = Vector3(0.08, 1.3, 0.08)
			mt.albedo_color = Color(0.55, 0.45, 0.3)
		_:
			bm.size = Vector3(0.07, 0.8, 0.14)
			mt.albedo_color = Color(0.75, 0.78, 0.85)
	mt.metallic = 0.7
	mt.roughness = 0.3
	bm.material = mt
	return bm

func _swap_weapon_mesh(spec: String) -> void:
	# E59装备视觉三层之mesh通道: born换形/died还原(实体信号驱动, 与vfx同钩)
	if player == null or player.weapon_anchor == null:
		return
	var att: Node3D = player.weapon_anchor
	for ch in att.get_children():
		if ch is Node3D and not bool(ch.get_meta("bound_vfx", false)) and String(ch.name) != "EQUIP_MESH":
			ch.visible = spec == ""  # E62: 火球排除走meta  # 默认剑: 无装备mesh时显示(E59修: BOUND_VFX火球不在此列, 曾被误隐)
	if _equip_weapon_mesh != null and is_instance_valid(_equip_weapon_mesh):
		_equip_weapon_mesh.queue_free()
		_equip_weapon_mesh = null
	if spec == "":
		return
	var mi := MeshInstance3D.new()
	mi.name = "EQUIP_MESH"
	if spec.begins_with("prog:"):
		mi.mesh = _prog_weapon_mesh(spec.substr(5))
	elif ResourceLoader.exists(spec):
		var res = load(spec)
		if res is PackedScene:
			var inst = (res as PackedScene).instantiate()
			if inst is Node3D:
				att.add_child(inst)
				_equip_weapon_mesh = inst if inst is MeshInstance3D else null
				return
		elif res is Mesh:
			mi.mesh = res
	# E59.2(主人真机逮住: 占形抄了默认剑的静姿校正变换=飞离手1.4m): 挂点局部零变换=握柄即原点(美术契约)
	# 占形盒中心沿刀身上移半刃; glb模型按约定(原点=握柄)直接零变换即对位
	if spec.begins_with("prog:"):
		mi.position = Vector3(0, 0.45, 0)
	att.add_child(mi)
	_equip_weapon_mesh = mi
	# mesh_offset兜底(个别模型原点不守约定时表调: [x,y,z, ax,ay,az] 位置+欧拉角)
	var mo: Array = []
	if not spec.begins_with("prog:") and player != null:
		var it_e := EquipDB.item(String(player.data.get("_last_weapon_id", "")))
		mo = it_e.get("mesh_offset", [])
	if mo.size() >= 3:
		mi.position += Vector3(float(mo[0]), float(mo[1]), float(mo[2]))
	if mo.size() >= 6:
		mi.rotation = Vector3(deg_to_rad(float(mo[3])), deg_to_rad(float(mo[4])), deg_to_rad(float(mo[5])))

func _bone_global_rest(sk: Skeleton3D, idx: int) -> Transform3D:
	var t: Transform3D = sk.get_bone_rest(idx)
	var p := sk.get_bone_parent(idx)
	while p >= 0:
		t = sk.get_bone_rest(p) * t
		p = sk.get_bone_parent(p)
	return t

func _equip_sword(u) -> void:
	# v25结构修(主人19:25二次抓到白棒子): 判据=有真3D资产(visual_root)者永不挂占位盒剑。
	# 教训: 先试过按网格命名探测(sword/axe...), 实测Barbarian武器融在身体网格"Ch19"里
	# 名字探测必漏=又一处"凭猜施工"被取证拦回。占位盒剑只属于方块占位人, 结构上分家。
	if u.visual_root != null:
		return
	var pivot := Node3D.new()
	pivot.position = Vector3(0.45, 0.55, 0.0)
	pivot.rotation = Vector3(0.85, 0.45, 0.0)
	u.body_mesh.add_child(pivot)
	var sw := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.11, 0.95, 0.11)
	sw.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.84, 0.88)
	sw.material_override = mat
	sw.position = Vector3(0, 0.42, -0.3)
	sw.rotation.x = -PI / 2.0
	pivot.add_child(sw)
	u.swing_pivot = pivot
	u.weapon_anchor = pivot  # 盒剑单位同接判定锚(雷②全量焊响)

func _equip_wedge(u, radius: float = 0.0, angle_deg: float = 0.0) -> void:
	# v16审计(P1-9): 缺省从招式表首攻hitbox推导, 不再两处硬编码漂移
	if radius <= 0.0:
		for mm2 in u.data.get("moves", []):
			if String(mm2.get("type", "")) == "attack" and not mm2.get("hitbox", {}).is_empty():
				var hb2: Dictionary = mm2.get("hitbox", {})
				radius = float(hb2.get("radius", 1.4)) + 0.4
				angle_deg = float(hb2.get("angle_deg", 140.0))
				break
	if angle_deg <= 0.0:
		angle_deg = 140.0
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	var verts := PackedVector3Array()
	var n := 10
	var half := deg_to_rad(angle_deg * 0.5)
	for i in n:
		var a0 := -half + 2.0 * half * float(i) / float(n)
		var a1 := -half + 2.0 * half * float(i + 1) / float(n)
		verts.append(Vector3(0, 0.06, 0))
		verts.append(Vector3(sin(a0) * radius, 0.06, -cos(a0) * radius))
		verts.append(Vector3(sin(a1) * radius, 0.06, -cos(a1) * radius))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1, 0.18, 0.12, 0.6)
	mi.material_override = mat
	mi.visible = false
	u.add_child(mi)
	u.wedge_mesh = mi


func oklab_of(c: Color) -> Color:
	# E21 P0: 与grade.gdshader to_oklab同公式(sRGB→linear→LMS→cbrt→Lab)
	var lr: float = c.r / 12.92 if c.r <= 0.04045 else pow((c.r + 0.055) / 1.055, 2.4)
	var lg: float = c.g / 12.92 if c.g <= 0.04045 else pow((c.g + 0.055) / 1.055, 2.4)
	var lb: float = c.b / 12.92 if c.b <= 0.04045 else pow((c.b + 0.055) / 1.055, 2.4)
	var ml: float = 0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb
	var mm: float = 0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb
	var ms: float = 0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb
	ml = pow(maxf(ml, 0.0), 1.0 / 3.0); mm = pow(maxf(mm, 0.0), 1.0 / 3.0); ms = pow(maxf(ms, 0.0), 1.0 / 3.0)
	return Color(0.2104542553 * ml + 0.7936177850 * mm - 0.0040720468 * ms,
		1.9779984951 * ml - 2.4285922050 * mm + 0.4505937099 * ms,
		0.0259040371 * ml + 0.7827717662 * mm - 0.8086757660 * ms, 1.0)

func _scene_spawned() -> bool:
	# E30 G1b: 场景实体(spawn)已建标记——重载场景时不重复生成单位(切场景=换布景, 单位保留)
	return _spawn_built

var _spawn_built := false

var _outline_mats: Array = []  # E32: 所有描边材质(视野变时统一喂width_m)
var _mask_sv: SubViewport = null       # E35: 剪影遮罩视口(只渲角色层)
var _mask_cam: Camera3D = null
var _mask_rt: Texture2D = null
var _mask_img: Image = null
var _mask_frame_i := 0
var _grab_dead := false  # E37d: dummy渲染器抓帧失败一次即停(防每帧ERROR刷屏)
var perf_panel: ColorRect = null  # E38(主人11-28建议): 性能浮窗——默认关, F5开关, 右上角每秒刷
var perf_label: Label = null
var perf_acc := 0.0
var dmg_nums: Array = []  # E39.4飘字: [{label, t, vy}] 上限40(群怪防刷屏)
var equip_mgr = null  # W2装备(EquipMgr): 5槽/地上拾取/保底掉落
var ui_inv = null  # W2-B段: Tab角色面板(装备/背包/属性)
var drop_rng := RandomNumberGenerator.new()  # 种子可设(闸T5掉序可复现)
var _sil_mat: ShaderMaterial = null

func _attach_outline(host: Node) -> void:
	# E32描边机制(主人方案): Inverted Hull壳——克隆host下每个mesh, 沿法线外扩1屏幕像素只画背面纯黑
	# 活体单位默认挂(_make_unit), 场景物按表白名单挂(props.outline=true)
	var srcs: Array = []
	var stq: Array = [host]
	while not stq.is_empty():
		var nq: Node = stq.pop_back()
		for cq in nq.get_children():
			stq.append(cq)
		if nq is MeshInstance3D and not nq.name.begins_with("OL_"):
			srcs.append(nq)
	for src in srcs:
		if src.mesh == null or src.mesh is PlaneMesh or src.mesh is QuadMesh:
			continue  # E33g2: 血条quad不描边
		# E33g17(壳挂点终局): 壳必须与src同级(骨骼src的父=壳的父), skeleton照抄src.skeleton天然正确;
		# 旧挂src之下时路径算术多一层(../..)在Godot相对路径解析里反而指偏→bind pose黑团(壳开壳关对比实锤: 壳开=2300px黑麻团)
		var shp: Node = src.get_parent()
		if shp == null:
			continue
		if not (shp is Skeleton3D) and not (src.get_parent() is Node3D):
			continue
		if not (shp is Skeleton3D):
			continue  # 蒙皮mesh才描边(武器硬表面件走白名单以后精做)
		var shell := MeshInstance3D.new()
		shell.mesh = src.mesh
		var om := ShaderMaterial.new()
		om.shader = load("res://shaders/outline.gdshader")
		shell.material_override = om
		shell.name = "OL_" + src.name
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_outline_mats.append(om)
		shell.add_to_group("pixel2d")  # E33: 描边壳与本体同批量化
		# E33g19根因终案(红壳实验实锤): 描边壳是**新场景节点**——Godot蒙皮要求节点显式skin引用, 只设skeleton不够; 且新节点默认skin=null→bind pose。正解=照抄src的skin引用+同级挂+骨骼照抄
		shp.add_child(shell)
		if String(src.skeleton) != "":
			shell.skeleton = src.skeleton
		if src.skin != null:
			shell.skin = src.skin

var _pixelized_mats: Array = []  # E33: 像素化材质引用(视野联动喂grid_m)

func _pixelize_2d_flat(mi: MeshInstance3D) -> void:
	# E35p: 白名单场景物的像素化——纯色材质版(每面吸附到最近板色, 保留明暗面数但去掉连续渐变)
	if mi.material_override is StandardMaterial3D:
		var src: StandardMaterial3D = mi.material_override
		var dup := src.duplicate() as StandardMaterial3D
		var c: Color = dup.albedo_color
		# 面明暗由光照给, 材质保持原色; 渐变压制=roughness1+specular0(像素面平坦)
		dup.roughness = 1.0
		dup.metallic = 0.0
		dup.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mi.material_override = dup

func _pixelize_2d(host: Node) -> void:
	# E33(主人方案: 活体默认/场景白名单): 3D→2D像素化=直接替换本体材质(UV吸附大色块+描边壳)
	# 首版克隆壳路废——同体双mesh同深度Z-fighting, 本体永远赢=档3"无差别"真身
	# E33g6遍历根=host自身(旧根是host.visual_root→只扫到骨骼子树, 武器/挂饰等host直属mesh全漏=蓝灰件乱插的真身)
	var stq: Array = [host]
	while not stq.is_empty():
		var nq: Node = stq.pop_back()
		for cq in nq.get_children():
			stq.append(cq)
		if nq is MeshInstance3D and String(nq.name).begins_with("OL_"):
			nq.visible = false  # E33g8: 旧描边壳隐藏(新OLPX同级壳接替), 防双壳
		if nq is MeshInstance3D and nq.mesh != null and (nq.material_override is StandardMaterial3D or (nq.material_override == null and nq.mesh.get_surface_count() > 0 and nq.mesh.surface_get_material(0) is StandardMaterial3D)):
			var sm: StandardMaterial3D = nq.material_override if nq.material_override != null else nq.mesh.surface_get_material(0)
			if sm.albedo_texture == null:
				continue  # 纯色材质无纹理可量化, 跳过(描边仍生效)
			# E33g3: override材质可能是被早期降采样污染的副本(山贼蓝幽灵衣)——纹理优先取槽位原材质(4096真衣)
			if nq.material_override != null and nq.mesh.get_surface_count() > 0:
				var slotm = nq.mesh.surface_get_material(0)
				if slotm is StandardMaterial3D and (slotm as StandardMaterial3D).albedo_texture != null and (slotm as StandardMaterial3D).albedo_texture.get_width() > sm.albedo_texture.get_width():
					sm = slotm
			var pm := ShaderMaterial.new()
			pm.shader = load("res://shaders/pixelize.gdshader")
			# E33g9: 蒙皮声明走shader render_mode(见pixelize.gdshader)——ShaderMaterial无此属性(瞎猜当场现形)
			pass  # E33g7修正: 本体ShaderMaterial蒙皮自动工作(引擎vertex前应用骨骼)——黑麻团真身=OLPX描边壳skeleton路径错一层(壳是Ch19的子, "../"只到Ch19不到Skeleton3D)
			# E33g根因(主人v168"山贼绘制问题"实锤=蓝色幽灵): 纹理是材质属性不是mesh属性——共享mesh的模型(山贼/夜煞共用Ch19网格)用surface_get_material(0)取"槽位默认材质"(蓝幽灵色), 不是该实例自己的贴图→把山贼染成蓝灰还盖本体
			# 正解=用即将被替换的本体材质sm自己的albedo_texture
			pm.set_shader_parameter("char_tex", sm.albedo_texture)
			pm.set_shader_parameter("uv_cells", 96.0)  # E33g13: 96格=细吸附, 色漂移(肩甲蓝块)减半而块感仍在(4096纹理粗吸附必然漂移, 能力边界已交底)
			nq.set_meta("px_orig_mat", sm)
			nq.material_override = pm
			_pixelized_mats.append(pm)
			# E33g2: 像素化本体配专属描边壳(pixelize+draw_line+cull_front, 同格量化外扩半格)
			var olx := MeshInstance3D.new()
			olx.mesh = nq.mesh
			var olm := ShaderMaterial.new()
			olm.shader = load("res://shaders/pixelize_line.gdshader")
			olm.set_shader_parameter("grid_m", 1.5 * (cam.size / 270.0) if cam != null else 0.08)
			olx.material_override = olm
			olx.name = "OLPX_" + nq.name
			olx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if nq.get_parent() != null:
				nq.get_parent().add_child(olx)  # E33g19: 同级挂+骨骼/skin双照抄(蒙皮三件套)
				if String(nq.skeleton) != "":
					olx.skeleton = nq.skeleton
				if nq.skin != null:
					olx.skin = nq.skin
# E33e事故链全清: sort_to_previous/sort_offset均非3D属性(瞎猜API名, 出厂带病+验证超时错怪机器=双错)——3D遮挡本应走深度缓冲, 病根在"竖面地面墙", 见E33f回滚

func _update_outline_width() -> void:
	# 1屏幕像素的世界宽 = 垂直视野米 / 画布高270(正交无透视, 全画布恒定)
	if _outline_mats.is_empty():
		return
	# E33h(主人v171实机判"描边比截图粗"): 截图=近景特写(角色100px), 实机=默认视线(角色31px)——2px世界宽在近景显细在实机显粗(占角色1/15=糊边)。描边按实机维度: 1px外扩+0.35半像素余量(法线外扩斜向投影损耗)
	# E34d(主人v174"厚描边盔甲"判): 法线外扩1px在斜俯视下轮廓带≈1.5-2px宽+本体深色衣=黑带与身体连成一片像盔甲; 收0.6px=屏幕半像素带, 黑线独立成线不吃身体
	var w_m: float = 0.6 * cam.size / 270.0 if cam != null else 0.033
	if not _pixelized_mats.is_empty():
		var gm33: float = cam.size / 270.0 if cam != null else 0.055
		for pm33 in _pixelized_mats:
			pm33.set_shader_parameter("grid_m", gm33)
	for om in _outline_mats:
		om.set_shader_parameter("width_m", w_m)

func _make_bar_quad(u, w: float, h: float, y: float, col: Color, slot: String) -> void:
	# E25k5根因收口: 条mesh用竖面QuadMesh(面朝相机零压缩)——PlaneMesh平铺+旋转补偿在斜视下高度被压到~1px(条糊进身体=主人"两条红条"里那条假红), 这是条类乱象的几何总根
	var bgq := MeshInstance3D.new()
	var pmm := QuadMesh.new()
	pmm.size = Vector2(w, h)
	bgq.mesh = pmm
	bgq.rotation_degrees = Vector3(-90, 0, 0)  # E25l: 一次性面朝上(平躺)——条高0.10m平躺斜视压成1.6px可读; 不再逐帧billboard(螺旋bug源)
	var bm: ShaderMaterial = ShaderMaterial.new()
	bm.shader = load("res://shaders/bar_combined.gdshader")
	bm.set_shader_parameter("bar_color", col)
	bgq.material_override = bm
	bgq.position = Vector3(0, y, 0)
	bgq.name = "Bar_" + slot
	bgq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	u.add_child(bgq)
	match slot:
		"hp": u.bar_mat = bm
		"poise":
			u.bar2_mat = bm
			bm.set_shader_parameter("frame_color", Color(0.04, 0.05, 0.06, 0.55))  # E25b: 半透明薄框
		"inner": u.bar3_mat = bm

func _equip_poise_bar(u) -> void:
	_make_bar_quad(u, 0.9, 0.10, 2.07, Color(0.35, 0.85, 0.9), "poise")  # E25k8c: 2px条

func _equip_inner_bar(u) -> void:
	_make_bar_quad(u, 0.9, 0.10, 1.99, Color(0.3, 0.9, 0.45), "inner")  # E25k8c: 2px条

func _equip_mob_box(u) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 1.0, 1.0)
	mi.mesh = bm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.unshaded = true
	mm.albedo_color = Color(0.15, 0.95, 1.0, 0.5)
	mi.material_override = mm
	mi.position = Vector3(0, 0.6, 0)
	mi.visible = false
	u.add_child(mi)
	u.body_box_mesh = mi

func load_settings() -> Dictionary:
	if FileAccess.file_exists("user://settings.cfg"):
		return JSON.parse_string(FileAccess.get_file_as_string("user://settings.cfg"))
	return {}

func save_settings(sc: Dictionary) -> void:
	var wf := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
	if wf != null:
		wf.store_string(JSON.stringify(sc))

func _ui_in(c: Control) -> void:
	_ui(c)

func apply_settings_now(sc: Dictionary) -> void:
	# E19f设置系统P1: 光影档/全屏即时应用(渲染模式走重启通道)
	_light_stage = clampi(int(sc.get("light_stage", _light_stage)), 0, 4)
	_apply_light_stage()
	var fs := bool(sc.get("fullscreen", false))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)

func _ui(l: Control) -> void:
	if _ui_font == null:
		_ui_font = load("res://fonts/ui.woff2") as Font
	if _ui_font != null:
		l.add_theme_font_override("font", _ui_font)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.offset = Vector2(0, 54)  # 11-18排版: 让开顶部布局牌(10~60), 消除叠字
	add_child(hud)
	var bg := ColorRect.new()
	bg.position = Vector2(10, 10)
	bg.size = Vector2(206, 24)
	bg.color = Color(0.05, 0.05, 0.08, 0.8)
	hud.add_child(bg)
	seg_a = ColorRect.new(); seg_a.color = Color(0.3, 0.5, 1.0); seg_a.position = Vector2(12, 13); hud.add_child(seg_a)
	seg_b = ColorRect.new(); seg_b.color = Color(1.0, 0.25, 0.2); seg_b.position = Vector2(12, 13); hud.add_child(seg_b)
	seg_c = ColorRect.new(); seg_c.color = Color(0.55, 0.55, 0.6); seg_c.position = Vector2(12, 13); hud.add_child(seg_c)
	playhead = ColorRect.new(); playhead.color = Color(1, 1, 1); playhead.size = Vector2(2, 28); playhead.position = Vector2(12, 11); hud.add_child(playhead)
	hud_label = Label.new(); _ui(hud_label); hud_label.position = Vector2(12, 36); hud.add_child(hud_label)
	state_label = Label.new(); _ui(state_label); state_label.position = Vector2(12, 116); add_child(state_label)
	hud.visible = false
	feedback_label = Label.new()
	_ui(feedback_label)
	feedback_label.position = Vector2(14, 150)
	feedback_label.modulate.a = 0.0
	add_child(feedback_label)
	# E18: 左下角玩家状态HUD(名字+血/韧性/内力三槽)——2D层, 结构性免疫3D吸附抖动
	corner_hud = CanvasLayer.new()
	corner_hud.layer = 2
	add_child(corner_hud)
	# E18f: 删overscale setter——Godot4.7 CanvasLayer无此属性(运行时invalid get报错致本函数中断, 三槽全丢真身; 上轮"顺序修"改的是不存在的属性=瞎修)
	var cname := Label.new()
	_ui(cname)
	cname.text = "女剑士"
	cname.position = Vector2(8, 214)  # E18d: 窗口÷ps=480x270画布, 底部留白(232太靠边被裁)
	corner_hud.add_child(cname)
	# E36: 常驻Lv+经验条(名牌上方一行, 灰盒但恒在——成长必须可见可感)
	var elv := Label.new()
	_ui(elv)
	elv.text = "Lv1  经验 0/3"
	elv.position = Vector2(8, 184)  # E35z25(主人截图: 经验行200与名牌214/条212三线叠压): 文字上移, 行距拉开
	elv.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	corner_hud.add_child(elv)
	exp_label = elv
	# E35z25c(两次竖排都压字——竖空间本来就不够): 经验条改横排在文字右侧同行, 垂直方向零交叠(结构解)
	var ebx := ColorRect.new()
	ebx.color = Color(0.04, 0.04, 0.06, 0.9)
	ebx.position = Vector2(120, 188)
	ebx.size = Vector2(72, 8)
	corner_hud.add_child(ebx)
	exp_fill = ColorRect.new()
	exp_fill.color = Color(0.85, 0.75, 0.3)
	exp_fill.position = Vector2(121, 189)
	exp_fill.size = Vector2(0, 6)
	corner_hud.add_child(exp_fill)
	var rows := [["hp", Color(0.85, 0.2, 0.2), 512], ["poise", Color(0.35, 0.85, 0.9), 524], ["inner", Color(0.3, 0.9, 0.45), 536]]
	corner_fills = []
	# E26d: 玩家三槽同名牌风格——黑框+暗色残量底+亮fill(残量不再是纯黑, 掉血可见"少了哪一截")
	var darks := [Color(0.32, 0.07, 0.07), Color(0.08, 0.30, 0.33), Color(0.10, 0.34, 0.16)]
	var di18 := 0
	for rr in rows:
		var bgr := ColorRect.new()
		bgr.color = Color(0.04, 0.04, 0.06, 0.95)
		bgr.position = Vector2(8, float(rr[2]) / 2.0 - 18.0)
		bgr.size = Vector2(120, 8)
		corner_hud.add_child(bgr)
		var dkr := ColorRect.new()
		dkr.color = darks[di18]
		dkr.position = Vector2(9, float(rr[2]) / 2.0 - 17.0)
		dkr.size = Vector2(118, 6)
		corner_hud.add_child(dkr)
		var fr2 := ColorRect.new()
		fr2.color = rr[1]
		fr2.position = Vector2(9, float(rr[2]) / 2.0 - 17.0)
		fr2.size = Vector2(118, 6)  # E26d: 6px厚(旧4)+暗底衬残量
		corner_hud.add_child(fr2)
		di18 += 1
		corner_fills.append(fr2)

func _set_rot(q: Node3D, r: Vector3) -> void:
	var t := q.transform
	t.basis = Basis.from_euler(r)
	q.transform = t

func _foe_top_y(u) -> float:
	# 头顶=碰撞体顶+0.15(表驱动可靠, 不含武器)
	var top := 1.75
	var cs2: CollisionShape3D = null
	for ch2 in u.get_children():
		if ch2 is CollisionShape3D:
			cs2 = ch2
			break
	if cs2 != null and cs2.shape is CapsuleShape3D:
		var cp: CapsuleShape3D = cs2.shape
		top = cs2.position.y + cp.height * 0.5 + 0.15
	elif cs2 != null and cs2.shape is BoxShape3D:
		var bp: BoxShape3D = cs2.shape
		top = cs2.position.y + bp.size.y * 0.5 + 0.15
	return top


var _st_icon_cache := {}
var _ws60_cache := {}

func _wstatus_static() -> Dictionary:
	if _ws60_cache.is_empty():
		var j = TableIO.load_json("res://data/config/wuxing_status.json")
		if j != null:
			_ws60_cache = j
	return _ws60_cache

func _status_icon_tex(key: String) -> Texture2D:
	# E60: 表icons路径优先(美术槽), 空=程序化8x8点阵占位
	var ws60 := _wstatus_static()
	var ipath := String(ws60.get("icons", {}).get(key, ""))
	if ipath != "" and ResourceLoader.exists(ipath):
		return load(ipath)
	if _st_icon_cache.has(key):
		return _st_icon_cache[key]
	var patterns := {
		"灼烧": ["00011000","00111100","01111110","01111110","00111100","00011000","00001000","00000000"],
		"中毒": ["00011000","00111100","01100110","01100110","01111110","00111100","00011000","00000000"],
		"迟缓": ["00011000","00111100","01111110","01111110","00111100","00011000","00000000","00000000"],
		"破甲": ["01111110","00111100","00011000","00001100","00000110","00000011","00000000","00000000"],
		"虚弱": ["11000011","01100110","00111100","00011000","00011000","00111100","01100110","11000011"],
		"出血": ["00011000","00111100","01111110","01111110","00111100","00011000","00011000","00000000"],
	}
	var colors := {
		"灼烧": Color(1.0, 0.45, 0.1), "中毒": Color(0.4, 0.9, 0.35), "迟缓": Color(0.35, 0.65, 0.95),
		"破甲": Color(0.75, 0.75, 0.8), "虚弱": Color(0.75, 0.5, 0.9), "出血": Color(0.95, 0.2, 0.2),
	}
	var pat: Array = patterns.get(key, ["00000000","00111100","01111110","01111110","01111110","01111110","00111100","00000000"])
	var col: Color = colors.get(key, Color(1, 1, 1))
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		var row := String(pat[y])
		for x in 8:
			img.set_pixel(x, y, col if x < row.length() and row[x] == "1" else Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	_st_icon_cache[key] = tex
	return tex

func _build_foe_hud() -> void:
	# E26名牌2D化: 每敌人 hp红条+poise青条(屏幕层, 16px宽×2px高×2条紧贴)
	_foe_hud = CanvasLayer.new()
	_foe_hud.layer = 2  # E26c: 名牌进SubViewport画布内(与玩家HUD/帧数据条同层, sv截图可拍; 旧layer3挂根窗口=headless拍不到+分辨率脱钩)
	sv.add_child(_foe_hud)
	# E26e(主人v140三判): 遍历sv全部单位(木桩曾被units_all.erase漏登记→其3D条存活=木桩不一样+移动闪真身); 名牌放大26×9+暗色残量底(与v139差异肉眼可辨)
	var allu: Array = []
	for nd in sv.get_children():
		if nd != player and nd.get("hp") != null and nd.get("data") != null:
			allu.append(nd)
	for u in allu:
		var bg := ColorRect.new()
		bg.color = Color(0.04, 0.04, 0.06, 0.95)
		bg.size = Vector2(26, 9)
		_foe_hud.add_child(bg)
		var hpdk := ColorRect.new()
		hpdk.color = Color(0.32, 0.07, 0.07)
		hpdk.size = Vector2(24, 3)
		hpdk.position = Vector2(1, 1)
		bg.add_child(hpdk)
		var hpr := ColorRect.new()
		hpr.color = Color(0.85, 0.2, 0.2)
		hpr.size = Vector2(24, 3)
		hpr.position = Vector2(1, 1)
		bg.add_child(hpr)
		var podk := ColorRect.new()
		podk.color = Color(0.08, 0.30, 0.33)
		podk.size = Vector2(24, 3)
		podk.position = Vector2(1, 5)
		bg.add_child(podk)
		var pur := ColorRect.new()
		pur.color = Color(0.35, 0.85, 0.9)
		pur.size = Vector2(24, 3)
		pur.position = Vector2(1, 5)
		bg.add_child(pur)
		for nn in ["HpBar", "Bar_poise", "Bar_inner"]:
			var q = u.get_node_or_null(nn)
			if q != null:
				q.visible = false
		var stl := Label.new()
		# E45.1修3(4倍放大自验逮住): 名牌在sv层吃主题子集字体, "破甲"两字缺字形=豆腐块——状态名新词必须显式全量fusion12
		var _fjs := load("res://fonts/ui_fusion12.ttf") as Font
		if _fjs != null:
			stl.add_theme_font_override("font", _fjs)
		var us_np: Variant = TableIO.load_json("res://data/config/ui_style.json")
		var si_cfg: Dictionary = (us_np if us_np is Dictionary else {}).get("nameplate", {}).get("status_icons", {})
		stl.add_theme_font_size_override("font_size", int(si_cfg.get("text_font_size", 8)))
		stl.add_theme_color_override("font_color", Color(1, 0.92, 0.5))
		stl.add_theme_constant_override("outline_size", 4)
		stl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		var si_c2: Dictionary = si_cfg
		var to: Array = si_c2.get("text_offset", [-14, 10])
		stl.position = Vector2(float(to[0]), float(to[1]))  # E60.1: 数字行位置表驱动
		bg.add_child(stl)
		var icrow := HBoxContainer.new()
		icrow.name = "StatusIcons"
		var io: Array = si_cfg.get("icons_origin", [-34, -2])
		icrow.position = Vector2(float(io[0]), float(io[1]))
		icrow.add_theme_constant_override("separation", int(si_cfg.get("gap_px", 2)))
		bg.add_child(icrow)
		_foe_bars.append({"unit": u, "bg": bg, "hp": hpr, "po": pur, "st": stl, "icons": icrow})

func _update_foe_bars_2d() -> void:
	if _foe_hud == null or cam == null:
		return
	for fb in _foe_bars:
		var u = fb["unit"]
		if not is_instance_valid(u):
			fb["bg"].visible = false
			continue
		var top: float = _foe_top_y(u)
		var sp: Vector2 = cam.unproject_position(u.global_position + Vector3(0, top, 0))
		var bg: ColorRect = fb["bg"]
		bg.visible = u.hp > 0.0 and sp.x > -50 and sp.x < 530 and sp.y > -50 and sp.y < 600
		bg.position = Vector2(roundi(sp.x - 13), roundi(sp.y - 13))
		var hr: float = clampf(u.hp / maxf(1.0, float(u.data["resources"]["hp"]["max"])), 0.0, 1.0)
		var pr2: float = clampf(u.poise / maxf(1.0, u.poise_max), 0.0, 1.0)
		fb["hp"].size.x = roundf(24.0 * hr)
		fb["po"].size.x = roundf(24.0 * pr2)
		# E60(扎实化⑤): 状态角标=图标行(点阵图+剩余秒), 文字降为tooltip——一眼辨状态
		var stxt := ""
		var refreshed := false  # E45.4(主人问刷新表现, 业界对齐WoW/暗黑4): 状态连续不演消失重现, 刷新瞬间=闪白+脉冲
		if not fb.has("last_rem"):
			fb["last_rem"] = {}
		for sk in u.statuses.keys():
			if bool(u.statuses[sk].get("hidden", false)):
				continue  # E45.2信息分层: 内部机制状态(易伤窗)不显形, 玩家只看得见自己理解的状态
			var rem_now: float = float(u.statuses[sk]["remaining"])
			var rem_old: float = float(fb["last_rem"].get(sk, -9.9))
			if rem_now > rem_old + 0.15:
				refreshed = true  # remaining跳回=续上, 演脉冲
			stxt += "%s%.1f " % [sk, rem_now]
			fb["last_rem"][sk] = rem_now
		fb["st"].text = stxt
		# E60状态图标行: 每可见状态一枚(表icons优先, 空=程序点阵), tooltip=名+desc
		var si_cfg61: Dictionary = TableIO.load_json("res://data/config/ui_style.json").get("nameplate", {}).get("status_icons", {}) if FileAccess.file_exists(TableIO.resolve_path("res://data/config/ui_style.json")) else {}
		var icrow: HBoxContainer = fb["icons"]
		var want := {}
		for sk2 in u.statuses.keys():
			if not bool(u.statuses[sk2].get("hidden", false)):
				want[String(sk2)] = true
		var have := {}
		for c in icrow.get_children():
			var ck := String(c.get_meta("st_key", ""))
			if want.has(ck):
				have[ck] = c
			else:
				c.queue_free()
		for wk in want.keys():
			if have.has(wk):
				continue
			var tr := TextureRect.new()
			tr.set_meta("st_key", wk)
			tr.texture = _status_icon_tex(String(wk))
			var siz_i: int = int(si_cfg61.get("size_px", 13))
			tr.custom_minimum_size = Vector2(siz_i, siz_i)
			var sd60: Dictionary = _wstatus_static().get("statuses", {}).get(String(wk), {})
			tr.tooltip_text = "%s\n%s" % [String(wk), String(sd60.get("desc", ""))]
			icrow.add_child(tr)
		if refreshed:
			fb["pulse"] = 0.25
		if float(fb.get("pulse", 0.0)) > 0.0:
			fb["pulse"] = float(fb["pulse"]) - get_physics_process_delta_time()
			var pp: float = 1.0 + 0.35 * (float(fb["pulse"]) / 0.25)
			fb["st"].scale = Vector2(pp, pp)
			fb["st"].pivot_offset = Vector2(20, 4)
			fb["icons"].scale = Vector2(pp, pp)
			fb["icons"].pivot_offset = Vector2(16, 6)
			fb["st"].add_theme_color_override("font_color", Color(1, 1, 1))
		else:
			fb["st"].scale = Vector2(1, 1)
			fb["icons"].scale = Vector2(1, 1)
			fb["st"].add_theme_color_override("font_color", Color(1, 0.92, 0.5))

func _build_char_panel() -> void:
	# E36: P键角色面板(灰盒: 等级/经验/四属性/装备三槽) — 与W2装备系统共用
	char_panel = ColorRect.new()
	char_panel.color = Color(0.05, 0.05, 0.08, 0.92)
	char_panel.position = Vector2(140, 60)
	char_panel.size = Vector2(200, 150)
	char_panel.visible = false
	corner_hud.add_child(char_panel)
	panel_labels = []
	for i in 8:
		var pl := Label.new()
		_ui(pl)
		pl.position = Vector2(12, 8 + i * 17)
		pl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.92))
		char_panel.add_child(pl)
		panel_labels.append(pl)

func _refresh_panel() -> void:
	if char_panel == null or not char_panel.visible:
		return
	var g: Dictionary = URScript.growth_cfg.get("player", {})
	var th: Array = g.get("exp_to_level", [0, 3])
	var nxt: int = int(th[mini(player.level, th.size() - 1)]) if player.level < th.size() else -1
	panel_labels[0].text = "角色 · %s" % String(player.data.get("display_name", "?"))
	panel_labels[1].text = "等级 Lv%d" % player.level
	panel_labels[2].text = ("经验 %d/%d" % [player.exp, nxt]) if nxt >= 0 else "经验 %d(MAX)" % player.exp
	panel_labels[3].text = "生命 %.0f/%.0f" % [player.hp, player.hp_max]
	panel_labels[4].text = "攻击 x%.2f" % player.stat_mult("attack", 1.0)
	panel_labels[5].text = "韧性 %.0f" % player.poise_max
	panel_labels[6].text = "速度 %.2f" % player.speed
	panel_labels[7].text = "装备: 武器[无] 护甲[无] 饰品[无]"

func _on_player_leveled(_u, nl: int) -> void:
	Pres.trigger(null, "on_levelup", {})  # E63: 升级音效走管线
	if OS.get_environment("NO_SAVE") == "":
		SaveMgr.rotate_auto(self)  # E61.1: 自动存滚动3份
	# E36: 升级=屏幕中央弹窗2秒+面板即时刷新
	# E36c(主人11-27"数值是硬编码吗"自查): 文案从曲线实时算差值——改表+8%弹窗就喊+8%, 消灭写死文案(广告先行家族补刀)
	var cv: Dictionary = URScript.growth_cfg.get("player", {}).get("curve", {})
	var atk_c: Array = cv.get("attack", [])
	var hp_c: Array = cv.get("hp", [])
	var txt := "升级！Lv%d" % nl
	if atk_c.size() >= nl and nl >= 2:
		txt += "  攻击+%d%%" % int(round((float(atk_c[nl - 1]) - float(atk_c[nl - 2])) * 100))
	if hp_c.size() >= nl and nl >= 2:
		txt += "  生命上限+%d%%" % int(round((float(hp_c[nl - 1]) - float(hp_c[nl - 2])) * 100))
	levelup_label.text = txt
	levelup_label.visible = true
	levelup_t = 2.0
	_refresh_panel()

func _update_hud() -> void:
	# E18: 左下角三槽每帧刷(2D整数宽度, 无3D相位问题)
	# (兜底挪到函数首行——旧版在frame_hud早退之后, 开关一关三槽永不刷新=您截图"槽乱变"的当下真身)
	if exp_label != null and player != null:
		var gth: Array = URScript.growth_cfg.get("player", {}).get("exp_to_level", [0, 3])
		var nx: int = int(gth[mini(player.level, gth.size() - 1)]) if player.level < gth.size() else player.exp + 1
		exp_label.text = "Lv%d  经验 %d/%d" % [player.level, player.exp, nx]
		var frac := clampf(float(player.exp) / maxf(1.0, float(nx)), 0.0, 1.0)
		exp_fill.size.x = 70.0 * frac
	_perf_overlay(get_physics_process_delta_time())  # E38
	_tick_dmg_nums(get_physics_process_delta_time())  # E39.4
	equip_mgr.tick(get_physics_process_delta_time())  # W2: 地上件浮动+碰触拾取
	Pres.tick(get_physics_process_delta_time(), float(Engine.get_physics_frames()) / 60.0)  # E47a: bound脉冲呼吸
	if levelup_t > 0.0:
		levelup_t -= get_process_delta_time()
		if levelup_t <= 0.0:
			levelup_label.visible = false
	if corner_fills.size() == 3 and player != null:
		var rr0 := clampf(player.hp / maxf(1.0, float(player.data["resources"]["hp"]["max"])), 0.0, 1.0)
		var rr1 := clampf(player.poise / maxf(1.0, player.poise_max), 0.0, 1.0)
		var rr2 := clampf(player.inner / maxf(1.0, player.inner_max), 0.0, 1.0)
		corner_fills[0].size.x = 118.0 * rr0
		corner_fills[1].size.x = 118.0 * rr1
		corner_fills[2].size.x = 118.0 * rr2
	# 11-18主人定装: 帧数据HUD=玩法级看招训练器(README自v15就在宣传它), 独立开关frame_hud常开, 不再搭debug车
	if not style_cfg().get("frame_hud", true):
		hud.visible = false
		return
	var atkr = null
	for u2 in units_all:
		if u2.state == u2.ATTACK and is_instance_valid(u2):
			atkr = u2
			break
	if atkr == null and player.state == player.ATTACK:
		atkr = player
	if atkr == null:
		# 常驻参照(主人10:43令): 无人出招时显示玩家主招静止帧数据, 训练器不该闪没
		var bm: Dictionary = player.move_def(player.basic_attack_id())
		if bm.is_empty():
			hud.visible = false
			return
		hud.visible = true
		var fb: Dictionary = bm.get("frames", {})
		var su0: float = float(fb.get("startup", 4))
		var ac0: float = float(fb.get("active", 3))
		var rc0: float = float(fb.get("recovery", 8))
		var tot0: float = maxf(1.0, su0 + ac0 + rc0)
		seg_a.position.x = 12
		seg_a.size = Vector2(200.0 * su0 / tot0, 18)
		seg_b.position.x = 12 + 200.0 * su0 / tot0
		seg_b.size = Vector2(200.0 * ac0 / tot0, 18)
		seg_c.position.x = 12 + 200.0 * (su0 + ac0) / tot0
		seg_c.size = Vector2(200.0 * rc0 / tot0, 18)
		playhead.position.x = 12
		hud_label.text = "%s · 待招: startup %df | hit %df | recover %df" % [String(player.data.get("display_name", "?")), int(su0), int(ac0), int(rc0)]
		return
	if atkr != null and atkr.runner != null:
		hud.visible = true
		var f: Dictionary = atkr.runner.move.get("frames", {})
		var su: float = float(f.get("startup", 4))
		var ac: float = float(f.get("active", 3))
		var rc: float = float(f.get("recovery", 8))
		var tot: float = maxf(1.0, su + ac + rc)
		seg_a.position.x = 12
		seg_a.size = Vector2(200.0 * su / tot, 18)
		seg_b.position.x = 12 + 200.0 * su / tot
		seg_b.size = Vector2(200.0 * ac / tot, 18)
		seg_c.position.x = 12 + 200.0 * (su + ac) / tot
		seg_c.size = Vector2(200.0 * rc / tot, 18)
		var prog: float = clampf(atkr.runner._t * 60.0 / tot, 0.0, 1.0)
		playhead.position.x = 12 + 200.0 * prog
		hud_label.text = "%s: startup %df | hit %df | recover %df" % [String(atkr.data.get("display_name", atkr.data.get("id", "?"))), int(su), int(ac), int(rc)]
	else:
		hud.visible = false

var _pix_font: Font = null  # E39e(主人"字体不好看"): 伤害数字=像素点阵体(Press Start 2P, OFL), 正文黑体与像素武侠不搭
var _fxn: Dictionary = {}  # E39g(主人: 美术槽要留, 后期优化不改代码): 伤害数字全参数表驱动 fx_numbers.json
var _fxn_font_loaded := false
var dmg_hud: CanvasLayer = null
var dmg_legend: Control = null  # E39m: 图例每帧随窗口同比(ready时窗口未定尺寸=一次性k39必错)  # E39h(主人"灰图像深青"): 飘字挂根视口层=grade色板管线之外, 数字保持表配真色(旧挂sv内被24色吸附=灰→深青真身)

func _ext_table(name: String) -> String:
	# E49(主人15:00"json归纳统一"): 全表统一走TableIO data/config镜像路——平铺特例废除(双约定=上轮放错层事故温床)
	var res_path := "res://data/config/" + name
	var resolved := TableIO.resolve_path(res_path)
	if resolved != res_path:
		return resolved
	return ""

func _fxn_get() -> Dictionary:
	if _fxn.is_empty():
		var side := _ext_table("fx_numbers.json")
		var f := FileAccess.open(side if side != "" else "res://data/config/fx_numbers.json", FileAccess.READ)
		assert(f != null, "FXN fx_numbers.json 读不到(发布路径零静默)")
		_fxn = JSON.parse_string(f.get_as_text())
		assert(_fxn.has("kinds") and _fxn.has("pop") and _fxn.has("rise"), "FXN 表结构缺关键段")
	return _fxn

func _on_damage_number(u, amount: float, kind: String, elem: String) -> void:
	# E39.4伤害飘字; E39f(主人"还是简陋, 借LoL效果")升级: LoL配方=粗描边+弹出回弹+上浮减速+尾段淡出+颜色语义, 全引擎能力零美术
	if amount < 0.5 or dmg_nums.size() >= int(_fxn_get().get("max_on_screen", 40)):
		return
	var fx: Dictionary = _fxn_get()
	var kd: Dictionary = fx["kinds"].get(kind, fx["kinds"]["normal"])
	var kcol: Array = kd["color"]
	# E39l(主人批"三便宜槽"): z_order图层序/layout_overrides分元素布局/kind_icons第二图标位——全表驱动零硬编码
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmg_hud.add_child(box)
	var lay: Dictionary = _fxn_get().get("layout", {})
	var lvo: Dictionary = _fxn_get().get("layout_overrides", {})
	if lvo.has(elem):
		lay = lvo[elem]  # 该元素有专属布局则整体替换(美术调火徽记偏移不动金)
	var nodes: Dictionary = {}
	var isc: float = float(_fxn_get().get("icon_scale", 2.0))
	var icn_path := String(_fxn_get().get("icons", {}).get(elem, ""))
	if icn_path != "":
		var itex := load(icn_path) as Texture2D
		if itex != null:
			nodes["icon"] = _dmg_icon(itex, lay.get("icon", {}), isc)
	# 第二图标位: 按克制kind挂图(如ke=暴击星), 不配则不挂
	var kind_path := String(_fxn_get().get("kind_icons", {}).get(kind, ""))
	if kind_path != "":
		var ktex := load(kind_path) as Texture2D
		if ktex != null:
			nodes["kind_icon"] = _dmg_icon(ktex, lay.get("kind_icon", {"x": 0, "y": -10}), isc)
	var lbl := Label.new()
	var npos: Dictionary = lay.get("number", {})
	lbl.position = Vector2(float(npos.get("x", 20)), float(npos.get("y", 0)))
	_ui(lbl)
	if not _fxn_font_loaded:
		_pix_font = load(String(fx["font"])) as Font
		_fxn_font_loaded = true
	if _pix_font != null:
		lbl.add_theme_font_override("font", _pix_font)
	lbl.add_theme_font_size_override("font_size", int(fx["font_size"]))
	lbl.text = str(roundi(amount))
	var base_scale: float = float(kd["scale"])
	lbl.add_theme_color_override("font_color", Color(float(kcol[0]), float(kcol[1]), float(kcol[2])))
	var ocol: Array = fx["outline_color"]
	lbl.add_theme_color_override("font_outline_color", Color(float(ocol[0]), float(ocol[1]), float(ocol[2])))
	lbl.add_theme_constant_override("outline_size", int(fx["outline_size"]))
	lbl.scale = Vector2(1, 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodes["number"] = lbl
	var zord: Array = lay.get("z_order", ["icon", "kind_icon", "number"])  # 数组后=画在上
	for zn in zord:
		if nodes.has(zn):
			box.add_child(nodes[zn])
	for zn in nodes:
		if not zord.has(zn):
			box.add_child(nodes[zn])
	# E45.2(主人②"伤害数字挡住破甲"): 轨道制——同目标按序轮转±轨, 取代纯随机抖动(随机会撞轨, 轮转物理隔开)
	var trk_i: int = int(u.get_meta("dmg_trk")) if u.has_meta("dmg_trk") else 0
	u.set_meta("dmg_trk", trk_i + 1)
	var tg: float = float(_fxn_get().get("track_gap", 16.0))
	var trk_off: float = float((trk_i % 3) - 1) * tg  # E45.3(主人"不用隔那么远, 同轨可覆盖"+业界对账): WoW/暗黑式纵向堆叠——横向仅微错开±12px防完全重合, 同轨重叠由旧字淡出自然解决; 真分区=dealt/taken(打人在敌头/挨打在己头)天然已成立
	dmg_nums.append({"lbl": box, "t": 0.7, "u": u, "s": base_scale, "jx": trk_off + randf_range(-2.0, 2.0)})

func _dmg_icon(tex: Texture2D, pos: Dictionary, sc: float) -> TextureRect:
	# E39l: 飘字图标统一构造(尺寸=8×icon_scale画布px, 位置=表配偏移)
	var ic := TextureRect.new()
	ic.texture = tex
	ic.size = Vector2(8.0 * sc, 8.0 * sc)
	ic.stretch_mode = TextureRect.STRETCH_SCALE
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(float(pos.get("x", 0)), float(pos.get("y", 0)))
	return ic

func _tick_dmg_nums(delta: float) -> void:
	# E39f: 运动曲线化——上浮用ease-out(起步快尾减速, LoL手感), 缩放用弹出回弹(1.35倍弹入0.12s回基), 淡出后0.3s
	var fx2: Dictionary = _fxn_get()
	var rise_h: float = float(fx2["rise"]["height_m"])
	var ease_r: float = float(fx2["rise"]["ease_rate"])
	var pop_o: float = float(fx2["pop"]["overshoot"])
	var pop_t: float = float(fx2["pop"]["settle_s"])
	var fade_t: float = float(fx2["fade_s"])
	for i in range(dmg_nums.size() - 1, -1, -1):
		var dn: Dictionary = dmg_nums[i]
		dn["t"] -= delta
		var uu = dn["u"]
		if not is_instance_valid(uu) or not is_instance_valid(dn["lbl"]):
			if is_instance_valid(dn["lbl"]):
				dn["lbl"].queue_free()
			dmg_nums.remove_at(i)
			continue
		var life: float = float(fx2["life_s"]) - float(dn["t"])
		var rise: float = rise_h * (1.0 - exp(-life * ease_r))
		var sp: Vector2 = cam.unproject_position(uu.global_position + Vector3(0, 3.3 + rise * 0.55, 0))  # E45.2: 飘字出生抬到名牌上方1米, 纵向也分区
		var k39: float = float(get_viewport().get_visible_rect().size.x) / 480.0  # 画布→窗口缩放(整数倍铁律保证恒整)
		if dmg_legend != null and is_instance_valid(dmg_legend):
			var lg3: Dictionary = _fxn_get().get("legend", {})
			dmg_legend.scale = Vector2(k39, k39)
			dmg_legend.position = Vector2(float(lg3.get("x", 474)) * k39 - dmg_legend.size.x * k39, float(lg3.get("y", 6)) * k39)
		var jit: float = dn.get("jx", 0.0)
		dn["lbl"].position = sp * k39 + Vector2(jit * k39, 0)
		var base_scale: float = dn["s"]
		var pop: float = 1.0 + pop_o * maxf(0.0, 1.0 - life / pop_t)
		# E39k(主人实机"没看见图标"病根): 内容(徽记/字体/偏移)随窗口同比缩放——旧版只缩位置, 1080p下16px徽记缩成针尖
		dn["lbl"].scale = Vector2(base_scale * pop * k39, base_scale * pop * k39)
		dn["lbl"].modulate.a = clampf(float(dn["t"]) / fade_t, 0.0, 1.0)
		if dn["t"] <= 0.0:
			dn["lbl"].queue_free()
			dmg_nums.remove_at(i)

func _perf_snapshot() -> Dictionary:
	# E37c(主人"要实测不要猜测"): 性能快照随遥测回传——实机群怪帧时/渲染量自动上报
	# p50/p95: 最近120帧的physics/process采样(m0每帧记录)
	return {
		"fps": Engine.get_frames_per_second(),
		"units": units_all.size(),
		"phys_p50": _pt_p50, "phys_p95": _pt_p95,
		"proc_p50": _pr_p50, "proc_p95": _pr_p95,
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
	}

var _pt_hist: Array = []
var _pr_hist: Array = []
var _pt_p50 := 0.0
var _pt_p95 := 0.0
var _pr_p50 := 0.0
var _pr_p95 := 0.0
var _perf_t0 := 0

func _perf_overlay(delta: float) -> void:
	# E38: 浮窗可见时每秒刷一次(逐帧刷=仪表本身成负载, 本末倒置)
	if perf_panel == null or not perf_panel.visible:
		return
	perf_acc += delta
	if perf_acc < 1.0:
		return
	perf_acc = 0.0
	var snap: Dictionary = _perf_snapshot()
	perf_label.text = "FPS %.0f\n帧p50 %.1fms\n帧p95 %.1fms\n单位 %d\ndraw %d" % [
		float(snap["fps"]), snap["phys_p50"] / 1000.0, snap["phys_p95"] / 1000.0, int(snap["units"]), int(snap["draw_calls"])]

func _perf_tick() -> void:
	# E37c修复(主人实机遥测当场逮住: p50恒0): _perf_t0从未赋值致永不采样——"设了≠生效了"第N次, 遥测的价值
	var now := Time.get_ticks_usec()
	if _perf_t0 > 0:
		_pt_hist.append(float(now - _perf_t0))
		if _pt_hist.size() > 120:
			_pt_hist.pop_front()
		if _pt_hist.size() >= 120 and Engine.get_physics_frames() % 120 == 0:
			var sh: Array = _pt_hist.duplicate()
			sh.sort()
			_pt_p50 = float(sh[60])
			_pt_p95 = float(sh[int(120 * 0.95)])
	_perf_t0 = now

func _spawn_foe(path: String, col: Color, pos: Vector3):
	var u = _make_unit(preload("res://scripts/core/unit_data.gd"), path, col, pos)
	u.scene_ref = sv
	_equip_sword(u)
	if style_cfg().get("debug_visuals", true):
		_equip_wedge(u)
	_equip_poise_bar(u)
	u.is_ai = true
	u.ai_target = player
	units_all.append(u)
	return u

func _click_r(node) -> float:
	# 点击容差=体型半径(主人19:44): 本build无global_aabb(590错实锤), 用check_asset同款 global_transform*get_aabb
	if node.visual_root != null and node.body_mesh != null:
		var ab: AABB = node.body_mesh.global_transform * node.body_mesh.get_aabb()
		return maxf(0.75, maxf(ab.size.x, ab.size.z) * 0.5)
	return 0.6

func _update_hover() -> void:
	# 主人19:44体验修; 11-17跟手二次修: 悬停与点击判据同源——先打碰撞体(身体任意处=立即可选),
	# 地面容差仅兜底(此前只用地面投影, 60°俯角下鼠标停胸口=落点飘到身后 → "看着在敌人上却选不中")
	if _demo or player == null:
		return
	var mp := ir.sv_mouse(_mouse_pos)
	var o: Vector3 = cam.project_ray_origin(mp)
	var d: Vector3 = cam.project_ray_normal(mp)
	var tgt = null
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
	q.collision_mask = 1
	var hit = sv.find_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["collider"] is URScript:
		var hc = hit["collider"]
		if hc != player and hc.state != hc.DEAD and hc.group != player.group:
			tgt = hc
	if tgt == null:
		var pt := ir.ground_point(o, d)
		if pt != Vector3.INF:
			var bestd := 9999.0
			for node in sv.get_children():
				if "state" in node and node != player and node.state != node.DEAD and node.group != player.group:
					var dd: float = Vector2(node.position.x - pt.x, node.position.z - pt.z).length()
					var rr: float = _click_r(node)
					if dd <= rr and dd < bestd:
						bestd = dd
						tgt = node
	if tgt != null:
		if hover_ring == null:
			hover_ring = MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.5
			tm.outer_radius = 0.62
			hover_ring.mesh = tm
			var hm := StandardMaterial3D.new()
			hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hm.albedo_color = Color(1.0, 0.35, 0.2, 0.85)
			hover_ring.material_override = hm
			sv.add_child(hover_ring)
		hover_ring.visible = true
		hover_ring.global_position = tgt.position + Vector3(0, 0.07, 0)
		var hr: float = _click_r(tgt)
		hover_ring.scale = Vector3(hr / 0.55, 1.0, hr / 0.55)
		_set_cursor(true)
	else:
		if hover_ring != null:
			hover_ring.visible = false
		_set_cursor(false)

var _cursor_hand: Texture2D = null

func _set_cursor(hand: bool) -> void:
	# 本build无Input.set_mouse_cursor(探测实锤), 走set_custom_mouse_cursor官方替代; 传null=恢复系统默认
	if _cursor_hand == null:
		var im := Image.create(14, 16, false, Image.FORMAT_RGBA8)
		im.fill(Color(0, 0, 0, 0))
		for i in 10:
			var px := 4 + i / 2
			var py := 2 + i
			if px < 14 and py < 16:
				im.set_pixel(px, py, Color(1, 1, 1, 1))
				if px + 1 < 14:
					im.set_pixel(px + 1, py, Color(0.1, 0.1, 0.1, 1))
		for xx in range(3, 10):
			im.set_pixel(xx, 13, Color(1, 1, 1, 1))
			if xx + 1 < 10:
				im.set_pixel(xx, 14, Color(0.1, 0.1, 0.1, 1))
		_cursor_hand = ImageTexture.create_from_image(im)
	if hand:
		Input.set_custom_mouse_cursor(_cursor_hand, Input.CURSOR_POINTING_HAND, Vector2(4, 2))
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)

func _ray_aabb(ro: Vector3, rd: Vector3, box: AABB) -> Array:
	# slab法: [t, 命中面法线(朝光源侧)]; 未命中返回[-1, ZERO]
	var tmin := 0.0
	var tmax := 1e18
	var axis := 0
	var sgn := -1.0
	for i in 3:
		var lo: float = box.position[i]
		var hi: float = box.end[i]
		var oi: float = ro[i]
		var di: float = rd[i]
		if absf(di) < 1e-8:
			if oi < lo or oi > hi:
				return [-1.0, Vector3.ZERO]
			continue
		var t1 := (lo - oi) / di
		var t2 := (hi - oi) / di
		if t1 > t2:
			var tt := t1
			t1 = t2
			t2 = tt
		if t1 > tmin:
			tmin = t1
			axis = i
			sgn = -signf(di)
		if t2 < tmax:
			tmax = t2
		if tmin > tmax:
			return [-1.0, Vector3.ZERO]
	if tmin <= 0.0:
		return [-1.0, Vector3.ZERO]
	var n2 := Vector3.ZERO
	n2[axis] = sgn
	return [tmin, n2]

func _fake_shadow_off(u) -> void:
	var q: MeshInstance3D = _fake_shadows.get(u)
	if q != null:
		q.visible = false

func _fake_shadow_off_g(u) -> void:
	var q: MeshInstance3D = _fake_shadows_g.get(u)
	if q != null:
		q.visible = false

func _tick_fire_fake_shadows() -> void:
	# E66(12-28鬼影案终案): 墙面篝火影改CPU假影——Intel UHD上点光shadowmap接收端滞留(容器软渲染不复现,
	# ADDITIVE/SPLIT/reverse_cull三旋钮真机全试败); 地面真影保留(无病)。业界像素游戏对点光影的标准做法,
	# 零驱动依赖+省GPU。开关=presentation.json fire_wall_fake_shadow(开关随职责, 不搭debug车)。
	var on := int(style_cfg().get("fire_wall_fake_shadow", 1)) == 1
	var fpos := Vector3.ZERO
	var frange := 0.0
	if _cf_fire != null and is_instance_valid(_cf_fire) and _cf_fire.visible and on:
		fpos = _cf_fire.global_position
		frange = _cf_fire.omni_range
	var cand: Array = [player]
	cand.append_array(units_all)
	for u in cand:
		if u == null or not is_instance_valid(u) or not (u is Node3D) or not (u as Node3D).visible or frange <= 0.0:
			_fake_shadow_off(u)
			_fake_shadow_off_g(u)
			continue
		var up: Vector3 = (u as Node3D).global_position
		var d: float = up.distance_to(fpos)
		if d > frange * 0.95 or d < 0.15:
			_fake_shadow_off(u)
			_fake_shadow_off_g(u)
			continue
		# E66 v320b: 先求墙命中(墙影+地面影截断共用)
		var dir0 := (up + Vector3(0, 0.75, 0) - fpos).normalized()
		var best_t := 1e18
		var best_n := Vector3.ZERO
		for ab in _wall_aabbs:
			var hit: Array = _ray_aabb(fpos, dir0, ab)
			if hit[0] > 0.0 and hit[0] < best_t and hit[0] < frange and absf((hit[1] as Vector3).y) < 0.5:
				# 12-28 v318判词"影跑到建筑物顶面": 只收竖面命中, 顶/底面直接跳过
				best_t = hit[0]
				best_n = hit[1]
		# E66地面假影: 人在光池内就有; 长度截断到墙根(12-28案: 贴墙时影穿进楼 footprint=被楼吃掉)
		var gq: MeshInstance3D = _fake_shadows_g.get(u)
		var dirg: Vector3 = (up - fpos) * Vector3(1, 0, 1)
		if dirg.length_squared() > 0.0001:
			dirg = dirg.normalized()
			if gq == null:
				if _fake_shadow_mat == null:
					var sm0 := StandardMaterial3D.new()
					sm0.albedo_texture = FIRE_SHADOW_TEX
					sm0.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					sm0.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					sm0.cull_mode = BaseMaterial3D.CULL_DISABLED
					_fake_shadow_mat = sm0
				gq = MeshInstance3D.new()
				var qmg := QuadMesh.new()
				qmg.size = Vector2(1, 1)
				gq.mesh = qmg
				gq.material_override = _fake_shadow_mat.duplicate()
				gq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				gq.layers = 1
				sv.add_child(gq)
				_fake_shadows_g[u] = gq
			# 12-28 v318判词"扇形更不合适"返工: 弃椭圆拖尾公式(taper画崩成扇), 改人形剪影横铺——
			# 局部Y轴=光射线水平方向(头朝远端), 经典像素游戏径向影观感
			var lengg: float = clampf(0.9 + d * 0.22, 1.0, 2.2)
			if best_t < 1e17:
				lengg = minf(lengg, maxf((best_t - d) * 0.9, 0.4))
			var t2g: Vector3 = Vector3.UP.cross(dirg)
			var bg := Basis(t2g * lengg * (24.0 / 48.0), dirg * lengg, Vector3.UP)  # v321: 宽随贴图比例, 固定0.5也是棒子感来源之一
			gq.global_transform = Transform3D(bg, up + dirg * lengg * 0.40 + Vector3(0, 0.12, 0))
			gq.visible = true
			(gq.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, clampf(0.85 * (1.0 - d / frange) + 0.25, 0.3, 1.0))
		elif gq != null:
			gq.visible = false
		var dir := dir0
		if best_t > 1e17:
			_fake_shadow_off(u)
			continue
		var q: MeshInstance3D = _fake_shadows.get(u)
		if q == null:
			q = MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(1, 1)
			q.mesh = qm
			if _fake_shadow_mat != null:
				q.material_override = _fake_shadow_mat.duplicate()
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.layers = 1
			sv.add_child(q)
			_fake_shadows[u] = q
		var sc26: float = clampf(best_t / maxf(d, 0.3), 0.7, 3.0)
		var h: float = 1.5 * sc26
		# 12-28 v321判词"变成棒子": quad宽高必须=贴图原生比例24/48(v322重画: 旧32宽两侧留白=人形显瘦), 旧0.62固定宽把人形压成细棍
		var w: float = h * (24.0 / 48.0)
		var center: Vector3 = fpos + dir * best_t + Vector3(0, h * 0.5 - 0.25, 0)
		var n: Vector3 = best_n  # 12-28 v319修: quad法线须朝光源侧(best_n本义=受光面法线), 旧版取反=把自己按进墙3cm=被墙深度挡死(截图实证墙影消失)
		var t2: Vector3 = Vector3.UP.cross(n)
		if t2.length_squared() < 0.01:
			t2 = Vector3.RIGHT
		t2 = t2.normalized()
		# 显式列构造(弃.scaled()——实测列缩放错乱): 列x=宽轴*w, y=高*h, z=法线*1
		var b := Basis(t2 * w, Vector3.UP * h, n)
		q.global_transform = Transform3D(b, center + n * 0.12)
		q.visible = true
		(q.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, clampf(0.9 * (1.0 - d / frange) + 0.2, 0.3, 1.0))

func _process(_dt: float) -> void:
	_hard_bounds()  # 12-30五判: 帧尾再钳一次——物理帧里父节点钳在子节点(unit_runtime移动)之前, 同帧内仍可越到49.7; 帧尾钳=玩家真正看到的像素被结构锁界内(验收维度=主人描述的维度)

func _physics_process(delta: float) -> void:
	# E57(D6定案补全): WASD并存移动——镜头锁定正交(A3), 屏幕向=世界向固定映射; 按住期间持续刷移动令
	if not _demo:
		var wv := Vector2.ZERO
		if IM.held("move_up"):
			wv.y -= 1.0
		if IM.held("move_down"):
			wv.y += 1.0
		if IM.held("move_left"):
			wv.x -= 1.0
		if IM.held("move_right"):
			wv.x += 1.0
		if wv != Vector2.ZERO and player.state != player.DEAD:
			player.move_to(player.global_position + Vector3(wv.x, 0, wv.y) * 3.0, "wasd")
	_perf_tick()  # E37c: 帧时采样
	_tick_waves(delta)  # E65: 波次
	_hard_bounds()  # E67(主人12-30四判): 界内硬钳——真机dt尖峰可穿透0.6薄墙(move_and_slide单步隧穿), 容器定步长测不出; 出界在结构上不允许
	_oob_rescue()  # E65r2: 出界必回(12-26主人实机案: 越过界墙→无地板→重力接管=移动令全部失效)
	var st28: Dictionary = style_cfg()
	# E13 配方§4: 光源逐帧抖动(隔离区实测: 成本极低观感收益大)
	for fl in _fire_lights:
		var e := float(fl["base"]) * (0.8 + 0.4 * randf())
		fl["light"].light_energy = e
		if fl.has("base_pos"):
			# E66 v323: 位置微抖1mm=引擎"灯没动=影图可以不重画"优化的解药(energy变化不dirty影图)
			fl["light"].position = (fl["base_pos"] as Vector3) + Vector3(randf() * 0.002 - 0.001, randf() * 0.002 - 0.001, randf() * 0.002 - 0.001)
		fl["mesh"].albedo_color = Color(1.0, 0.6, 0.2).lerp(Color(1.0, 0.85, 0.4), (e - 0.8 * float(fl["base"])) / (0.4 * float(fl["base"]) + 0.001))
	_tick_fire_fake_shadows()  # E66: 墙面篝火影=CPU假影(结构性根治Intel点光影滞留)
	if _grade_mat != null and cam != null:
		# E28j: 锚=相机屏幕位置整数化(与相机网格同坐标系统一); 所有grade材质持有者统一喂
		var cam28: Vector3 = cam.position
		var cg28 := Vector2(roundf(cam28.x * 270.0 / cam.size), roundf(cam28.z * 270.0 / cam.size * 0.8575))  # E33f动态密度
		_grade_mat.set_shader_parameter("cam_grid", cg28)
	_update_hover()
	if OS.get_environment("DEMO") == "" and legend_label == null:
		legend_label = Label.new()
		_ui(legend_label)
		legend_label.text = "  ".join(IM.hud_lines())  # E57: 说明行从input_map自动生成, 文字与键位永不分家
		legend_label.position = Vector2(12, 10)
		legend_label.modulate = Color(1, 1, 1, 0.72)
		add_child(legend_label)
	if not _fatal_assets.is_empty():
		return  # 发布版缺资产: 红字界面已挂, 玩法拒绝启动(结构上不允许静默带病出厂)
	ir.rmb_follow(delta)
	for r in units_all:
		r.step(delta, true)
	# E13v14撤v13条吸附(主人判v46血条移动变黑): bg/fill宽度不同各自round错位, 黑框吞红条=我引入的bug。
	# 条闪烁的正解在精灵化路线A3(条UI层化, CanvasLayer窗口分辨率绘制, 永不爬格), 不在3D薄片上打补丁。
	# 轻功: 进入状态当帧先画预期轨迹(线头钉在起手位), 再推进移动
	if player.state == player.MOBILITY:
		if not _mob_in:
			_mob_in = true  # 释放不再画确认线: 瞄准预览即承诺(主人18:47定)
		_trail_t += delta
		if _trail_t >= 0.05:
			_trail_t = 0.0
			fx.trail(player.global_position)
	else:
		_mob_in = false
	# 轻功瞄准制: 按住Q/E=预览实时跟鼠标, 松手=沿预览释放; 预览与出手验证共用同一轨迹数学
	if not _demo:
		if IM.held("mobility_1"):
			_aiming = "yiwei"  # E54(主人12-08定): 瞄准=纯预览层, 零副作用——按下不打断移动(旧v14"停身选向"废除), 只有松手释放才接管身体
		elif IM.held("mobility_2"):
			_aiming = "shenling"
		elif _aiming != "":
			var mp := ir.sv_mouse(_mouse_pos)
			var o: Vector3 = cam.project_ray_origin(mp)
			var d3: Vector3 = cam.project_ray_normal(mp)
			var pt := ir.ground_point(o, d3)
			if pt != Vector3.INF:
				if player.start_mobility(_aiming, pt):
					fx.click_ring(pt)
				else:
					ir.show_feedback("轻功不可放（太近/内力不足/冷却中）")
			_aiming = ""
			fx.clear_aim()
		if _aiming != "" and player.state != player.MOBILITY:
			var mp2 := ir.sv_mouse(_mouse_pos)
			var o2: Vector3 = cam.project_ray_origin(mp2)
			var d2: Vector3 = cam.project_ray_normal(mp2)
			var pt2 := ir.ground_point(o2, d2)
			if pt2 != Vector3.INF:
				_aim_pt = pt2
				fx.update_aim_preview(_aiming, pt2)

	ir.fade_feedback(delta)
	player.step(delta, true)
	dummy.step(delta, true)
	shake_t = maxf(0.0, shake_t - delta)
	var p: Vector3 = player.global_position
	var jit := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_t * 0.9 if shake_t > 0.0 else Vector3.ZERO
	# E18k 沸腾终解(TRACE实锤: 吸附网格0.0648m/步, 角色每步0.05m→相机被round拽跳0.13m=2px, 步幅≠网格=±1px量化蹦极)
	# 吸附网格方案宣告终结——任何网格都造不出"连续运动的整数像素"。正解=连续相机+固定视线:
	# 整屏平移严格=玩家位移×PPU连续滑移, 纹理相位连续(视觉静止), 零蹦极。当年"几何死因"的真正出路在此。
	# E20双病共治(复盘: v129治judder时拆了v122治沸腾的相机网格=主次病二选一, 错误): 相机网格恢复(沸腾死) + 玩家速度对齐整数px/帧(judder死, 见zhujiao.json)
	# E28i: 相机屏幕位置=round(玩家屏幕位置+偏移)——旧式round(p)+偏移致相机以0.857px/帧连续滑(伪量化), 现锚屏幕坐标真整数
	# E33f沸腾正解(动态密度): 屏幕PPU随视野变——x向=270/cam.size, z向投影=0.8575×270/cam.size(视线倾角余弦×垂直PPU, 15m档=15.438与v148验收值吻合)
	var ppu33: float = 270.0 / cam.size
	var pv := Vector3(round(p.x * ppu33) / ppu33, p.y, round((p.z + 8.1) * ppu33 * 0.8575) / (ppu33 * 0.8575) - 8.1)
	var cam_p := pv + Vector3(0, 14.0, 8.1) + jit
	cam.position = cam_p
	cam.look_at(cam_p + Vector3(0, -0.857668, -0.514204), Vector3.UP)  # E28k沸腾总根: 相机网格+固定视线=两半同锁(v122本尊)
	# E33f: 地面回静态水平面, 无每帧钉位
	_update_foe_bars_2d()
	if _mask_cam != null and cam != null:
		_mask_cam.global_transform = cam.global_transform  # E35: 遮罩相机=主相机克隆(剪影对齐)
		_mask_cam.size = cam.size
		# E35z14手动抓帧: GPU纹理→Image→新Texture2D喂grade(480x270拷贝<0.5ms)
		# E35z18(主人v223"朝火移动后描边消失"未愈): 隔2帧抓=移动中遮罩永远旧一帧, 环画在角色旧位置=看着消失; 改每帧抓(拷贝成本实测<0.5ms, 换来环跟手)
		_mask_frame_i += 1
		# E37d(dummy渲染器防刷屏): 无真实渲染后端时抓帧=每帧刷ERROR(闸日志2.5万行), 一次性探测后停用
		if _mask_sv != null and not _grab_dead:
			_mask_img = _mask_sv.get_texture().get_image()
			if _mask_img == null or _mask_img.is_empty():
				_grab_dead = true
				_mask_img = null
			if _mask_img != null and not _mask_img.is_empty():
				# E35z16(主人v219"锯齿感强"): 240×135降采样=环宽2画布px楼梯感; 回全分辨率480×270(环=1px), 尺寸恒一致由create保证
				_grab_dead = false
				if _mask_rt == null:
					_mask_rt = ImageTexture.create_from_image(_mask_img)
				else:
					_mask_rt.update(_mask_img)
				if _grade_mat != null:
					_grade_mat.set_shader_parameter("mask_tex", _mask_rt)
					_grade_mat.set_shader_parameter("mask_size", Vector2(480, 270))
	_update_outline_width()
	_update_regions()
	if _grade_mat != null and int(st28.get("palette_mode", 0)) == 1:
		# E28c雷案入档: 此喂参行曾嵌在if块内, "缺资产return"在其上方跳过了它→cam_grid恒0=世界锚从未生效(局部控制流吞副作用=肉眼查不出, T21当场逮住)
		# 正解=副作用移到函数顶部无条件执行; 相位用当帧相机网格直算(与相机同一pv, 无滞后)
		pass
	_update_hud()
	if _shot_dir == "tour" and state_label != null:
		var names := {0: "IDLE", 1: "MOVE", 2: "ATTACK (swing)", 3: "HITLIGHT (flash)", 4: "STAGGER (poise-break)", 5: "KNOCKDOWN (slam)", 6: "DEAD", 7: "MOBILITY (yiwei)"}
		state_label.text = "STATE: %s   出血: %s" % [str(names.get(player.state, "?")), "ON" if player.has_status("出血") else "off"]
	if _demo:
		_frames += 1
		var interval := cap_every
		if _shots == 0:
			base_ts = 0.5
			Engine.time_scale = base_ts
		if _shots == 24:
			base_ts = 0.5
			Engine.time_scale = base_ts
		if _frames % interval == 0 and _shots < cap_total:
			var img := get_window().get_texture().get_image()
			img.save_png("res://shots/" + _shot_dir + "/f%03d.png" % _shots)
			_shots += 1
			if _shots >= cap_total:
				Engine.time_scale = 1.0
				get_tree().quit()

func _on_hit_landed(_unit, _dmg: float) -> void:
	# R2终案(主人 11-10 21:50): 零停顿——不顿世界也不顿受击者, 高频轻攻不可能把Boss锁死
	# 反馈=命中火花+白闪红闪+击退+血条+音效(M4); 晃屏同案已关
	fx.spark(_unit)

func _on_bleed(unit) -> void:
	fx.drip(unit)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and OS.get_environment("NO_SAVE") == "":
		SaveMgr.rotate_auto(self)  # E61.1: 退出自动存(滚动)
	# P0-3 失焦防护: 窗口失焦=松开一切按住态
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_rmb_held = false
		if _aiming != "":
			_aiming = ""
			fx.clear_aim()


func _apply_light_stage() -> void:
	# E19d五档(主人17:13两问重排): 引擎投影影经主人GPU实锤可用→升为1/2/4档常开, 档3留"无投影影"对比位
	if _grade_mat == null:
		return
	var q := 0.0 if _light_stage == 0 else 24.0
	var d := 0.0 if _light_stage == 0 else 0.6
	_grade_mat.set_shader_parameter("quantize", q)
	_grade_mat.set_shader_parameter("dither", d)
	# E21 P1-1: 色板模式下F8档0(原3D)关色板, 其余档开——五档可辨
	if int(style_cfg().get("palette_mode", 0)) == 1 and _grade_mat.get_shader_parameter("pal_rgb") != null:
		_grade_mat.set_shader_parameter("palette_mode", 0 if _light_stage == 0 else 1)
		# E24场景板(主人11-22: 不同场景不同色板): 夜景档切palette_scenes.night, 其余回全局板
		var st24: Dictionary = style_cfg()
		# E30: 场景色板优先(palette_scene随场景表, 夜景档的night板保留=双钩子按当前场景/档取)
		var psrc: Array = st24.get("palette", [])
		var scps: Dictionary = st24.get("palette_scenes", {})
		var want_ps: String = String(_scene_palette())
		if want_ps != "" and scps.has(want_ps):
			psrc = scps[want_ps]
		elif _light_stage == 2 and scps.has("night"):
			psrc = scps["night"]
		if psrc.size() == 24:
			var pr24 := PackedColorArray()
			var lr24 := PackedColorArray()
			for hx24 in psrc:
				var c24 := Color(String(hx24))
				pr24.append(c24)
				lr24.append(oklab_of(c24))
			_grade_mat.set_shader_parameter("pal_rgb", pr24)
			_grade_mat.set_shader_parameter("pal_lab", lr24)
	# E35z3(读回探针实锤: 影距被_apply_light_stage重置回默认50/100=我v192/195的"影距修复"从未生效——"还是没解决"的完整真相): 每次灯档应用后重设场景影距
	_sun_ref.directional_shadow_max_distance = _scene_shadow_dist
	_sun_ref.distance_fade_shadow = 0.0
	var night := _light_stage == 2 or _light_stage == 4
	# E29档义修正(主人v150: 档2与档4无差): 旧式把档4错开成"有影"(与档2同)——档4本义=夜景无投影影对比档; 档位表: 0无影/1有/2有/3无/4无
	var smap := _light_stage == 1 or _light_stage == 2
	if _sun_ref != null:
		_sun_ref.light_color = Color(0.55, 0.62, 0.85) if night else Color(1.0, 0.96, 0.88)
		_sun_ref.light_energy = 0.55 if night else 1.25  # E35o: 白天方向光1.0→1.25配0.45环境光=明暗比~2.7x
		# E35z回稳(容器自证否决35°): 35°下顶侧受光趋同, 剖面极差塌到3=全平——58°是厚楼台阶感的实测最优([139→113→93]); 细楼问题归几何(墙厚0.6→1.2m场景表改), 不再动光
		_sun_ref.rotation_degrees = Vector3(-46, 130, 0) if night else Vector3(-45, 90, 0)  # E35z9: 光从正东, 端盖恒同暗
		_sun_ref.shadow_enabled = smap
		if smap:
			_sun_ref.shadow_opacity = 0.62
	if _cf_fire != null:
		# 12-26火影案三修: att4.0下墙面火光≈0=影存在但不可见(E19f收紧是"影不存在"时代的开销优化, 现在影管线通了值得放宽)
		var en27 := 3.6 if night else 2.4
		_cf_fire.light_energy = en27
		for fl27 in _fire_lights:
			if fl27["light"] == _cf_fire:
				fl27["base"] = en27  # flicker每帧覆写energy, 档位切换须同步base否则白改
		_cf_fire.visible = _light_stage != 0
		# E19e修正: Godot4点光阴影=Light3D.shadow_enabled(omni_*是Godot3遗产API名, 运行时报错今日暴露); max距离用shadow_max_distance
		# E66 v323重案(主人12-29证词): "修改定格前都是模型的实时投影"=引擎影在我机大部分正常只偶发定格——
		# 我"整体停摆"判词过重, 为治偶发定格砍掉实时形状=丢西瓜捡芝麻。恢复引擎影, 定格病用光源位置
		# 每帧微抖(1mm不可见)强制shadowmap重画治(v313 flicker只动energy=不触发影图重画, 救不了是必然)。
		# 假影降级为style.json fire_wall_fake_shadow=1 的回退档, 默认关。
		_cf_fire.shadow_enabled = smap
		_cf_fire.omni_attenuation = 2.5  # E19f收紧4.0→火影案三修2.5: 保光池轮廓但让2米内墙面有真实火光贡献, 影才看得见


func _unhandled_input(ev: InputEvent) -> void:
	# W2: 数字键1-8=穿背包第i件(主人定灰盒交互; 不用F功能键)
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var slot_i := IM.ev_number("equip_slot", ev, 8)
		if slot_i >= 0:
			equip_mgr.equip_from_bag("equip", slot_i)  # E57: 键位经input_map(equip_slot族)
			return
	if IM.ev_key(ev, "debug_diag"):
		# E35诊断轮(主人实机=唯一有病管线): F12循环三档, 主人走到发病位现场切换, 暗带在哪档回来=病在哪档
		_diag_mode = (_diag_mode + 1) % 5
		# 每档先回基线再施加自己的差异(防叠加污染)
		_sun_ref.rotation_degrees = Vector3(-45, 90, 0)
		_sun_ref.light_energy = 1.25
		_sun_ref.shadow_enabled = _light_stage in [1, 2, 4]
		var we35 = null
		for c35 in sv.get_children():
			if c35 is WorldEnvironment:
				we35 = c35
				break
		if we35 != null:
			we35.environment.ambient_light_energy = 0.45
		_grade_mat.set_shader_parameter("palette_mode", 1)
		_grade_mat.set_shader_parameter("outline_on", 1)
		if _diag_mode == 0:
			ir.show_feedback("诊断C: 基线 — 病应在这档")
		elif _diag_mode == 1:
			_sun_ref.shadow_enabled = false
			ir.show_feedback("诊断A: 关投影影 (已枪毙)")
		elif _diag_mode == 2:
			_sun_ref.rotation_degrees = Vector3(-35, 50, 0)
			ir.show_feedback("诊断B: 俯角35° (已枪毙)")
		elif _diag_mode == 3:
			# 诊断D: v184光能快照(俯角35+环境光0.7+太阳1.0)——B只测角度没测能量, 这档测整套
			_sun_ref.rotation_degrees = Vector3(-35, 50, 0)
			_sun_ref.light_energy = 1.0
			if we35 != null:
				we35.environment.ambient_light_energy = 0.7
			ir.show_feedback("诊断D: v184光能全套(35°+0.7+1.0) — 暗带回来=病在v186能量")
		else:
			# 诊断E: 后处理全关(色板/环检测)——兜底: 病在grade管线内
			_grade_mat.set_shader_parameter("palette_mode", 0)
			_grade_mat.set_shader_parameter("outline_on", 0)
			ir.show_feedback("诊断E: 关色板+关描边环 — 暗带回来=病在后处理")
	if IM.ev_key(ev, "fullscreen_combo"):
		pass
	if IM.ev_key(ev, "perf"):
		if perf_panel != null:
			perf_panel.visible = not perf_panel.visible
			ir.show_feedback("性能浮窗: " + ("开" if perf_panel.visible else "关"))
	if IM.ev_key(ev, "debug_compare"):
		# E35z16(主人v219追问F4): 对比模式——一键起/收另一渲染器第二实例(同场景表, 独立进程, 窗口并排看差异)
		if _cmp_pid == -1:
			var exe44 := OS.get_executable_path()
			if exe44 == "" or exe44 == "godot":
				ir.show_feedback("对比模式仅打包版可用")
			else:
				var other := "gl_compatibility" if RenderingServer.get_current_rendering_method() != "gl_compatibility" else "mobile"
				_cmp_pid = OS.create_process(exe44, PackedStringArray(["--rendering-method", other, "--", "--compare", "--position", "1932,80"]))
				ir.show_feedback("对比实例(%s)已拉起 pid=%d, 再按F4收起" % [other, _cmp_pid])
		else:
			OS.create_process("taskkill", PackedStringArray(["/pid", str(_cmp_pid), "/f"]))
			_cmp_pid = -1
			ir.show_feedback("对比实例已收起")
	if IM.ev_key(ev, "debug_wall"):
		# E35z7(端盖案v211未愈+反向): 不再外部猜——引擎自报墙每个面: 世界法线/太阳dot/朝相机dot/最终色
		var rep := ""
		var sun_d37: Vector3 = -_sun_ref.global_transform.basis.z  # 光行进方向
		var cam_f37: Vector3 = -cam.global_transform.basis.z
		rep += "光行进=%.2f/%.2f/%.2f 相机朝=%.2f/%.2f/%.2f 玩家=%s\n" % [sun_d37.x, sun_d37.y, sun_d37.z, cam_f37.x, cam_f37.y, cam_f37.z, str(player.global_position)]
		for nd in sv.get_children():
			if nd is MeshInstance3D and nd.position.x > 8 and nd.position.y > 1.0:
				var msh: ArrayMesh = nd.mesh
				if msh == null:
					rep += "墙mesh空\n"
					break
				var arr: Array = msh.surface_get_arrays(0)
				var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var tr37: Transform3D = nd.global_transform
				var i37 := 0
				while i37 < nrm.size():
					var wn: Vector3 = tr37.basis * nrm[i37]
					# 每面只报一次(4顶点同法线): 法线/朝太阳dot(受光)/朝相机dot(可见性,负=面向相机)
					rep += "法线%.2f/%.2f/%.2f 受光=%.2f 朝机=%.2f\n" % [wn.x, wn.y, wn.z, wn.dot(-sun_d37), wn.dot(-cam_f37)]
					i37 += 4
				break
		var wdir := OS.get_executable_path().get_base_dir().path_join("diagnostics")
		DirAccess.make_dir_recursive_absolute(wdir)
		var rf := FileAccess.open(wdir + "/wallreport.txt", FileAccess.WRITE)
		rf.store_string(rep)
		rf.close()
		ir.show_feedback("墙面光照报告已存(CTRL+F10)")
	if IM.ev_key(ev, "debug_mask"):
		# E35z20g(条糊环案): 鼠标左键+F10=遮罩落盘maskdbg.png——主人实机遮罩直证(容器blob已证血条出遮罩, 需实机复核火区)
		var mdbg: Image = _mask_sv.get_texture().get_image()
		var mdir := OS.get_executable_path().get_base_dir().path_join("diagnostics")
		DirAccess.make_dir_recursive_absolute(mdir)
		mdbg.save_png(mdir + "/maskdbg.png")
		ir.show_feedback("遮罩已存 maskdbg.png")
	if IM.ev_key(ev, "debug_dump"):
		_dump_diag()
	if IM.ev_key(ev, "fullscreen"):
		var fm := not (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fm else DisplayServer.WINDOW_MODE_WINDOWED)
		var fs := {}
		if FileAccess.file_exists("user://settings.cfg"):
			fs = JSON.parse_string(FileAccess.open("user://settings.cfg", FileAccess.READ).get_as_text())
		fs["fullscreen"] = fm
		var wf := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		wf.store_string(JSON.stringify(fs))
	if _demo:
		return
	if IM.ev_mouse(ev, "move_attack"):
		_rmb_held = (ev as InputEventMouseButton).pressed
		if (ev as InputEventMouseButton).pressed:
			var mpc := ir.sv_mouse(ev.position)
			var o: Vector3 = cam.project_ray_origin(mpc)
			var d: Vector3 = cam.project_ray_normal(mpc)
			var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
			q.collision_mask = 1
			var hit = sv.find_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit["collider"] is URScript:
				player.order_attack(hit["collider"], "human")
			else:
				var pt := ir.ground_point(o, d)
				if pt != Vector3.INF:
					ir.resolve_order(pt)
	if ev is InputEventMouseMotion:
		_mouse_pos = ev.position
	if ev is InputEventMouseButton:
		_mouse_pos = ev.position  # 点击同帧刷新(按住/瞄准路径共用最新指针位)
	if IM.ev_key(ev, "save_quick"):
		SaveMgr.save(self, "quick")
		return
	if IM.ev_key(ev, "load_quick"):
		var lq: int = SaveMgr.load_into(self, "quick")
		if lq == 0:
			ir.show_feedback("无快速存档")
		return
	if IM.ev_key(ev, "settings"):
		if _settings_menu != null:
			if _settings_menu.visible:
				_settings_menu.close()
			else:
				_settings_menu.open()
		return
	if IM.ev_key(ev, "light_stage") and not _demo:
		_light_stage = (_light_stage + 1) % 5
		_apply_light_stage()
		var sc8: Dictionary = load_settings()
		sc8["light_stage"] = _light_stage
		save_settings(sc8)  # E19f: F8与设置页同源(快捷键改动也落盘)
		if state_label != null:
			state_label.text = "光影档: %s" % ["原3D", "像素·白天·投影影", "像素·夜景·篝火·投影影", "像素·白天·无投影影(对比)", "像素·夜景·无投影影(对比)"][_light_stage]
		return
	if IM.ev_key(ev, "debug_panel"):
		# E36: P键角色面板(成长/装备统一入口)
		if char_panel != null:
			char_panel.visible = not char_panel.visible
			_refresh_panel()
	if IM.ev_key(ev, "sparring") and not _demo:
		_combat = not _combat
		for u1 in sv.get_children():
			if "is_ai" in u1 and u1.is_ai:
				u1.ai_target = player if _combat else null
		ir.show_feedback("切磋模式：敌人激活，全力进攻" if _combat else "切磋模式：敌人收回，站桩陪练")
	if IM.ev_key(ev, "mobility_qte"):
		player.respond("human")  # 雷③焊响: 轻功QTE续飞接空格(之前无任何按键能触发)

func _load_scene(sid: String) -> void:
	# E30 G1: 场景=数据——ground/props由表声明(主人四问之1定案: 精简不该是机制特例)
	_scene_id = sid  # E65修(M8逮住): 换图必须同步记账, 否则存档map字段记错图
	var path := "res://data/scenes/%s.json" % sid
	if not FileAccess.file_exists(path):
		push_error("SCENE 表缺失: %s (发布路径零静默)" % path)
		return
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var g: Dictionary = t.get("ground", {})
	var gi := MeshInstance3D.new()
	var gp := PlaneMesh.new()  # E33f回滚(主人v167"现象一样"逼出的真身): 竖面地面=穿过玩家的竖直大墙, 墙在篝火前=篝火被整块盖掉("线越过篝火才出现"=墙深度交界线)——竖面架构方向性错误, 回水平面
	var gsz: Variant = g.get("size", 44.0)
	if gsz is Array:
		gp.size = Vector2(float(gsz[0]), float(gsz[1]))
	else:
		gp.size = Vector2(float(gsz), float(gsz))
	gi.mesh = gp
	var gm2 := ShaderMaterial.new()
	gm2.shader = load("res://shaders/ground.gdshader")
	_ground_mat = gm2
	var gtx := String(g.get("tex", ""))
	if gtx != "" and ResourceLoader.exists(gtx):
		gm2.set_shader_parameter("tex", load(gtx))
	var tiles_v: Variant = g.get("tiles", 22.0)
	var tiles_f := float(tiles_v)
	if gsz is Array:
		tiles_f = float(tiles_v) * float(gsz[0]) / 44.0  # 块数随x尺寸缩放=纹理物理密度恒定
	gm2.set_shader_parameter("tiles", tiles_f)
	gi.material_override = gm2
	gi.position = Vector3(0, 0.012, 0)
	gi.name = "GroundPlane"
	gi.add_to_group("scene_obj")
	sv.add_child(gi)
	# E68(2027-01-01边缘案总修·结构层1): 超大隐形物理地板(顶面y=0,layer=1)——地面PlaneMesh本身无碰撞体,玩家站立全靠props/墙碰撞;墙外=无地板真空,任何把角色推出墙的手段(帧尖峰隧穿/轻功直赋越界/击退)都让其坠入"地图下方"且救援只捞y>-0.5. 此地板让任意坐标脚下都有物理支撑,坠落在结构上不可能. 无mesh=不改虚空视觉;layer=1与玩家mask匹配;horizontal射线(y>=0.5)打不到顶面y=0,不干扰轻功墙检.
	var _void_floor := StaticBody3D.new()
	var _vfc := CollisionShape3D.new()
	var _vfs := BoxShape3D.new()
	_vfs.size = Vector3(400, 0.2, 400)
	_vfc.shape = _vfs
	_void_floor.add_child(_vfc)
	_void_floor.collision_layer = 1
	_void_floor.collision_mask = 0
	_void_floor.position = Vector3(0, -0.1, 0)  # 顶面=0.2/2-0.1=0 → 与玩家脚底齐平
	_void_floor.name = "VoidFloor"
	_void_floor.add_to_group("scene_obj")
	sv.add_child(_void_floor)
	_ground_mesh_size = Vector2(float(gsz[0]) if gsz is Array else float(gsz), float(gsz[1]) if gsz is Array else float(gsz))
	if OS.get_environment("DIAG_GI") != "":
		print("DIAGGI 地面已建 pos=", gi.position, " tex=", String(g.get("tex", "")), " exists=", ResourceLoader.exists(String(g.get("tex", ""))))
	for pr in t.get("props", []):
		var kind := String(pr.get("kind", "box"))
		var pos: Array = pr.get("pos", [0, 0, 0])
		if kind == "box":
			var col: Array = pr.get("color", [0.5, 0.5, 0.5])
			var sz: Array = pr.get("size", [1, 1, 1])
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(float(sz[0]), float(sz[1]), float(sz[2]))
			mi.mesh = bm
			# E35z10(主人设计判决"立体感依赖太阳方向就不合理"): 建筑=结构化面着色shader——明暗由法线朝向定(顶1.0/侧0.72/端面0.62), unshaded与太阳解耦; 太阳只剩投影影/光池职责
			var fsm := ShaderMaterial.new()
			fsm.shader = load("res://shaders/facet_shade.gdshader")
			fsm.set_shader_parameter("base_color", Vector3(float(col[0]), float(col[1]), float(col[2])))
			mi.material_override = fsm
			mi.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
			mi.add_to_group("scene_obj")
			mi.name = "bld_box" if float(sz[1]) > 1.5 else "prop_box"
			if float(sz[1]) > 1.5:
				sv.add_child(mi)
				_wall_aabbs.append(mi.global_transform * mi.get_aabb())  # E66: 先挂树拿全局变换(下方重复add_child由引擎改名兜底, 见尾注)
				sv.remove_child(mi)
			if bool(pr.get("outline", false)):
				if int(style_cfg().get("outline_mode", 1)) == 0:
					_attach_outline(mi)
				else:
					mi.layers = 2  # E35白名单: 进outline层=剪影描边opt-in
			# E35p(主人v186"两个红圈只治了一个"复盘): 白名单物同时是像素化白名单——纯色材质在_pixelize_2d里被"无纹理跳过"挡住, 破例走色板吸附(立体面数不变, 每面塌成一块=2D味)
			if bool(pr.get("pixel2d", false)) or bool(pr.get("outline", false)):
				_pixelize_2d_flat(mi)
			if bool(pr.get("pixel2d", false)):
				_pixelize_2d(mi)  # E33白名单: 场景物opt-in 3D转2D
			sv.add_child(mi)
			# E30 G1e: 地面盒(collider=false)仍建碰撞体=物理地板——单位CharacterBody3D靠它站立; "false"本义=不可攻击(战斗目标), 物理与可攻击是两个概念(混淆致全场坠入虚空)
			var is_floor_only := not bool(pr.get("collider", true))
			if true:
				var sb := StaticBody3D.new()
				sb.position = mi.position
				var cs := CollisionShape3D.new()
				var shp := BoxShape3D.new()
				shp.size = bm.size
				cs.shape = shp
				sb.add_child(cs)
				sb.collision_layer = int(pr.get("layer", 1)) if not is_floor_only else 1  # E30 G1f自查: 地板layer=4是我瞎改——旧值1(玩家mask不含4=踩空坠虚空, 上轮"虚空"真身), 表迁移必须逐字节抄旧值
				sb.add_to_group("scene_obj")
				if bool(pr.get("boundary", false)):
					sb.add_to_group("boundary")  # E67(主人12-30裁定): 界墙=轻功贴脸即停不反弹(窄巷内墙才弹)
				sv.add_child(sb)
		elif kind == "bamboo":
			pass
		elif kind == "campfire":
			# E30 G1d: 篝火实体化(光+火焰+柴堆, 从_build_lights硬编码迁来——场景一切进表, 不留代码特例)
			var cfx := float(pos[0]); var cfz := float(pos[2])
			var cfl := OmniLight3D.new()
			cfl.light_color = Color(1.0, 0.55, 0.22)
			cfl.light_energy = 1.6
			cfl.omni_range = float(pr.get("range", 8.0))  # 12-26火影案: 6→8, 影距=range
			cfl.omni_attenuation = 3.0
			cfl.position = Vector3(cfx, 1.0, cfz)  # 12-26主人判词"火光要投人形影": 0.6m=影锥几何够不到3m墙(墙影高=1.5*d墙/d人>墙顶); 抬到1.0m火苗中上部, 人距火2m内墙影成立(探针几何账)
			cfl.add_to_group("campfire")
			cfl.add_to_group("scene_obj")
			# E35z23b(容器复现定案: 白天114/夜景火影开0/关149): 遮罩相机不收篝火灯——light_cull_mask=1让火光(含其投影影)只作用层1主世界; 遮罩层2角色纯太阳造型, 火影再也染不了它; 主世界角色身上的火光表现由blob与光池承担(像素游戏本分)
			cfl.light_cull_mask = 1
			# 12-26火影案终破(探针I实锤): Godot4 OmniLight3D.shadow_normal_bias默认=1.0(方向光0.05)——接收面沿法线外挪1米采样, 0.55米外的1.4米角色永远挡不到=篝火影被偏移整体吞杀。显式钉0.05。
			cfl.shadow_normal_bias = 0.05
			# 12-28鬼影下半场(主人v313真机仍定格): 双抛物面默认PARALLEL_SPLIT分内外两层壳, 投射体跨层界=影闪/定格——"边界最易触发"的头号解释。ADDITIVE无分界; reverse_cull_face=Godot文档对近距caster的标准旋钮。
			# 12-28鬼影A/B链: 2=SPLIT(出厂默认)→0=ADDITIVE(v314真机仍定格, 分层论证伪)→1=CUBE(v315: 六面体独立pass, 绕开Intel双抛物线病家)。仍定格=转假影方案, 不再赌旋钮。
			cfl.omni_shadow_mode = 1
			cfl.shadow_reverse_cull_face = true
			# E35z23(夜景火影断环定案): 篝火投影caster只收层1——遮罩层2角色不被火影投成纯黑剪影(compat第二视口shadowmap→遮罩实体黑→误判背景→断环, 容器三档复现: 白天110/夜景0/关火影149)
			cfl.shadow_caster_mask = 3  # 12-26追案修: 断环案终解是light_cull_mask=1(上两行), caster_mask=1是失败尝试的冗余残留——它把层2角色从篝火影资格里多杀了一遍; 放回1+2
			_cf_fire = cfl
			sv.add_child(cfl)
			var cfm := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(0.34, 0.5, 0.34)
			cfm.mesh = cbm
			var cfm2 := StandardMaterial3D.new()
			cfm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cfm2.albedo_color = Color(1.0, 0.55, 0.18)
			cfm.material_override = cfm2
			# 12-28鬼影案(E30 G1d迁移欠账): 表驱动篝火漏进_fire_lights抖动名单——旧篝火逐帧能量抖动使影图每帧保证重画从不定格, 新篝火全静态=投射体进出光池边界时引擎脏逻辑漏删旧影(主人实机"偶尔定格")。回加=修滞留+恢复光池跃动。
			_fire_lights.append({"light": cfl, "mesh": cfm2, "base": 2.4, "base_pos": cfl.position})
			cfm.position = Vector3(cfx, 0.25, cfz)
			cfm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cfm.add_to_group("scene_obj")
			cfm.add_to_group("campfire_mesh")
			sv.add_child(cfm)
			var cfw := MeshInstance3D.new()
			var cwm := BoxMesh.new()
			cwm.size = Vector3(0.5, 0.12, 0.5)
			cfw.mesh = cwm
			var cwm2 := StandardMaterial3D.new()
			cwm2.albedo_color = Color(0.25, 0.2, 0.16)
			cfw.material_override = cwm2
			cfw.position = Vector3(cfx, 0.06, cfz)
			cfw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cfw.add_to_group("scene_obj")
			sv.add_child(cfw)
	# E30 G1b表驱动补全: 光预设/出生点随表(主人四问之1: 场景一切声明进表, 不留代码特例)
	var lp := String(t.get("light_preset", "day"))
	var stg: Dictionary = style_cfg()
	var stl: Dictionary = stg.get("light_presets", {})
	if stl.has(lp):
		var stn: Dictionary = stg.duplicate(true)
		stn["time_of_day"] = lp
		_rebuild_lights(stn)
	var sp: Dictionary = t.get("spawn", {})
	if not sp.is_empty() and not _spawn_built and player != null:
		player.position = Vector3(sp["player"][0], 0, sp["player"][2])
		_last_spawn_pos = player.position  # E65r2: 出生点记账(存档坐标出界时落回这里)
		for foearr in sp.get("foes", []):
			_spawn_foe(String(foearr[0]), Color(foearr[1][0], foearr[1][1], foearr[1][2]), Vector3(foearr[2][0], 0, foearr[2][2]))
		_spawn_built = true
	# E35z2(主机诊断: compat渲染器无shadow map→前八轮容器实验全在无影系统上测影, 结构性无效; 症状主人mobile可复现): 影区锚相机是引擎LOD, 玩家走远楼出影区→桩投到立面的影消失→"立方体变长方形"; 影距=场景表shadow_dist声明(主人白名单语义), 缺省对角线×2.5保全图恒在影区
	var dg33: float = Vector2(float(gsz[0]) if gsz is Array else float(gsz), float(gsz[1]) if gsz is Array else float(gsz)).length()
	_scene_shadow_dist = float(t.get("shadow_dist", dg33 * 2.5))
	if _sun_ref != null:
		_sun_ref.directional_shadow_max_distance = _scene_shadow_dist
		_sun_ref.distance_fade_shadow = 0.0
	_scene_regions = t.get("regions", [])
	_scene_half = Vector2((float(gsz[0]) if gsz is Array else float(gsz)) / 2.0, (float(gsz[1]) if gsz is Array else float(gsz)) / 2.0)  # E65r2尺子; 12-26修: gsz标量场景曾在此崩([0] on float)
	# E65(W4-A波次): 清场触发刷下波(薄版: 三波=成长节奏锚, 精英波=头目占位)
	_wave_cfg = t.get("waves", [])
	_wave_i = 0
	if region_label == null and not _scene_regions.is_empty():
		region_label = Label.new()
		_ui(region_label)
		region_label.position = Vector2(12, 246)
		region_label.modulate = Color(1, 1, 1, 0.6)
		sv.add_child(region_label)
	var grove: Dictionary = t.get("bamboo_grove", {})
	if not grove.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 42  # 确定性布点(每次加载同林型=截图可对比)
		var btex := load(String(grove.get("tex", "")))
		if grove.has("rect"):
			# E30 G2.5: 矩形竹林阵(大地图模式)——内外双圈密度+随机散布
			var rc: Array = grove["rect"]
			var rx0: float = float(rc[0]); var rz0: float = float(rc[1]); var rx1: float = float(rc[2]); var rz1: float = float(rc[3])
			var cnt2: int = int(grove.get("count", 60))
			for bi2 in range(cnt2):
				var bx := rng.randf_range(rx0, rx1)
				var bz := rng.randf_range(rz0, rz1)
				if absf(bx) < 8.0 and absf(bz) < 8.0:
					continue  # 中央演武场留空
				var h2: float = rng.randf_range(4.0, 6.0)
				var jm2 := MeshInstance3D.new()
				var cyl2 := CylinderMesh.new()
				cyl2.top_radius = 0.09
				cyl2.bottom_radius = 0.11
				cyl2.height = h2
				var jmat2 := StandardMaterial3D.new()
				jmat2.albedo_texture = load(String(grove.get("tex", "")))
				jmat2.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				jm2.mesh = cyl2
				jm2.material_override = jmat2
				jm2.position = Vector3(bx, h2 * 0.5, bz)
				jm2.add_to_group("scene_obj")
				sv.add_child(jm2)
				var jb2 := StaticBody3D.new()
				jb2.position = jm2.position
				var jcs2 := CollisionShape3D.new()
				var jsh2 := CylinderShape3D.new()
				jsh2.height = h2
				jsh2.radius = 0.11
				jcs2.shape = jsh2
				jb2.add_child(jcs2)
				jb2.add_to_group("scene_obj")
				sv.add_child(jb2)
		for ring in grove.get("rings", []):
			var rr: float = float(ring[0])
			for bi in range(int(ring[1])):
				var ang := (float(bi) / float(ring[1])) * TAU + rng.randf_range(-0.12, 0.12)
				var jr := rr + rng.randf_range(-1.2, 1.2)
				var h: float = rng.randf_range(float(grove.get("height", [4, 6])[0]), float(grove.get("height", [4, 6])[1]))
				var jm := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.09
				cyl.bottom_radius = 0.11
				cyl.height = h
				var jmat := StandardMaterial3D.new()
				jmat.albedo_texture = btex
				jmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				jm.mesh = cyl
				jm.material_override = jmat
				jm.position = Vector3(cos(ang) * jr, h * 0.5, sin(ang) * jr)
				jm.add_to_group("scene_obj")
				sv.add_child(jm)
				var jb := StaticBody3D.new()
				jb.position = jm.position
				var jcs := CollisionShape3D.new()
				var jsh := CylinderShape3D.new()
				jsh.height = h
				jsh.radius = 0.11
				jcs.shape = jsh
				jb.add_child(jcs)
				jb.add_to_group("scene_obj")
				sv.add_child(jb)

func _rebuild_lights(st: Dictionary) -> void:
	# E30: 场景光预设切换(太阳色/能量/夜暗度随preset, 复用_apply_light_stage的preset机制)
	var lp := String(st.get("time_of_day", "day"))
	var preset: Dictionary = st.get("light_presets", {}).get(lp, {})
	if _sun_ref != null and not preset.is_empty():
		var sc2: Array = preset.get("sun_color", [1.0, 0.96, 0.88])
		_sun_ref.light_color = Color(float(sc2[0]), float(sc2[1]), float(sc2[2]))
		_sun_ref.light_energy = float(preset.get("sun_energy", 0.9))

func _hard_bounds() -> void:
	# 每物理帧把玩家x/z钳进界墙内侧面(留胶囊半径0.35)——任何手段(隧穿/击退/救援间隙)出界都在下一帧被结构拦回; 只钳越界轴=贴墙滑行不误伤
	if player == null or _demo:
		return
	var m := 0.35
	var p: Vector3 = player.global_position
	var cx := clampf(p.x, -(_scene_half.x - m), _scene_half.x - m)
	var cz := clampf(p.z, -(_scene_half.y - m), _scene_half.y - m)
	if cx != p.x or cz != p.z:
		player.global_position = Vector3(cx, p.y, cz)
		if player.move_target != Vector3.ZERO:
			var t: Vector3 = player.move_target
			player.move_target = Vector3(clampf(t.x, -(_scene_half.x - m), _scene_half.x - m), 0, clampf(t.z, -(_scene_half.y - m), _scene_half.y - m))

func _oob_rescue() -> void:
	# 出界恢复: 地面无定义区(重力接管/移动令失效)不允许玩家滞留——拉回边缘内、落回地面
	if player == null or _demo:
		return
	var pos: Vector3 = player.global_position
	# 12-30校正(主人三判): 触发线0.8→0.2——旧值把"轻功贴墙合法停步位"(half-0.35)当出界反复拽回=主人看到的"边缘反弹"另一半真相
	if pos.y > -0.5 and absf(pos.x) <= _scene_half.x - 0.2 and absf(pos.z) <= _scene_half.y - 0.2:
		return
	_log_edge_event("rescue")  # E68结构层2: 出界救援每次触发都取证——真机"反弹/下沉"发生时此文件直证哪层在拽人+坐标+速度+版本
	var lim := Vector2(maxf(0.0, _scene_half.x - 1.2), maxf(0.0, _scene_half.y - 1.2))
	var nx := clampf(pos.x, -lim.x, lim.x)
	var nz := clampf(pos.z, -lim.y, lim.y)
	player.global_position = Vector3(nx, 0.0, nz)  # 坠速由kinematic位移接管, 无需清velocity
	player.move_target = Vector3.ZERO
	ir.show_feedback("已回到边界内")

var _edge_log_lines := 0
func _log_edge_event(what: String) -> void:
	# E68结构层2: 边缘事件取证落盘 diagnostics/edge_events.log——只记出界救援这类异常态(正常贴墙停步不触发),防刷屏设上限
	if _edge_log_lines > 500:
		return
	_edge_log_lines += 1
	var base := OS.get_executable_path().get_base_dir().path_join("diagnostics")
	DirAccess.make_dir_recursive_absolute(base)
	var f := FileAccess.open(base + "/edge_events.log", FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(base + "/edge_events.log", FileAccess.WRITE)
	if f != null:
		f.seek_end()
		var pv: Vector3 = player.velocity if player != null else Vector3.ZERO
		var pp: Vector3 = player.global_position if player != null else Vector3.ZERO
		f.store_line("%s | %s | build=%d | pos=(%.2f,%.2f,%.2f) | vel=(%.2f,%.2f,%.2f)" % [Time.get_datetime_string_from_system(), what, _build_number(), pp.x, pp.y, pp.z, pv.x, pv.y, pv.z])
		f.close()

func _build_number() -> int:
	# 版本号从配置读, 取证日志每行带版本——免得再靠人眼确认跑的是哪一版
	var vp := "res://data/config/version.json"
	if FileAccess.file_exists(vp):
		var vd = JSON.parse_string(FileAccess.get_file_as_string(vp))
		if vd is Dictionary:
			return int(vd.get("build", 0))
	return 0

func _tick_waves(delta: float) -> void:
	if _wave_cfg.is_empty() or _demo or player == null:
		return
	_wave_quiet -= delta
	if _wave_quiet > 0.0:
		return
	var alive := 0
	for u in units_all:
		if u.is_ai and u.state != u.DEAD:
			alive += 1
	if alive > 0:
		return
	if _wave_i >= _wave_cfg.size():
		ir.show_feedback("此区域已平定！")
		_wave_cfg = []
		return
	var w: Dictionary = _wave_cfg[_wave_i]
	_wave_i += 1
	for sp in w.get("spawns", []):
		_spawn_foe("res://data/units/%s.json" % String(sp[0]), Color(0.42, 0.38, 0.3), Vector3(float(sp[1][0]), 0, float(sp[1][2])))
	ir.show_feedback("第 %d/%d 波来袭！" % [_wave_i, _wave_cfg.size()])
	_wave_quiet = 0.8  # 防同帧连刷

func region_bonus_at(pos: Vector3, key: String) -> float:
	# E12/W4-A: 区域机制查询API(窄巷反弹+30%等)——嵌套区取最小(最具体)区
	var best_area := INF
	var best_val := 0.0
	for rg in _scene_regions:
		var r: Array = rg.get("rect", [])
		if r.size() < 4:
			continue
		if pos.x >= float(r[0]) and pos.x <= float(r[2]) and pos.z >= float(r[1]) and pos.z <= float(r[3]):
			var area: float = (float(r[2]) - float(r[0])) * (float(r[3]) - float(r[1]))
			var v := float(rg.get("bonus", {}).get(key, 0.0))
			if area < best_area:
				best_area = area
				best_val = v
	return best_val

func _update_regions() -> void:
	# E30 G2.5 区域层(隔离区分区语义移植): regions=表声明的矩形区+名字, 玩家入区→HUD区域名(触发器/生成器G3再挂)
	if _scene_regions.is_empty():
		return
	var pxz: Vector3 = player.global_position
	var found := ""
	for rg in _scene_regions:
		var r: Array = rg["rect"]
		if pxz.x >= float(r[0]) and pxz.x <= float(r[2]) and pxz.z >= float(r[1]) and pxz.z <= float(r[3]):
			found = String(rg["name"])
			break
	if found != _cur_region:
		_cur_region = found
		if region_label != null:
			region_label.text = found

func _scene_palette() -> String:
	var spath := "res://data/scenes/%s.json" % _scene_id
	if not FileAccess.file_exists(spath):
		return ""
	var spt: Variant = JSON.parse_string(FileAccess.get_file_as_string(spath))
	if spt is Dictionary:
		var ps: Variant = (spt as Dictionary).get("palette_scene", "")
		return String(ps) if ps != null else ""
	return ""

func _clear_scene() -> void:
	_fire_lights.clear()  # 12-28鬼影案: 篝火灯入抖动名单后, 换图必须清账——悬空引用在flicker循环里炸=每帧tick中断=区域/波次全哑
	_wall_aabbs.clear()  # E66
	for _fq in _fake_shadows.values():
		_fq.queue_free()
	_fake_shadows.clear()
	for _fq2 in _fake_shadows_g.values():
		_fq2.queue_free()
	_fake_shadows_g.clear()
	for nd in sv.get_children():
		if nd.is_in_group("scene_obj"):
			nd.queue_free()

func _static_box(pos: Vector3, size: Vector3, col: Color, layer := 1) -> void:
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	mi.name = "bld_box"  # E27i2: T20光照断言可寻址
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = size
	cs.shape = shp
	sb.add_child(cs)
	sb.collision_layer = layer
	sb.collision_mask = 0
	sb.position = pos
	sv.add_child(sb)
	_wall_aabbs.append(AABB(pos - size * 0.5, size))  # E66: 硬编码楼也进假影名单
