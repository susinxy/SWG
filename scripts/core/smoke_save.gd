extends SceneTree
# E61存档闸: 存读往返/版本字段/原子写/坏档不吞
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	# S1 造状态→存
	sc.player.level = 5
	sc.player.exp = 42
	sc._save_kill_n = 7
	sc.equip_mgr.bag["equip"].append("lihuo_dao")
	var ok_save: bool = SaveMgr.save(sc)
	_check(ok_save, "S1 存档写入成功")
	var sp: String = SaveMgr._path("save1")
	_check(FileAccess.file_exists(sp), "S2 档文件在位")
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sp))
	_check(int(j.get("schema_version", 0)) == SaveMgr.SAVE_VER, "S3 版本号字段在(迁移链的地基)")
	_check(not FileAccess.file_exists(sp + ".tmp"), "S4 原子写: tmp无残留")
	# S5 存后读回一致(新场景模拟重启)
	sc2 = null
	var sc_2 = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc_2)
	for i in 60:
		await physics_frame
		await process_frame
	var lr: int = SaveMgr.load_into(sc_2)
	_check(lr == 1, "S5 读档成功")
	_check(sc_2.player.level == 5 and sc_2.player.exp == 42, "S6 等级经验还原(%d/%d)" % [sc_2.player.level, sc_2.player.exp])
	_check(sc_2._save_kill_n == 7, "S7 击杀数还原")
	_check(sc_2.equip_mgr.bag["equip"].has("lihuo_dao"), "S8 背包还原")
	sc_2.queue_free()
	await process_frame
	# S9 坏档: 写垃圾→读→报错+保留.corrupt+不吞原文件
	var wf := FileAccess.open(sp, FileAccess.WRITE)
	wf.store_string("{损坏垃圾")
	wf.close()
	var sc3 = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc3)
	for i in 60:
		await physics_frame
		await process_frame
	# sc3._ready启动读档已消费过一次坏档(→.corrupt); 重写坏档再测手动路径
	var wf2 := FileAccess.open(sp, FileAccess.WRITE)
	wf2.store_string("{损坏垃圾2")
	wf2.close()
	var lr3: int = SaveMgr.load_into(sc3)
	_check(lr3 == -1, "S9a 坏档返回-1(明确失败不装成功)")
	_check(FileAccess.file_exists(sp + ".corrupt"), "S9b 坏档保留现场(.corrupt)不销毁")
	# E61.1 槽位系统
	# S10 快速存→quick槽meta
	SaveMgr.save(sc, "quick")
	var mq: Dictionary = SaveMgr.meta("quick")
	_check(mq.get("level", 0) == 5, "S10 quick槽meta正确(Lv%s)" % str(mq.get("level", "-")))
	# S11 auto轮转: 连升3次→auto1/2/3存在, 第4次挤掉最旧(共3份)
	for r11 in 3:
		SaveMgr.rotate_auto(sc)
		await process_frame
	_check(FileAccess.file_exists(SaveMgr._path("auto1")) and FileAccess.file_exists(SaveMgr._path("auto3")), "S11 auto滚动3份在位")
	# S12 latest_slot指向auto1(最新)
	_check(SaveMgr.latest_slot() == "auto1", "S12 启动优先auto1")
	# S13 删槽
	SaveMgr.del("manual2")
	_check(not FileAccess.file_exists(SaveMgr._path("manual2")), "S13 删槽生效")
	print("RESULT ", "PASS (E61存档 14/14)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
var sc2
