extends Node
const URScript = preload("res://scripts/core/unit_runtime.gd")
# M0 试玩场景 v2（队列②打击反馈版）：点地走、点木桩追击连砍、命中微顿+震屏+血条+破韧僵直
# DEMO=hit：脚本化走向木桩连砍并录帧

var force_visual := ""
var force_scale := -1.0
var force_yaw := -999.0
static var STYLE = null
static func style_cfg() -> Dictionary:
	# 闸门(主人11-16定): 调试可视化默认关; DEMO 渲染环境显式开启(验收片需要判定探针)
	if OS.get_environment("DEMO") != "":
		var c: Dictionary = _style_cfg_cache()
		c["debug_visuals"] = true
		return c
	return _style_cfg_cache()

static func _style_cfg_cache() -> Dictionary:
	if STYLE == null:
		var f := FileAccess.open("res://data/config/style.json", FileAccess.READ)
		STYLE = JSON.parse_string(f.get_as_text())
	return STYLE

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
var _rmb_held := false
var _rmb_t := 0.0
var _mouse_pos := Vector2.ZERO
var _mob_in := false
var _aiming := ""
var _aim_mesh = null
var _e5_rows: Array = []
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
	sun.rotation_degrees = Vector3(-50, 35, 0)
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
	for fire in preset.get("fires", []):
		var ol := OmniLight3D.new()
		var fp: Array = fire["pos"]
		ol.position = Vector3(float(fp[0]), float(fp[1]), float(fp[2]))
		var fc: Array = fire.get("color", [1, 0.5, 0.2])
		ol.light_color = Color(float(fc[0]), float(fc[1]), float(fc[2]))
		ol.light_energy = float(fire.get("energy", 2.0))
		ol.omni_range = float(fire.get("range", 5.0))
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
		sv.add_child(fm)

