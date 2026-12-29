extends SceneTree
# W4-A地图系统闸: 出生点/窄巷bonus/水面裁定④/边界/切图复位
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize():
	# M1 表结构: bamboo.json机制字段齐
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes/bamboo.json"))
	var has_narrow := false
	var has_water := false
	for rg in t["regions"]:
		if String(rg["name"]) == "窄巷" and float(rg.get("bonus", {}).get("rebound_dist", 0)) == 0.3:
			has_narrow = true
		if String(rg["name"]) == "水潭":
			has_water = true
			_check(float(rg.get("bonus", {}).get("walk_speed", 0)) == 0.0, "M3 水面无减速(主人裁定④'水面如平地', 有人加减速这盏红灯拦)")
	_check(has_narrow and has_water, "M1 窄巷/水潭区在表(bonus=0.3)")
	# M2 出生点合法: 界内且不落墙内
	var bounds: Array = t["ground"].get("size", [100, 60])
	var ok_spawn := true
	for fs in t["spawn"]["foes"]:
		var pz: Array = fs[1]
		if absf(float(pz[0])) > float(bounds[0]) / 2.0 or absf(float(pz[2])) > float(bounds[1]) / 2.0:
			ok_spawn = false
	_check(ok_spawn, "M2 出生点全在界内")
	# M4 边界: 四面墙collider=true
	var walls := 0
	for pr in t["props"]:
		if bool(pr.get("collider", false)) and (float(pr["size"][0]) >= 90.0 or float(pr["size"][2]) >= 50.0):
			walls += 1
	_check(walls >= 4, "M4 边界墙≥4面(实%d)" % walls)
	# M5 运行时装载+查询: 切bamboo图后实测(默认图=training, 必须先换图——W4地图入口)
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	sc._load_scene("bamboo")
	for i in 10:
		await physics_frame
		await process_frame
	var in_alley: float = sc.region_bonus_at(Vector3(20, 0, 2), "rebound_dist")
	var outside: float = sc.region_bonus_at(Vector3(0, 0, 0), "rebound_dist")
	_check(absf(in_alley - 0.3) < 0.001 and absf(outside) < 0.001, "M5 运行时bonus实测(巷内=%.1f 巷外=%.1f)" % [in_alley, outside])
	# M6 嵌套区: 窄巷∩遭遇区 → 取最小(窄巷)
	var nested: float = sc.region_bonus_at(Vector3(21, 0, -5), "rebound_dist")
	_check(absf(nested - 0.3) < 0.001, "M6 嵌套区取最小区(巷内仍0.3)")
	# M7 波次: 杀光当前→0.9s后刷第2波
	var foes0 := 0
	for u in sc.units_all:
		if u.is_ai: foes0 += 1
	for u in sc.units_all:
		if u.is_ai and u.state != u.DEAD:
			u.last_attacker = sc.player
			u.take_hit(9999.0, 0.0, Vector2.ZERO, 0.0, "none")
	for i in 70:
		await physics_frame
		await process_frame
	var foes1 := 0
	for u in sc.units_all:
		if u.is_ai and u.state != u.DEAD: foes1 += 1
	_check(foes1 >= 3, "M7 清场→波2刷出(活敌=%d, 首波%d)" % [foes1, foes0])
	# M8 存档地图字段: 存→读回map一致
	SaveMgr.save(sc, "manual3")
	var mjv = JSON.parse_string(FileAccess.get_file_as_string(SaveMgr._path("manual3")))
	var mj: Dictionary = mjv if mjv is Dictionary else {}
	_check(String(mj["player"].get("map", "")) == "bamboo", "M8 存档记图(=%s)" % String(mj["player"].get("map", "-")))
	SaveMgr.del("manual3")
	# M9 出界恢复(12-26主人实机案): 扔出界→1帧内拉回界内, 不再坠虚空
	var pl9 = sc.player
	pl9.global_position = Vector3(60, 2, 0)
	for i in 4:
		await physics_frame
		await process_frame
	_check(absf(pl9.global_position.x) < 49.5 and pl9.global_position.y > -0.5, "M9 出界→拉回(实测%.1f,%.1f)" % [pl9.global_position.x, pl9.global_position.y])
	# M10 坏档复活: 存出界坐标的档→读回必须安全位(禁带病复活)
	pl9.global_position = Vector3(80, -50, 0)
	SaveMgr.save(sc, "manual3")
	pl9.global_position = Vector3.ZERO
	SaveMgr.load_into(sc, "manual3")
	for i in 4:
		await physics_frame
		await process_frame
	_check(absf(sc.player.global_position.x) < 49.5 and sc.player.global_position.y > -0.5, "M10 出界档→安全复活(x=%.1f y=%.1f)" % [sc.player.global_position.x, sc.player.global_position.y])
	SaveMgr.del("manual3")
	# M11 滑步穿墙闸(12-29案: mask=2死射线让E12窄巷机制全架空): 朝界墙冲滑步, 终位必须被墙挡住
	var pl11 = sc.player
	pl11.global_position = Vector3(47.5, 0.4, 0.0)
	pl11.velocity = Vector3.ZERO
	pl11.inner = 999.0
	pl11.cooldowns["yiwei"] = 0.0
	var ok11: bool = pl11.start_mobility("yiwei", Vector3(51.5, 0.0, 0.0))
	_check(ok11, "M11a 轻功可发动(前置自检)")
	for w11 in range(60):
		await physics_frame
		await process_frame
	_check(pl11.global_position.x < 50.0 and pl11.global_position.y > -0.5, "M11 滑步被界墙挡住(实测x=%.1f y=%.1f)" % [pl11.global_position.x, pl11.global_position.y])
	print("RESULT ", "PASS (W4-A地图 13/13)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
