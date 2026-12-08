extends SceneTree
var fails := 0
func _ck(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok: fails += 1
func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	var p = sc.player
	# 测试招式注入玩家表
	var testmove := {"id":"e52b_test","type":"attack","name":"E52B试","category":"挥","frames":{"startup":1,"active":40,"recovery":1},
		"damage":10.0,"poise_damage":0,"knockback":0,"element":"none","combo":[],
		"hitboxes":[{"id":"blade","mode":"parallel","anchor":"weapon","shape":"arc","radius":3.0,"angle_deg":160,"damage_mult":1.0},
			{"id":"palm","mode":"parallel","anchor":"static","offset":[0.0,0.0,1.2],"shape":"arc","radius":1.0,"angle_deg":120,"damage_mult":0.3}]}
	p.data["moves"].append(testmove)
	var foe1 = null
	for u in sc.units_all:
		if String(u.data.get("id",""))=="shanzei":
			foe1=u
			break
	foe1.state=0
	foe1.hp=500.0
	foe1.global_position = p.global_position + Vector3(1.0, 0, 0.8)
	p.facing = Vector2(1.0, 0.8).normalized()
	var hp0: float = foe1.hp
	var ok_atk: bool = p.start_attack("e52b_test")
	_ck(ok_atk, "Z0 零击退招式可出手(击退预算与判定资格解耦)")
	for i in 45:
		await physics_frame
		await process_frame
	print("E keys=", p.swing_hit_ids.keys())
	# Z4: 零击退招命中本身(掌法可行性)
	_ck(p.swing_hit_ids.has("blade|%d" % foe1.get_instance_id()), "E1 blade区(weapon锚)命中")
	_ck(p.swing_hit_ids.has("palm|%d" % foe1.get_instance_id()), "E2 palm区(static锚)同帧独立命中同一敌(双区并列成立)")
	var total: float = hp0 - foe1.hp
	_ck(total > 0.0, "E3 双区合计掉血%.1f(剑10×系数+掌3×系数)" % total)
	quit(1 if fails>0 else 0)