func _ready() -> void:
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
	var wsize := DisplayServer.window_get_size()
	var cv: Array = st.get("canvas", [960, 540])
	var cw := int(cv[0])
	if wsize.x >= cv[0]:
		cw = int(wsize.x / ps)
		var chh := int(wsize.y / ps)
		sv.size = Vector2i(cw, chh)
	else:
		sv.size = Vector2i(cw, int(cv[1]))
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var blit := TextureRect.new()
	blit.set_anchors_preset(Control.PRESET_FULL_RECT)
	blit.stretch_mode = TextureRect.STRETCH_SCALE
	blit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	blit.texture = sv.get_texture()
	var gm := ShaderMaterial.new()
	var lut_path := String(st.get("lut", ""))
	if lut_path != "" and FileAccess.file_exists(lut_path):
		# LUT 路线(业界标准): 美术在调色软件出 .cube, 换表即换风格
		gm.shader = load("res://shaders/lut.gdshader")
		gm.set_shader_parameter("lut", preload("res://scripts/core/lut_loader.gd").load_cube(lut_path))
		gm.set_shader_parameter("intensity", float(st.get("lut_intensity", 1.0)))
	else:
		# 回退: 三参数简化档(中性默认)
		gm.shader = load("res://shaders/grade.gdshader")
		var g: Dictionary = st.get("grade", {})
		gm.set_shader_parameter("dark_sat", float(g.get("dark_sat", 1.0)))
		gm.set_shader_parameter("danger_boost", float(g.get("danger_boost", 1.0)))
		gm.set_shader_parameter("quantize", float(g.get("quantize", 0)))
	blit.material = gm
	add_child(blit)
	# D1 显示设置: user://settings.cfg (窗口尺寸/全屏), 与风格画布互不干扰
	var sc := {}
	if FileAccess.file_exists("user://settings.cfg"):
		sc = JSON.parse_string(FileAccess.open("user://settings.cfg", FileAccess.READ).get_as_text())
	var wsz: Array = sc.get("window", [int(cv[0]) * 2, int(cv[1]) * 2])
	DisplayServer.window_set_size(Vector2i(int(wsz[0]), int(wsz[1])))
	if bool(sc.get("fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.65, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.6)
	env.ambient_light_energy = 0.7
	we.environment = env
	sv.add_child(we)
	_build_lights()
	_static_box(Vector3(0, -0.15, 0), Vector3(40, 0.3, 40), Color(0.34, 0.40, 0.28))
	_static_box(Vector3(-6, 0.9, -4), Vector3(3, 1.8, 3), Color(0.50, 0.45, 0.38))
	_static_box(Vector3(7, 1.2, -6), Vector3(2.5, 2.4, 2.5), Color(0.42, 0.46, 0.52))
	_static_box(Vector3(5, 0.7, 5), Vector3(2, 1.4, 2), Color(0.55, 0.40, 0.32))
	_static_box(Vector3(8.6, 1.5, 3.5), Vector3(0.6, 3.0, 7.0), Color(0.45, 0.42, 0.48), 2)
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
	dummy = _make_unit(UD, "res://data/units/muzhuang.json", Color(0.62, 0.42, 0.22), dd)
	if OS.get_environment("DEMO") == "e5":
		# 桩列在搭场景时就位(第一帧前), 演示期间零搬运零凭空
		dummy.position = Vector3(0, 0, 1.5)
		var cols := [Color(0.85, 0.65, 0.2), Color(0.3, 0.65, 0.35)]
		for i in 2:
			var r = _make_unit(UD, "res://data/units/muzhuang.json", cols[i], Vector3(0, 0, 3.0 + i * 1.5))
			r.scene_ref = sv
			_e5_rows.append(r)
		var heavy = _make_unit(UD, "res://data/units/muzhuang_heavy.json", Color(0.7, 0.15, 0.5), Vector3(0, 0, 6.0))
		heavy.scene_ref = sv
		_e5_rows.append(heavy)
	if not _equip_real_sword(player):
		_equip_sword(player)
	if style_cfg().get("debug_visuals", true):
		_equip_wedge(player, 1.5, 120.0)
	_equip_poise_bar(player)
	_equip_poise_bar(dummy)
	_equip_inner_bar(player)
	if style_cfg().get("debug_visuals", true):
		_equip_mob_box(player)
	player.scene_ref = sv
	dummy.scene_ref = sv
	player.hit_landed.connect(_on_hit_landed)
	player.bleed_tick.connect(_on_bleed)
	dummy.bleed_tick.connect(_on_bleed)
	_build_hud()
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 11.0
	sv.add_child(cam)
	cam.current = true
	var demomode := OS.get_environment("DEMO")
	if demomode == "":
		# ⑥可玩版: 演武场自由模式
		dummy.free()
		dummy = _spawn_foe("res://data/units/muzhuang.json", Color(0.62, 0.42, 0.22), Vector3(3.0, 0.0, 0.0))
		dummy.is_ai = false
		dummy.group = 0
		_e5_rows.erase(dummy)
		# v15主人指令: 基础移动手感未验收前, 敌人全撤场只留木桩(干扰项清零, 一单一验)
		# 回归待主人点头: shanzei/tiezhang/yesha 三敌见 git 历史
		pass
	if OS.get_environment("AI_DEBUG") != "" and player != null:
		await get_tree().create_timer(10.0).timeout
		print("DBG_PLAYER hp=", player.hp, " state=", player.state, " pos=", player.global_position)
		for u in _e5_rows:
			print("DBG_FOE id=", u.data.get("id","?"), " hp=", u.hp, " state=", u.state, " pos=", u.global_position)
	if OS.get_environment("AI_DEBUG") != "" and player.body_mesh != null:
		await get_tree().process_frame
		var a: AABB = player.body_mesh.global_transform * player.body_mesh.get_aabb()
		print("DBG_AABB size=", a.size, " pos=", a.position)
	if demomode == "hit" or demomode == "hitn":
		_normal = (demomode == "hitn")
		_demo = true
		_shot_dir = "hit"
		DirAccess.make_dir_recursive_absolute("res://shots/hit")
		_run_demo()
	if demomode == "mob" or demomode == "mobn":
		_normal = (demomode == "mobn")
		_demo = true
		_shot_dir = "mob"
		cap_every = 6
		cap_total = 260
		DirAccess.make_dir_recursive_absolute("res://shots/mob")
		_run_mob_demo()
	if demomode == "e5":
		_shot_dir = "e5"
		cap_every = 2
		cap_total = 130
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e5")
		_run_e5_demo()
	if demomode == "e7c":
		_shot_dir = "e7c"
		cap_every = 3
		cap_total = 600
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e7c")
		_run_e7c_demo()
	if demomode == "e7b":
		_shot_dir = "e7b"
		cap_every = 3
		cap_total = 420
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e7b")
		_run_e7b_demo()
	if demomode == "e7":
		_shot_dir = "e7"
		cap_every = 3
		cap_total = 420
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/e7")
		_run_e7_demo()
	if demomode == "tour":
		_shot_dir = "tour"
		cap_every = 3
		cap_total = 420
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/tour")
		_run_tour_demo()
	if demomode == "mob1":
		_shot_dir = "mob1"
		cap_every = 3
		cap_total = 160
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/mob1")
		_run_mob1_demo()
	if demomode == "mob2":
		_shot_dir = "mob2"
		cap_every = 3
		cap_total = 160
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/mob2")
		_run_mob2_demo()

func _make_unit(UD, path: String, col: Color, pos: Vector3):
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
	if vp != "" and ResourceLoader.exists(vp):
		var ps := load(vp) as PackedScene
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
				u.base_color = col
				used_glb = true
	if not used_glb:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 1.6, 0.5)
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mi.material_override = mat
		mi.position = Vector3(0, 0.8, 0)
		u.add_child(mi)
		u.body_mesh = mi
		u.base_color = col
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(0.7, 1.6, 0.5)
	cs.shape = shp
	u.add_child(cs)
	var bg := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.9, 0.09)
	bg.mesh = pm
	var bgm := StandardMaterial3D.new()
	bgm.albedo_color = Color(0.08, 0.08, 0.1)
	bgm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bgm
	bg.position = Vector3(0, 2.0, 0)
	u.add_child(bg)
	var fill := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(0.86, 0.06)
	fill.mesh = pm2
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.85, 0.2, 0.2)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.material_override = fm
	fill.position = Vector3(0, 2.01, 0.001)
	u.add_child(fill)
	u.bar_fill = fill
	sv.add_child(u)
	return u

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
	sw.transform = hr.affine_inverse() * T_sk
	u.weapon_anchor = att  # 判定锥实读真剑位置(anchor=weapon)
	print("REAL_SWORD on grip=", grip, " blade=", d, " hr_org=", hr.origin)
	return true

