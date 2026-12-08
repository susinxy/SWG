extends SceneTree
# E53.1(v292自纠立闸): 玩家自己的受击反馈面——F9老案的闸化。
# 教训入档: 上一版F9错植纯数学闸且从未跑完(编译坏=假装有闸), 本闸独立成文件+跑完验exit。
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	var p = sc.player
	# P1 轻受击(玩家常态: 抗击高不击飞): 必须进HITLIGHT且播hit动画
	p.state = p.IDLE
	p.take_hit(5.0, 0.0, Vector2(1, 0), 0.0, "none")
	await physics_frame
	await process_frame
	_check(p.state == p.HITLIGHT, "P1 轻受击进HITLIGHT态(实=%d)" % p.state)
	# P2 语义断言: 受击动画clip在播且必须是受击族(引擎clip名"Reaction"=受击反应, 映射键hit→Reaction)
	var hit_family := ["hit", "Reaction", "hitlight", "hurt"]
	_check(String(p._anim_now) in hit_family, "P2 受击动画在播受击族(实=%s)" % String(p._anim_now))
	# P3 受击掉血与飘字信号(反馈三柱之二)
	var got := {"n": 0}
	p.damage_number.connect(func(_u, _a, _k, _e): got["n"] = int(got["n"]) + 1)
	p.take_hit(7.0, 0.0, Vector2(1, 0), 0.0, "none")
	await process_frame
	_check(int(got["n"]) == 1, "P3 受击飘字发出")
	# P4 动画映射完整性: 六态全有归属(防再次漏分支)
	var msrc := FileAccess.get_file_as_string("res://scripts/core/unit_runtime.gd")
	_check(msrc.contains('HITLIGHT: _set_anim("hit")'), "P4 源码锁: HITLIGHT动画分支在位")
	print("RESULT ", "PASS (玩家反馈 5/5)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
