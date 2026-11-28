extends SceneTree
# E36-W1数值底座闸: 管线合成/曲线单调/Lv1基线不变/经验升级
var UR := preload("res://scripts/core/unit_runtime.gd")
func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 80:
		await physics_frame
		await process_frame
	var fails := 0
	# T1 Lv1基线: 攻乘区=1.0(伤害与v230逐位一致的前提)
	var m1: float = sc.player.stat_mult("attack", 1.0)
	if absf(m1 - 1.0) > 0.0001:
		print("FAIL W1-T1 Lv1攻乘区=", m1)
		fails += 1
	else:
		print("OK W1-T1 Lv1攻乘区=1.0(基线不变)")
	# T2 管线合成: 升级后攻乘区=曲线值; 装备乘区叠加
	sc.player.level = 3
	sc.player._sync_level_mods()  # E37: 直接改level测试时须手动同步修改器(正式路径走add_exp/_recalc_stats)
	var m3: float = sc.player.stat_mult("attack", 1.0)
	sc.player.set_equip_mods({"attack": 2.0})
	var me: float = sc.player.stat_mult("attack", 1.0)
	# E37标准语义: 同属性多源=聚合(1+Σ), 非旧版连乘——2.0装备(+100%)×1.1等级(+10%)=2.1(GAS/MC业界口径)
	if absf(m3 - 1.1) > 0.001 or absf(me - 2.1) > 0.001:
		print("FAIL W1-T2 曲线=", m3, " 带装备=", me)
		fails += 1
	else:
		print("OK W1-T2 管线合成(Lv3=1.1 聚合装备2.0=2.1)")
	sc.player.set_equip_mods({})
	sc.player.level = 1
	# T3 经验升级: add_exp跨阈值→level+1且leveled信号发过
	var got := [0]
	sc.player.leveled.connect(func(_u, nl): got[0] = nl)
	sc.player.exp = 2
	sc.player.add_exp(1)  # 到3=Lv2阈值
	if got[0] != 2 or sc.player.level != 2:
		print("FAIL W1-T3 升级=", sc.player.level, " 信号=", got[0])
		fails += 1
	else:
		print("OK W1-T3 经验阈值升级+信号(Lv2)")
	# T4 升级补足hp: max 100→105, 当前血+5不满血回
	var hp_before: float = sc.player.hp
	var mx_before: float = sc.player.hp_max
	sc.player.level = 3
	sc.player._recalc_stats()
	if absf(sc.player.hp_max - mx_before * (1.1 / 1.05)) > 0.01 or absf(sc.player.hp - (hp_before + sc.player.hp_max - mx_before)) > 0.01:
		print("FAIL W1-T4 max=", sc.player.hp_max, " hp=", sc.player.hp)
		fails += 1
	else:
		print("OK W1-T4 升级补足(增量补血非回满)")
	# 复位
	sc.player.level = 1
	sc.player._recalc_stats()
	# T5 击杀归属: 玩家打死山贼→经验入账
	var foe = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "shanzei":
			foe = u
			break
	if foe != null:
		foe.last_attacker = sc.player
		foe.hp = 1.0
		var exp_before: int = sc.player.exp
		foe.take_hit(50.0, 0.0)
		for i in 3:
			await physics_frame
		if sc.player.exp <= exp_before:
			print("FAIL W1-T5 击杀未入账 exp=", sc.player.exp)
			fails += 1
		else:
			print("OK W1-T5 击杀归属→经验入账")
	# T6 成长UI可见性(主人11-27拍板: 可见可感知=系统的一部分)
	if sc.exp_label == null or not String(sc.exp_label.text).contains("经验"):
		print("FAIL W1-T6 常驻经验条缺失/文案错: ", sc.exp_label.text if sc.exp_label != null else "null")
		fails += 1
	else:
		print("OK W1-T6 常驻Lv/经验条在位: ", sc.exp_label.text)
	sc.player.level = 1
	sc.player.exp = 0
	sc.player.add_exp(3)
	if not sc.levelup_label.visible or not String(sc.levelup_label.text).contains("升级"):
		print("FAIL W1-T7 升级弹窗未出现")
		fails += 1
	else:
		print("OK W1-T7 升级弹窗: ", sc.levelup_label.text)
	var pk := InputEventKey.new()
	pk.pressed = true
	pk.physical_keycode = KEY_P
	sc._unhandled_input(pk)
	if sc.char_panel == null or not sc.char_panel.visible or not String(sc.panel_labels[1].text).contains("Lv"):
		print("FAIL W1-T8 P面板未开/内容缺")
		fails += 1
	else:
		print("OK W1-T8 P面板已开: ", sc.panel_labels[1].text, " / ", sc.panel_labels[4].text)
	sc._unhandled_input(pk)
	if sc.char_panel.visible:
		print("FAIL W1-T9 面板不可关")
		fails += 1
	else:
		print("OK W1-T9 面板可关(P键toggle)")
	if fails == 0:
		print("RESULT PASS (E36-W1数值底座+成长UI 9/9)")
	else:
		print("RESULT FAIL ", fails)
	quit(1 if fails > 0 else 0)