func _bone_global_rest(sk: Skeleton3D, idx: int) -> Transform3D:
	var t: Transform3D = sk.get_bone_rest(idx)
	var p := sk.get_bone_parent(idx)
	while p >= 0:
		t = sk.get_bone_rest(p) * t
		p = sk.get_bone_parent(p)
	return t

func _equip_sword(u) -> void:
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

func _equip_wedge(u, radius: float, angle_deg: float) -> void:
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

func _equip_poise_bar(u) -> void:
	var bg := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.9, 0.06)
	bg.mesh = pm
	var bgm := StandardMaterial3D.new()
	bgm.albedo_color = Color(0.08, 0.08, 0.1)
	bgm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bgm
	bg.position = Vector3(0, 1.86, 0)
	u.add_child(bg)
	var fill := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(0.86, 0.045)
	fill.mesh = pm2
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.35, 0.85, 0.9)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.material_override = fm
	fill.position = Vector3(0, 1.87, 0.001)
	u.add_child(fill)
	u.bar2_fill = fill

func _equip_inner_bar(u) -> void:
	var bg := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.9, 0.06)
	bg.mesh = pm
	var bgm := StandardMaterial3D.new()
	bgm.albedo_color = Color(0.08, 0.08, 0.1)
	bgm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bgm
	bg.position = Vector3(0, 1.72, 0)
	u.add_child(bg)
	var fill := MeshInstance3D.new()
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(0.86, 0.045)
	fill.mesh = pm2
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.9, 0.45)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.material_override = fm
	fill.position = Vector3(0, 1.73, 0.001)
	u.add_child(fill)
	u.bar3_fill = fill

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

func _build_hud() -> void:
	hud = CanvasLayer.new()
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
	hud_label = Label.new(); hud_label.position = Vector2(12, 36); hud.add_child(hud_label)
	state_label = Label.new(); state_label.position = Vector2(12, 62); add_child(state_label)
	hud.visible = false

func _update_hud() -> void:
	if not style_cfg().get("debug_visuals", true):
		hud.visible = false
		return
	var atkr = player if player.state == 2 else (dummy if (dummy != null and dummy.state == 2 and is_instance_valid(dummy)) else null)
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
		hud_label.text = "%s: startup %df | hit %df | recover %df" % [String(atkr.data.get("id", "?")), int(su), int(ac), int(rc)]
	else:
		hud.visible = false

func _run_demo() -> void:
	await get_tree().create_timer(0.4).timeout
	player.order_attack(dummy)

func _run_e7c_demo() -> void:
	# group演示: 两山贼同组互砍(幕1免伤) → 运行时改组(幕2真打+击退)
	await get_tree().create_timer(0.8).timeout
	dummy.position = Vector3(0, 0, -99)
	var a = _spawn_foe("res://data/units/shanzei.json", Color(0.75, 0.55, 0.25), Vector3(0.0, 0.0, 2.5))
	var b = _spawn_foe("res://data/units/shanzei.json", Color(0.85, 0.45, 0.45), Vector3(0.0, 0.0, 3.4))
	a.ai_target = b
	b.ai_target = a
	player.position = Vector3(-6, 0, 3)
	await get_tree().create_timer(5.0).timeout
	print("E7C 幕1后 hp_a=", a.hp, " hp_b=", b.hp, " (同组应没掉血)")
	b.set_group(3)
	print("E7C 已改组 b.group=", b.group)
	for i in 8:
		await get_tree().create_timer(1.0).timeout
		print("E7C 幕2 t%d hp_a=%s hp_b=%s" % [i, str(a.hp), str(b.hp)])

