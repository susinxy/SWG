class_name DemoRunners
# v16审计拆分(P1): 演示脚本(测试基建)独立模块, 宿主回引用 m; 与玩法运行时解耦, 拆后 m0_main 只剩"场景装配+运行时循环"
extends Node

var m  # m0_main 宿主


func _run_demo() -> void:
	await m.get_tree().create_timer(0.4).timeout
	m.player.order_attack(m.dummy)
func _run_e7c_demo() -> void:
	# group演示: 两山贼同组互砍(幕1免伤) → 运行时改组(幕2真打+击退)
	await m.get_tree().create_timer(0.8).timeout
	m.dummy.position = Vector3(0, 0, -99)
	var a = m._spawn_foe("res://data/units/shanzei.json", Color(0.75, 0.55, 0.25), Vector3(0.0, 0.0, 2.5))
	var b = m._spawn_foe("res://data/units/shanzei.json", Color(0.85, 0.45, 0.45), Vector3(0.0, 0.0, 3.4))
	a.ai_target = b
	b.ai_target = a
	m.player.position = Vector3(-6, 0, 3)
	await m.get_tree().create_timer(5.0).timeout
	print("E7C 幕1后 hp_a=", a.hp, " hp_b=", b.hp, " (同组应没掉血)")
	b.set_group(3)
	print("E7C 已改组 b.group=", b.group)
	for i in 8:
		await m.get_tree().create_timer(1.0).timeout
		print("E7C 幕2 t%d hp_a=%s hp_b=%s" % [i, str(a.hp), str(b.hp)])
func _run_e7b_demo() -> void:
	# 1v3阵型: 三敌排成一线挡在渡江航线上(山贼/铁塔汉/山贼)
	# 预期预算链: 260→220(穿贼1)→20(铁塔汉晃而不飞)→0(被贼2拦停)=一夫当关半成功
	await m.get_tree().create_timer(0.8).timeout
	m.dummy.free()
	m.dummy = m._spawn_foe("res://data/units/muzhuang.json", Color(0.62, 0.42, 0.22), Vector3(0, 0, 99))
	# 守阵: ai_target 暂空(无目标不动), 撞阵落地后才激活还手
	for spec in [["shanzei", Color(0.75, 0.55, 0.25), 2.5], ["tiezhang", Color(0.55, 0.45, 0.6), 4.5], ["shanzei", Color(0.75, 0.55, 0.25), 6.2]]:
		var u = m._spawn_foe("res://data/units/%s.json" % spec[0], spec[1], Vector3(0.0, 0.0, spec[2]))
		u.is_ai = false
	await m.get_tree().create_timer(1.0).timeout
	m.player.inner = m.player.inner_max
	m.player.cooldowns.clear()
	m.player.start_mobility("yiwei", Vector3(0, 0, 7.0))  # 渡江撞阵
	await m.get_tree().create_timer(1.6).timeout
	for u in m.units_all:
		if u.is_ai == false and String(u.data.get("id", "")) != "muzhuang":
			u.is_ai = true
			u.ai_target = m.player                        # 落地后三敌开始还手
	await m.get_tree().create_timer(5.0).timeout
func _run_e7_demo() -> void:
	# ⑤1v1: 山贼先攻三轮(玩家白闪受击), 玩家反击破韧, 收尾渡江
	await m.get_tree().create_timer(0.8).timeout
	m.dummy.free()
	m.dummy = m._make_unit(preload("res://scripts/core/unit_data.gd"), "res://data/units/shanzei.json", Color(0.75, 0.55, 0.25), Vector3(2.5, 0.0, 0.0))
	m.dummy.scene_ref = m.sv
	m._equip_sword(m.dummy)
	if m.style_cfg().get("debug_visuals", true):
		m._equip_wedge(m.dummy, 1.4, 110.0)
	m._equip_poise_bar(m.dummy)
	m.dummy.is_ai = true
	m.dummy.ai_target = m.player
	await m.get_tree().create_timer(5.0).timeout          # 幕1: 山贼连攻, 玩家站着挨打(白闪/红闪/击退)
	m.player.order_attack(m.dummy)                            # 幕2: 玩家反击
	await m.get_tree().create_timer(3.4).timeout
	m.player.attack_target = null
	await m.get_tree().create_timer(1.0).timeout            # 幕3: 破韧出血窗口(若已破)
	m.player.inner = m.player.inner_max
	m.player.cooldowns.clear()
	m.player.start_mobility("yiwei", m.dummy.global_position + Vector3(2, 0, 0))
	await m.get_tree().create_timer(2.2).timeout
