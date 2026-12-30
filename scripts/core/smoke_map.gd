extends SceneTree
# W4-A地图系统闸: 出生点/窄巷bonus/水面裁定④/边界/切图复位
var fails := 0
var checks := 0
func _check(ok: bool, msg: String) -> void:
	checks += 1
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
	# 12-30 v327: 期望值随新语义更新——硬钳停在49.65(界墙内侧-胶囊0.35), 旧值49.5是"救援拽到half-1.2=48.8"时代写的
	_check(absf(pl9.global_position.x) <= 49.66 and pl9.global_position.y > -0.5, "M9 出界→钳回贴墙位(实测%.2f,%.2f)" % [pl9.global_position.x, pl9.global_position.y])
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
	# M11 滑步撞界墙=贴脸即停(12-30主人二判: 不许反弹不许坠落不许靠出界保护拉回):
	# 旧版只断言x<50——穿墙坠落后rescue拉回也能骗过(代理指标罪). 新断言: 停在墙前且全程未坠、未反弹折返
	var pl11 = sc.player
	pl11.global_position = Vector3(47.5, 0.4, 0.0)
	pl11.velocity = Vector3.ZERO
	pl11.inner = 999.0
	pl11.cooldowns["yiwei"] = 0.0
	pl11.mob_bounced = false
	var ok11: bool = pl11.start_mobility("yiwei", Vector3(51.5, 0.0, 0.0))
	_check(ok11, "M11a 轻功可发动(前置自检)")
	var min_y11 := 99.0
	for w11 in range(60):
		await physics_frame
		await process_frame
		min_y11 = minf(min_y11, pl11.global_position.y)
	var x11: float = float(pl11.global_position.x)
	_check(x11 > 48.8 and x11 < 50.0, "M11b 一苇贴墙停(x=%.2f, 旧病=穿墙后靠救援拉回或折返)" % x11)
	_check(min_y11 > -0.1, "M11c 全程零坠落(最低y=%.2f, '地图下方'病红灯)" % min_y11)
	_check(not pl11.mob_bounced, "M11d 界墙零反弹(主人裁定: 边缘=限制不许弹)" )
	# M12 顶墙不原地跑(12-30案: v324修复写进死文件player_unit, 玩家实体=UnitRuntime从未生效):
	# 先清场(残敌会让engage每帧重申追击令污染测试), 再指墙外目标→必须自行停下(IDLE)
	for u12 in sc.units_all:
		if u12.is_ai and u12.state != u12.DEAD:
			u12.last_attacker = sc.player
			u12.take_hit(9999.0, 0.0, Vector2.ZERO, 0.0, "none")
	for w12b in range(10):
		await physics_frame
		await process_frame
	var pl12 = sc.player
	pl12.attack_target = null
	pl12.global_position = Vector3(44.0, 0.0, 0.0)
	pl12.velocity = Vector3.ZERO
	pl12.move_target = Vector3(60.0, 0.0, 0.0)
	pl12.state = pl12.MOVE
	for w12 in range(180):
		await physics_frame
		await process_frame
	var x12: float = float(pl12.global_position.x)
	_check(pl12.state == pl12.IDLE and x12 > 44.0 and x12 < 50.0, "M12 顶墙自动停步(状态=%d x=%.2f, 不再原地永跑)" % [pl12.state, x12])
	# M13 窄巷内墙反弹回归(界墙不弹≠内墙不弹——验收单①机制必须活): 蛇灵巷内冲东巷墙→必须反弹
	var pl13 = sc.player
	pl13.global_position = Vector3(19.5, 0.4, 2.0)
	pl13.velocity = Vector3.ZERO
	pl13.inner = 999.0
	pl13.cooldowns["shenling"] = 0.0
	pl13.mob_bounced = false
	var ok13 = pl13.start_mobility("shenling", Vector3(27.0, 0.0, 2.0))
	for w13 in range(80):
		await physics_frame
		await process_frame
	_check(ok13 and pl13.mob_bounced and pl13.global_position.x < 23.7, "M13 窄巷内墙仍反弹(bounced=%s x=%.2f)" % [str(pl13.mob_bounced), pl13.global_position.x])
	# M14 击退不穿墙(同病根: kb直赋position零碰撞检查):
	var pl14 = sc.player
	pl14.global_position = Vector3(47.0, 0.0, 0.0)
	pl14.velocity = Vector3.ZERO
	pl14.kb = Vector2(14.0, 0.0)
	var min_y14 := 99.0
	for w14 in range(60):
		await physics_frame
		await process_frame
		min_y14 = minf(min_y14, pl14.global_position.y)
	_check(pl14.global_position.x < 50.0 and min_y14 > -0.1, "M14 击退被墙吃掉不穿墙(x=%.2f 最低y=%.2f)" % [pl14.global_position.x, min_y14])
	# M15 硬钳兜底(主人12-30四判): 真机dt尖峰可隧穿薄墙, 容器定步长测不出——
	# 直接摆到界墙外模拟隧穿既成事实, 断言下一物理帧被结构钳回界内且零坠落:
	var pl15 = sc.player
	pl15.move_target = Vector3.ZERO
	pl15.velocity = Vector3.ZERO
	pl15.global_position = Vector3(55.0, 0.0, 3.0)  # 界墙在50.0, 55=已穿出去
	await physics_frame
	await process_frame
	var out15: Vector3 = pl15.global_position
	_check(out15.x <= 49.66 and out15.y > -0.1, "M15 出界下一帧钳回界内(x=%.2f y=%.2f, 结构上不允许滞留界外)" % [out15.x, out15.y])
	print("RESULT ", "PASS (W4-A地图 %d/%d)" % [checks, checks] if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
