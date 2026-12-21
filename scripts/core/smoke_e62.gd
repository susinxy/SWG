extends SceneTree
var fails := 0
func _sample(sc, nd, want_green: bool) -> int:
	var svimg: Image = sc.sv.get_texture().get_image()
	var spv: Vector2 = sc.cam.unproject_position(nd.global_position)
	var n := 0
	for dy in range(-12, 13, 1):
		for dx in range(-12, 13, 1):
			var c := svimg.get_pixel(clampi(int(spv.x)+dx, 0, svimg.get_width()-1), clampi(int(spv.y)+dy, 0, svimg.get_height()-1))
			if want_green:
				if c.g > 0.55 and c.g > c.r * 1.4 and c.g > c.b * 1.2:
					n += 1
			else:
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
	var kkey := "装备槽:weapon|" + str(sc.player.get_instance_id())
	# X1 假路径: 报错+灰盒兜底不崩
	for act in Pres.pipeline_db["on_equip_applied"]:
		act["params"]["scene_path"] = "res://art/fx/not_exist.tscn"
	sc.equip_mgr.collect("lihuo_dao")
	await process_frame
	var nd = Pres.bound_nodes.get(kkey, null)
	if nd == null: fails += 1
	print(("OK " if nd != null else "FAIL ") + "X1 假路径→灰盒兜底+大声报错(不静默不崩)")
	if nd != null:
		sc.equip_mgr._unequip_slot("weapon")
		await process_frame
	# X2 真场景: 绿叶tscn上位
	for act in Pres.pipeline_db["on_equip_applied"]:
		act["params"]["scene_path"] = "res://art/fx/test_leaf_fx.tscn"
	sc.equip_mgr.collect("lihuo_dao")
	await process_frame
	var nd2 = Pres.bound_nodes.get(kkey, null)
	var iface := SceneSlot.find_iface(nd2, "anchor") if nd2 != null else null
	var x2ok: bool = nd2 != null and nd2.name == "LeafFx" and iface != null
	if not x2ok: fails += 1
	print(("OK " if x2ok else "FAIL ") + "X2 美术tscn上位(实例名LeafFx+命名接口anchor可寻址)")
	await RenderingServer.frame_post_draw
	var g := _sample(sc, nd2, true)
	if g <= 0: fails += 1
	print(("OK " if g > 0 else "FAIL ") + "X2b 绿叶真上屏(像素=%d/625)" % g)
	sc.sv.get_texture().get_image().save_png("/tmp/e62_leaf.png")
	# X3 清空路径: 回灰盒橙球
	sc.equip_mgr._unequip_slot("weapon")
	await process_frame
	for act in Pres.pipeline_db["on_equip_applied"]:
		act["params"]["scene_path"] = ""
	sc.equip_mgr.collect("lihuo_dao")
	await process_frame
	var nd3 = Pres.bound_nodes.get(kkey, null)
	await RenderingServer.frame_post_draw
	var o := _sample(sc, nd3, false)
	if o <= 0: fails += 1
	print(("OK " if o > 0 else "FAIL ") + "X3 清路径回灰盒橙球(双向=%d/625)" % o)
	print("RESULT ", "PASS (E62场景槽 4/4)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
