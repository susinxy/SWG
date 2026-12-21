extends SceneTree
# E64成长节奏闸: 杀N只得X经验→升级点与表一致(节奏骨架的回归锁)
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize():
	var g: Dictionary = TableIO.load_json("res://data/config/growth.json")
	var etl: Array = g["player"]["exp_to_level"]
	var ke: Dictionary = g["kills_exp"]
	# P1 曲线单调递增
	var mono := true
	for i in range(1, etl.size()):
		if int(etl[i]) <= int(etl[i-1]):
			mono = false
	_check(mono, "P1 经验曲线单调递增")
	# P2 节奏锚点: 3山贼=Lv2(9s内), 8=Lv3, 15=Lv4, 25=Lv5
	_check(int(etl[1]) == 3 and int(etl[2]) == 8 and int(etl[4]) == 25, "P2 锚点Lv2=3/Lv3=8/Lv5=25")
	# P3 经验梯度与血量正相关(山贼60hp=1exp, 铁杖120hp=3exp)
	_check(int(ke["shanzei"]) < int(ke["tiezhang"]), "P3 强敌经验高")
	# P4 实机: 杀3只山贼到Lv2(经验管线端到端)
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	var lv0: int = sc.player.level
	var killed := 0
	# 场景山贼仅1只(灰盒固定): 杀光全部敌=端到端验经验入账; 节奏升级用add_exp直灌(表阈值机制)
	for u in sc.units_all:
		if u != sc.player and u.state != u.DEAD and String(u.data.get("id", "")) != "muzhuang":
			u.last_attacker = sc.player
			u.take_hit(9999.0, 0.0, Vector2.ZERO, 0.0, "none")
			killed += 1
	await process_frame
	_check(sc.player.exp >= 1, "P4a 击杀入账(经验管线端到端, exp=%s)" % str(sc.player.exp))
	sc.player.add_exp(3)
	await process_frame
	_check(sc.player.level >= lv0 + 1, "P4b exp达3→升级(实=%d→%d)" % [lv0, sc.player.level])
	# P5 升级后attack真变(曲线吃到)
	var atk: float = sc.player.stats.get_final("attack")
	_check(atk > 1.0, "P5 升级攻涨(=%.2f, Lv2曲线1.05)" % atk)
	print("RESULT ", "PASS (E64节奏 5/5)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