func _spawn_foe(path: String, col: Color, pos: Vector3):
	var u = _make_unit(preload("res://scripts/core/unit_data.gd"), path, col, pos)
	u.scene_ref = sv
	_equip_sword(u)
	if style_cfg().get("debug_visuals", true):
		_equip_wedge(u, 1.4, 110.0)
	_equip_poise_bar(u)
	u.is_ai = true
	u.ai_target = player
	_e5_rows.append(u)
	return u

func _run_e7b_demo() -> void:
	# 1v3阵型: 三敌排成一线挡在渡江航线上(山贼/铁塔汉/山贼)
	# 预期预算链: 260→220(穿贼1)→20(铁塔汉晃而不飞)→0(被贼2拦停)=一夫当关半成功
	await get_tree().create_timer(0.8).timeout
	dummy.free()
	dummy = _spawn_foe("res://data/units/muzhuang.json", Color(0.62, 0.42, 0.22), Vector3(0, 0, 99))
	# 守阵: ai_target 暂空(无目标不动), 撞阵落地后才激活还手
	for spec in [["shanzei", Color(0.75, 0.55, 0.25), 2.5], ["tiezhang", Color(0.55, 0.45, 0.6), 4.5], ["shanzei", Color(0.75, 0.55, 0.25), 6.2]]:
		var u = _spawn_foe("res://data/units/%s.json" % spec[0], spec[1], Vector3(0.0, 0.0, spec[2]))
		u.is_ai = false
	await get_tree().create_timer(1.0).timeout
	player.inner = player.inner_max
	player.cooldowns.clear()
	player.start_mobility("yiwei", Vector3(0, 0, 7.0))  # 渡江撞阵
	await get_tree().create_timer(1.6).timeout
	for u in _e5_rows:
		if u.is_ai == false and String(u.data.get("id", "")) != "muzhuang":
			u.is_ai = true
			u.ai_target = player                        # 落地后三敌开始还手
	await get_tree().create_timer(5.0).timeout

func _run_e7_demo() -> void:
	# ⑤1v1: 山贼先攻三轮(玩家白闪受击), 玩家反击破韧, 收尾渡江
	await get_tree().create_timer(0.8).timeout
	dummy.free()
	dummy = _make_unit(preload("res://scripts/core/unit_data.gd"), "res://data/units/shanzei.json", Color(0.75, 0.55, 0.25), Vector3(2.5, 0.0, 0.0))
	dummy.scene_ref = sv
	_equip_sword(dummy)
	if style_cfg().get("debug_visuals", true):
		_equip_wedge(dummy, 1.4, 110.0)
	_equip_poise_bar(dummy)
	dummy.is_ai = true
	dummy.ai_target = player
	await get_tree().create_timer(5.0).timeout          # 幕1: 山贼连攻, 玩家站着挨打(白闪/红闪/击退)
	player.order_attack(dummy)                            # 幕2: 玩家反击
	await get_tree().create_timer(3.4).timeout
	player.attack_target = null
	await get_tree().create_timer(1.0).timeout            # 幕3: 破韧出血窗口(若已破)
	player.inner = player.inner_max
	player.cooldowns.clear()
	player.start_mobility("yiwei", dummy.global_position + Vector3(2, 0, 0))
	await get_tree().create_timer(2.2).timeout

func _run_tour_demo() -> void:
	# 状态驱动巡礼: 每段等真实状态, 不靠固定等待估时长
	await get_tree().create_timer(1.4).timeout                     # IDLE
	player.move_to(Vector3(0.0, 0.0, 3.0))
	while player.state == player.MOVE:
		await get_tree().create_timer(0.1).timeout                 # MOVE 全程
	await get_tree().create_timer(0.6).timeout                     # IDLE
	player.order_attack(dummy)
	var guard := 0
	while player.state != player.ATTACK and guard < 100:
		await get_tree().create_timer(0.1).timeout                 # 索敌走近
		guard += 1
	await get_tree().create_timer(1.0).timeout                     # ATTACK 刀光展示
	while player.state == player.ATTACK:
		await get_tree().create_timer(0.1).timeout
	player.attack_target = null
	player.take_hit(4.0, 2.0, Vector2(1, 0), 0.0)
	await get_tree().create_timer(0.1).timeout                     # HITLIGHT 白闪
	await get_tree().create_timer(0.8).timeout
	player.take_hit(2.0, 999.0, Vector2(1, 0), 0.0)
	while player.state == player.STAGGER:
		await get_tree().create_timer(0.1).timeout                 # STAGGER 摇摆
	await get_tree().create_timer(1.6).timeout                     # IDLE 但 BLEED:ON
	player.inner = player.inner_max
	player.cooldowns.clear()
	player.start_mobility("yiwei", Vector3(0, 0, -5))
	await get_tree().create_timer(0.15).timeout                    # MOBILITY 渡江
	player.take_hit(2.0, 1.0, Vector2(0, -1), 300.0)
	while player.state == player.KNOCKDOWN:
		await get_tree().create_timer(0.1).timeout                 # KNOCKDOWN 截倒
	await get_tree().create_timer(0.8).timeout                     # 起身 IDLE
	player.take_hit(9999.0, 0.0, Vector2(0, -1), 0.0)
	await get_tree().create_timer(2.0).timeout                     # DEAD 压扁

