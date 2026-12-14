extends SceneTree
# E59装备mesh通道闸: 换武器换形+卸下还原(实体信号驱动, 与vfx同钩)
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _find_eq(sc) -> MeshInstance3D:
	var att = sc.player.weapon_anchor
	for ch in att.get_children():
		if ch is MeshInstance3D and String(ch.name) == "EQUIP_MESH" and is_instance_valid(ch):
			return ch
	return null

func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	var em = sc.equip_mgr
	# M1 穿火刀→红刃占形+默认剑隐藏
	em.collect("lihuo_dao")
	await process_frame
	var eq := _find_eq(sc)
	_check(eq != null, "M1 穿火刀→占形mesh挂上")
	_check(eq != null and eq.mesh.material.albedo_color.r > 0.9 and eq.mesh.material.albedo_color.g < 0.5, "M2 占形=火刀红色系")
	# M2b E59.2: 占形必须在手边(主人真机案: 抄静姿校正变换飞离1.4m)——距离断言
	var hand_pos: Vector3 = sc.player.weapon_anchor.global_position
	var dist2 := hand_pos.distance_to(eq.global_position)
	_check(dist2 < 0.9, "M2b 占形在手边(距手%.2fm, 阈值0.9)" % dist2)
	# M3 卸下→还原
	em._unequip_slot("weapon")
	await process_frame
	_check(_find_eq(sc) == null, "M3 卸下→占形清除")
	var def_vis := false
	for ch in sc.player.weapon_anchor.get_children():
		if ch is MeshInstance3D and String(ch.name) != "EQUIP_MESH" and ch.visible:
			def_vis = true
	_check(def_vis, "M4 卸下→默认剑还原显示")
	# M5 表完整性: 全部武器mesh槽非空(宪法2: 字段有主)
	var miss := 0
	var wf := DirAccess.open("res://data/equipment/weapons")
	for wfn in wf.get_files():
		if not String(wfn).ends_with(".json"):
			continue
		var wd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/equipment/weapons/" + String(wfn)))
		if not wd.has("mesh"):
			miss += 1
	_check(miss == 0, "M5 武器mesh槽全覆盖(缺%d)" % miss)
	print("RESULT ", "PASS (E59 5/5)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
