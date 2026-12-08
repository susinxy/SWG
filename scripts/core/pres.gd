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
				# E55(主人12-08"2.5倍=整体变慢"案): 绝对帧数封顶语义(业界GameInstance式), 弃倍率(倍率把定格拉长=慢动作)
				var mf := float(p.get("max_frames", 8))
				if ctx.has("attacker"):
					var fr: float = minf(float(ctx.get("frames", 0.0)) * 60.0, mf) / 60.0
					ctx["attacker"].pres_hitstop(fr)
				if ctx.has("victim"):
					var fr2: float = minf(float(ctx.get("frames", 0.0)) * 60.0, mf) / 60.0
					ctx["victim"].pres_hitstop(fr2)
			"sfx":
				pass  # 音频系统未接入: 词典登记预留, enabled=false永不执行到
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
				var pol := String((pipeline_db.get("bound_defaults", {})).get("end_policy", "fade"))
				if pol == "kill":
					nd.queue_free()
				else:
					var fs := float(pipeline_db.get("bound_defaults", {}).get("fade_s", 0.2))
					var twn: Tween = nd.create_tween()
					twn.tween_property(nd, "modulate:a", 0.0, fs)
					twn.tween_callback(nd.queue_free)

static func _spawn_bound(unit, p: Dictionary) -> Node3D:
	# 占位视觉: 脉冲光球billboard(美术槽asset填贴图即替换)
	var sp := Sprite3D.new()
	var asset := String(p.get("asset", ""))
	var tex: Texture2D = null
	if asset != "" and ResourceLoader.exists(asset):
		tex = load(asset)
	else:
		# 程序化光点: 32x32 径向
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d: float = Vector2(x - 16, y - 16).length() / 16.0
				var a2: float = clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a2 * a2))
		tex = ImageTexture.create_from_image(img)
	sp.texture = tex
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false  # Sprite3D无unshaded属性(Godot4: shaded=false即不受光)
	var c: Array = p.get("color", [1, 0.5, 0.1])
	sp.modulate = Color(float(c[0]), float(c[1]), float(c[2]))  # Sprite3D用modulate(无albedo_color)
	var sz := float(p.get("size", 0.16))
	sp.scale = Vector3(sz, sz, sz)
	sp.position = Vector3(0.25, 1.35, 0)
	sp.set_meta("pulse_hz", float(p.get("pulse_hz", 3.0)))
	sp.set_meta("base_scale", sz)
	unit.add_child(sp)
	return sp

# 每帧脉冲(由m0 tick调用): "正在"的呼吸感
static func tick(delta: float, t_now: float) -> void:
	for kkey in bound_nodes:
		var nd = bound_nodes[kkey]
		if not is_instance_valid(nd):
			continue
		var bs := float(nd.get_meta("base_scale"))
		var hz := float(nd.get_meta("pulse_hz"))
		var s: float = bs * (1.0 + 0.25 * sin(t_now * hz * TAU))
		nd.scale = Vector3(s, s, s)
