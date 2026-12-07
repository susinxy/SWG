extends SceneTree
# E47a表现管线闸: 词典装载/表值生效/enabled注销/bound生命周期(出生-刷新免疫-驱散退场)。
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
	Pres.ensure_loaded()
	# P1 词典与管线装载
	_check(Pres.actions_db.size() >= 5, "P1 词典动作数(实%d)" % Pres.actions_db.size())
	_check(Pres.pipeline_db.has("on_hit") and Pres.acts_for("on_hit").size() >= 2, "P1b on_hit管线在位")

	var foe = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "shanzei":
			foe = u
			break
	foe.state = 0
	foe.wuxing = "none"

	# P2 表值生效: 改flash duration→受击闪白时长跟表
	for act in Pres.pipeline_db["on_hit"]:
		if String(act["action"]) == "flash":
			act["params"]["duration"] = 0.3
	foe._flash_t = 0.0
	foe.take_hit(10.0, 0.0, Vector2.ZERO, 0.0, "none")
	_check(absf(foe._flash_t - 0.3) < 0.001, "P2 表改闪白0.3→实闪%.3f" % foe._flash_t)

	# P3 enabled=false注销: 关掉飘字动作→信号不发
	var cnt_before := 0
	foe.damage_number.connect(func(_u, _a, _k, _e): cnt_before += 1)
	for act in Pres.pipeline_db["on_hit"]:
		if String(act["action"]) == "float_number":
			act["enabled"] = false
	foe.take_hit(10.0, 0.0, Vector2.ZERO, 0.0, "none")
	_check(cnt_before == 0, "P3 飘字注销后不发(计%d)" % cnt_before)
	for act in Pres.pipeline_db["on_hit"]:
		if String(act["action"]) == "float_number":
			act["enabled"] = true
		if String(act["action"]) == "flash":
			act["params"]["duration"] = 0.12

	# P4 bound生命周期: 灼烧挂上→火苗出生; 刷新→同一实例; 驱散→消失
	foe.apply_status("灼烧", 6.0, 5.0)
	await process_frame
	var kid := "状态:" + str(foe.get_instance_id()) + "|灼烧"
	_check(Pres.bound_nodes.has(kid) and is_instance_valid(Pres.bound_nodes[kid]), "P4 灼烧挂上→火苗出生")
	var node_a = Pres.bound_nodes.get(kid, null)
	foe.apply_status("灼烧", 6.0, 5.0)  # 刷新
	await process_frame
	_check(Pres.bound_nodes.has(kid) and Pres.bound_nodes[kid] == node_a, "P4b 刷新免疫(特效不重生不重挂)")
	foe.purge_status("灼烧")
	await process_frame
	_check(not Pres.bound_nodes.has(kid), "P4c 驱散→bound退场(登记清除)")

	# P5 词典一致性: bound类动作在管线on_status_applied引用, 词典kind=bound
	var ok5 := true
	for act in Pres.acts_for("on_status_applied"):
		if String(act["action"]) == "bind_effect" and String(Pres.actions_db["bind_effect"]["kind"]) != "bound":
			ok5 = false
	_check(ok5, "P5 bind_effect词典kind=bound")

	print("RESULT ", "PASS (E47a管线 7/7)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
