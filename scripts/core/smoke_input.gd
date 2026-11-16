extends SceneTree
# 输入/指令层回归门(11-16 v11 新建): 来源执法/意图解析/锁定规则/QTE接线/判定锚点形状
var fail := 0
func _check(cond: bool, name: String) -> void:
	if cond:
		print("OK ", name)
	else:
		print("FAIL ", name)
		fail += 1

func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var pj: Dictionary = JSON.parse_string(FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ).get_as_text())
	var sj: Dictionary = JSON.parse_string(FileAccess.open("res://data/units/shanzei.json", FileAccess.READ).get_as_text())
	# T1 来源执法(雷①)
	var dummy_u = UR.new(); dummy_u.setup(JSON.parse_string(FileAccess.open("res://data/units/muzhuang.json", FileAccess.READ).get_as_text()))
	_check(not dummy_u.move_to(Vector3(1,0,0), "human"), "T1a 木桩拒收human指令")
	_check(not dummy_u.order_attack(dummy_u, "script"), "T1b 木桩拒收script指令")
	var ai_u = UR.new(); ai_u.setup(sj)
	_check(not ai_u.move_to(Vector3(1,0,0), "human"), "T1c AI单位拒收human指令")
	_check(ai_u.move_to(Vector3(1,0,0), "script"), "T1d AI单位接受script指令")
	_check(ai_u.move_to(Vector3(2,0,0), "ai"), "T1e AI单位接受ai指令")
	# T3 锁定/可断(雷④)
	var u = UR.new(); u.setup(pj)
	u.order_attack(ai_u, "script")
	_check(u.start_attack("jian_pi"), "T3a 重击可施放")
	for i in 6:
		u.step(1.0/60.0, false)
	_check(not u.move_to(Vector3(5,0,0), "script"), "T3b 重击锁定: 移动令被拒")
	_check(u.state == u.ATTACK, "T3c 重击仍在 ATTACK")
	u.state = u.IDLE; u.cooldowns.clear(); u.inner = 100
	u.start_attack("jian_qushou")
	for i in 3:
		u.step(1.0/60.0, false)
	_check(u.move_to(Vector3(5,0,0), "script"), "T3d 轻攻可断: 移动令生效")
	_check(u.state == u.MOVE, "T3e 轻攻断后转 MOVE")
	# T4 QTE接线(雷③)
	u.state = u.MOBILITY; u.mob_qte_t = 0.5
	u.respond("script")
	_check(u.mob_qte_t <= 0.0, "T4a respond清除QTE窗")
	var src := FileAccess.open("res://scripts/core/m0_main.gd", FileAccess.READ).get_as_text()
	_check(src.contains("KEY_SPACE") and src.contains("respond(\"human\")"), "T4b 空格已接respond(源码消费)")
	# T5 武器锚点(雷②)
	var att = UR.new(); att.setup(pj)
	var tgt = UR.new(); tgt.setup(sj); tgt.position = Vector3(0, 0, -1.3)
	att.facing = Vector2(0, -1)
	att.order_attack(tgt, "script")
	var anchor := Node3D.new()
	att.weapon_anchor = anchor
	anchor.position = Vector3(0, 0, 2.5)  # 剑在身后
	_check(att.start_attack("jian_qushou"), "T5a 身后剑可施放")
	for i in 10:
		att.step(1.0/60.0, false)
	_check(tgt.hp >= 60.0, "T5b 剑在身后砍不到(anchor=weapon实读)")
	att.cooldowns.clear(); att.inner = 100; att.swing_hit_ids.clear()
	anchor.position = Vector3(0, 0, -0.8)  # 剑在前
	att.order_attack(tgt, "script")
	_check(att.start_attack("jian_qushou"), "T5c 身前剑可施放")
	for i in 10:
		att.step(1.0/60.0, false)
	_check(tgt.hp < 60.0, "T5d 剑到身前砍到了")
	# T6 矩形判定(刺≠扫)
	var att2 = UR.new(); att2.setup(pj)
	var tgt2 = UR.new(); tgt2.setup(sj); tgt2.position = Vector3(0.8, 0, -1.0)  # 侧前0.8m
	att2.facing = Vector2(0, -1)
	att2.order_attack(tgt2, "script")
	_check(att2.start_attack("jian_ci"), "T6a 刺可施放")
	for i in 10:
		att2.step(1.0/60.0, false)
	_check(tgt2.hp >= 60.0, "T6b 刺是窄框: 侧前0.8m不该中(rect实读)")
	att2.cooldowns.clear(); att2.inner = 100; att2.swing_hit_ids.clear()
	tgt2.position = Vector3(0, 0, -1.5)
	att2.order_attack(tgt2, "script")
	att2.start_attack("jian_ci")
	for i in 10:
		att2.step(1.0/60.0, false)
	_check(tgt2.hp < 60.0, "T6c 刺正面1.5m命中")
	# T7 坐标映射回归(v15案: 窗口像素直喂子视口相机=点击错位): 禁一切未换算的 project_ray 调用
	var src2 := FileAccess.open("res://scripts/core/m0_main.gd", FileAccess.READ).get_as_text() + FileAccess.open("res://scripts/core/input_router.gd", FileAccess.READ).get_as_text()
	for bad in ["project_ray_origin(ev.position)", "project_ray_origin(_mouse_pos)", "project_ray_origin(get_viewport"]:
		_check(not src2.contains(bad), "T7 无裸窗口坐标: " + bad)
	print("INPUT_SMOKE fails=", fail)
	print("RESULT ", "PASS" if fail == 0 else "FAIL")
	quit(0 if fail == 0 else 1)
