extends SceneTree
# 同步冒烟：不经引擎帧循环，直接驱动 step()，确定性验证走路逻辑
func _init():
	var PU = preload("res://scripts/core/player_unit.gd")
	var p = PU.new()
	var fail := 0
	var f = p.snap8(Vector2(0.2, 0.98))
	var ok8 := false
	for c in [Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1),Vector2(0.7071,0.7071),Vector2(0.7071,-0.7071),Vector2(-0.7071,0.7071),Vector2(-0.7071,-0.7071)]:
		if f.distance_to(c) < 0.02:
			ok8 = true
	if not ok8:
		print("FAIL snap8 ", f)
		fail += 1
	p.move_to(Vector3(2.5, 0, 0))
	if p.state != p.MOVE:
		print("FAIL 下达目标后应为MOVE")
		fail += 1
	var guard := 0
	while p.state == p.MOVE and guard < 600:
		p.step(1.0 / 60.0, false)
		guard += 1
	if p.state != p.IDLE:
		print("FAIL 未到达 state=", p.state, " pos=", p.position)
		fail += 1
	elif p.position.distance_to(Vector3(2.5, 0, 0)) > 0.5:
		print("FAIL 偏离目标 pos=", p.position)
		fail += 1
	elif guard > 120:
		print("FAIL 到达太慢(帧数=", guard, ")")
		fail += 1
	if p.facing.distance_to(Vector2(1, 0)) > 0.01:
		print("FAIL 朝向应吸附到+x, 实际=", p.facing)
		fail += 1
	print("SMOKE_WALK ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
