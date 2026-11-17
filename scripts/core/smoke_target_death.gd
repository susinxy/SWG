extends SceneTree
func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var pj = JSON.parse_string(FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ).get_as_text())
	var mj = JSON.parse_string(FileAccess.open("res://data/units/muzhuang.json", FileAccess.READ).get_as_text())
	var sj = JSON.parse_string(FileAccess.open("res://data/units/shanzei.json", FileAccess.READ).get_as_text())
	# 案1: 玩家(指令攻击者) vs 木桩
	var p = UR.new()
	p.setup(pj)
	var d = UR.new()
	d.setup(mj)
	d.position = Vector3(0, 0, -1.0)
	p.order_attack(d, "script")
	var dead_frame := -1
	var attacks_after_death := 0
	for i in 900:
		p.step(1.0 / 60.0, false)
		d.step(1.0 / 60.0, false)
		if dead_frame < 0 and d.state == d.DEAD:
			dead_frame = i
		elif dead_frame >= 0 and p.state == p.ATTACK and p.attack_target == d:
			attacks_after_death += 1
	# 容差校准(11-17连招后语义): 致死一击落在段中, 当前段收招=合法承诺(≤1段≈30帧); 不变量=链必断+令必清
	var ok1: bool = dead_frame > 0 and attacks_after_death <= 30 and p.attack_target == null
	# 案2: AI攻击者 vs 主角
	var a = UR.new()
	a.setup(sj)
	a.is_ai = true
	var t = UR.new()
	t.setup(pj)
	t.position = Vector3(0, 0, -1.0)
	a.ai_target = t
	var dead2 := -1
	var ai_after := 0
	for i in 1800:
		a.step(1.0 / 60.0, false)
		t.step(1.0 / 60.0, false)
		if dead2 < 0 and t.state == t.DEAD:
			dead2 = i
		elif dead2 >= 0 and a.state == a.ATTACK:
			ai_after += 1
		# 容差=两记挥砍(承诺窗口内合法); 核心不变量=令终清
	var ok2: bool = dead2 > 0 and ai_after <= 30 and a.ai_target == null
	print("SMOKE_DEATH ", "PASS" if ok1 and ok2 else "FAIL", " 案1(令清+零新挥)=", ok1, " 案2(仅收势+令清)=", ok2, " AI余挥帧=", ai_after)
	quit(0 if ok1 and ok2 else 1)
