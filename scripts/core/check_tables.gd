extends SceneTree
# 表域安检门: 导出/换装前必跑。引用完整性+必填字段, 违规即 FAIL
func _initialize():
	var fails := 0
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
	print("TABLE_CHECK units=", ids.size(), " fails=", fails)
	print("RESULT ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
