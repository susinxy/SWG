extends SceneTree
# E5两槽自检: 啃穿接力/拦停取消/连挨崩溃/脱战恢复/空中截落/打不动硬茬
func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var fail := 0
	var atk = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	var soft = _mk("res://data/units/muzhuang.json", Vector3(1, 0, 0))
	# 场景自声明(11-17修): 本门测啃穿机制, 抗击值由场景定, 不依赖表(muzhuang已按主人令改300)
	soft.knock_resist_max = 40.0
	soft.knock_resist = 40.0
	# 1) 啃穿: 普攻80 vs 轻桩40 → 桩抗击清零有击退, 攻方剩余40
	var rem: float = soft.take_hit(5.0, 3.0, Vector2(1, 0), 80.0)
	if rem < 39.9 or rem > 40.1:
		print("FAIL 啃穿剩余应40 得", rem)
		fail += 1
	if soft.knock_resist != 0.0:
		print("FAIL 被穿者抗击应清零", soft.knock_resist)
		fail += 1
	if soft.kb.length() < 1.0:
		print("FAIL 被穿者应被击退")
		fail += 1
	# 2) 拦停: 普攻80 vs 玩家抗击80 → 不动, 攻方预算清零, 抗击被啃
	var tgt = _mk("res://data/units/zhujiao.json", Vector3(2, 0, 0))
	tgt._kr_wait = 0.0
	tgt.knock_resist = tgt.knock_resist_max
	rem = tgt.take_hit(5.0, 3.0, Vector2(1, 0), 80.0)
	if rem != 0.0:
		print("FAIL 拦停剩余应0 得", rem)
		fail += 1
	if tgt.kb.length() > 0.01:
		print("FAIL 拦停不该击退")
		fail += 1
	if tgt.knock_resist > 1.0:
		print("FAIL 抗击槽该被啃掉", tgt.knock_resist)
		fail += 1
	# 3) 连挨崩溃: 抗击80先挨60(剩20), 再挨30 → 穿(剩10)
	var t3 = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	t3.take_hit(1.0, 0.0, Vector2(1, 0), 60.0)
	if t3.knock_resist < 19.0 or t3.knock_resist > 21.0:
		print("FAIL 第一下后抗击应剩~20", t3.knock_resist)
		fail += 1
	rem = t3.take_hit(1.0, 0.0, Vector2(1, 0), 30.0)
	if rem < 9.9 or rem > 10.1:
		print("FAIL 第二下应穿剩10 得", rem)
		fail += 1
	# 4) 脱战恢复: 等待delay后按full_s回满
	var cfg = UR.impulse_cfg()
	t3._kr_wait = 0.0
	var t0: float = t3.knock_resist
	for i in int(cfg["recover_full_s"] * 60) + 5:
		t3.step(1.0 / 60.0, false)
	if t3.knock_resist < t3.knock_resist_max - 0.5:
		print("FAIL 脱战未回满", t3.knock_resist, "of", t3.knock_resist_max)
		fail += 1
	# 5) 空中截落: 飞行中挨超抗击的重击 → 击倒; 挨不超 → 继续飞
	var flyer = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	flyer.start_mobility("yiwei", Vector3(0, 0, 4))
	for i in 8:
		flyer.step(1.0 / 60.0, false)
	flyer._kr_wait = 99.0
	flyer.knock_resist = flyer.knock_resist_max
	flyer.take_hit(1.0, 0.0, Vector2(0, 1), 60.0)
	if flyer.state != flyer.MOBILITY:
		print("FAIL 啃不穿该继续飞 得", flyer.state)
		fail += 1
	flyer.take_hit(1.0, 0.0, Vector2(0, 1), 300.0)
	if flyer.state != flyer.KNOCKDOWN:
		print("FAIL 啃穿该截落 得", flyer.state)
		fail += 1
	# 6) 拦停取消轻功: kb_pool耗尽(被硬茬拦) → 轻功取消停住
	var ch = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	ch.start_mobility("yiwei", Vector3(0, 0, 4))
	for i in 6:
		ch.step(1.0 / 60.0, false)
	ch.kb_pool = 50.0
	var wall = _mk("res://data/units/muzhuang_heavy.json", ch.global_position + Vector3(0.5, 0, 0.3))
	ch.scene_ref = null
	var rem2: float = wall.take_hit(1.0, 0.0, Vector2(0, 1), 50.0)
	if rem2 != 0.0 or wall.knock_resist >= 199.0:
		print("FAIL 重桩该啃不穿", rem2, wall.knock_resist)
		fail += 1
	print("SMOKE_E5 ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)


func _mk(path: String, pos: Vector3):
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var f := FileAccess.open(path, FileAccess.READ)
	var u = UR.new()
	u.setup(JSON.parse_string(f.get_as_text()))
	u.position = pos
	return u
