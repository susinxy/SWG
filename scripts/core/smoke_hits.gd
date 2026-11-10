extends SceneTree
func _init():
	var HS = preload("res://scripts/core/hit_solver.gd")
	var fail := 0
	var s = HS.new()
	var from := Vector3.ZERO
	var face := Vector3(0, 0, -1)
	# 正面1米 应中
	if not s.point_in_arc(from, face, 1.4, 120.0, Vector3(0, 0, -1.0)):
		print("FAIL 正面应中"); fail += 1
	# 背后 不应中
	if s.point_in_arc(from, face, 1.4, 120.0, Vector3(0, 0, 1.0)):
		print("FAIL 背后不应中"); fail += 1
	# 超射程 不应中
	if s.point_in_arc(from, face, 1.4, 120.0, Vector3(0, 0, -3.0)):
		print("FAIL 超距不应中"); fail += 1
	# 侧45度在120°扇形内 应中；侧80度 不应中
	if not s.point_in_arc(from, face, 1.4, 120.0, Vector3(0.9, 0, -0.9)):
		print("FAIL 侧45应在扇内"); fail += 1
	if s.point_in_arc(from, face, 1.4, 120.0, Vector3(1.37, 0, -0.24)):
		print("FAIL 侧80应在扇外"); fail += 1
	# 一刀一目标：同目标第二次不中；新一刀重置可再中
	var t1 := Vector3(0, 0, -1.0)
	s.begin_swing()
	if not s.try_hit(7, from, face, 1.4, 120.0, t1):
		print("FAIL 首击应中"); fail += 1
	if s.try_hit(7, from, face, 1.4, 120.0, t1):
		print("FAIL 同刀不应重算"); fail += 1
	s.begin_swing()
	if not s.try_hit(7, from, face, 1.4, 120.0, t1):
		print("FAIL 新刀应可再中"); fail += 1
	print("SMOKE_HITS ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
