class_name Pres
extends RefCounted
# E47a表现管线运行时: 词典(actions.json)+管线表(presentation.json)双表驱动。
# 纪律: 表缺失=硬失败(发布零静默); 未登记action/越界参数=运行assert(表检之外的第二道)。
# bound类生命周期: on_status_applied出生/on_status_removed退场, 刷新免疫(不重发信号)。

static var actions_db: Dictionary = {}
static var pipeline_db: Dictionary = {}
static var _loaded := false
static var bound_nodes := {}   # "unit_id|status_key" -> Node3D

static func ensure_loaded() -> void:
	if _loaded:
		return
	var a = TableIO.load_json("res://data/config/actions.json")
	var p = TableIO.load_json("res://data/config/presentation.json")
	assert(a != null and p != null, "PRES 词典/管线表读不到(发布路径零静默)")
	actions_db = a["actions"]
	pipeline_db = p["pipeline"]
	_loaded = true

static func acts_for(event: String) -> Array:
	ensure_loaded()
	return pipeline_db.get(event, [])

static func _check_registered(aname: String) -> void:
	assert(actions_db.has(aname), "PRES 未登记动作(词典=唯一词源): " + aname)

# 事件触发: 遍历该事件动作清单执行(instant类)
static func trigger(host, event: String, ctx: Dictionary) -> void:
	ensure_loaded()
	for act in acts_for(event):
		if not bool(act.get("enabled", true)):
			continue
		var aname := String(act["action"])
		_check_registered(aname)
		var p: Dictionary = act.get("params", {})
		match aname:
			"flash":
				var dur := float(p.get("duration", 0.12))
				var ca: Array = p.get("color", [1.0, 1.0, 1.0])
				if ctx.has("unit"):
					ctx["unit"].pres_flash(dur, Color(float(ca[0]), float(ca[1]), float(ca[2])))
			"float_number":
				var skip := float(p.get("skip_if_dmg_below", 0.5))
				if float(ctx.get("dmg", 0.0)) >= skip and ctx.has("unit"):
					ctx["unit"].pres_emit_number(float(ctx["dmg"]), String(ctx.get("kind3", "normal")), String(ctx.get("elem", "none")))
			"hitstop":
				# E55.1(主人12-09定): 定格时长=招式设计值直取, 无运行时封顶("设了=生效", 暗刀废除); 防呆归表检明拦(>30帧=FAIL)
				if bool(p.get("enabled", true)):
					var fr: float = float(ctx.get("frames", 0.0))
					if ctx.has("attacker"):
						ctx["attacker"].pres_hitstop(fr)
					if ctx.has("victim"):
						ctx["victim"].pres_hitstop(fr)
			"sfx":
				# E63: 音频通道接入(主人12-21批)——event名查audio.json, 程序占位音/真音效由表决定
				var ev_name := String(p.get("event", ""))
				if ev_name != "" and AudioFx.inst != null and is_instance_valid(AudioFx.inst):
					AudioFx.inst.play(ev_name)
			"bind_effect":
				pass  # bound类不走trigger, 走status信号(见on_status_event)

# bound类: 状态信号驱动(出生/退场), 刷新不重发=免疫
# E48a: bind_to="类型:名字"(不带前缀默认"状态:")——目录册语法
static func _bind_parts(bind_to: String) -> Array:
	if ":" in bind_to:
		return [bind_to.get_slice(":", 0), bind_to.get_slice(":", 1)]
	return ["状态", bind_to]

static func on_status_event(host, unit, key: String, applied: bool) -> void:
	ensure_loaded()
	var kkey := "状态:" + str(unit.get_instance_id()) + "|" + key
	if applied:
		for act in acts_for("on_status_applied"):
			var parts := _bind_parts(String(act.get("bind_to", "")))
			if String(parts[0]) != "状态" or String(parts[1]) != key:
				continue
			var aname := String(act["action"])
			_check_registered(aname)
			assert(String(actions_db.get(aname, {}).get("kind", "")) == "bound", "PRES bind_effect必须为bound类")
			if bound_nodes.has(kkey) and is_instance_valid(bound_nodes[kkey]):
				continue  # 已在(理论上不会收到重复applied, 双保险)
			var p: Dictionary = act.get("params", {})
			bound_nodes[kkey] = _spawn_bound(unit, p)
	else:
		for act in acts_for("on_status_applied"):
			var parts2 := _bind_parts(String(act.get("bind_to", "")))
			if String(parts2[0]) != "状态" or String(parts2[1]) != key:
				continue
			if not bound_nodes.has(kkey):
				continue
			var nd = bound_nodes[kkey]
			bound_nodes.erase(kkey)
			if is_instance_valid(nd):
				nd.visible = false
				nd.queue_free()

