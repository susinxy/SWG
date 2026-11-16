extends SceneTree
# 敌人AI冒烟门(11-16夜煞/铁塔汉哑火案焊的死闸): 自由模式模拟12秒, 每敌必须真出手
func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var UD = preload("res://scripts/core/unit_data.gd")
	var fail := 0
	var player = UR.new()
	var pf := FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ)
	player.setup(JSON.parse_string(pf.get_as_text()))
	player.position = Vector3.ZERO
	var foes := {}
	for f in ["shanzei", "tiezhang", "yesha"]:
		var fa := FileAccess.open("res://data/units/%s.json" % f, FileAccess.READ)
		var u = UR.new()
		u.setup(JSON.parse_string(fa.get_as_text()))
		u.position = Vector3(randf() * 2.0 - 1.0, 0, -4.0)
		u.is_ai = true
		u.ai_target = player
		foes[f] = u
	var seen := {}
	for i in 720:
		player.step(1.0 / 60.0, false)
		for f in foes:
			var u = foes[f]
			u.step(1.0 / 60.0, false)
			if u.state == u.ATTACK:
				seen[f] = true
	for f in ["shanzei", "tiezhang", "yesha"]:
		if not seen.has(f):
			print("FAIL ", f, " 12秒内从未出手(AI哑火)")
			fail += 1
	if player.hp >= 100.0:
		print("FAIL 玩家零掉血(命中链未通) hp=", player.hp)
		fail += 1
	print("FOE_AI_SMOKE 出手敌=", seen.keys(), " 玩家hp=", player.hp)
	print("RESULT ", "PASS" if fail == 0 else "FAIL")
	quit(0 if fail == 0 else 1)