func _run_mob_demo() -> void:
	await get_tree().create_timer(0.4).timeout
	# 幕1: 一苇渡江直线突进(自动命中)
	dummy.position = Vector3(5.0, 0.0, 4.0)
	player.inner = player.inner_max
	player.cooldowns.clear()
	player.attack_target = dummy
	player.start_mobility("yiwei", Vector3(4.2, 0.0, 3.4))
	await get_tree().create_timer(3.0).timeout
	# 幕2: 蛇灵游身S形, 撞东墙反弹 (先解除索敌, 否则自动挥砍占状态导致拒放)
	player.attack_target = null
	player.inner = player.inner_max
	player.cooldowns.clear()
	if not player.start_mobility("shenling", Vector3(6.5, 0.0, 3.5)):
		print("MOB_DEMO FAIL 幕2蛇灵被拒 state=", player.state)
	else:
		print("MOB_DEMO 幕2已放 pos=", player.global_position, " total=", player.mob_total, " amp=", player.mob_amp)
	for k in range(18):
		await get_tree().create_timer(0.15).timeout
		print("MOB_DEMO t%02d pos=%s state=%s phase=%s" % [k, str(player.global_position), str(player.state), str(player.runner.phase)])
	# 幕3: 突进中途被截, QTE窗口内不响应→空中击落
	player.inner = player.inner_max
	player.cooldowns.clear()
	player.move_target = Vector3(-6.0, 0.0, -4.0)
	player.state = player.MOVE
	await get_tree().create_timer(1.2).timeout
	if player.state == player.IDLE:
		player.start_mobility("yiwei", Vector3(-6.5, 0.0, -4.0))
		await get_tree().create_timer(0.18).timeout
		dummy.take_hit(2.0, 4.0, Vector2(0, 1), 0.0)
		dummy.attack_target = null
		var dir2: Vector3 = player.global_position - dummy.global_position
		player.take_hit(3.0, 3.0, Vector2(dir2.x, dir2.z), 0.0)
		await get_tree().create_timer(0.8).timeout
		player.inner = player.inner_max
		player.cooldowns.clear()
		player.attack_target = dummy
		player.start_mobility("yiwei", Vector3(2.5, 0.0, 1.5))

func _run_e5_demo() -> void:
	# E5两槽实战: 桩列已在_ready就位(三轻桩+一重桩), 这里只发动渡江
	await get_tree().create_timer(0.9).timeout
	player.inner = player.inner_max
	player.cooldowns.clear()
	player.start_mobility("yiwei", Vector3(0, 0, 6.0))
	for i in 8:
		await get_tree().create_timer(0.3).timeout
		print("E5_DEMO t%02d 玩家z=%s pool=%s | 桩1 z=%s | 桩2 z=%s | 桩3 z=%s | 重 z=%s" % [i, str(floor(player.global_position.z * 10) / 10), str(player.kb_pool), str(floor(dummy.global_position.z * 10) / 10), str(floor(_e5_rows[0].global_position.z * 10) / 10), str(floor(_e5_rows[1].global_position.z * 10) / 10), str(floor(_e5_rows[2].global_position.z * 10) / 10)])

func _run_mob1_demo() -> void:
	# 一苇渡江单演: 三次皆冲向木桩(木桩开局即站在对岸), 被撞着走
	await get_tree().create_timer(0.6).timeout
	for i in 3:
		player.inner = player.inner_max
		player.cooldowns.clear()
		var dest: Vector3 = dummy.global_position
		if not player.start_mobility("yiwei", dest):
			print("MOB_DEMO FAIL mob1第%d次被拒 state=%s dist=%s" % [i + 1, str(player.state), str((dest - player.global_position).length())])
		await get_tree().create_timer(1.0).timeout
		# 撞完后走回对岸再渡: 距离自然拉开, 不用传送
		var back: Vector3 = Vector3(0, 0, 0)
		player.move_to(back)
		await get_tree().create_timer(2.6).timeout
		player.move_to(dummy.global_position)
		await get_tree().create_timer(1.0).timeout