func _run_tour_demo() -> void:
	# 状态驱动巡礼: 每段等真实状态, 不靠固定等待估时长
	await m.get_tree().create_timer(1.4).timeout                     # IDLE
	m.player.move_to(Vector3(0.0, 0.0, 3.0))
	while m.player.state == m.player.MOVE:
		await m.get_tree().create_timer(0.1).timeout                 # MOVE 全程
	await m.get_tree().create_timer(0.6).timeout                     # IDLE
	m.player.order_attack(m.dummy)
	var guard := 0
	while m.player.state != m.player.ATTACK and guard < 100:
		await m.get_tree().create_timer(0.1).timeout                 # 索敌走近
		guard += 1
	await m.get_tree().create_timer(1.0).timeout                     # ATTACK 刀光展示
	while m.player.state == m.player.ATTACK:
		await m.get_tree().create_timer(0.1).timeout
	m.player.attack_target = null
	m.player.take_hit(4.0, 2.0, Vector2(1, 0), 0.0)
	await m.get_tree().create_timer(0.1).timeout                     # HITLIGHT 白闪
	await m.get_tree().create_timer(0.8).timeout
	m.player.take_hit(2.0, 999.0, Vector2(1, 0), 0.0)
	while m.player.state == m.player.STAGGER:
		await m.get_tree().create_timer(0.1).timeout                 # STAGGER 摇摆
	await m.get_tree().create_timer(1.6).timeout                     # IDLE 但 BLEED:ON
	m.player.inner = m.player.inner_max
	m.player.cooldowns.clear()
	m.player.start_mobility("yiwei", Vector3(0, 0, -5))
	await m.get_tree().create_timer(0.15).timeout                    # MOBILITY 渡江
	m.player.take_hit(2.0, 1.0, Vector2(0, -1), 300.0)
	while m.player.state == m.player.KNOCKDOWN:
		await m.get_tree().create_timer(0.1).timeout                 # KNOCKDOWN 截倒
	await m.get_tree().create_timer(0.8).timeout                     # 起身 IDLE
	m.player.take_hit(9999.0, 0.0, Vector2(0, -1), 0.0)
	await m.get_tree().create_timer(2.0).timeout                     # DEAD 压扁
func run_e7y() -> void:
	# 夜煞1v1: 快频率连刺(验证Shinobi模型+帧数倍率手感)
	await m.get_tree().create_timer(0.8).timeout
	m.dummy.free()
	m.dummy = m._make_unit(preload("res://scripts/core/unit_data.gd"), "res://data/units/yesha.json", Color(0.35, 0.35, 0.38), Vector3(2.5, 0.0, 0.0))
	m.dummy.scene_ref = m.sv
	m._equip_sword(m.dummy)
	if m.style_cfg().get("debug_visuals", true):
		m._equip_wedge(m.dummy)
	m._equip_poise_bar(m.dummy)
	m.dummy.is_ai = true
	m.dummy.ai_target = m.player
	await m.get_tree().create_timer(6.0).timeout
	m.player.order_attack(m.dummy)
	await m.get_tree().create_timer(6.0).timeout

