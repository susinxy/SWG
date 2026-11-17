extends SceneTree
# E11连招冒烟门(11-17主人批准蓝图): 自动推进/落空断链/一次CD/走A断链/AI同路/破韧断轻击不断
var fail := 0
func _ck(cond: bool, name: String) -> void:
	if cond:
		print("OK ", name)
	else:
		print("FAIL ", name)
		fail += 1

func _mk(UR, path):
	var u = UR.new()
	u.setup(JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text()))
	return u

func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	# 断言1: 一次发起自动跑完3段(零额外输入), 每段命中回内
	var p = _mk(UR, "res://data/units/zhujiao.json")
	var t = _mk(UR, "res://data/units/muzhuang_heavy.json")
	t.position = Vector3(0, 0, -1.0)
	p.order_attack(t, "script")
	p.inner = 40.0
	var hits := [0]
	p.hit_landed.connect(func(_u, _d): hits[0] += 1)
	for i in 240:
		p.step(1.0/60.0, false)
		t.step(1.0/60.0, false)
		if p.state == p.IDLE and i > 30:
			break
	_ck(hits[0] >= 3, "断言1a 自动推进: 3段全打中(命中=%d)" % hits[0])
	_ck(p.inner > 40.0, "断言1b 每段回内(内力40→%s)" % str(p.inner))
	_ck(p.chain_idx >= 2, "断言1c 段计数到3(chain_idx=%d)" % p.chain_idx)
	# 断言2: 落空断链
	var p2 = _mk(UR, "res://data/units/zhujiao.json")
	var t2 = _mk(UR, "res://data/units/muzhuang_heavy.json")
	t2.position = Vector3(0, 0, -9.0)  # 够不着
	p2.facing = Vector2(0, -1)
	p2.start_attack("jian_qushou")
	_ck(float(p2.cooldowns.get("jian_qushou", 0.0)) > 0.0, "断言3 链起手计CD一次")
	var hits2 := [0]
	p2.hit_landed.connect(func(_u, _d): hits2[0] += 1)
	for i in 120:
		p2.step(1.0/60.0, false)
	_ck(hits2[0] == 0 and p2.state == p2.IDLE, "断言2 段1落空→断链只打1段")
	# 断言3: 整链一次CD(冷却在段1起手计, 链中不重复扣)
	# 断言4: 走A断链(挥可取消)
	var p4 = _mk(UR, "res://data/units/zhujiao.json")
	var t4 = _mk(UR, "res://data/units/muzhuang_heavy.json")
	t4.position = Vector3(0, 0, -1.0)
	p4.order_attack(t4, "script")
	for i in 12:
		p4.step(1.0/60.0, false)  # 段1起手+命中
	p4.order_attack(null, "script")
	var ok4 = p4.move_to(Vector3(3, 0, 0), "script")
	_ck(ok4 and p4.state == p4.MOVE and not p4.chain_active, "断言4 走A断链(挥类可取消)")
	# 断言5: AI同路(山贼2段链自动跑)
	var a5 = _mk(UR, "res://data/units/shanzei.json")
	var t5 = _mk(UR, "res://data/units/zhujiao.json")
	t5.position = Vector3(0, 0, -1.0)
	a5.position = Vector3(0, 0, -1.3)
	a5.is_ai = true
	a5.ai_target = t5
	var hits5 := [0]
	a5.hit_landed.connect(func(_u, _d): hits5[0] += 1)
	for i in 240:
		a5.step(1.0/60.0, false)
		t5.step(1.0/60.0, false)
	_ck(hits5[0] >= 2, "断言5 AI山贼2段链自动跑(命中=%d)" % hits5[0])
	# 断言6: 破韧断链/轻受击不断链
	var p6 = _mk(UR, "res://data/units/zhujiao.json")
	var t6 = _mk(UR, "res://data/units/muzhuang_heavy.json")
	t6.position = Vector3(0, 0, -1.0)
	p6.order_attack(t6, "script")
	for i in 12:
		p6.step(1.0/60.0, false)
	p6.take_hit(1.0, 2.0, Vector2(0, 1), 0.0)  # 轻受击(不夺权)
	for i in 6:
		p6.step(1.0/60.0, false)
	_ck(p6.chain_active, "断言6a 轻受击不断链(连招照打)")
	p6.take_hit(1.0, 999.0, Vector2(0, 1), 0.0)  # 破韧
	_ck(not p6.chain_active and p6.state == p6.STAGGER, "断言6b 破韧断链")
	print("SMOKE_COMBO fails=", fail)
	print("RESULT ", "PASS" if fail == 0 else "FAIL")
	quit(0 if fail == 0 else 1)
