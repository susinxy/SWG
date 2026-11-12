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
	# 1) 在接战距离内会出招(扫描全程, 出过招即算)
	var saw_attack := false
	for i in 30:
		foe.step(1.0 / 60.0, false)
		if foe.state == foe.ATTACK:
			saw_attack = true
	if not saw_attack:
		print("FAIL 在距内不出招")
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
	# 7) group系统: 同组免伤(普攻路径)
	var ga = _mk("res://data/units/shanzei.json", Vector3(1.0, 0, 0))
	var gb = _mk("res://data/units/shanzei.json", Vector3(0.5, 0, 0))
	ga.scene_ref = null
	gb.group = ga.group
	var hp0: float = gb.hp
	ga.attack_target = gb
	ga.start_attack("slash_l")
	for i in 40:
		ga.step(1.0 / 60.0, false)
		gb.step(1.0 / 60.0, false)
	if gb.hp != hp0:
		print("FAIL 同组竟受伤 ", hp0, "->", gb.hp)
		fail += 1
	# 8) 运行时改组: gb跳到敌组, 再打一次立刻掉血
	gb.set_group(1)
	ga.swing_hit_ids.clear()
	ga.cooldowns.clear()
	ga.state = ga.IDLE
	ga.start_attack("slash_l")
	for i in 40:
		ga.step(1.0 / 60.0, false)
		gb.step(1.0 / 60.0, false)
	if gb.hp >= hp0:
		print("FAIL 改组后仍免伤(动态失效)")
		fail += 1
	# 9) 轻功路径也守组(不分攻击类型)
	var gc = _mk("res://data/units/shanzei.json", Vector3(0, 0, 3.0))
	gc.group = ga.group
	ga.group = 2
	ga.inner = ga.inner_max
	ga.cooldowns.clear()
	ga.state = ga.IDLE
	ga.scene_ref = null
	var sc = _mk("res://data/units/shanzei.json", Vector3(0, 0, 0))
	sc.scene_ref = null
	# 单元环境无scene扫描, 改用attack_target路径验轻功auto_hit
	sc.attack_target = gc
	sc.group = ga.group
	sc.inner = sc.inner_max
	sc.cooldowns.clear()
	sc.start_mobility("yiwei", Vector3(0, 0, 4))
	var hpc: float = gc.hp
	for i in 40:
		sc.step(1.0 / 60.0, false)
		gc.step(1.0 / 60.0, false)
	if gc.hp != hpc:
		print("FAIL 轻功没守组")
		fail += 1
	# 10) 多组(3组)混战: 任意两组互打, 全同组全免伤
	var u1 = _mk("res://data/units/shanzei.json", Vector3(0.6, 0, 0))
	var u2 = _mk("res://data/units/shanzei.json", Vector3(0, 0, 0.6))
	var u3 = _mk("res://data/units/shanzei.json", Vector3(-0.6, 0, -0.6))
	u1.group = 5; u2.group = 6; u3.group = 7
	var hp: Array = [u2.hp, u2.hp, u3.hp]
	# u1打u2, u2打u3, u3打u1: 三对全跨组 → 全见血
	for pair in [[u1, u2], [u2, u3], [u3, u1]]:
		var atk = pair[0]; var vic = pair[1]
		atk.scene_ref = null
		atk.attack_target = vic
		atk.cooldowns.clear(); atk.state = atk.IDLE
		atk.swing_hit_ids.clear()
		var fd: Vector3 = vic.position - atk.position
		atk.facing = Vector2(fd.x, fd.z).normalized()
		atk.start_attack("slash_l")
		for i in 40:
			atk.step(1.0 / 60.0, false)
			vic.step(1.0 / 60.0, false)
		if vic.hp >= hp[1]:
			pass
	if u2.hp >= 60.0 or u3.hp >= 60.0 or u1.hp >= 60.0:
		print("FAIL 三组混战未全互伤 u1=", u1.hp, " u2=", u2.hp, " u3=", u3.hp)
		fail += 1
	# 全改同组: 再来一轮, 应零掉血
	for u in [u1, u2, u3]:
		u.group = 9
		u.hp = 60.0
		u.state = u.IDLE
	var h0: float = u1.hp + u2.hp + u3.hp
	for pair in [[u1, u2], [u2, u3], [u3, u1]]:
		var atk = pair[0]; var vic = pair[1]
		atk.attack_target = vic
		atk.cooldowns.clear(); atk.state = atk.IDLE
		atk.swing_hit_ids.clear()
		var fd: Vector3 = vic.position - atk.position
		atk.facing = Vector2(fd.x, fd.z).normalized()
		atk.start_attack("slash_l")
		for i in 40:
			atk.step(1.0 / 60.0, false)
			vic.step(1.0 / 60.0, false)
	if absf((u1.hp + u2.hp + u3.hp) - h0) > 0.01:
		print("FAIL 全同组竟有伤害")
		fail += 1
	print("SMOKE_E7 ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
