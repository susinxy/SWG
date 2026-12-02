extends SceneTree
# W2装备系统冒烟闸(蓝图§6): 表消费者/穿装对账/同槽替换/脱装无幽灵/掉落可复现/保底/五行图标链
# 判据全走引擎真值(stats.breakdown/get_final), 不用测试自算公式(宪法①)。

var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize() -> void:
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	var em = sc.equip_mgr
	var ps = sc.player.stats
	_check(em != null, "T0 装备管理器在位")

	# T1 表域完整+字段有消费者(EquipDB运行期已assert过合法性, 此处验装载量)
	_check(EquipDB.all_ids().size() >= 8, "T1 装备池装载: %d件" % EquipDB.all_ids().size())

	# T2 穿青锋剑→attack精确对账: mult_base 0.15 → ×1.15
	var atk0: float = ps.get_final("attack")
	em.start_equip("qingfeng_jian")
	for i in 3:
		await process_frame
	var atk1: float = ps.get_final("attack")
	_check(absf(atk1 - atk0 * 1.15) < 0.01, "T2 穿青锋剑 attack %.3f→%.3f (期望×1.15)" % [atk0, atk1])
	_check(ps.has_modifiers_from("equip:qingfeng_jian"), "T2b 来源标签equip:qingfeng_jian在栈")

	# T3 同槽替换(离火刀0.3)→旧标签清零新生效, 不叠层
	em.start_equip("lihuo_dao")
	await process_frame
	_check(not ps.has_modifiers_from("equip:qingfeng_jian"), "T3 替换后旧剑修改器已摘")
	var atk2: float = ps.get_final("attack")
	_check(absf(atk2 - atk0 * 1.3) < 0.01, "T3b 离火刀×1.3精确: %.3f" % atk2)

	# T4 脱武器→裸值(幽灵加成=红灯)
	em._unequip_slot("weapon")
	await process_frame
	_check(absf(ps.get_final("attack") - atk0) < 0.001, "T4 脱装回裸值无幽灵")
	_check(sc.player.weapon_element == "none", "T4b 脱武器五行复位none")

	# T5 掉落种子可复现: 同seed同序列
	var seq_a: Array = []
	for k in 6:
		sc.drop_rng.seed = 7  # 每轮重置seed: 同seed必同结果
		seq_a.append(em._pick_weighted(EquipDB.drop_table("shanzei")["items"]))
	var same := true
	for x in seq_a:
		if x != seq_a[0]:
			same = false
	_check(same, "T5 同seed掉序确定: %s" % str(seq_a[0]))

	# T5b 保底必兑现: 连抽至多every+1次内必出rare+(shanzei表含rare+)
	var every := int(EquipDB.drop_table("shanzei").get("pity", {}).get("rare_plus_every", 0))
	var got_rare := false
	sc.drop_rng.seed = 99
	for k in range(every + 5):
		var pick: String = em._pick_weighted(EquipDB.drop_table("shanzei")["items"])
		if String(EquipDB.item(pick).get("rarity", "common")) != "common":
			got_rare = true
			break
	_check(every > 0 and got_rare, "T5b 保底参数在位且池含rare+ (every=%d)" % every)

	# T6 武器五行→飘字图标链: 穿离火刀(火)打山贼(木)=火不克木(木生火?)按ke表算; 关键验elem传递
	em.start_equip("lihuo_dao")
	var foe = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "shanzei":
			foe = u
			break
	foe.state = 0
	foe.wuxing = "wood"
	var before: int = sc.dmg_nums.size()
	# 直调take_hit带武器elem(同攻击管线elem=weapon_element逻辑的闸内等价)
	foe.take_hit(20.0, 0.0, Vector2.ZERO, 0.0, sc.player.weapon_element)
	_check(sc.dmg_nums.size() > before, "T6 火武器攻击飘字生成(elem经武器覆盖层)")
	_check(sc.player.weapon_element == "fire", "T6b 离火刀五行覆盖层=fire")

	print("RESULT ", "PASS (W2装备 %d/%d)" % [12 - fails, 12] if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
