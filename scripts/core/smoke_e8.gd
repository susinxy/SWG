extends SceneTree
# E8 轨迹单一评估器守门: 新招式只供数据, 系统链路(预览/飞行/反弹)必须同源
func _initialize():
	var TM = load("res://scripts/core/trajectory_math.gd")
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var fail := 0
	# 1) line族: t=1 落点=全预算, 无侧移
	var line_md := {"trajectory": {"primitive": "line", "distance": 4.5}}
	var p1: Vector2 = TM.position_at(line_md, 1.0, 4.5)
	if absf(p1.x - 4.5) > 0.01 or absf(p1.y) > 0.001:
		print("FAIL line落点 ", p1)
		fail += 1
	# 2) s_curve族: 与公式数值抽查一致(推进=total*t, 侧移=amp*sin(2pi*freq*t))
	var s_md := {"trajectory": {"primitive": "s_curve", "distance": 2.2, "amp": 0.7, "freq": 1.5}}
	var p2: Vector2 = TM.position_at(s_md, 0.33, 2.2)
	if absf(p2.x - 2.2 * 0.33) > 0.001 or absf(p2.y - 0.7 * sin(PI * 2.0 * 1.5 * 0.33)) > 0.001:
		print("FAIL s_curve抽查 ", p2)
		fail += 1
	# 3) 飞行管线=评估器: 实际渡江落点 == position_at(t=1) 预测
	var f := FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ)
	var u = UR.new()
	u.setup(JSON.parse_string(f.get_as_text()))
	u.position = Vector3.ZERO
	u.start_mobility("yiwei", Vector3(6, 0, 0))
	var g := 0
	while u.state == u.MOBILITY and g < 300:
		u.step(1.0 / 60.0, false)
		g += 1
	var pred: Vector2 = TM.position_at(u.move_def("yiwei"), 1.0, u.mob_total)
	if absf(u.position.x - pred.x) > 0.05:
		print("FAIL 飞行落点", u.position.x, " != 评估器预测", pred.x)
		fail += 1
	# 4) 未知primitive: 两端一致回退line(不分叉)
	var odd := {"trajectory": {"primitive": "spiral", "distance": 3.0}}
	var po: Vector2 = TM.position_at(odd, 1.0, 3.0)
	if absf(po.x - 3.0) > 0.01 or absf(po.y) > 0.001:
		print("FAIL 未知型未回退line ", po)
		fail += 1
	print("SMOKE_E8 ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
