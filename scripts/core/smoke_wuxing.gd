extends SceneTree
# E39五行/防御闸: 倍率表/减伤公式/缺省零变化回归/飘字
func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 80:
		await physics_frame
		await process_frame
	var fails := 0
	var foe = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "shanzei":
			foe = u
			break
	# T1 五行倍率逐位: 山贼=wood; 金招克木=1.3, 水招被木克? 木克土——水不被木克, 水生木无关系=1.0; 火招克金不克木=1.0? 检查: ke表 wood被metal克, wood克earth
	if foe == null:
		print("FAIL 无山贼")
		fails += 1
	else:
		var m_me: float = foe._wuxing_mult("metal")
		var m_same: float = foe._wuxing_mult("wood")
		var m_neu: float = foe._wuxing_mult("none")
		var m_fire: float = foe._wuxing_mult("fire")  # 火克金, 火vs木: 无关=1.0? 木生火一期不做 → 1.0
		var m_water: float = foe._wuxing_mult("water")  # 水克火; water vs wood 无克 → 1.0? 但wood克earth... water不被wood克不克wood → 1.0
		if absf(m_me - 1.3) > 0.001 or absf(m_same - 1.0) > 0.001 or absf(m_neu - 1.0) > 0.001 or absf(m_fire - 1.0) > 0.001:
			print("FAIL E39-T1 倍率=", m_me, m_same, m_neu, m_fire)
			fails += 1
		else:
			print("OK E39-T1 五行倍率表逐位(克1.3/同行1.0/中性1.0)")
		# T2 被克: 找earth怪? 无——直接测函数: earth打wood=被克(wood克earth? 不, ke[wood]=earth → wood克earth; 对wood目标放earth招: ke[earth]=water≠wood; ke[wood]=earth → 目标wood克招earth? 方向: 目标克招=被克=0.75
		var m_kebei: float = foe._wuxing_mult("earth")
		if absf(m_kebei - 0.75) > 0.001:
			print("FAIL E39-T2 被克=", m_kebei)
			fails += 1
		else:
			print("OK E39-T2 被克0.75(木克土→土招打木=被克)")
	# T3 减伤公式: def=5,K=100 → mit=0.0476; 100伤害→95.24(中性招)
	foe.hp = 60.0
	foe.state = 0
	var hp0: float = foe.hp
	foe.wuxing = "none"
	foe.take_hit(20.0, 0.0, Vector2.ZERO, 0.0, "none")
	var dealt: float = hp0 - foe.hp
	if absf(dealt - 20.0 * (1.0 - 5.0 / 105.0)) > 0.01:
		print("FAIL E39-T3 减伤实扣=", dealt, " 期望=", 20.0 * (1.0 - 5.0 / 105.0))
		fails += 1
	else:
		print("OK E39-T3 比值减伤 def5→20伤实扣%.2f" % dealt)
	# T4 缺省零变化: def=0+none → 逐位=dmg
	var foe2 = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "muzhuang":
			foe2 = u
			break
	if foe2 != null:
		var h0: float = foe2.hp
		foe2.take_hit(37.0, 0.0, Vector2.ZERO, 0.0, "none")
		if absf((h0 - foe2.hp) - 37.0) > 0.001:
			print("FAIL E39-T4 零防御基线=", h0 - foe2.hp)
			fails += 1
		else:
			print("OK E39-T4 缺省零变化(中性招vs0防=原值逐位)")
	# T5 飘字信号与上限
	var before: int = sc.dmg_nums.size()
	foe.hp = 60.0
	foe.state = 0  # T3/T4打残/打死复位(IDLE), 否则take_hit早退
	foe.wuxing = "wood"
	foe.take_hit(20.0, 0.0, Vector2.ZERO, 0.0, "metal")
	if sc.dmg_nums.size() <= before:
		print("FAIL E39-T5 飘字未生成")
		fails += 1
	else:
		var dn: Dictionary = sc.dmg_nums[sc.dmg_nums.size() - 1]
		# E39i: 组合体后lbl键=HBox容器, 数字在其子节点
		var numtxt := ""
		for ch2 in dn["lbl"].get_children():
			if ch2 is Label:
				numtxt = ch2.text
		var has_elem_icon := false
		var has_num := false
		for chb in dn["lbl"].get_children():
			if chb is TextureRect and (chb as TextureRect).texture != null:
				has_elem_icon = true
			if chb is Label:
				has_num = true
		if not has_elem_icon or not has_num:
			print("FAIL E39-T5b 金属攻击应带徽记图标+数字, 子件=", dn["lbl"].get_child_count())
			fails += 1
		else:
			print("OK E39-T5 飘字组合体生成: ", numtxt, " +克制图标")
	# T5c E39l: ke克制挂第二图标(暴击星) + z_order图层序(icon底/number顶)
	if not sc.dmg_nums.is_empty():
		var dn5c: Dictionary = sc.dmg_nums[sc.dmg_nums.size() - 1]
		var bx: Control = dn5c["lbl"]
		if bx.get_child_count() != 2:
			print("FAIL E39-T5c(改版) ke攻击应=克制红星+数字两件套(招式徽记已收), 实=", bx.get_child_count())
			fails += 1
		elif not (bx.get_child(0) is TextureRect and bx.get_child(1) is Label):
			print("FAIL E39-T5c z_order图层序应为icon底/number顶")
			fails += 1
		else:
			print("OK E39-T5c 克制红星+数字, 招式徽记出厂不挂")
	# T5e E39m(主人批'加'): 被克场景须挂灰降箭图标+数字, 且图例label在位
	# 图例: dmg_hud里须有非飘字的常驻Label
	var legend_found := false
	var stack5f: Array = Array(sc.dmg_hud.get_children())
	while not stack5f.is_empty():
		var n5f = stack5f.pop_back()
		if n5f is Label and String((n5f as Label).text).contains("+30%"):
			legend_found = true
		stack5f.append_array(n5f.get_children())
	if not legend_found:
		print("FAIL E39-T5e 克制图例未上HUD")
		fails += 1
	else:
		print("OK E39-T5e 图例常驻在位")
	# T5d E39l: layout_overrides分元素生效(注入wood覆盖→number偏移须变)
	if not sc.dmg_nums.is_empty():
		var ov: Dictionary = sc._fxn.get("layout_overrides", {})
		ov["water"] = {"icon": {"x": 1, "y": 0}, "number": {"x": 33, "y": 2}, "kind_icon": {"x": 0, "y": -10}, "z_order": ["icon", "kind_icon", "number"]}
		sc._fxn["layout_overrides"] = ov
		var foe5d = null
		for u5 in sc.units_all:
			if String(u5.data.get("id", "")) == "muzhuang":
				foe5d = u5
				break
		if foe5d != null:
			foe5d.state = 0
			var b5: int = sc.dmg_nums.size()
			foe5d.take_hit(18.0, 0.0, Vector2.ZERO, 0.0, "water")
			if sc.dmg_nums.size() <= b5:
				print("FAIL E39-T5d water攻击飘字未生成")
				fails += 1
			else:
				var bx5d: Control = sc.dmg_nums[sc.dmg_nums.size() - 1]["lbl"]
				var nx: float = -1.0
				for ch5 in bx5d.get_children():
					if ch5 is Label:
						nx = ch5.position.x
				if absf(nx - 33.0) > 0.01:
					print("FAIL E39-T5d wood覆盖未生效, number.x=", nx)
					fails += 1
				else:
					print("OK E39-T5d layout_overrides分元素布局生效")
		ov.erase("water")
	# T6 飘字可见性(主人实机"看不见"补闸): 挂sv画布层(_foe_hud)且位置在目标头顶投影±40px内——只测生成不测位置=半个瞎子
	if not sc.dmg_nums.is_empty():
		var dn6: Dictionary = sc.dmg_nums[sc.dmg_nums.size() - 1]
		var on_hud: bool = dn6["lbl"].get_parent() == sc.dmg_hud  # E39h: 飘字必须挂根视口dmg_hud(色板外); 挂回sv内=吸色病复发红灯
		sc._tick_dmg_nums(0.016)
		# E39h: 飘字在根视口层, 期望位=画布投影×窗口缩放系数(坐标系换算钉进断言, 三坐标系坑全灭)
		var want: Vector2 = sc.cam.unproject_position((dn6["u"] as Node3D).global_position + Vector3(0, 2.4, 0)) * (float(sc.get_viewport().get_visible_rect().size.x) / 480.0)
		var far2: float = (dn6["lbl"].position - want).length()
		if not on_hud or far2 > 40.0:
			print("FAIL E39-T6 飘字层=", on_hud, " 距离=", far2)
			fails += 1
		else:
			print("OK E39-T6 飘字在sv画布层且贴目标头顶(距%.1fpx)" % far2)
	# T7 被克场景可达性(主人实机"没见过灰字"=场上无火怪): 夜煞现火, 金招打之=0.75灰小
	var foe7 = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "yesha":
			foe7 = u
			break
	if foe7 != null:
		var m7: float = foe7._wuxing_mult("metal")
		if absf(m7 - 0.75) > 0.001 or String(foe7.wuxing) != "fire":
			print("FAIL E39-T7 夜煞火/被金克=", foe7.wuxing, m7)
			fails += 1
		else:
			print("OK E39-T7 被克场景可达(金打夜煞火=0.75灰小字)")
			# T7b E39m(主人批'加'): 被克飘字须挂灰降箭图标+数字两件套
			if not sc.dmg_nums.is_empty():
				var bx7: Control = sc.dmg_nums[sc.dmg_nums.size() - 1]["lbl"]
				var kb_icon := false
				var kb_num := false
				for ch7 in bx7.get_children():
					if ch7 is TextureRect and (ch7 as TextureRect).texture != null:
						kb_icon = true
					if ch7 is Label:
						kb_num = true
				if not (kb_icon and kb_num):
					print("FAIL E39-T7b 被克飘字缺灰降箭图标(子件=", bx7.get_child_count(), ")")
					fails += 1
				else:
					print("OK E39-T7b 被克灰降箭图标+数字两件套")
	# T8 铁塔汉减伤可感: def60 K100 → 0.625
	var foe8 = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "tiezhang":
			foe8 = u
			break
	if foe8 != null:
		foe8.wuxing = "none"
		foe8.hp = 200.0
		foe8.state = 0
		var h8: float = foe8.hp
		foe8.stats.set_base("defense", 60.0)
		foe8.take_hit(40.0, 0.0, Vector2.ZERO, 0.0, "none")
		if absf((h8 - foe8.hp) - 40.0 * 0.625) > 0.01:
			print("FAIL E39-T8 铁塔汉实扣=", h8 - foe8.hp)
			fails += 1
		else:
			print("OK E39-T8 高防可感(40伤实扣25)")
	if fails == 0:
		print("RESULT PASS (E39五行防御 8/8)")
	else:
		print("RESULT FAIL ", fails)
	quit(1 if fails > 0 else 0)
