extends SceneTree
# 状态系统自检: S1刷新 S2乘法 S3共用(敌人同规则) 出血自动挂载 不可驱散
func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var f := FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ)
	var raw = JSON.parse_string(f.get_as_text())
	var fail := 0
	var u = UR.new()
	u.setup(raw)
	var hp0: float = u.hp
	u.apply_status("bleed", 10.0, 1.2, true, {})
	for i in 75:
		u.step(1.0 / 60.0, false)
	if hp0 - u.hp < 9.0:
		print("FAIL 出血掉血不足 ", hp0 - u.hp)
		fail += 1
	var u2 = UR.new()
	u2.setup(raw)
	u2.apply_status("m1", 0.0, 5.0, false, {"damage_taken": 1.5})
	u2.apply_status("m2", 0.0, 5.0, false, {"damage_taken": 2.0})
	var m: float = u2.stat_mult("damage_taken", 1.0)
	if absf(m - 3.0) > 0.01:
		print("FAIL 乘法合成不对 ", m)
		fail += 1
	var h0: float = u2.hp
	u2.take_hit(4.0, 0.0)
	if not (h0 - u2.hp >= 11.5):
		print("FAIL 受击倍率未生效 ", h0 - u2.hp)
		fail += 1
	var u3 = UR.new()
	u3.setup(raw)
	u3.take_hit(0.0, 25.0)
	u3.take_hit(0.0, 25.0)
	if u3.state != u3.STAGGER:
		print("FAIL 未破韧 ", u3.state)
		fail += 1
	if not u3.has_status("bleed"):
		print("FAIL 破韧未自动挂出血")
		fail += 1
	u3.purge_status("bleed")
	if not u3.has_status("bleed"):
		print("FAIL 出血应不可驱散")
		fail += 1
	var hb: float = u3.hp
	for i in 90:
		u3.step(1.0 / 60.0, false)
	if hb - u3.hp < 3.5:
		print("FAIL 破韧出血未滴血 ", hb - u3.hp)
		fail += 1
	print("SMOKE_STATUS ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
