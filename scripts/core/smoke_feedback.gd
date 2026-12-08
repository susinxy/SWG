extends SceneTree
# 自检：打击反馈全链路——扣血/扣韧/破韧僵直/1.25倍伤/超时回满/内力消耗与回退/冷却/致死
func _load_and_check(path: String, UD) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw = JSON.parse_string(f.get_as_text())
	var v = UD.validate(raw)
	if not v.get("ok", false):
		print("校验失败 ", path, v)
		return {}
	return raw

func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var UD = preload("res://scripts/core/unit_data.gd")
	var pd = _load_and_check("res://data/units/zhujiao.json", UD)
	var td = _load_and_check("res://data/units/muzhuang.json", UD)
	if pd.is_empty() or td.is_empty():
		print("FAIL 档案加载失败")
		quit(1)
		return
	var player = UR.new()
	player.setup(pd.get("data", pd))
	var dummy = UR.new()
	dummy.setup(td.get("data", td))
	var fail := 0
	# 玩家攻击木桩：直接起招并推进
	player.position = Vector3.ZERO
	dummy.position = Vector3(1.0, 0, 0)
	player.facing = Vector2(1, 0)
	player.attack_target = dummy
	var mid = player.basic_attack_id()
	player.inner = 50.0
	if not player.start_attack(mid):
		print("FAIL 起手失败")
		fail += 1
	var hits_before = dummy.hp
	for i in 120:
		player.step(1.0 / 60.0, false)
		dummy.step(1.0 / 60.0, false)
	if dummy.hp >= hits_before:
		print("FAIL 三连斩没打中木桩")
		fail += 1
	if player.inner <= 50.0:
		print("FAIL 命中没回内力")
		fail += 1
	if dummy.state != dummy.HITLIGHT and dummy.state != dummy.IDLE and dummy.state != dummy.STAGGER:
		print("FAIL 木桩受击状态异常 ", dummy.state)
		fail += 1
	# 韧性: 木桩25, 三连斩每段3 → 连打多轮直到破韧
	var guard := 0
	while dummy.state != dummy.STAGGER and guard < 40:
		player.inner = player.inner_max
		player.start_attack(mid)
		for i in 120:
			player.step(1.0 / 60.0, false)
			dummy.step(1.0 / 60.0, false)
		guard += 1
		if dummy.state == dummy.DEAD:
			break
	if dummy.state == dummy.STAGGER:
		# 破韧期受伤1.25倍
		var h0 = dummy.hp
		dummy.take_hit(4.0, 0.0)
		if not (h0 - dummy.hp >= 4.9):
			print("FAIL 破韧期1.25倍伤不成立, 差=", h0 - dummy.hp)
			fail += 1
		# 超时回满
		for i in 70:
			dummy.step(1.0 / 60.0, false)
		if dummy.state == dummy.IDLE and dummy.poise < dummy.poise_max:
			print("FAIL 破韧超时未回满")
			fail += 1
	else:
		print("FAIL 未能触发破韧, 状态=", dummy.state)
		fail += 1
	# 冷却拒发
	player.inner = player.inner_max
	var ok1 = player.start_attack(mid)
	var ok2 = player.start_attack(mid)
	if ok2:
		print("FAIL 冷却期还能连发")
		fail += 1
	# 击退: 受击应沿来向位移
	var dummy2 = UR.new()
	dummy2.setup(td)
	dummy2.position = Vector3(0, 0, 0)
	# 场景自声明(11-17修): 本段测击退位移物理, 抗击按场景压低(muzhuang表现在是300)
	dummy2.knock_resist_max = 40.0
	dummy2.knock_resist = 40.0
	dummy2.take_hit(1.0, 1.0, Vector2(1, 0), 240.0)
	for i in 30:
		dummy2.step(1.0 / 60.0, false)
	if dummy2.position.x < 1.0:
		print("FAIL 击退未生效 pos=", dummy2.position)
		fail += 1
	# E5抗击槽: 同力240, 抗击40 vs 抗击160 → 超出量200/80, 飞得远≈2.5倍
	var d3 = UR.new()
	d3.setup(td)
	d3.knock_resist = 40.0
	d3._kr_wait = 999.0
	d3.position = Vector3.ZERO
	d3.take_hit(1.0, 1.0, Vector2(1, 0), 240.0)
	for i in 30:
		d3.step(1.0 / 60.0, false)
	var disp_w1: float = d3.position.x
	d3.knock_resist = 160.0
	d3.kb = Vector2.ZERO
	d3.position = Vector3.ZERO
	d3.take_hit(1.0, 1.0, Vector2(1, 0), 240.0)
	for i in 30:
		d3.step(1.0 / 60.0, false)
	var disp_w2: float = d3.position.x
	if not (disp_w1 > 2.5 and disp_w2 > 0.8 and disp_w2 < disp_w1 * 0.55):
		print("FAIL 抗击槽击退不成立 w1=", disp_w1, " w2=", disp_w2)
		fail += 1
	# 致死
	for r in 60:
		dummy.take_hit(50.0, 0.0)
		if dummy.state == dummy.DEAD:
			break
	if dummy.state != dummy.DEAD:
		print("FAIL 打不死")
		fail += 1
	# F9 E53(主人12-08真机逮住): 玩家轻受击必须播受击动画(HITLIGHT动画映射回归锁)
	var plr = sc.player
	plr.state = plr.IDLE
	plr.take_hit(5.0, 0.0, Vector2(1, 0), 0.0, "none")  # 零击退=落HITLIGHT(玩家抗击高, 常态)
	await physics_frame
	await process_frame
	if plr.state == plr.HITLIGHT and String(plr._anim_now) == "hit":
		print("OK F9 轻受击=HITLIGHT+hit动画(不再idle装没事)")
	else:
		print("FAIL F9 轻受击动画缺失 state=", plr.state, " anim=", plr._anim_now)
		fail += 1
	print("SMOKE_FEEDBACK ", "PASS" if fail == 0 else "FAIL(%d)" % fail)
	quit(0 if fail == 0 else 1)
