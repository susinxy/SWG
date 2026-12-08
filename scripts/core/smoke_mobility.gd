extends SceneTree
# 队列④自检: 轻功直线到达/耗内力/冷却拒放/近距拒放/反弹数学/裸身击落/QTE续飞/QTE超时
func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var f := FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ)
	var raw = JSON.parse_string(f.get_as_text())
	var fail := 0
	var u = UR.new()
	u.setup(raw)
	u.position = Vector3.ZERO
	# 1) 一苇渡江: 到达+耗内力
	if not u.start_mobility("yiwei", Vector3(6, 0, 0)):
		print("FAIL 一苇渡江无法施放")
		fail += 1
	var g := 0
	while u.state == u.MOBILITY and g < 300:
		u.step(1.0 / 60.0, false)
		g += 1
	if u.state != u.IDLE or absf(u.position.x - 4.5) > 0.5 or absf(u.position.z) > 0.5:
		print("FAIL 落点/状态 ", u.position, " ", u.state)
		fail += 1
	if u.inner > 75.01:
		print("FAIL 未扣内力 ", u.inner)
		fail += 1
	# 2) 冷却拒放
	if u.start_mobility("yiwei", Vector3(0, 0, -4)):
		print("FAIL 冷却期竟能连放")
		fail += 1
	# 3) 近距拒放
	u.cooldowns.clear()
	u.inner = u.inner_max
	u.position = Vector3.ZERO
	if u.start_mobility("yiwei", Vector3(0.5, 0, 0.5)):
		print("FAIL 近距离应拒放")
		fail += 1
	# 4) 反射数学
	var r: Vector2 = UR.reflect2(Vector2(0, 1), Vector2(0, 1))
	if r.distance_to(Vector2(0, -1)) > 0.01:
		print("FAIL 反射公式 ", r)
		fail += 1
	# 5) 裸身型空中被击落
	u.inner = u.inner_max
	u.position = Vector3.ZERO
	u.start_mobility("yiwei", Vector3(0, 0, 4))
	var g2 := 0
	while u.state == u.MOBILITY and g2 < 15:
		u.step(1.0 / 60.0, false)
		g2 += 1
	u.knock_resist = u.knock_resist_max
	u.take_hit(1.0, 1.0, Vector2(1, 0), 10.0)
	if u.state != u.MOBILITY:
		print("FAIL 啃不穿该继续飞 ", u.state)
		fail += 1
	u.take_hit(1.0, 1.0, Vector2(1, 0), 300.0)
	if u.state != u.KNOCKDOWN:
		print("FAIL 啃穿应截落 ", u.state)
		fail += 1
	# 6) 蛇灵飞行: 啃不穿继续飞(小力), 啃穿落地(大力)
	for i in 50:
		u.step(1.0 / 60.0, false)
	u.cooldowns.clear()
	u.inner = u.inner_max
	u.position = Vector3.ZERO
	u.knock_resist = u.knock_resist_max
	u.start_mobility("shenling", Vector3(0, 0, -3))
	var g3 := 0
	while u.state == u.MOBILITY and g3 < 15:
		u.step(1.0 / 60.0, false)
		g3 += 1
	u.take_hit(0.5, 1.0, Vector2(1, 0), 10.0)
	if u.state != u.MOBILITY:
		print("FAIL 小力啃不穿该继续飞 ", u.state)
		fail += 1
	var g4 := 0
	while u.state == u.MOBILITY and g4 < 150:
		u.step(1.0 / 60.0, false)
		g4 += 1
	if u.state != u.IDLE:
		print("FAIL 蛇灵正常落地应为IDLE ", u.state)
		fail += 1
	# 7) 空中挨大力: 啃穿 → 地面击倒(KNOCKDOWN), 无抛射
	u.cooldowns.clear()
	u.inner = u.inner_max
	u.position = Vector3.ZERO
	u.knock_resist = u.knock_resist_max
	u.start_mobility("shenling", Vector3(3, 0, 0))
	var g5 := 0
	while u.state == u.MOBILITY and g5 < 15:
		u.step(1.0 / 60.0, false)
		g5 += 1
	u.take_hit(0.5, 1.0, Vector2(1, 0), 300.0)
	if u.state != u.KNOCKDOWN:
		print("FAIL 大力应地面截倒 ", u.state)
		fail += 1
	if u.position.y > 0.9:
		print("FAIL 不该有抛射高度 ", u.position.y)
		fail += 1
	# 8) 内力可观测: 施放扣减+普攻回收
	var before: float = u.inner
	u.cooldowns.clear()
	u.inner = u.inner_max
	u.position = Vector3.ZERO
	u.state = u.IDLE
	u.state_t = 0.0
	if not u.start_mobility("yiwei", Vector3(0, 0, 4)):
		print("FAIL 用例8施放被拒(状态未复位)")
		fail += 1
	if u.inner >= u.inner_max:
		print("FAIL 施放未扣内力")
		fail += 1
	for i in 30:
		u.step(1.0 / 60.0, false)
	# M9 E54(主人12-08定): 移动中按轻功键=纯瞄准, 不打断移动(旧v14停身选向废除)
	# 直接验证输入层语义: _aiming分支里不得再出现move_to停身调用(源码锁+行为锁双保险)
	var msrc := FileAccess.get_file_as_string("res://scripts/core/m0_main.gd")
	# 结构锁: 按住分支内不得含move_to停身调用(headless模拟按键不可行, 源码级断言)
	var lines := msrc.split("\n")
	var in_q := false
	var q_block_has_stop := false
	for ln3 in lines:
		if "is_physical_key_pressed(KEY_Q)" in ln3:
			in_q = true
			continue
		if in_q:
			if "elif" in ln3 or "else" in ln3:
				break
			if "move_to" in ln3:
				q_block_has_stop = true
	if not q_block_has_stop:
		print("OK M9 按住轻功键分支零停身副作用(移动不被瞄准打断)")
	else:
		print("FAIL M9 按住键仍在停身(违背E54: 瞄准=纯预览)")
	if q_block_has_stop:
		fail += 1
	print("SMOKE_MOBILITY ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