static func _mk_fire_orb(p: Dictionary) -> MeshInstance3D:
	# E48b已证配方(单变量实验+修复验证图): MeshInstance3D+QuadMesh+unshaded billboard+scissor+no_depth_test
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	var dm := float(p.get("size_m", 0.35))
	q.size = Vector2(dm, dm)
	mi.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.alpha_scissor_threshold = 0.3
	mt.no_depth_test = true  # buff光球永不被身体遮挡(59°俯视下深度遮挡=火苗案真凶)
	var c: Array = p.get("color", [1, 0.5, 0.1])
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	# E48b修2: 实心硬边圆(渐变alpha被scissor裁到剩5px核心=像素验收逮住); 像素画风全圆显示
	for y in 24:
		for x in 24:
			var d: float = Vector2(x - 12, y - 12).length() / 12.0
			var a: float = 1.0 if d < 0.82 else 0.0
			img.set_pixel(x, y, Color(float(c[0]), float(c[1]), float(c[2]), a))
	mt.albedo_texture = ImageTexture.create_from_image(img)
	mi.material_override = mt
	return mi

static func _fx_node(p: Dictionary) -> Node3D:
	# E62场景槽: bind_effect.params.scene_path 填美术.tscn路径即上位(粒子/动画/组合全解锁), 空=灰盒光球
	var sp_path := String(p.get("scene_path", ""))
	var node: Node3D
	if sp_path != "":
		node = SceneSlot.instantiate_or(sp_path, _mk_fire_orb(p), null)
	else:
		node = _mk_fire_orb(p)
	node.set_meta("pulse_hz", float(p.get("pulse_hz", 3.0)))
	return node

static func _spawn_bound(unit, p: Dictionary) -> Node3D:
	var sp := _fx_node(p)
	sp.set_meta("bound_vfx", true)
	unit.add_child(sp)
	sp.position = Vector3(0.3, 1.9, 0)  # 头顶暴露位(名牌旁)
	sp.set_meta("pulse_hz", float(p.get("pulse_hz", 3.0)))
	sp.set_meta("base_scale", 1.0)
	return sp

static func on_equip_event(host, unit, slot: String, item_id: String, on: bool) -> void:
	ensure_loaded()
	var it: Dictionary = EquipDB.item(item_id)
	var elem := String(it.get("element", "none"))
	var kkey := "装备槽:" + slot + "|" + str(unit.get_instance_id())
	if on:
		for act in acts_for("on_equip_applied"):
			if String(act.get("bind_to", "")) != "装备槽:" + slot:
				continue
			var when: Dictionary = act.get("when", {})
			if when.has("element") and String(when["element"]) != elem:
				continue  # 条件过滤: 非火剑不点火
			if bound_nodes.has(kkey):
				continue
			bound_nodes[kkey] = _spawn_bound_at(unit, act.get("params", {}))
	else:
		if bound_nodes.has(kkey):
			var nd = bound_nodes[kkey]
			bound_nodes.erase(kkey)
			if is_instance_valid(nd):
				nd.visible = false  # 3D mesh无modulate, 灰盒期直接隐藏退出(scissor材质淡出需transparency=alpha改造, 美术期做)
				nd.queue_free()

static func _spawn_bound_at(unit, p: Dictionary) -> Node3D:
	# E48b.1(主人12-11纠偏: 附魔语义=火在剑身, 头顶球是状态语言): 挂武器骨骼挂点, 随剑挥动
	# 此前挂剑失败=Sprite3D/渐变纹理两坑, 与挂点无关; 最终配方(QuadMesh+硬边圆+no_depth_test)不受遮挡
	var sp := _fx_node(p)
	sp.set_meta("bound_vfx", true)  # E62修: 身份走meta(改名会吞美术场景自身name)
	var anchor: Node3D = unit.weapon_anchor if unit.weapon_anchor != null else unit
	anchor.add_child(sp)
	sp.position = Vector3(0, 0.35, 0)  # 挂点上方=剑身中段(剑柄挂点沿刀身方向)
	sp.set_meta("pulse_hz", float(p.get("pulse_hz", 3.0)))
	sp.set_meta("base_scale", 1.0)
	return sp

static func tick(delta: float, t_now: float) -> void:
	for kkey in bound_nodes:
		var nd = bound_nodes[kkey]
		if not is_instance_valid(nd):
			continue
		var bs := float(nd.get_meta("base_scale"))
		var hz := float(nd.get_meta("pulse_hz"))
		var s: float = bs * (1.0 + 0.25 * sin(t_now * hz * TAU))
		nd.scale = Vector3(s, s, s)