func _run_mob2_demo() -> void:
	# 蛇灵单演: S形穿桩撞墙反弹; 第二发朝来路折返
	await get_tree().create_timer(0.6).timeout
	for i in 2:
		player.inner = player.inner_max
		player.cooldowns.clear()
		var dest := Vector3(8.3, 0.0, 0.0) if i == 0 else Vector3(3.0, 0.0, 0.0)
		if not player.start_mobility("shenling", dest):
			print("MOB_DEMO FAIL mob2第%d次被拒 state=%s" % [i + 1, str(player.state)])
		await get_tree().create_timer(2.2).timeout

func _physics_process(delta: float) -> void:
	_rmb_follow(delta)
	for r in _e5_rows:
		r.step(delta, true)
	# 轻功: 进入状态当帧先画预期轨迹(线头钉在起手位), 再推进移动
	if player.state == player.MOBILITY:
		if not _mob_in:
			_mob_in = true  # 释放不再画确认线: 瞄准预览即承诺(主人18:47定)
		_trail_t += delta
		if _trail_t >= 0.05:
			_trail_t = 0.0
			_spawn_trail(player.global_position)
	else:
		_mob_in = false
	# 轻功瞄准制: 按住Q/E=预览实时跟鼠标, 松手=沿预览释放; 预览与出手验证共用同一轨迹数学
	if not _demo:
		if Input.is_physical_key_pressed(KEY_Q):
			if _aiming == "":
				player.move_to(player.global_position, "human")  # 停身选向(v14)
			_aiming = "yiwei"
		elif Input.is_physical_key_pressed(KEY_E):
			if _aiming == "":
				player.move_to(player.global_position, "human")
			_aiming = "shenling"
		elif _aiming != "":
			var mp := _sv_mouse(get_viewport().get_mouse_position())
			var o: Vector3 = cam.project_ray_origin(mp)
			var d3: Vector3 = cam.project_ray_normal(mp)
			var pt := _ground_point(o, d3)
			if pt != Vector3.INF:
				if player.start_mobility(_aiming, pt):
					_spawn_click_ring(pt)
			_aiming = ""
			_clear_aim_mesh()
		if _aiming != "" and player.state != player.MOBILITY:
			var mp2 := _sv_mouse(get_viewport().get_mouse_position())
			var o2: Vector3 = cam.project_ray_origin(mp2)
			var d2: Vector3 = cam.project_ray_normal(mp2)
			var pt2 := _ground_point(o2, d2)
			if pt2 != Vector3.INF:
				_aim_pt = pt2
				_update_aim_preview(_aiming, pt2)

	player.step(delta, true)
	dummy.step(delta, true)
	shake_t = maxf(0.0, shake_t - delta)
	var p: Vector3 = player.global_position
	var jit := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_t * 0.9 if shake_t > 0.0 else Vector3.ZERO
	cam.position = p + Vector3(0, 14.0, 8.1) + jit
	cam.look_at(p + Vector3(0, 0.5, 0), Vector3.UP)
	_update_hud()
	if _shot_dir == "tour" and state_label != null:
		var names := {0: "IDLE", 1: "MOVE", 2: "ATTACK (swing)", 3: "HITLIGHT (flash)", 4: "STAGGER (poise-break)", 5: "KNOCKDOWN (slam)", 6: "DEAD", 7: "MOBILITY (yiwei)"}
		state_label.text = "STATE: %s   BLEED: %s" % [str(names.get(player.state, "?")), "ON" if player.has_status("bleed") else "off"]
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
	_spawn_spark(_unit)

func _on_bleed(unit) -> void:
	_spawn_drip(unit)

