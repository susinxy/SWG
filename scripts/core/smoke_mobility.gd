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
	u.take_hit(1.0, 1.0, Vector2(1, 0), 10.0)
	if u.state != u.KNOCKDOWN:
		print("FAIL 裸身应被击落 ", u.state)
		fail += 1
	# 6) QTE型: 被截开窗, respond续飞到落地
	for i in 50:
		u.step(1.0 / 60.0, false)
	u.cooldowns.clear()
	u.inner = u.inner_max
	u.position = Vector3.ZERO
	u.start_mobility("shenling", Vector3(0, 0, -3))
	var g3 := 0
	while u.state == u.MOBILITY and g3 < 15:
		u.step(1.0 / 60.0, false)
		g3 += 1
	u.take_hit(0.5, 1.0, Vector2(1, 0), 5.0)
	if u.state != u.MOBILITY:
		print("FAIL QTE型不应直接击落 ", u.state)
		fail += 1
	u.respond()
	var g4 := 0
	while u.state == u.MOBILITY and g4 < 150:
		u.step(1.0 / 60.0, false)
		g4 += 1
	if u.state != u.IDLE:
		print("FAIL respond成功后应落地 ", u.state)
		fail += 1
	# 7) QTE超时/未了结落地→击落
	u.cooldowns.clear()
	u.inner = u.inner_max
	u.position = Vector3.ZERO
	u.start_mobility("shenling", Vector3(3, 0, 0))
	var g5 := 0
	while u.state == u.MOBILITY and g5 < 15:
		u.step(1.0 / 60.0, false)
		g5 += 1
	u.take_hit(0.5, 1.0, Vector2(1, 0), 5.0)
	var g6 := 0
	while u.state == u.MOBILITY and g6 < 60:
		u.step(1.0 / 60.0, false)
		g6 += 1
	if u.state != u.KNOCKDOWN:
		print("FAIL QTE超时应击落 ", u.state)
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
	print("SMOKE_MOBILITY ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
