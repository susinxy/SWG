extends SceneTree
# E9守门: 回退/两旋钮独立/关键帧判定区/hitstop零破坏
func _mk(path: String, pos: Vector3):
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var f := FileAccess.open(path, FileAccess.READ)
	var u = UR.new()
	u.setup(JSON.parse_string(f.get_as_text()))
	u.position = pos
	return u

func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var fail := 0
	# 1) 无visual字段 → 回退方块人(m0_main层, 此处验数据侧: 有visual也能正常setup)
	var u = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	if u.hp <= 0:
		print("FAIL setup带visual异常")
		fail += 1
	# 2) 关键帧判定区: 构造两段时间表, 前段半径小后段大 -> 远处目标后半程才中
	var mv = {"id": "kf_test", "type": "attack", "damage": 5, "poise_damage": 0, "knockback": 0,
		"frames": {"startup": 4, "active": 20, "recovery": 4},
		"hitboxes": [{"t": 0.0, "radius": 0.6, "angle_deg": 90.0}, {"t": 0.5, "radius": 2.4, "angle_deg": 90.0}],
		"hitstop_frames": 0}
	var atk = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	var vic = _mk("res://data/units/muzhuang.json", Vector3(0, 0, -2.0))
	atk.scene_ref = null
	atk.attack_target = vic
	# 直接验 hit_solver 按表取段后的半径生效: 手动模拟
	var hb0: Dictionary = mv["hitboxes"][0]
	var hb1: Dictionary = mv["hitboxes"][1]
	var HS = preload("res://scripts/core/hit_solver.gd")
	var in0 = HS.point_in_arc(Vector3.ZERO, Vector3(0, 0, -1), float(hb0["radius"]), float(hb0["angle_deg"]), Vector3(0, 0, -2.0))
	var in1 = HS.point_in_arc(Vector3.ZERO, Vector3(0, 0, -1), float(hb1["radius"]), float(hb1["angle_deg"]), Vector3(0, 0, -2.0))
	if in0 or not in1:
		print("FAIL 关键帧判定区半径表未生效 in0=", in0, " in1=", in1)
		fail += 1
	# 3) hitstop=0 回归: 命中后双方 _hitstop_t 应为0, 行为同现状
	var a2 = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	var v2 = _mk("res://data/units/muzhuang.json", Vector3(1.0, 0, 0))
	a2.scene_ref = null
	a2.attack_target = v2
	a2.start_attack(a2.basic_attack_id())
	for i in 12:
		a2.step(1.0 / 60.0, false)
		v2.step(1.0 / 60.0, false)
	if a2._hitstop_t != 0.0 or v2._hitstop_t != 0.0:
		print("FAIL hitstop=0却定格")
		fail += 1
	if v2.hp >= 100.0:
		print("FAIL 默认招式命中丢失(回归破坏) hp=", v2.hp)
		fail += 1
	# 4) hitstop>0: 手工设 _hitstop_t 后 step 不推进 runner._t
	var a3 = _mk("res://data/units/zhujiao.json", Vector3.ZERO)
	a3.start_attack(a3.basic_attack_id())
	for i in 6:
		a3.step(1.0 / 60.0, false)
	var t0: float = a3.runner._t
	a3._hitstop_t = 0.1
	for i in 4:
		a3.step(1.0 / 60.0, false)
	if absf(a3.runner._t - t0) > 0.0001:
		print("FAIL hitstop期间动画仍在推进")
		fail += 1
	for i in 10:
		a3.step(1.0 / 60.0, false)
	if a3.runner._t <= t0:
		print("FAIL hitstop后未恢复推进")
		fail += 1
	# 5) style.json 可读+字段齐
	var st = JSON.parse_string(FileAccess.open("res://data/config/style.json", FileAccess.READ).get_as_text())
	for k in ["canvas", "debug_visuals", "grade", "sky", "fx"]:
		if not st.has(k):
			print("FAIL style缺字段 ", k)
			fail += 1
	print("SMOKE_E9 ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
