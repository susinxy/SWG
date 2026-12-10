extends SceneTree
# E48b装备槽实体化闸: 生命周期4断言 + 像素可见2断言(验收升级: 节点存在≠看得见, 这次采样sv真身)
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _orange_at(sc, nd) -> int:
	var svimg: Image = sc.sv.get_texture().get_image()
	var spv: Vector2 = sc.cam.unproject_position(nd.global_position)
	var n := 0
	for dy in range(-14, 15, 1):
		for dx in range(-14, 15, 1):
			var c := svimg.get_pixel(clampi(int(spv.x)+dx, 0, svimg.get_width()-1), clampi(int(spv.y)+dy, 0, svimg.get_height()-1))
			if c.r > 0.55 and c.r > c.g * 1.3 and c.g > c.b:
				n += 1
	return n

func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	Pres.ensure_loaded()
	var em = sc.equip_mgr
	var kkey := "装备槽:weapon|" + str(sc.player.get_instance_id())
	# P1 穿火剑→born
	em.start_equip("lihuo_dao")
	await process_frame
	_check(Pres.bound_nodes.has(kkey) and is_instance_valid(Pres.bound_nodes[kkey]), "P1 火剑穿上→实体绑定出生")
	# P2 像素可见(核心升级: 光球必须在画面上)
	await RenderingServer.frame_post_draw
	var nd = Pres.bound_nodes[kkey]
	var orange := _orange_at(sc, nd)
	_check(orange >= 10, "P2 剑火在sv画面像素可见(橙=%d, 阈值10, 10x图实证)" % orange)
	# P3 换水剑→died且无新bound
	em.start_equip("boyu_jian")
	await process_frame
	_check(not Pres.bound_nodes.has(kkey), "P3 换水剑→火苗退场(when条件: 水不点火)")
	# P4 再穿火剑→重生
	em.start_equip("lihuo_dao")
	await process_frame
	_check(Pres.bound_nodes.has(kkey), "P4 再穿火剑→重生")
	# P5 卸下→消失+画面干净
	em._unequip_slot("weapon")
	await process_frame
	await RenderingServer.frame_post_draw
	_check(not Pres.bound_nodes.has(kkey), "P5 卸下→退场")
	# 像素复查: 原位置橙色应回落(容忍残留<8)
	# P6v2: 退场是0.2s淡出(fade), 等它播完再采样(此前在淡出中采样=测到残留, 闸自己的时序bug)
	await physics_frame
	await physics_frame
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var orange2 := 0
	if is_instance_valid(sc.player):
		var svimg2: Image = sc.sv.get_texture().get_image()
		var spv2: Vector2 = sc.cam.unproject_position(sc.player.global_position + Vector3(0.42, 1.75, 0))
		var n6 := 0
		for dy in range(-14, 15, 1):
			for dx in range(-14, 15, 1):
				var c6 := svimg2.get_pixel(clampi(int(spv2.x)+dx, 0, svimg2.get_width()-1), clampi(int(spv2.y)+dy, 0, svimg2.get_height()-1))
				if c6.r > 0.55 and c6.r > c6.g * 1.3 and c6.g > c6.b:
					n6 += 1
		orange2 = n6
	_check(orange2 < 10, "P6 退场后像素干净(橙=%d)" % orange2)
	print("RESULT ", "PASS (E48b 6/6 含像素验收)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