func _spawn_drip(unit) -> void:
	if unit == null or not (unit is Node3D):
		return
	var s := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.45, 0.45)
	s.mesh = pl
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.albedo_color = Color(0.85, 0.1, 0.1, 0.95)
	s.material_override = mm
	s.position = (unit as Node3D).global_position + Vector3(randf_range(-0.2, 0.2), 1.1, randf_range(-0.2, 0.2))
	s.rotation_degrees = Vector3(-35, 0, 0)
	sv.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "position:y", s.position.y - 0.6, 0.5)
	tw.parallel().tween_property(mm, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(s.queue_free)

func _spawn_spark(target) -> void:
	# 分层定案(主人 11-15 22:46): 本弧光=判定生效时刻的调试可视化(与扇形wedge配对: 扇形=范围, 弧光=时机),
	# 随 debug_visuals 开关; 真剑光属美术VFX资产位, 将来走招式表 texture 字段接入, 不占此层。
	if not style_cfg().get("debug_visuals", true):
		return
	if target == null or not (target is Node3D):
		return
	if player.state == player.MOBILITY:
		_spawn_mob_burst(target)
		return
	var tp: Vector3 = (target as Node3D).global_position
	var dir: Vector3 = tp - player.global_position
	if dir.length() < 0.2:
		return
	var yaw := atan2(dir.x, dir.z)
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var segs := 12
	var a0 := yaw - deg_to_rad(55.0)
	var a1 := yaw + deg_to_rad(55.0)
	for i2 in segs + 1:
		var a: float = lerp(a0, a1, float(i2) / float(segs))
		verts.append(Vector3(sin(a) * 1.0, 0.0, cos(a) * 1.0))
		verts.append(Vector3(sin(a) * 1.42, 0.0, cos(a) * 1.42))
	for i2 in segs:
		var b := i2 * 2
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 2, b + 1, b + 3]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.albedo_color = Color(1, 1, 0.94, 0.95)
	mi.material_override = mm
	mi.position = player.global_position
	mi.position.y = 0.1
	sv.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.18, 1.0, 1.18), 0.1)
	tw.parallel().tween_property(mm, "albedo_color:a", 0.0, 0.13)
	tw.tween_callback(mi.queue_free)

func _clear_aim_mesh() -> void:
	if _aim_mesh != null and is_instance_valid(_aim_mesh):
		_aim_mesh.queue_free()
	_aim_mesh = null

func _traj_points(from: Vector3, dest: Vector3, md: Dictionary) -> Array:
	# 唯一轨迹数学源: 招式数据 -> 采样点列(含撞墙反弹), 瞄准预览与出手验证共用
	var dvec := Vector2(dest.x - from.x, dest.z - from.z)
	if dvec.length() < 0.05:
		return []
	var dir2 := dvec.normalized()
	var total := minf(dvec.length(), float(md.get("trajectory", {}).get("distance", 4.0)))
	var pts: Array = []
	var rem := total
	var cur := from
	var guard := 0
	while rem > 0.05 and guard < 3:
		guard += 1
		var perp := Vector2(-dir2.y, dir2.x)
		var seg := 40
		var hit_k := seg + 1
		for k in range(1, seg + 1):
			var e := float(k) / float(seg)
			var dv: Vector2 = URScript.traj_pos(md, e, rem)
			var p2: Vector2 = Vector2(cur.x, cur.z) + dir2 * dv.x + perp * dv.y
			var b := Vector3(p2.x, cur.y + 0.9, p2.y)
			var q := PhysicsRayQueryParameters3D.create(Vector3(cur.x, cur.y + 0.9, cur.z), b)
			q.collision_mask = 2
			q.exclude = [player.get_rid()]
			var h = sv.find_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty():
				hit_k = k - 1
				var nrm: Vector3 = h["normal"]
				dir2 = URScript.reflect2(dir2, Vector2(nrm.x, nrm.z))
				cur = Vector3(h["position"].x, cur.y, h["position"].z)
				rem = rem * (1.0 - float(k) / float(seg))
				break
		for k2 in range(mini(hit_k, seg) + 1):
			var e2 := float(k2) / float(seg)
			var dv2: Vector2 = URScript.traj_pos(md, e2, rem)
			var p3: Vector2 = Vector2(cur.x, cur.z) + dir2 * dv2.x + perp * dv2.y
			pts.append(Vector3(p3.x, 0.12, p3.y))
		if hit_k > seg:
			break
	return pts

func _update_aim_preview(mid: String, dest: Vector3) -> void:
	# 开关分家(11-16 v13): 预览线=玩法UI(预览即承诺), 走自己的 aim_preview, 不随调试开关死
	if not style_cfg().get("aim_preview", true):
		return
	var md: Dictionary = player.move_def(mid)
	if md.is_empty():
		return
	var pts := _traj_points(player.global_position, dest, md)
	var cost := float(md.get("cost", {}).get("inner", 0))
	var ok: bool = pts.size() >= 2 and player.inner >= cost and float(player.cooldowns.get(mid, 0.0)) <= 0.0
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	if pts.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p in pts:
			im.surface_add_vertex(p)
		im.surface_end()
	mi.mesh = im
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.unshaded = true
	mm.albedo_color = Color(0.15, 0.95, 1.0, 0.9) if ok else Color(1.0, 0.3, 0.2, 0.9)
	mi.material_override = mm
	sv.add_child(mi)
	if _aim_mesh != null and is_instance_valid(_aim_mesh):
		_aim_mesh.queue_free()
	_aim_mesh = mi

