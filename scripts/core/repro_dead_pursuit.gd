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
	print("案1 阵亡帧=", dead_frame, " 死后玩家ATTACK帧=", attacks_after_death, " 令未清=", p.attack_target == d)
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
	print("案2 阵亡帧=", dead2, " AI死后ATTACK帧=", ai_after, " ai_target未清=", a.ai_target == t)
	quit()
