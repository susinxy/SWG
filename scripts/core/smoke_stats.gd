extends SceneTree
# E37属性引擎闸(对齐业界标准语义: MC三运算/GAS聚合与生命周期)
func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 80:
		await physics_frame
		await process_frame
	var fails := 0
	var st = sc.player.stats
	# T1 运算顺序与聚合: (base+add)×(1+Σmb)×(1+Σmt)
	st.add_modifier("test", "attack", "add", 0.05)
	st.add_modifier("test", "attack", "mult_base", 0.10)
	st.add_modifier("t2", "attack", "mult_base", 0.05)  # 同op不同源=Σ聚合
	st.add_modifier("test", "attack", "mult_total", 0.20)
	var f: float = st.get_final("attack")
	var want := (1.0 + 0.05) * (1.0 + 0.10 + 0.05) * (1.0 + 0.20)
	if absf(f - want) > 0.0001:
		print("FAIL E37-T1 聚合=", f, " 期望=", want)
		fails += 1
	else:
		print("OK E37-T1 运算顺序/聚合(MC/GAS标准)=", f)
	st.remove_modifiers_by_src("test")
	st.remove_modifiers_by_src("t2")
	# T2 override: 最高order生效
	st.add_modifier("ov1", "speed", "override", 2.0)
	st.add_modifier("ov2", "speed", "override", 3.0)
	if absf(st.get_final("speed") - 3.0) > 0.0001:
		print("FAIL E37-T2 override=", st.get_final("speed"))
		fails += 1
	else:
		print("OK E37-T2 override后到生效")
	st.remove_modifiers_by_src("ov1")
	st.remove_modifiers_by_src("ov2")
	# T3 计时到期自动撤
	st.add_modifier("timed", "attack", "mult_total", 0.5, 0.2)
	var before: float = st.get_final("attack")
	st.tick(0.25)
	var after: float = st.get_final("attack")
	if absf(before - 1.5) > 0.001 or absf(after - 1.0) > 0.0001:
		print("FAIL E37-T3 到期=", before, "->", after)
		fails += 1
	else:
		print("OK E37-T3 计时修改器到期自动撤")
	# T4 状态=修改器镜像: 上虚弱→attack降, 净化→回
	sc.player.apply_status("testweak", 0.0, 5.0, false, {"attack": 0.8})
	var w: float = sc.player.stat_mult("attack", 1.0)
	sc.player.purge_status("testweak")
	var w2: float = sc.player.stat_mult("attack", 1.0)
	if absf(w - 0.8) > 0.001 or absf(w2 - 1.0) > 0.0001:
		print("FAIL E37-T4 状态镜像=", w, w2)
		fails += 1
	else:
		print("OK E37-T4 状态上/解=修改器增/撤(生命周期归一)")
	# T5 升级/降级: 修改器替换, 数值可回退
	sc.player.level = 3
	sc.player._recalc_stats()
	var lv3: float = sc.player.stat_mult("attack", 1.0)
	sc.player.level = 1
	sc.player._recalc_stats()
	var lv1: float = sc.player.stat_mult("attack", 1.0)
	if absf(lv3 - 1.1) > 0.001 or absf(lv1 - 1.0) > 0.0001:
		print("FAIL E37-T5 等级=", lv3, lv1)
		fails += 1
	else:
		print("OK E37-T5 等级升降=修改器替换可回退")
	# T6 装备入口: set_equip_mods
	sc.player.set_equip_mods({"attack": 1.2})
	var eq: float = sc.player.stat_mult("attack", 1.0)
	sc.player.set_equip_mods({})
	var eq0: float = sc.player.stat_mult("attack", 1.0)
	if absf(eq - 1.2) > 0.001 or absf(eq0 - 1.0) > 0.0001:
		print("FAIL E37-T6 装备=", eq, eq0)
		fails += 1
	else:
		print("OK E37-T6 装备=修改器提供者(穿脱即换)")
	# T7 无孤儿: 所有修改器src在白名单
	var bad := 0
	for m in st.mods:
		var src := String(m["src"])
		if not (src == "level" or src == "equip" or src.begins_with("status:") or src == "test"):
			bad += 1
	if bad > 0:
		print("FAIL E37-T7 孤儿修改器=", bad)
		fails += 1
	else:
		print("OK E37-T7 修改器全有主")
	# T8 breakdown可解释
	var bd: String = st.breakdown("attack")
	if not bd.contains("="):
		print("FAIL E37-T8 breakdown=", bd)
		fails += 1
	else:
		print("OK E37-T8 可解释: ", bd)
	# T9 群怪规模基准(主人11-28定标: 同屏50-80单位)
	var engines := []
	for u in 80:
		var st2 = preload("res://scripts/core/stat_engine.gd").new()
		st2.load_registry()
		st2._resolve_bases(sc.player.data)
		for k in 5:
			st2.add_modifier("status:s" + str(k), "attack", "mult_total", 0.05, 999.0)
			st2.add_modifier("status:t" + str(k), "damage_taken", "mult_base", 0.03, 999.0)
		engines.append(st2)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		for st3 in engines:
			st3.tick(0.016)
	var t1 := Time.get_ticks_usec()
	var per_frame: float = float(t1 - t0) / 200.0
	if per_frame > 80.0:
		print("FAIL E37-T9 群怪tick=", per_frame, "us/帧 (超预算80)")
		fails += 1
	else:
		print("OK E37-T9 群怪基准: 80单位tick=", "%.1f" % per_frame, "us/帧")
	if fails == 0:
		print("RESULT PASS (E37属性引擎 9/9)")
	else:
		print("RESULT FAIL ", fails)
	quit(1 if fails > 0 else 0)
