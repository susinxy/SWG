extends SceneTree
# 冒烟：MoveRunner 相位时间线 + 命中盒开关事件 + 取消白名单(E2-Q2) 验证
func _init():
	var MR = preload("res://scripts/core/move_runner.gd")
	var move = {"id": "jian_ci", "frames": {"startup": 6, "active": 2, "recovery": 10}, "cancels_into": ["yiwei"]}
	var fail := 0
	var r = MR.new()
	var opens: Array = []
	var closes: Array = []
	r.hitbox_open.connect(func(id): opens.append(id))
	r.hitbox_close.connect(func(id): closes.append(id))
	r.start(move)
	var seen: Array = []
	for i in 100:
		r.advance(1.0 / 60.0)
		if seen.is_empty() or seen[-1] != r.phase:
			seen.append(r.phase)
	if seen != ["startup", "active", "recovery", "done"]:
		print("FAIL 相位序列 ", seen)
		fail += 1
	if opens.size() != 1 or closes.size() != 1:
		print("FAIL 盒事件 ", opens.size(), closes.size())
		fail += 1
	var r2 = MR.new()
	r2.start(move)
	for i in 6:
		r2.advance(1.0 / 60.0)
	if r2.phase != "active" or r2.can_cancel_into("yiwei"):
		print("FAIL active期不该可取消, phase=", r2.phase)
		fail += 1
	for i in 2:
		r2.advance(1.0 / 60.0)
	if r2.phase != "recovery" or not r2.can_cancel_into("yiwei"):
		print("FAIL recovery期白名单应可取消, phase=", r2.phase)
		fail += 1
	if r2.can_cancel_into("jian_pi"):
		print("FAIL 白名单外不应可取消")
		fail += 1
	print("SMOKE_MOVES ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
