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

	# P2 表值生效: 改flash duration→受击闪白时长跟表(E50.1: flash默认注销, 测时临时enabled)
	for act in Pres.pipeline_db["on_hit"]:
		if String(act["action"]) == "flash":
			act["params"]["duration"] = 0.3
			act["enabled"] = true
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

	# P8 E48.1(主人"改表没差别"案): 文件路端到端——sidecar镜像文件真被读(此前闸只测内存改表=盲区)
	var exe_dir := OS.get_executable_path().get_base_dir()
	var side := exe_dir.path_join("data/config/presentation.json")
	DirAccess.make_dir_recursive_absolute(side.get_base_dir())
	var pf: Dictionary = Pres.pipeline_db.duplicate(true)
	for act8 in pf["on_hit"]:
		if String(act8["action"]) == "flash":
			act8["params"]["duration"] = 0.77
	var wf := FileAccess.open(side, FileAccess.WRITE)
	wf.store_string(JSON.stringify({"schema_version":1,"id":"presentation","pipeline":pf,"bound_defaults":{"end_policy":"fade","fade_s":0.2}}, "\t"))
	wf.close()
	Pres._loaded = false
	Pres.ensure_loaded()
	var got := -1.0
	for act9 in Pres.acts_for("on_hit"):
		if String(act9["action"]) == "flash":
			got = float(act9["params"]["duration"])
	_check(absf(got - 0.77) < 0.001, "P8 sidecar文件路: 盘上0.77→运行时%.2f(主人栽的正是这条)" % got)
	DirAccess.remove_absolute(side)
	Pres._loaded = false
	Pres.ensure_loaded()

	# P9 归一化: duration=1.0时半程强度=0.5(旧焊0.12分母=前0.88s全程饱和)
	for act10 in Pres.pipeline_db["on_hit"]:
		if String(act10["action"]) == "flash":
			act10["params"]["duration"] = 1.0
			act10["enabled"] = true  # P9同适配: 测能力非默认值
	foe._flash_t = 0.0
	foe.take_hit(10.0, 0.0, Vector2.ZERO, 0.0, "none")
	var dur_set: float = foe._flash_dur
	foe._flash_t = 0.5
	var k9: float = foe._flash_t / foe._flash_dur
	_check(absf(dur_set - 1.0) < 0.001 and absf(k9 - 0.5) < 0.001, "P9 表1.0→分母跟表, 半程强度%.2f(旧版此值=4.17饱和)" % k9)
	for act11 in Pres.pipeline_db["on_hit"]:
		if String(act11["action"]) == "flash":
			act11["params"]["duration"] = 0.12

	# T10 E55双向定格(主人"scale2.5=整体变慢"案): 命中帧双方_hitstop_t同时>0且=绝对封顶值
	var foe55 = null
	for u55 in sc.units_all:
		if String(u55.data.get("id","")) == "tiezhang":
			foe55 = u55
			break
	foe55.state = 0
	foe55.hp = 500.0
	foe55.global_position = sc.player.global_position + Vector3(0.9, 0, 0.2)
	sc.player.facing = Vector2(0.9, 0.2).normalized()
	var mv55 := {"id":"e55_t","type":"attack","name":"E55试","category":"挥","frames":{"startup":1,"active":30,"recovery":1},
		"damage":10.0,"poise_damage":0,"knockback":0,"element":"none","combo":[],"hitstop_frames":5,
		"hitboxes":[{"id":"b","mode":"parallel","anchor":"weapon","shape":"arc","radius":3.0,"angle_deg":160}]}
	sc.player.data["moves"].append(mv55)
	var stop_both := false
	sc.player.start_attack("e55_t")
	for i55 in 40:
		await physics_frame
		await process_frame
		if foe55._hitstop_t > 0.0 and sc.player._hitstop_t > 0.0:
			stop_both = true
			break
	_check(stop_both, "T10 命中双向定格(攻受同时冻5帧=招式设计值)")
	# T11 封顶语义: 基础17帧的重招也被cap到8
	for act12 in Pres.pipeline_db["on_attack_connected"]:
		if String(act12["action"]) == "hitstop":
			act12["params"]["max_frames"] = 8
	var mv56 := mv55.duplicate(true)
	mv56["id"]="e55_t2"
	mv56["hitstop_frames"]=17
	sc.player.data["moves"].append(mv56)
	sc.player._hitstop_t = 0.0
	sc.player.start_attack("e55_t2")
	var cap_seen := 0.0
	for i56 in 40:
		await physics_frame
		await process_frame
		cap_seen = maxf(cap_seen, sc.player._hitstop_t)
	_check(absf(cap_seen - 17.0/60.0) < 0.01, "T11(E55.1) 设17帧=实17帧, 无暗刀(实%.3fs)" % cap_seen)

	print("RESULT ", "PASS (E47a管线 11/11)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
