extends SceneTree
# 表域安检门: 导出/换装前必跑。引用完整性+必填字段, 违规即 FAIL
func _initialize():
	var fails := 0
	# E36c(growth.json消费者安检, 主人"硬编码吗"之问的制度化): 表字段必须有代码消费者, 无主字段=FAIL(宪法2)
	# E37: stats.json注册表安检(属性id唯一+必有base/base_from+全单位可解析)
	if FileAccess.file_exists("res://data/config/stats.json"):
		var sfa := FileAccess.open("res://data/config/stats.json", FileAccess.READ)
		var sd: Dictionary = JSON.parse_string(sfa.get_as_text())
		var seen_ids := {}
		for a in sd.get("attributes", []):
			var aid := String(a.get("id", ""))
			if aid == "" or seen_ids.has(aid):
				print("FAIL 表检: stats.json 属性id空或重复 ", aid)
				fails += 1
			seen_ids[aid] = true
			if not a.has("base") and not a.has("base_from"):
				print("FAIL 表检: stats.json 属性无基值来源 ", aid)
				fails += 1
		if fails == 0:
			print("OK 表检: stats.json 注册表规范")
	# E39g: fx_numbers.json美术槽安检(结构完整+代码消费者在位)
	if FileAccess.file_exists("res://data/config/fx_numbers.json"):
		var xfa := FileAccess.open("res://data/config/fx_numbers.json", FileAccess.READ)
		var xd: Dictionary = JSON.parse_string(xfa.get_as_text())
		for seg in ["kinds.ke", "kinds.kebei", "kinds.normal", "pop.overshoot", "rise.height_m", "layout.z_order", "layout.kind_icon", "kind_icons", "layout_overrides", "legend"]:
			var cur: Variant = xd
			var okp := true
			for sp in seg.split("."):
				if cur is Dictionary and cur.has(sp):
					cur = cur[sp]
				else:
					okp = false
					break
			if not okp:
				print("FAIL 表检: fx_numbers.json 缺 ", seg)
				fails += 1
		var cs := FileAccess.open("res://scripts/core/m0_main.gd", FileAccess.READ)
		if cs != null and not cs.get_as_text().contains("fx_numbers.json"):
			print("FAIL 表检: fx_numbers.json 无消费者(m0_main未引用)")
			fails += 1
		if fails == 0:
			print("OK 表检: fx_numbers.json 美术槽规范")
	# E41 B1: ui_style.json安检(面板主题表: 结构+消费者在位+顶层无主字段红灯)
	if FileAccess.file_exists("res://data/config/ui_style.json"):
		var ufa := FileAccess.open("res://data/config/ui_style.json", FileAccess.READ)
		var ud: Dictionary = JSON.parse_string(ufa.get_as_text())
		for seg in ["panel.width", "panel.bg_color", "text.title_size", "text.stat_color"]:
			var cur: Variant = ud
			var okp := true
			for sp2 in seg.split("."):
				if cur is Dictionary and cur.has(sp2):
					cur = cur[sp2]
				else:
					okp = false
					break
			if not okp:
				print("FAIL 表检: ui_style.json 缺 ", seg)
				fails += 1
		var ucs := FileAccess.open("res://scripts/core/ui_inventory.gd", FileAccess.READ)
		var ucsrc := ucs.get_as_text()
		if not ucsrc.contains("ui_style.json"):
			print("FAIL 表检: ui_style.json 无消费者(ui_inventory未引用)")
			fails += 1
		var m0cs := FileAccess.open("res://scripts/core/m0_main.gd", FileAccess.READ)
		if not m0cs.get_as_text().contains("_ext_table"):
			print("FAIL 表检: 主游戏未接sidecar出厂路(_ext_table缺位=调参房写的表没人读)")
			fails += 1
		if ucsrc.contains("Color(0.07") or ucsrc.contains("Vector2(430"):
			print("FAIL 表检: ui_inventory残留硬编码视觉参数(违E41三件套)")
			fails += 1
	# E45: wuxing_status.json安检(结构+消费者)
	if FileAccess.file_exists("res://data/config/wuxing_status.json"):
		var wj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/wuxing_status.json"))
		for seg in ["statuses.fire.dps", "statuses.wood.dur_s", "statuses.metal.mod.defense", "apply_on"]:
			var cur: Variant = wj
			var okp := true
			for sp2 in seg.split("."):
				if cur is Dictionary and cur.has(sp2):
					cur = cur[sp2]
				else:
					okp = false
					break
			if not okp:
				print("FAIL 表检: wuxing_status.json 缺 ", seg)
				fails += 1
		if not FileAccess.get_file_as_string("res://scripts/core/unit_runtime.gd").contains("wuxing_status.json"):
			print("FAIL 表检: wuxing_status.json 无消费者")
			fails += 1
	# E50.2(主人"hitstop没区别"案): 参数必须有供给方——管线动作依赖的表字段, 全表至少有一处非零供给(链路通但弹药空=白调)
	var pres_chk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	var need_ammo := false
	for evx in pres_chk["pipeline"]:
		for actx in pres_chk["pipeline"][evx]:
			if String(actx.get("action", "")) == "hitstop" and bool(actx.get("enabled", true)):
				need_ammo = true
	if need_ammo:
		var ammo := 0
		var uf := DirAccess.open("res://data/units")
		for uf0 in uf.get_files():
			if not uf0.ends_with(".json"):
				continue
			var ud: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/units/" + uf0))
			for m0x in ud.get("moves", []):
				if m0x is Dictionary and float(m0x.get("hitstop_frames", 0)) > 0.0:
					ammo += 1
		if ammo == 0:
			print("FAIL 表检: hitstop已启用但无任何招式供给hitstop_frames>0(管线有路无弹药)")
			fails += 1
	# E48a目录执法: bind_to类型必须入册且已实现; 状态名值域照旧绳结检查
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/entity_catalog.json"))
	var pd0: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	for ev0 in pd0["pipeline"]:
		for act0 in pd0["pipeline"][ev0]:
			if not act0.has("bind_to"):
				continue
			var bt0 := String(act0["bind_to"])
			var tp := "状态"
			var nm := bt0
			if ":" in bt0:
				tp = bt0.get_slice(":", 0)
				nm = bt0.get_slice(":", 1)
			if not cat["types"].has(tp):
				print("FAIL 表检: bind_to类型 '", tp, "' 未入实体目录册(名分先行)")
				fails += 1
			elif not String(cat["types"][tp].get("impl", "")).begins_with("implemented"):
				print("FAIL 表检: bind_to类型 '", tp, "' 已入册但信号未实现(planned不可订阅)")
				fails += 1
	# E47a补(主人12-07问"灼烧是什么"逮出的隐患): bind_to绳结两头必须对得上——改名断链=静默无特效不报错, 表检拦死
	var ws_keys := {}
	var wsd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/wuxing_status.json"))
	for ek in wsd.get("statuses", {}):
		ws_keys[String(wsd["statuses"][ek]["key"])] = true
	var pd2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	for ev2 in pd2["pipeline"]:
		for act2 in pd2["pipeline"][ev2]:
			if String(act2.get("action", "")) == "bind_effect":
				var bt := String(act2.get("bind_to", ""))
				if ":" in bt:
					bt = bt.get_slice(":", 1)  # E48a: 剥类型前缀再查状态名
				if not ws_keys.has(bt):
					print("FAIL 表检: bind_to '", bt, "' 在wuxing_status.json无此状态名(绳结断链)")
					fails += 1
	# E47a词典执法: 管线表引用的action必须登记/参数不越界/bound禁duration
	var act_db: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/actions.json"))
	var pres_t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	for ev in pres_t["pipeline"]:
		for act in pres_t["pipeline"][ev]:
			var an := String(act.get("action", ""))
			if not act_db["actions"].has(an):
				print("FAIL 表检: 管线引用未登记动作 ", an, " (词典=唯一词源)")
				fails += 1
				continue
			var spec: Dictionary = act_db["actions"][an]
			if String(spec.get("kind", "")) == "bound" and act.get("params", {}).has("duration"):
				print("FAIL 表检: bound动作 ", an, " 携带duration=给'正在'装闹钟(视觉撒谎事故源)")
				fails += 1
			for pk in act.get("params", {}):
				var sch: Dictionary = spec.get("params", {})
				if sch.has(pk):
					var pd = act["params"][pk]
					if pd is float or pd is int:
						if float(pd) < float(sch[pk]["min"]) - 0.001 or float(pd) > float(sch[pk]["max"]) + 0.001:
							print("FAIL 表检: ", an, ".", pk, "=", pd, " 越界[", sch[pk]["min"], ",", sch[pk]["max"], "]")
							fails += 1
	# E44反向执法: 生产码数值表必须走TableIO(直开res://=调参房改了游戏不读=两张皮重演)
	for tfile in ["scripts/core/unit_runtime.gd", "scripts/core/game_cfg.gd", "scripts/core/stat_engine.gd", "scripts/core/equip_db.gd", "scripts/core/m0_main.gd"]:
		var tsrc := FileAccess.get_file_as_string("res://" + tfile)
		for tname in ["growth.json", "wuxing.json"]:
			if tsrc.contains('FileAccess.open("res://data/config/' + tname) and not tfile.contains("table_io"):
				print("FAIL 表检: ", tfile, " 直开 ", tname, " 未走TableIO(活表会读不到)")
				fails += 1
	if FileAccess.file_exists("res://data/config/growth.json"):
		var gfa := FileAccess.open("res://data/config/growth.json", FileAccess.READ)
		var gd: Dictionary = JSON.parse_string(gfa.get_as_text())
		var gneed := ["player.exp_to_level", "player.curve.attack", "player.curve.hp", "kills_exp"]
		for kpath in gneed:
			var cur: Variant = gd
			var okp := true
			for seg in kpath.split("."):
				if cur is Dictionary and cur.has(seg):
					cur = cur[seg]
				else:
					okp = false
					break
			if not okp:
				print("FAIL 表检: growth.json 缺字段 ", kpath)
				fails += 1
		# 反向: 表里出现的顶层字段都要有消费者(新增字段没接线=红灯)
		var gconsumed := {"player": true, "kills_exp": true, "schema_version": true, "id": true, "note": true}
		for gk in gd.keys():
			if not gconsumed.has(gk):
				print("FAIL 表检: growth.json 字段无消费者 ", gk, " (宪法2: 实现或删)")
				fails += 1
		if fails == 0:
			print("OK 表检: growth.json 字段全有主")
	var dir := DirAccess.open("res://data/units")
	var ids := {}
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var fa := FileAccess.open("res://data/units/" + f, FileAccess.READ)
		var d: Dictionary = JSON.parse_string(fa.get_as_text())
		var uid := String(d.get("id", f))
		ids[uid] = true
		var move_ids := {}
		for m in d.get("moves", []):
			move_ids[String(m.get("id", ""))] = true
			var hb: Dictionary = m.get("hitbox", {})
			if String(m.get("type", "")) == "attack" and hb.is_empty():
				print("FAIL ", uid, "/", m.get("id"), " 攻击无hitbox")
				fails += 1
		# AI 引用校验(夜煞案): prefs 里每个 move/roll 键必须真实存在
		for p in d.get("ai", {}).get("prefs", []):
			var refs: Array = []
			if p.has("move"):
				refs.append(String(p["move"]))
			for k in p.get("roll", {}).keys():
				refs.append(String(k))
			for r in refs:
				if not move_ids.has(r):
					print("FAIL ", uid, " AI引用不存在招式 '", r, "' → 该敌永远哑火")
					fails += 1
		# 必填身份字段(沉默默认清剿)
		for field in ["speed", "knock_resist", "group"]:
			if not d.has(field):
				print("FAIL ", uid, " 缺必填字段 ", field, "(将吃代码默认值=沉默默认)")
				fails += 1
		var vp := String(d.get("visual", ""))
		if vp != "":
			if not ResourceLoader.exists(vp):
				print("FAIL ", uid, " visual 资源不存在: ", vp)
				fails += 1
			if not d.has("visual_yaw"):
				print("FAIL ", uid, " 真资产缺 visual_yaw 声明")
				fails += 1
	# 字段消费者安检(宪法11-16第2条): 表里出现的字段名必须有代码读取, 无主=FAIL
	var src := ""
	for sf in ["res://scripts/core/unit_runtime.gd", "res://scripts/core/m0_main.gd", "res://scripts/core/hit_solver.gd", "res://scripts/core/unit_data.gd", "res://scripts/core/move_runner.gd", "res://scripts/core/trajectory_math.gd", "res://scripts/core/game_cfg.gd", "res://scripts/core/fx_spawner.gd", "res://scripts/core/input_router.gd", "res://scripts/core/unit_ai.gd", "res://scripts/core/unit_visuals.gd", "res://scripts/core/demo_runners.gd"]:
		var sfa := FileAccess.open(sf, FileAccess.READ)
		if sfa != null:
			src += sfa.get_as_text()
	var whitelist := ["schema_version", "display_name", "kind", "name", "type", "id", "when", "roll", "act", "prefs", "t", "size", "segments", "poise_on_break", "resources", "moves", "ai", "frames", "cost", "hitbox", "hitboxes", "knockback", "damage", "trajectory", "amp", "freq", "distance", "wall_bounce", "startup", "active", "recovery", "inner", "cooldown_s", "radius", "angle_deg", "anchor", "bleed_dps", "damage_taken_mult", "think_interval_s", "visual", "visual_scale", "visual_yaw", "speed", "knock_resist", "group", "input_source", "max", "recovery_delay_s", "recovery_rate_s", "qte_window_s", "on_block", "on_crit"]
	print("SRC_LEN=", src.length(), " has_cancel=", src.contains("\"cancelable\""), " has_hp=", src.contains("\"hp\""))
	var orphans := {}
	for f2 in dir.get_files():
		if not f2.ends_with(".json"):
			continue
		var fa2 := FileAccess.open("res://data/units/" + f2, FileAccess.READ)
		var keys := {}
		var d2: Dictionary = JSON.parse_string(fa2.get_as_text())
		_collect_keys(d2, keys)
		# 数据值键不是字段名: 招式id/动画槽名/资源轴名 不参检
		var value_keys := {}
		for m2 in d2.get("moves", []):
			value_keys[String(m2.get("id", ""))] = true
		for ak in d2.get("anim_map", {}):
			value_keys[String(ak)] = true
		for vk in ["idle", "attack", "hit", "dead", "hp", "poise", "inner", "max"]:
			value_keys[vk] = true
		for k in keys:
			if value_keys.has(k):
				continue
			var q := char(34) + String(k) + char(34)
			if not whitelist.has(k) and not src.contains(q):
				orphans[k] = true
	if not orphans.is_empty():
		print("FAIL 无主字段(表里写了没人读=空名承诺): ", orphans.keys())
		fails += orphans.size()
	print("TABLE_CHECK units=", ids.size(), " fails=", fails)
	# E45: wuxing_status.json安检(结构+消费者)
	if FileAccess.file_exists("res://data/config/wuxing_status.json"):
		var wj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/wuxing_status.json"))
		for seg in ["statuses.fire.dps", "statuses.wood.dur_s", "statuses.metal.mod.defense", "apply_on"]:
			var cur: Variant = wj
			var okp := true
			for sp2 in seg.split("."):
				if cur is Dictionary and cur.has(sp2):
					cur = cur[sp2]
				else:
					okp = false
					break
			if not okp:
				print("FAIL 表检: wuxing_status.json 缺 ", seg)
				fails += 1
		if not FileAccess.get_file_as_string("res://scripts/core/unit_runtime.gd").contains("wuxing_status.json"):
			print("FAIL 表检: wuxing_status.json 无消费者")
			fails += 1
	# E50.2(主人"hitstop没区别"案): 参数必须有供给方——管线动作依赖的表字段, 全表至少有一处非零供给(链路通但弹药空=白调)
	var pres_chk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	var need_ammo := false
	for evx in pres_chk["pipeline"]:
		for actx in pres_chk["pipeline"][evx]:
			if String(actx.get("action", "")) == "hitstop" and bool(actx.get("enabled", true)):
				need_ammo = true
	if need_ammo:
		var ammo := 0
		var uf := DirAccess.open("res://data/units")
		for uf0 in uf.get_files():
			if not uf0.ends_with(".json"):
				continue
			var ud: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/units/" + uf0))
			for m0x in ud.get("moves", []):
				if m0x is Dictionary and float(m0x.get("hitstop_frames", 0)) > 0.0:
					ammo += 1
		if ammo == 0:
			print("FAIL 表检: hitstop已启用但无任何招式供给hitstop_frames>0(管线有路无弹药)")
			fails += 1
	# E48a目录执法: bind_to类型必须入册且已实现; 状态名值域照旧绳结检查
	var cat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/entity_catalog.json"))
	var pd0: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	for ev0 in pd0["pipeline"]:
		for act0 in pd0["pipeline"][ev0]:
			if not act0.has("bind_to"):
				continue
			var bt0 := String(act0["bind_to"])
			var tp := "状态"
			var nm := bt0
			if ":" in bt0:
				tp = bt0.get_slice(":", 0)
				nm = bt0.get_slice(":", 1)
			if not cat["types"].has(tp):
				print("FAIL 表检: bind_to类型 '", tp, "' 未入实体目录册(名分先行)")
				fails += 1
			elif not String(cat["types"][tp].get("impl", "")).begins_with("implemented"):
				print("FAIL 表检: bind_to类型 '", tp, "' 已入册但信号未实现(planned不可订阅)")
				fails += 1
	# E47a补(主人12-07问"灼烧是什么"逮出的隐患): bind_to绳结两头必须对得上——改名断链=静默无特效不报错, 表检拦死
	var ws_keys := {}
	var wsd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/wuxing_status.json"))
	for ek in wsd.get("statuses", {}):
		ws_keys[String(wsd["statuses"][ek]["key"])] = true
	var pd2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	for ev2 in pd2["pipeline"]:
		for act2 in pd2["pipeline"][ev2]:
			if String(act2.get("action", "")) == "bind_effect":
				var bt := String(act2.get("bind_to", ""))
				if ":" in bt:
					bt = bt.get_slice(":", 1)  # E48a: 剥类型前缀再查状态名
				if not ws_keys.has(bt):
					print("FAIL 表检: bind_to '", bt, "' 在wuxing_status.json无此状态名(绳结断链)")
					fails += 1
	# E47a词典执法: 管线表引用的action必须登记/参数不越界/bound禁duration
	var act_db: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/actions.json"))
	var pres_t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/config/presentation.json"))
	for ev in pres_t["pipeline"]:
		for act in pres_t["pipeline"][ev]:
			var an := String(act.get("action", ""))
			if not act_db["actions"].has(an):
				print("FAIL 表检: 管线引用未登记动作 ", an, " (词典=唯一词源)")
				fails += 1
				continue
			var spec: Dictionary = act_db["actions"][an]
			if String(spec.get("kind", "")) == "bound" and act.get("params", {}).has("duration"):
				print("FAIL 表检: bound动作 ", an, " 携带duration=给'正在'装闹钟(视觉撒谎事故源)")
				fails += 1
			for pk in act.get("params", {}):
				var sch: Dictionary = spec.get("params", {})
				if sch.has(pk):
					var pd = act["params"][pk]
					if pd is float or pd is int:
						if float(pd) < float(sch[pk]["min"]) - 0.001 or float(pd) > float(sch[pk]["max"]) + 0.001:
							print("FAIL 表检: ", an, ".", pk, "=", pd, " 越界[", sch[pk]["min"], ",", sch[pk]["max"], "]")
							fails += 1
	# E44反向执法: 生产码数值表必须走TableIO(直开res://=调参房改了游戏不读=两张皮重演)
	for tfile in ["scripts/core/unit_runtime.gd", "scripts/core/game_cfg.gd", "scripts/core/stat_engine.gd", "scripts/core/equip_db.gd", "scripts/core/m0_main.gd"]:
		var tsrc := FileAccess.get_file_as_string("res://" + tfile)
		for tname in ["growth.json", "wuxing.json"]:
			if tsrc.contains('FileAccess.open("res://data/config/' + tname) and not tfile.contains("table_io"):
				print("FAIL 表检: ", tfile, " 直开 ", tname, " 未走TableIO(活表会读不到)")
				fails += 1
	if FileAccess.file_exists("res://data/config/growth.json"):
		var gfa := FileAccess.open("res://data/config/growth.json", FileAccess.READ)
		var gd: Dictionary = JSON.parse_string(gfa.get_as_text())
		var gneed := ["player.exp_to_level", "player.curve.attack", "player.curve.hp", "kills_exp"]
		for kpath in gneed:
			var cur: Variant = gd
			var okp := true
			for seg in kpath.split("."):
				if cur is Dictionary and cur.has(seg):
					cur = cur[seg]
				else:
					okp = false
					break
			if not okp:
				print("FAIL 表检: growth.json 缺字段 ", kpath)
				fails += 1
		# 反向: 表里出现的顶层字段都要有消费者(新增字段没接线=红灯)
		var gconsumed := {"player": true, "kills_exp": true, "schema_version": true, "id": true, "note": true}
		for gk in gd.keys():
			if not gconsumed.has(gk):
				print("FAIL 表检: growth.json 字段无消费者 ", gk, " (宪法2: 实现或删)")
				fails += 1
		if fails == 0:
			print("OK 表检: growth.json 字段全有主")
	var dir := DirAccess.open("res://data/units")
	var ids := {}
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var fa := FileAccess.open("res://data/units/" + f, FileAccess.READ)
		var d: Dictionary = JSON.parse_string(fa.get_as_text())
		var uid := String(d.get("id", f))
		ids[uid] = true
		var move_ids := {}
		for m in d.get("moves", []):
			move_ids[String(m.get("id", ""))] = true
			var hb: Dictionary = m.get("hitbox", {})
			if String(m.get("type", "")) == "attack" and hb.is_empty():
				print("FAIL ", uid, "/", m.get("id"), " 攻击无hitbox")
				fails += 1
		# AI 引用校验(夜煞案): prefs 里每个 move/roll 键必须真实存在
		for p in d.get("ai", {}).get("prefs", []):
			var refs: Array = []
			if p.has("move"):
				refs.append(String(p["move"]))
			for k in p.get("roll", {}).keys():
				refs.append(String(k))
			for r in refs:
				if not move_ids.has(r):
					print("FAIL ", uid, " AI引用不存在招式 '", r, "' → 该敌永远哑火")
					fails += 1
		# 必填身份字段(沉默默认清剿)
		for field in ["speed", "knock_resist", "group"]:
			if not d.has(field):
				print("FAIL ", uid, " 缺必填字段 ", field, "(将吃代码默认值=沉默默认)")
				fails += 1
		var vp := String(d.get("visual", ""))
		if vp != "":
			if not ResourceLoader.exists(vp):
				print("FAIL ", uid, " visual 资源不存在: ", vp)
				fails += 1
			if not d.has("visual_yaw"):
				print("FAIL ", uid, " 真资产缺 visual_yaw 声明")
				fails += 1
	# 字段消费者安检(宪法11-16第2条): 表里出现的字段名必须有代码读取, 无主=FAIL
	var src := ""
	for sf in ["res://scripts/core/unit_runtime.gd", "res://scripts/core/m0_main.gd", "res://scripts/core/hit_solver.gd", "res://scripts/core/unit_data.gd", "res://scripts/core/move_runner.gd", "res://scripts/core/trajectory_math.gd", "res://scripts/core/game_cfg.gd", "res://scripts/core/fx_spawner.gd", "res://scripts/core/input_router.gd", "res://scripts/core/unit_ai.gd", "res://scripts/core/unit_visuals.gd", "res://scripts/core/demo_runners.gd"]:
		var sfa := FileAccess.open(sf, FileAccess.READ)
		if sfa != null:
			src += sfa.get_as_text()
	var whitelist := ["schema_version", "display_name", "kind", "name", "type", "id", "when", "roll", "act", "prefs", "t", "size", "segments", "poise_on_break", "resources", "moves", "ai", "frames", "cost", "hitbox", "hitboxes", "knockback", "damage", "trajectory", "amp", "freq", "distance", "wall_bounce", "startup", "active", "recovery", "inner", "cooldown_s", "radius", "angle_deg", "anchor", "bleed_dps", "damage_taken_mult", "think_interval_s", "visual", "visual_scale", "visual_yaw", "speed", "knock_resist", "group", "input_source", "max", "recovery_delay_s", "recovery_rate_s", "qte_window_s", "on_block", "on_crit"]
	print("SRC_LEN=", src.length(), " has_cancel=", src.contains("\"cancelable\""), " has_hp=", src.contains("\"hp\""))
	var orphans := {}
	for f2 in dir.get_files():
		if not f2.ends_with(".json"):
			continue
		var fa2 := FileAccess.open("res://data/units/" + f2, FileAccess.READ)
		var keys := {}
		var d2: Dictionary = JSON.parse_string(fa2.get_as_text())
		_collect_keys(d2, keys)
		# 数据值键不是字段名: 招式id/动画槽名/资源轴名 不参检
		var value_keys := {}
		for m2 in d2.get("moves", []):
			value_keys[String(m2.get("id", ""))] = true
		for ak in d2.get("anim_map", {}):
			value_keys[String(ak)] = true
		for vk in ["idle", "attack", "hit", "dead", "hp", "poise", "inner", "max"]:
			value_keys[vk] = true
		for k in keys:
			if value_keys.has(k):
				continue
			var q := char(34) + String(k) + char(34)
			if not whitelist.has(k) and not src.contains(q):
				orphans[k] = true
	if not orphans.is_empty():
		print("FAIL 无主字段(表里写了没人读=空名承诺): ", orphans.keys())
		fails += orphans.size()
	print("TABLE_CHECK units=", ids.size(), " fails=", fails)
	# E55.1防呆明拦(主人定"设了=生效"后的显式安全网): 招式顿帧>30帧=出厂FAIL(运行时不再暗调, 出厂前明拦)
	var ufg := DirAccess.open("res://data/units")
	for ufg0 in ufg.get_files():
		if not String(ufg0).ends_with(".json"):
			continue
		var ud9 = JSON.parse_string(FileAccess.get_file_as_string("res://data/units/" + String(ufg0)))
		if ud9 == null:
			continue
		for m9 in ud9.get("moves", []):
			if m9 is Dictionary and float(m9.get("hitstop_frames", 0)) > 30.0:
				print("FAIL 表检: ", ufg0, " 招式 ", m9.get("id"), " hitstop_frames=", m9.get("hitstop_frames"), " >30帧(定格>0.5秒=卡顿, 请改小)")
				fails += 1

	# E55.2(验货机逮住b_char案): art/资产全项目零引用=WARN点名(候选死资产, 出厂验货兜底)
	var src_all := ""
	for sf in ["scripts/core", "tools", "data"]:
		var sd2 := DirAccess.open("res://" + sf)
		if sd2 == null:
			continue
		for f2 in sd2.get_files():
			if String(f2).ends_with(".gd") or String(f2).ends_with(".json"):
				src_all += FileAccess.get_file_as_string("res://" + sf + "/" + String(f2))
	var stack_a: Array = ["res://art"]
	while not stack_a.is_empty():
		var dirp := String(stack_a.pop_back())
		var d2 := DirAccess.open(dirp)
		if d2 == null:
			continue
		for f3 in d2.get_files():
			if String(f3).ends_with(".import") or String(f3).ends_with(".uid"):
				continue
			var base := (dirp + "/" + String(f3)).trim_prefix("res://")
			if (String(f3).ends_with(".png") or String(f3).ends_with(".glb")) and not src_all.contains(base):
				print("WARN 表检: 零引用资产 ", base)
		for sub in d2.get_directories():
			stack_a.append(dirp + "/" + String(sub))

		print("RESULT ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)

func _collect_keys(v: Variant, keys: Dictionary) -> void:
	if v is Dictionary:
		for k in v:
			keys[String(k)] = true
			_collect_keys(v[k], keys)
	elif v is Array:
		for e in v:
			_collect_keys(e, keys)
