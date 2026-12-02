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

	# T9 三列内容对账: 5槽按钮+背包行数+属性6行
	ui.toggle()
	await process_frame
	var panel = ui.panel
	var ce = panel.find_child("COL_EQUIP", true, false)
	var cb = panel.find_child("COL_BAG", true, false)
	var cs = panel.find_child("COL_STATS", true, false)
	var slot_btns := 0
	for c in ce.get_children():
		if c is Button:
			slot_btns += 1
	_check(slot_btns == 5, "T9 装备槽按钮=5 (实%d)" % slot_btns)
	_check(cs.get_child_count() >= 7, "T9b 属性列≥6行+五行行 (实%d)" % cs.get_child_count())

	# T10 点击背包件→穿装→属性列数字跟着变(全链: 按钮pressed→equip_mgr→stats→面板refill)
	em.bag.append("lihuo_dao")
	ui._refill()
	await process_frame
	var atk_before: float = sc.player.stats.get_final("attack")
	var bag_btn = null
	for c in cb.get_children():
		if c is Button and String(c.text).contains("离火刀"):
			bag_btn = c
			break
	if bag_btn == null:
		_check(false, "T10 背包按钮未生成")
	else:
		bag_btn.pressed.emit()
		await process_frame
		var atk_after: float = sc.player.stats.get_final("attack")
		_check(absf(atk_after - atk_before * 1.3) < 0.01, "T10 点击背包离火刀→attack×1.3 (%.3f→%.3f)" % [atk_before, atk_after])
		_check(em.bag.is_empty(), "T10b 穿后背包位消耗")
	ui.toggle()
	print("RESULT ", "PASS (W2面板 8/8)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