func _spawn_trail(p: Vector3) -> void:
	var s := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.5, 0.5)
	s.mesh = pl
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.albedo_color = Color(0.75, 0.9, 1.0, 0.5)
	s.material_override = mm
	s.position = p + Vector3(0, 0.05, 0)
	s.rotation_degrees = Vector3(-90, 0, 0)
	sv.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(mm, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(s.queue_free)

func _spawn_mob_burst(target) -> void:
	# 轻功撞碰反馈: 贴靶身的青色短闪, 形状/颜色都区别于普攻新月弧光
	var tp: Vector3 = (target as Node3D).global_position
	var s := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.9, 0.5)
	s.mesh = bm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.unshaded = true
	mm.albedo_color = Color(0.2, 1.0, 1.0, 0.85)
	s.material_override = mm
	s.position = tp + Vector3(0, 0.8, 0)
	sv.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(mm, "albedo_color:a", 0.0, 0.12)
	tw.parallel().tween_property(s, "scale", Vector3(1.6, 1.2, 1.6), 0.12)
	tw.tween_callback(s.queue_free)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_F11:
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
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT:
		_rmb_held = ev.pressed
		if ev.pressed:
			var mpc := _sv_mouse(ev.position)
			var o: Vector3 = cam.project_ray_origin(mpc)
			var d: Vector3 = cam.project_ray_normal(mpc)
			var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
			q.collision_mask = 1
			var hit = sv.find_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit["collider"] is URScript:
				player.order_attack(hit["collider"], "human")
			else:
				var pt := _ground_point(o, d)
				if pt != Vector3.INF:
					_resolve_order(pt)
	if ev is InputEventMouseMotion:
		_mouse_pos = ev.position
	if ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_SPACE:
		player.respond("human")  # 雷③焊响: 轻功QTE续飞接空格(之前无任何按键能触发)

func _resolve_order(pt: Vector3) -> void:
	# 指令意图解析(SC2/MOBA点容差): 地面点0.5m内有可攻击活体=攻击令, 否则移动令(永远响应=明确取消)
	# v9教训回滚: 不用"攻击令粘住"保护攻击意图, 那牺牲移动控制感
	var best = null
	var bestd := 0.5
	for node in sv.get_children():
		if "state" in node and node != player and node.state != node.DEAD and node.group != player.group:
			var dd: float = Vector2(node.position.x - pt.x, node.position.z - pt.z).length()
			if dd < bestd:
				bestd = dd
				best = node
	if best != null:
		player.order_attack(best, "human")
	else:
		player.move_to(pt, "human")
		_spawn_click_ring(pt)

func _spawn_click_ring(pt: Vector3) -> void:
	# 点击落点反馈(主人12:50点名, 业界SC2/暗黑标配): 精确感=看得见"我要去哪"
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.30
	mi.mesh = tm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = Color(0.35, 0.9, 1.0, 0.85)
	mi.material_override = mm
	mi.position = pt + Vector3(0, 0.06, 0)
	sv.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.45, 1.0, 0.45), 0.45)
	tw.parallel().tween_property(mm, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(mi.queue_free)

func _rmb_follow(delta: float) -> void:
	# 主人11-16定: 按住右键=持续追最新光标地面点(免点击点击点击)
	# v14瞄准优先(主人12:50): 进Q/E选向即停移动追逐, 否则角色吞光标, 方向不跟手
	if not _rmb_held or _demo or player == null or _aiming != "":
		return
	var mfc := _sv_mouse(_mouse_pos)
	var o: Vector3 = cam.project_ray_origin(mfc)
	var d: Vector3 = cam.project_ray_normal(mfc)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
	q.collision_mask = 1
	var hit = sv.find_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["collider"] is URScript:
		player.order_attack(hit["collider"], "human")
		return
	var pt := _ground_point(o, d)
	if pt != Vector3.INF:
		_resolve_order(pt)  # 逐帧重定向(v12跟手: 0.15s节流=台阶感来源, 业界按住=每帧)

func _sv_mouse(win_pos: Vector2) -> Vector2:
	# v15地基修复(主人12:55): cam在sv子视口(窗口÷pixel_scale), 射线取点必须先把窗口像素换算成sv像素
	# 旧bug: 直接喂窗口坐标→地面点从中心向外放大~3倍, 离中心越远偏差越大(方向对量错, 被"能走"掩盖)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if vs.x < 1.0 or vs.y < 1.0:
		return win_pos
	return Vector2(win_pos.x * sv.size.x / vs.x, win_pos.y * sv.size.y / vs.y)

func _ground_point(o: Vector3, d: Vector3) -> Vector3:
	if absf(d.y) < 0.0001:
		return Vector3.INF
	var t: float = -o.y / d.y
	if t < 0.0:
		return Vector3.INF
	return o + d * t

func _static_box(pos: Vector3, size: Vector3, col: Color, layer := 1) -> void:
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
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
