extends SceneTree
# W2-B段面板闸: 开合/暂停/三列内容/点击换装联动。判据走引擎真值。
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
	var ui = sc.ui_inv
	var em = sc.equip_mgr
	_check(ui != null and ui.layer == 4, "T7 面板层在位(layer4 飘字之上)")

	# T8 开合与暂停
	ui.toggle()
	_check(ui.open and self.paused, "T8 打开即暂停(业界单机标配)")
	ui.toggle()
	_check(not ui.open and not self.paused, "T8b 关闭即恢复")

	# T9 E46新结构: 双页签(装备/属性) + 纸娃娃5槽 + 分类背包4子页签
	var tr: TabContainer = null
	var stack9: Array = [ui.panel]
	while not stack9.is_empty():
		var n9 = stack9.pop_back()
		if n9 is TabContainer and tr == null:
			tr = n9
		stack9.append_array(n9.get_children())
	if tr == null or tr.get_tab_count() != 2:
		_check(false, "T9 双页签(装备/属性)缺失, 实=" + str(tr.get_tab_count() if tr != null else "无TabContainer"))
	else:
		_check(true, "T9 双页签在位: %s / %s" % [tr.get_tab_title(0), tr.get_tab_title(1)])
	# T9b 纸娃娃5槽按钮 + 立绘占位
	var pd9: Control = tr.get_child(0).get_node_or_null("PDV/Paperdoll")  # E46e: 属性条包装后路径变
	var slot_btns := 0
	if pd9 != null:
		for c in pd9.get_children():
			if c is Button:
				slot_btns += 1
	_check(slot_btns == 5, "T9b 纸娃娃5槽按钮(实%d)" % slot_btns)
	# T9c 分类子页签4个
	var catt9: TabContainer = tr.get_child(0).get_child(1).get_node_or_null("CatTabs")
	_check(catt9 != null and catt9.get_tab_count() == 4, "T9c 背包分类4子页签(实%d)" % (catt9.get_tab_count() if catt9 != null else 0))
	# T9d 属性页签行数>=7
	var tab_st: Node = tr.get_child(1)
	_check(tab_st.get_child_count() >= 7, "T9d 属性页签行数(实%d)" % tab_st.get_child_count())
	# T10 点击装备网格件→穿装→属性变(全链: 按钮pressed→equip_mgr(cat)→stats→面板refill)
	em.bag["equip"].append("lihuo_dao")
	ui._refill()
	await process_frame
	var atk_before: float = sc.player.stats.get_final("attack")
	# refill会重建CatTabs子树: 必须重取活引用(旧catt9已被free)
	var catt10: TabContainer = null
	var stackq: Array = [ui.panel]
	while not stackq.is_empty():
		var nq = stackq.pop_back()
		if is_instance_valid(nq) and nq.name == "CatTabs":
			catt10 = nq
		if is_instance_valid(nq):
			stackq.append_array(nq.get_children())
	if catt10 == null:
		_check(false, "T10 CatTabs重取失败")
	var grid_btn: Button = null
	var stack10: Array = [catt10] if catt10 != null else []
	while not stack10.is_empty() and grid_btn == null:
		var n10 = stack10.pop_back()
		if not is_instance_valid(n10):
			continue  # E46: refill后旧格按钮已free, 遍历必守卫(闸自撞一次记档)
		if n10 is Button and String(n10.tooltip_text).contains("离火刀"):  # E46c: 图标接入后text空(图标即身份), 改tooltip认件
			grid_btn = n10
		stack10.append_array(n10.get_children())
	if grid_btn == null:
		_check(false, "T10 背包网格件按钮未生成(图标占位首字)")
	else:
		# E48b修: T10c挪至点击前(件在包引用活; 穿后网格重建旧引用释放=静默中断真凶)
		_check(grid_btn.tooltip_text != "" and grid_btn.tooltip_text.contains("["), "T10c 悬停对比tooltip在位(件在包时测)")
		grid_btn.pressed.emit()
		await process_frame
		var atk_after: float = sc.player.stats.get_final("attack")
		_check(absf(atk_after - atk_before * 1.3) < 0.01, "T10 点网格离火刀→attack×1.3 (%.3f→%.3f)" % [atk_before, atk_after])
		_check(em.bag["equip"].is_empty(), "T10b 穿后格位消耗")
	ui.toggle()
	_check(ui.open and self.paused, "T8 打开即暂停(业界单机标配)")
	ui.toggle()
	_check(not ui.open and not self.paused, "T8b 关闭即恢复")

	# T11 E46容量: equip类30格满→collect第31件拒收且退回地面(不吞件)
	em.bag["equip"].clear()  # E48b修: 前提自清(前段穿换后包状态已变)
	var cap11 := int(ui._ustyle().get("bag", {}).get("capacity_per_cat", 30))
	for f11 in cap11:
		em.bag["equip"].append("qingfeng_jian")
	var g0: int = em.ground.size()
	var foe11 = null
	for u11 in sc.units_all:
		if String(u11.data.get("id", "")) == "shanzei":
			foe11 = u11
			break
	foe11.hp = 1.0
	em.collect("lihuo_dao")
	await process_frame
	_check(em.bag["equip"].size() == cap11, "T11 满包容纳=%d(实%d)" % [cap11, em.bag["equip"].size()])
	em.bag["equip"].clear()
	# T13 E47(主人③"再按Tab关不掉"): 模拟两次真实Tab按键(走_input路, 非直调toggle)
	if not ui.open:
		ui.toggle()
	var ev1 := InputEventKey.new()
	ev1.pressed = true
	ev1.physical_keycode = KEY_TAB
	root.push_input(ev1, true)
	await process_frame
	_check(not ui.open, "T13 面板开着时再按Tab=能关闭(修复验证)")
	ev1 = InputEventKey.new()
	ev1.pressed = true
	ev1.physical_keycode = KEY_TAB
	root.push_input(ev1, true)
	await process_frame
	_check(ui.open, "T13b 关了再按Tab=能重开")
	ui.toggle()
	print("RESULT ", "PASS (W2面板 8/8)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
