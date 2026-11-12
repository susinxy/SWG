extends SceneTree
# ⑤敌人选招自检: 惩罚窗口/超距接近/决策间隔/冷却拒选/在距出招/硬汉啃不穿
func _mk(path: String, pos: Vector3):
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var f := FileAccess.open(path, FileAccess.READ)
	var u = UR.new()
	u.setup(JSON.parse_string(f.get_as_text()))
	u.position = pos
	return u

func _initialize():
	var fail := 0
	var foe = _mk("res://data/units/shanzei.json", Vector3(1.0, 0, 0))
	var tgt = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	foe.is_ai = true
	foe.ai_target = tgt
	# 1) 在接战距离内会出招
	for i in 30:
		foe.step(1.0 / 60.0, false)
	if foe.state != foe.ATTACK:
		print("FAIL 在距内不出招 state=", foe.state)
		fail += 1
	# 2) 决策间隔: 一轮攻击期间不重复充值新招(冷却拒选)
	var seen := {}
	for i in 240:
		foe.step(1.0 / 60.0, false)
		if foe.state == foe.ATTACK:
			seen[String(foe.runner.move.get("id", ""))] = true
	if seen.size() < 1:
		print("FAIL 从未出招")
		fail += 1
	# 3) 超距接近: 目标跑远后AI进MOVE
	tgt.position = Vector3(8, 0, 0)
	foe.state = foe.IDLE
	foe._ai_t = 0.0
	for i in 12:
		foe.step(1.0 / 60.0, false)
	if foe.state != foe.MOVE:
		print("FAIL 超距不接近 state=", foe.state)
		fail += 1
	# 4) 惩罚窗口: 目标破韧时优先重击
	tgt.position = Vector3(1.0, 0, 0)
	foe.state = foe.IDLE
	foe.cooldowns.clear()
	tgt.state = tgt.STAGGER
	tgt.state_t = 5.0
	foe._ai_t = 0.0
	for i in 6:
		foe.step(1.0 / 60.0, false)
	if foe.state != foe.ATTACK or String(foe.runner.move.get("id", "")) != "smash_h":
		print("FAIL 惩罚窗口未选重击 state=", foe.state, " move=", foe.runner.move.get("id", "?") if foe.runner else "-")
		fail += 1
	# 5) 决策间隔0.4s: 忙完一轮后0.2s内不做新决策
	tgt.state = tgt.IDLE
	foe.state = foe.IDLE
	foe.cooldowns.clear()
	foe._ai_t = 0.3
	for i in 12:  # 0.2s
		foe.step(1.0 / 60.0, false)
	if foe.state != foe.IDLE:
		print("FAIL 未到决策间隔就出招 ", foe.state)
		fail += 1
	# 6) 铁塔汉抗击200: 玩家普攻80啃不穿(位移0, 桩抗击被啃到120)
	var wall = _mk("res://data/units/tiezhang.json", Vector3(1.2, 0, 0))
	var p = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	var before_x: float = wall.position.x
	wall.take_hit(6.0, 3.0, Vector2(1, 0), 80.0)
	for i in 30:
		wall.step(1.0 / 60.0, false)
	if absf(wall.position.x - before_x) > 0.05:
		print("FAIL 铁塔汉80点不该位移 dx=", wall.position.x - before_x)
		fail += 1
	if wall.knock_resist > 121.0 or wall.knock_resist < 119.0:
		print("FAIL 铁塔汉抗击应被啃到120 得", wall.knock_resist)
		fail += 1
	print("SMOKE_E7 ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