func _run_mob_demo() -> void:
	await m.get_tree().create_timer(0.4).timeout
	# 幕1: 一苇渡江直线突进(自动命中)
	m.dummy.position = Vector3(5.0, 0.0, 4.0)
	m.player.inner = m.player.inner_max
	m.player.cooldowns.clear()
	m.player.attack_target = m.dummy
	m.player.start_mobility("yiwei", Vector3(4.2, 0.0, 3.4))
	await m.get_tree().create_timer(3.0).timeout
	# 幕2: 蛇灵游身S形, 撞东墙反弹 (先解除索敌, 否则自动挥砍占状态导致拒放)
	m.player.attack_target = null
	m.player.inner = m.player.inner_max
	m.player.cooldowns.clear()
	if not m.player.start_mobility("shenling", Vector3(6.5, 0.0, 3.5)):
		print("MOB_DEMO FAIL 幕2蛇灵被拒 state=", m.player.state)
	else:
		print("MOB_DEMO 幕2已放 pos=", m.player.global_position, " total=", m.player.mob_total, " amp=", m.player.mob_amp)
	for k in range(18):
		await m.get_tree().create_timer(0.15).timeout
		print("MOB_DEMO t%02d pos=%s state=%s phase=%s" % [k, str(m.player.global_position), str(m.player.state), str(m.player.runner.phase)])
	# 幕3: 突进中途被截, QTE窗口内不响应→空中击落
	m.player.inner = m.player.inner_max
	m.player.cooldowns.clear()
	m.player.move_target = Vector3(-6.0, 0.0, -4.0)
	m.player.state = m.player.MOVE
	await m.get_tree().create_timer(1.2).timeout
	if m.player.state == m.player.IDLE:
		m.player.start_mobility("yiwei", Vector3(-6.5, 0.0, -4.0))
		await m.get_tree().create_timer(0.18).timeout
		m.dummy.take_hit(2.0, 4.0, Vector2(0, 1), 0.0)
		m.dummy.attack_target = null
		var dir2: Vector3 = m.player.global_position - m.dummy.global_position
		m.player.take_hit(3.0, 3.0, Vector2(dir2.x, dir2.z), 0.0)
		await m.get_tree().create_timer(0.8).timeout
		m.player.inner = m.player.inner_max
		m.player.cooldowns.clear()
		m.player.attack_target = m.dummy
		m.player.start_mobility("yiwei", Vector3(2.5, 0.0, 1.5))
func _run_e5_demo() -> void:
	# E5两槽实战: 桩列已在_ready就位(三轻桩+一重桩), 这里只发动渡江
	await m.get_tree().create_timer(0.9).timeout
	m.player.inner = m.player.inner_max
	m.player.cooldowns.clear()
	m.player.start_mobility("yiwei", Vector3(0, 0, 6.0))
	for i in 8:
		await m.get_tree().create_timer(0.3).timeout
		print("E5_DEMO t%02d 玩家z=%s pool=%s | 桩1 z=%s | 桩2 z=%s | 桩3 z=%s | 重 z=%s" % [i, str(floor(m.player.global_position.z * 10) / 10), str(m.player.kb_pool), str(floor(m.dummy.global_position.z * 10) / 10), str(floor(m.units_all[0].global_position.z * 10) / 10), str(floor(m.units_all[1].global_position.z * 10) / 10), str(floor(m.units_all[2].global_position.z * 10) / 10)])
func _run_mob1_demo() -> void:
	# 一苇渡江单演: 三次皆冲向木桩(木桩开局即站在对岸), 被撞着走
	await m.get_tree().create_timer(0.6).timeout
	for i in 3:
		m.player.inner = m.player.inner_max
		m.player.cooldowns.clear()
		var dest: Vector3 = m.dummy.global_position
		if not m.player.start_mobility("yiwei", dest):
			print("MOB_DEMO FAIL mob1第%d次被拒 state=%s dist=%s" % [i + 1, str(m.player.state), str((dest - m.player.global_position).length())])
		await m.get_tree().create_timer(1.0).timeout
		# 撞完后走回对岸再渡: 距离自然拉开, 不用传送
		var back: Vector3 = Vector3(0, 0, 0)
		m.player.move_to(back)
		await m.get_tree().create_timer(2.6).timeout
		m.player.move_to(m.dummy.global_position)
		await m.get_tree().create_timer(1.0).timeout
func _run_mob2_demo() -> void:
	# 蛇灵单演: S形穿桩撞墙反弹; 第二发朝来路折返
	await m.get_tree().create_timer(0.6).timeout
	for i in 2:
		m.player.inner = m.player.inner_max
		m.player.cooldowns.clear()
		var dest := Vector3(8.3, 0.0, 0.0) if i == 0 else Vector3(3.0, 0.0, 0.0)
		if not m.player.start_mobility("shenling", dest):
			print("MOB_DEMO FAIL mob2第%d次被拒 state=%s" % [i + 1, str(m.player.state)])
		await m.get_tree().create_timer(2.2).timeout
