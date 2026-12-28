extends SceneTree
# 输入/指令层回归门(11-16 v11 新建): 来源执法/意图解析/锁定规则/QTE接线/判定锚点形状
var fail := 0
var sc  # m0 场景(全链输入回归用)
func _check(cond: bool, name: String) -> void:
	if cond:
		print("OK ", name)
	else:
		print("FAIL ", name)
		fail += 1

func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var pj: Dictionary = JSON.parse_string(FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ).get_as_text())
	var sj: Dictionary = JSON.parse_string(FileAccess.open("res://data/units/shanzei.json", FileAccess.READ).get_as_text())
	# T1 来源执法(雷①)
	var dummy_u = UR.new(); dummy_u.setup(JSON.parse_string(FileAccess.open("res://data/units/muzhuang.json", FileAccess.READ).get_as_text()))
	_check(not dummy_u.move_to(Vector3(1,0,0), "human"), "T1a 木桩拒收human指令")
	_check(not dummy_u.order_attack(dummy_u, "script"), "T1b 木桩拒收script指令")
	var ai_u = UR.new(); ai_u.setup(sj)
	_check(not ai_u.move_to(Vector3(1,0,0), "human"), "T1c AI单位拒收human指令")
	_check(ai_u.move_to(Vector3(1,0,0), "script"), "T1d AI单位接受script指令")
	_check(ai_u.move_to(Vector3(2,0,0), "ai"), "T1e AI单位接受ai指令")
	# T3 锁定/可断(雷④)
	var u = UR.new(); u.setup(pj)
	u.order_attack(ai_u, "script")
	_check(u.start_attack("jian_pi"), "T3a 重击可施放")
	for i in 6:
		u.step(1.0/60.0, false)
	_check(not u.move_to(Vector3(5,0,0), "script"), "T3b 重击锁定: 移动令被拒")
	_check(u.state == u.ATTACK, "T3c 重击仍在 ATTACK")
	u.state = u.IDLE; u.cooldowns.clear(); u.inner = 100
	u.start_attack("jian_qushou")
	for i in 3:
		u.step(1.0/60.0, false)
	_check(u.move_to(Vector3(5,0,0), "script"), "T3d 轻攻可断: 移动令生效")
	_check(u.state == u.MOVE, "T3e 轻攻断后转 MOVE")
	# T4 QTE接线(雷③)
	u.state = u.MOBILITY; u.mob_qte_t = 0.5
	u.respond("script")
	_check(u.mob_qte_t <= 0.0, "T4a respond清除QTE窗")
	var src := FileAccess.open("res://scripts/core/m0_main.gd", FileAccess.READ).get_as_text()
	_check(src.contains('IM.ev_key(ev, "mobility_qte")') and src.contains("respond(\"human\")"), "T4b 空格经input_map接respond(E57后新形态)")
	# T5 武器锚点(雷②)
	var att = UR.new(); att.setup(pj)
	var tgt = UR.new(); tgt.setup(sj); tgt.position = Vector3(0, 0, -1.3)
	att.facing = Vector2(0, -1)
	att.order_attack(tgt, "script")
	var anchor := Node3D.new()
	att.weapon_anchor = anchor
	anchor.position = Vector3(0, 0, 2.5)  # 剑在身后
	_check(att.start_attack("jian_qushou"), "T5a 身后剑可施放")
	for i in 10:
		att.step(1.0/60.0, false)
	_check(tgt.hp >= 60.0, "T5b 剑在身后砍不到(anchor=weapon实读)")
	att.cooldowns.clear(); att.inner = 100; att.swing_hit_ids.clear()
	anchor.position = Vector3(0, 0, -0.8)  # 剑在前
	att.order_attack(tgt, "script")
	_check(att.start_attack("jian_qushou"), "T5c 身前剑可施放")
	for i in 10:
		att.step(1.0/60.0, false)
	_check(tgt.hp < 60.0, "T5d 剑到身前砍到了")
	# T6 矩形判定(刺≠扫)
	var att2 = UR.new(); att2.setup(pj)
	var tgt2 = UR.new(); tgt2.setup(sj); tgt2.position = Vector3(0.8, 0, -1.0)  # 侧前0.8m
	att2.facing = Vector2(0, -1)
	att2.order_attack(tgt2, "script")
	_check(att2.start_attack("jian_ci"), "T6a 刺可施放")
	for i in 10:
		att2.step(1.0/60.0, false)
	_check(tgt2.hp >= 60.0, "T6b 刺是窄框: 侧前0.8m不该中(rect实读)")
	att2.cooldowns.clear(); att2.inner = 100; att2.swing_hit_ids.clear()
	tgt2.position = Vector3(0, 0, -1.5)
	att2.order_attack(tgt2, "script")
	att2.start_attack("jian_ci")
	for i in 10:
		att2.step(1.0/60.0, false)
	_check(tgt2.hp < 60.0, "T6c 刺正面1.5m命中")
	# T7 坐标映射回归(v15案: 窗口像素直喂子视口相机=点击错位): 禁一切未换算的 project_ray 调用
	var src2 := FileAccess.open("res://scripts/core/m0_main.gd", FileAccess.READ).get_as_text() + FileAccess.open("res://scripts/core/input_router.gd", FileAccess.READ).get_as_text()
	for bad in ["project_ray_origin(ev.position)", "project_ray_origin(_mouse_pos)", "project_ray_origin(get_viewport"]:
		_check(not src2.contains(bad), "T7 无裸窗口坐标: " + bad)
	# ===== T8 全链输入回归(v21后补的债: v8-v10三轮输入打架当时全靠真人肉测) =====
	sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 9:
		await process_frame
	for nd in sc.sv.get_children():
		if "ai_target" in nd:
			nd.ai_target = null  # 断AI干扰
	var rs: Vector2 = sc.get_viewport().get_visible_rect().size
	var ss: Vector2 = sc.sv.size
	# 世界点→事件坐标(相机反投影后按 sv/root 比例换算)
	var w1 := Vector3(2.0, 0.0, -3.0)
	var p1: Vector2 = sc.cam.unproject_position(w1) * (rs / ss)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = p1
	sc._unhandled_input(ev)
	_check(sc.player.state == sc.player.MOVE and sc.player.move_target.distance_to(w1) < 0.8, "T8a 点地面=移动令落地")
	var foe = null
	for nd2 in sc.sv.get_children():
		if "ai_target" in nd2 and nd2 != sc.player and nd2.group == sc.player.group + 1:
			foe = nd2
			break
	if foe == null:
		for nd3 in sc.sv.get_children():
			if "ai_target" in nd3 and nd3 != sc.player and String(nd3.data.get("id", "")) == "shanzei":
				foe = nd3
				break
	var pe: Vector2 = sc.cam.unproject_position(foe.position + Vector3(0.15, 0, 0.15)) * (rs / ss)
	ev.position = pe
	sc._unhandled_input(ev)
	_check(sc.player.attack_target == foe, "T8b 点敌人=攻击令(带容差)")
	sc._unhandled_input(ev)  # 按住期间再点远处地面
	ev.position = p1
	sc._unhandled_input(ev)
	_check(sc.player.attack_target == null, "T8c 最新意图必胜(地面点击取消攻击令)")
	# T8d 按住追逐: 松键前鼠标移动→目标点更新
	ev.pressed = true
	ev.position = p1
	sc._unhandled_input(ev)
	var w2 := Vector3(4.0, 0.0, -2.0)
	var mm := InputEventMouseMotion.new()
	mm.position = sc.cam.unproject_position(w2) * (rs / ss)
	var mev := InputEventMouseButton.new()
	mev.button_index = MOUSE_BUTTON_RIGHT
	mev.pressed = true
	sc._unhandled_input(mev)
	sc._unhandled_input(mm)
	sc.ir.rmb_follow(0.2)
	_check(sc.player.move_target.distance_to(w2) < 1.0, "T8d 按住追逐=逐帧更新目标")
	# T8e 失焦松手
	sc._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(sc._rmb_held == false, "T8e 失焦自动松手")
	# T8f 死目标不进命令槽
	foe.state = foe.DEAD
	ev.pressed = true
	ev.position = pe
	sc._unhandled_input(ev)
	_check(sc.player.attack_target == null, "T8f 尸体不吃攻击令")
	# T8g 重攻锁定期间移动令被拒
	sc.player.state = sc.player.IDLE
	sc.player.inner = 100.0
	sc.player.cooldowns.clear()
	sc.player.start_attack("jian_pi")
	sc.ir.resolve_order(Vector3(-3.0, 0.0, -3.0))
	_check(sc.player.state == sc.player.ATTACK, "T8g 重攻锁定拒移动令")
	# T10 体型感知点击容差(主人19:44: 点Barbarian胳膊不再误判为点地面)
	var foe10 = null
	for nd4 in sc.sv.get_children():
		if "click_radius" in nd4 and nd4 != sc.player and String(nd4.data.get("id", "")) == "shanzei":
			foe10 = nd4
			break
	_check(foe10 != null and sc._click_r(foe10) > 0.7, "T10a Barbarian点击半径按体型(实测半宽≈0.74)")
	sc.player.state = sc.player.IDLE
	sc.player.attack_target = null
	foe10.state = foe10.IDLE  # T8f曾判它死刑, 复活复用
	sc.ir.resolve_order(foe10.position + Vector3(0.5, 0.0, 0.35))
	_check(sc.player.attack_target == foe10, "T10b 点其边缘=攻击令(旧0.5容差会跑过去)")
	sc.ir.resolve_order(sc.player.position + Vector3(0.0, 0.0, -6.0))
	_check(sc.player.attack_target == null and sc.player.state == sc.player.MOVE, "T10c 空地仍是移动令")
	# T9 白棒子防复发闸(主人19:25二次报障后立): 有真3D资产(visual_root)的单位身上不许存在占位盒剑
	for nd in sc.sv.get_children():
		if "visual_root" in nd and nd.visual_root != null:
			var found_box := false
			var st9: Array = [nd]
			while not st9.is_empty():
				var c9 = st9.pop_back()
				if c9 is MeshInstance3D and c9.mesh is BoxMesh:
					var bs: BoxMesh = c9.mesh
					if bs.size.y > 0.9 and bs.size.x < 0.15:
						found_box = true
				for cc9 in c9.get_children():
					st9.append(cc9)
			_check(not found_box, "T9 真资产单位无占位盒剑: " + String(nd.data.get("id", "?")))
	# T11 悬停即选(11-17跟手修): 鼠标停在敌人胸口(非地面投影)立刻亮圈
	var foe11 = null
	for nd5 in sc.sv.get_children():
		if "state" in nd5 and nd5 != sc.player and nd5.group != sc.player.group and nd5.state != nd5.DEAD and String(nd5.data.get("id", "")) == "tiezhang":
			foe11 = nd5
			break
	if foe11 == null:
		for nd6 in sc.sv.get_children():
			if "state" in nd6 and nd6 != sc.player and nd6.group != sc.player.group and nd6.state != nd6.DEAD:
				foe11 = nd6
				break
	var rs2: Vector2 = sc.get_viewport().get_visible_rect().size
	var ss2: Vector2 = sc.sv.size
	var mv := InputEventMouseMotion.new()
	mv.position = sc.cam.unproject_position(foe11.position + Vector3(0, 1.0, 0)) * (rs2 / ss2)
	sc._unhandled_input(mv)
	sc._update_hover()
	_check(sc.hover_ring != null and sc.hover_ring.visible and sc.hover_ring.global_position.distance_to(foe11.position + Vector3(0, 0.07, 0)) < 0.35, "T11 悬停胸口=立即可选")
	# T12 切磋开关(主人16:02提案): 默认被动, F9激活, 再按收回
	var any_foe = null
	for nd7 in sc.sv.get_children():
		if "is_ai" in nd7 and nd7.is_ai:
			any_foe = nd7
			break
	_check(any_foe != null and any_foe.ai_target == null, "T12a 默认站桩(自由模式敌人不主动出手)")
	var fk := InputEventKey.new()
	fk.pressed = true
	fk.physical_keycode = KEY_T
	sc._unhandled_input(fk)
	_check(any_foe.ai_target == sc.player, "T12b F9=全场激活")
	sc._unhandled_input(fk)
	_check(any_foe.ai_target == null, "T12c 再按=收回站桩")
	# T13 段动画防抖(11-18主人抓"只有两个动画"案): 链中每段动画必须持续播放, 不得逐帧切换
	var foe13 = null
	for nd8 in sc.sv.get_children():
		if "is_ai" in nd8 and nd8 != sc.player and String(nd8.data.get("id", "")) == "muzhuang":
			foe13 = nd8
			break
	if foe13 == null:
		for nd9 in sc.sv.get_children():
			if "is_ai" in nd9 and nd9 != sc.player and nd9.group != sc.player.group and nd9.state != nd9.DEAD:
				foe13 = nd9
				break
	var lift := InputEventMouseButton.new()
	lift.button_index = MOUSE_BUTTON_RIGHT
	lift.pressed = false
	sc._unhandled_input(lift)  # 消T8f遗留按住态(子测试间状态卫生)
	sc.player.move_target = sc.player.position
	foe13.position = sc.player.position + Vector3(0, 0, -1.0)
	sc.player.state = sc.player.IDLE
	sc.player.facing = Vector2(0, -1)
	sc.player.inner = 100.0
	sc.player.cooldowns.clear()
	sc.player.order_attack(foe13, "human")
	var anim_seq: Array = []
	for i in 40:
		await physics_frame
		if sc.player.chain_active and sc.player.chain_idx >= 1:
			anim_seq.append(sc.player._anim_now)
	var run_max := 0
	var run_cur := 0
	var prev := ""
	for a in anim_seq:
		if a == prev:
			run_cur += 1
		else:
			run_cur = 1
		run_max = maxi(run_max, run_cur)
		prev = a
	_check(run_max >= 3, "T13 段动画持续播放(最长连持=%d帧, 抖动=1)" % run_max)
	# T15 帧数据HUD玩法级常显(主人11-18"还是没看见"定装): 切磋激活后敌人出招→HUD自动浮现其帧数据
	var fk15 := InputEventKey.new()
	fk15.pressed = true
	fk15.physical_keycode = KEY_T
	sc._unhandled_input(fk15)
	var hud_seen := false
	for i in 600:
		await physics_frame
		if sc.hud.visible and String(sc.hud_label.text).contains("startup"):
			hud_seen = true
			break
	_check(hud_seen, "T15 自由模式HUD常显(敌人出招即现帧数据)")
	_check(sc.hud.visible and String(sc.hud_label.text).length() > 0, "T16 HUD常驻不闪没(待招态也显示)")
	sc._unhandled_input(fk15)
	# T17 画风基线v1执法(主人11-18拍板): 出厂参数必须=验收货, 改画风须重走判图
	var st17: Dictionary = GameCfg.style_cfg()
	_check(int(st17.get("pixel_scale", 0)) == 4, "T17 窗口放大=4x(基线v1.2)")
	_check(sc.sv.size == Vector2i(480, 270), "T17 内部分辨率=480x270(2D感平衡点)")
	_check(String(st17.get("lut", "")) == "res://art/luts/quarantine.cube", "T17 LUT=quarantine(基线v1)")
	_check(String(st17.get("ground_tile", "")) == "res://art/tiles/grass64.png", "T17 地表贴图在位(基线v1)")
	_check(ResourceLoader.exists(String(st17.get("ground_tile", ""))), "T17 地表贴图在盘(基线v1)")
	_check(absf(float(st17.get("ground_tiles", 0.0)) - 21.912) < 0.02, "T17 地表=v122验收配置(相位钉格实验作废, 相机网格+此值=主人确认OK态)")
	_check(absf(float(st17.get("grade", {}).get("quantize", 9.0))) < 0.01, "T17 量化归零(布艺教训)")
	# E27h: 布艺教训真身=渐变带全强度抖动(0.6)致规则条纹; 0.3半强度经主人v143认可画面无布艺——断言随认知更新(不是删保护, 是把阈值定在安全线内)
	_check(float(st17.get("grade", {}).get("dither", 9.0)) <= 0.31, "T17 抖动≤0.3(布艺教训安全线)")
	# T14 中文字体接线(11-18豆腐块案): 所有露出Label必须挂CJK字体覆盖
	for lab_name in ["hud_label", "state_label", "feedback_label", "legend_label"]:
		var lab = sc.get(lab_name)
		if lab != null:
			_check(lab.has_theme_font_override("font"), "T14 " + lab_name + " 中文字体已挂")
	print("INPUT_SMOKE fails=", fail)
	# T18(E26名牌2D化断言): 每敌人屏幕条位=bg锚点, 红/青像素须在且宽度=ratio×16(2D层无遮挡队列变量)
	for foe18 in sc.units_all:
		if foe18 == sc.player:
			continue
		var fid18: String = String(foe18.data.get("id", "?"))
		var fb18 = null
		for fb20 in sc._foe_bars:
			if fb20["unit"] == foe18:
				fb18 = fb20
				break
		if fb18 == null:
			_check(false, "T18[%s] 无名牌登记" % fid18)
			continue
		var bg18: ColorRect = fb18["bg"]
		_check(bg18.visible, "T18[%s] 名牌在屏" % fid18)
		var bp18: Vector2 = bg18.get_viewport_transform() * bg18.global_position  # E26f: 画布→屏幕真变换(sv内CanvasLayer坐标即画布坐标)
		await sc.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img18: Image = sc.sv.get_texture().get_image()
		var rd18 := 0
		var cy18 := 0
		for y18 in range(int(bp18.y), int(bp18.y) + 9):
			for x18 in range(int(bp18.x), int(bp18.x) + 26):
				if x18 < 0 or y18 < 0 or x18 >= img18.get_width() or y18 >= img18.get_height():
					continue
				var c18: Color = img18.get_pixel(x18, y18)
				if c18.r > 0.55 and c18.g < 0.35:
					rd18 += 1
				elif c18.g > 0.40 and c18.b > 0.40 and c18.r < c18.g - 0.10:
					cy18 += 1
		var hr18: float = foe18.hp / maxf(1.0, float(foe18.data["resources"]["hp"]["max"]))
		_check(rd18 >= int(22.0 * hr18) - 3, "T18[%s] 血条红px=%d 与ratio%.2f相称" % [fid18, rd18, hr18])
		_check(cy18 >= 18, "T18[%s] 韧性条青px=%d" % [fid18, cy18])
	# T27b(E37c): 性能遥测采样必须活着(p50>0)——静默遥测=假遥测(主人实机逮住p50恒0案)
	# E37d修闸自身: 采样需攒满120帧窗口才出分位, 检查点前必须暖机(否则仪表没通电就查表=假红灯)
	for i in 300:
		await physics_frame
	var snap27b: Dictionary = sc._perf_snapshot()
	_check(float(snap27b["phys_p50"]) > 0.0, "T27b 性能遥测采样活着(p50=%.1fus)" % float(snap27b["phys_p50"]))
	# T27(E35w真凶案立闸): 场景树WorldEnvironment必须==1——第二张=世界环境争抢(v182埋雷v184炸, 六轮才挖回)
	var we37 := 0
	var stq37: Array = [sc]
	while not stq37.is_empty():
		var nq37: Node = stq37.pop_back()
		for cq37 in nq37.get_children():
			stq37.append(cq37)
		if nq37 is WorldEnvironment:
			we37 += 1
	_check(we37 == 1, "T27 世界环境唯一(WorldEnvironment=%d, 必须1)" % we37)
	# T24(E30 G2.5区域层闸): 竹林表三区域判定+大地图站立
	var sc24 = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc24)
	for w24 in range(60):
		await physics_frame
	sc24._clear_scene()
	await sc24.get_tree().process_frame
	sc24._load_scene("bamboo")
	sc24._scene_id = "bamboo"
	for w24b in range(10):
		await physics_frame
		await process_frame
	var rg_ok := true
	var cases24 := {Vector3(-40, 0, 0): "竹林入口", Vector3(0, 0, 0): "演武空场", Vector3(40, 0, 0): "深竹·遭遇区"}
	for tp24 in cases24:
		sc24.player.position = tp24
		for w24c in range(4):
			await physics_frame
			await process_frame
		if String(sc24._cur_region) != String(cases24[tp24]):
			rg_ok = false
	_check(rg_ok, "T24a 三区域判定全对")
	sc24.player.position = Vector3(0, 0, 0)
	for w24d in range(30):
		await physics_frame
	_check(absf(sc24.player.global_position.y) < 0.05, "T24b 大地图(100x60)站立稳")
	sc24.queue_free()
	# T26(E33c沸腾案终局立闸, 主人v165"地面又沸腾"抓出T21盲区): z向移动=0.857px/帧非整数, 整米18px恰好抵消——运动补偿帧差(每帧粒度)才杀得住
	var sc26 = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc26)
	for w26 in range(60):
		await physics_frame
	sc26.player.state = sc26.player.MOVE
	sc26.player.move_target = sc26.player.global_position + Vector3(0, 0, -3.0)
	var prev26: Image = null
	var worst26 := 0.0
	for f26 in range(10):
		await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img26: Image = sc26.sv.get_texture().get_image()
		if prev26 != null and f26 >= 4:
			var best26 := 1e9
			for d26 in [-1, 0, 1, 2]:
				var s26 := 0.0
				var n26 := 0
				for y26 in range(150, 250, 3):
					for x26 in range(120, 360, 3):
						var a26: Color = prev26.get_pixel(x26, y26)
						var b26: Color = img26.get_pixel(x26, clampi(y26+d26, 0, 269))
						s26 += absf(a26.r-b26.r)+absf(a26.g-b26.g)+absf(a26.b-b26.b)
						n26 += 1
				best26 = minf(best26, s26 / n26)
			worst26 = maxf(worst26, best26)
		prev26 = img26
	sc26.queue_free()
	_check(worst26 < 0.02, "T26 z向每帧运动补偿差<0.02(沸腾=非零, 竖面地面+PPU18统一)")
	# T21(E28沸腾回归闸, 主人v147点名): 整米位移后同世界点屏幕色不变(图案rigid随地流走, 零相位爬移)
	# 12-26(v312火光放宽案): 采样点(240,200)落进训练场篝火光池, flicker逐帧抖动=相位爬移假FAIL——本闸验相机锚定, 冻结火光噪声
	sc._fire_lights.clear()
	if sc._cf_fire != null:
		sc._cf_fire.shadow_enabled = false
		sc._cf_fire.light_energy = 2.4  # clear后energy冻在flicker随机残值=光池边缘位置漂移, 钉回base保采样点稳定  # 12-26(v312): 火影随人动=合法动态, 但本闸验"相机锚定静态图案", 须排除动态caster(影过采样点=两次拍摄色差不等于爬移)
	var p21: Vector3 = sc.player.global_position
	sc.player.move_target = p21
	for w21 in range(30):
		await sc.get_tree().physics_frame
		await sc.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img21a: Image = sc.sv.get_texture().get_image()
	var c21a: Color = img21a.get_pixel(240, 200)
	sc.player.position = p21 + Vector3(1.0, 0.0, 0.0)
	sc.player.move_target = sc.player.position
	for w21b in range(30):
		await sc.get_tree().physics_frame
		await sc.get_tree().process_frame
	sc.player.move_target = sc.player.position  # 相机已跟到位
	for w21c in range(10):
		await sc.get_tree().physics_frame
		await sc.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img21b: Image = sc.sv.get_texture().get_image()
	var c21b: Color = img21b.get_pixel(222, 200)  # 相机右18px→同世界点落屏x-18
	var d21: float = absf(c21a.r - c21b.r) + absf(c21a.g - c21b.g) + absf(c21a.b - c21b.b)
	_check(d21 < 0.06, "T21 整米位移同世界点色一致(爬移%.3f<0.06=世界锚定生效)" % d21)
	sc.player.position = p21
	sc.player.move_target = p21
	# T22(E28d, 沸腾案终局立闸): 亚像素闪烁测量——相机移1像素(0.0556m), 同世界点亮度不得跨明暗档(差>0.25=闪烁)
	for w22 in range(20):
		await sc.get_tree().physics_frame
		await sc.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img22a: Image = sc.sv.get_texture().get_image()
	var c22a: Color = img22a.get_pixel(240, 210)
	sc.player.position = p21 + Vector3(1.0 / 18.0, 0, 0)
	sc.player.move_target = sc.player.position
	for w22b in range(20):
		await sc.get_tree().physics_frame
		await sc.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img22b: Image = sc.sv.get_texture().get_image()
	var c22b: Color = img22b.get_pixel(239, 210)  # 1px位移→同世界点落屏x-1
	var lum22a: float = c22a.r * 0.299 + c22a.g * 0.587 + c22a.b * 0.114
	var lum22b: float = c22b.r * 0.299 + c22b.g * 0.587 + c22b.b * 0.114
	_check(absf(lum22a - lum22b) < 0.25, "T22 1像素位移无跨档闪烁(Δ明度%.3f)" % absf(lum22a - lum22b))
	sc.player.position = p21
	sc.player.move_target = p21
	# T20(E27i2, 主人v146"没差异"教训): 光照两档必须机器可验——建筑顶面(亮档)与侧面(暗档)明度差>0.12
	var bld = null
	for nd20 in sc.sv.get_children():
		var ch20 = nd20.get_node_or_null("bld_box")
		if ch20 != null:
			bld = ch20
			break
	if bld != null:
		var cam20: Camera3D = sc.cam
		var bp20: Vector2 = cam20.unproject_position(bld.get_parent().global_position + Vector3(0, 0.9, 0)) * Vector2(640.0/480.0, 360.0/270.0)  # E28l2: sv相机屏幕→窗口截图坐标(旧版坐标系错配采到草地冒充顶面); 锚建筑中心
		await sc.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img20: Image = root.get_texture().get_image()
		var top_l := 0.0
		var side_l := 0.0
		for sx in range(int(bp20.x) - 10, int(bp20.x) + 10):
			var ct: Color = img20.get_pixel(clampi(sx, 0, img20.get_width() - 1), clampi(int(bp20.y) - 16, 0, img20.get_height() - 1))
			top_l = maxf(top_l, ct.r + ct.g + ct.b)
			var cs: Color = img20.get_pixel(clampi(sx, 0, img20.get_width() - 1), clampi(int(bp20.y) - 6, 0, img20.get_height() - 1))
			side_l = maxf(side_l, cs.r + cs.g + cs.b)
		# E28l断言随验收态: toon两档已关(它是v147-149沸腾的放大器, 主人v145验收态=连续光照); T20改守"明暗有层次"(连续光照差≥0.05=光照未被误关/黑屏)
		_check(top_l - side_l > 0.05, "T20 建筑顶/侧面明暗层次存在(差%.2f≥0.05, 连续光照验收态)" % (top_l - side_l))
	# T19(E26G2动态闸门: 静态只证明"在", 动态才证明"对"): 打了必须掉/僵直完必须回满/HUD与条同源
	# 闸门顺序纪律(E26G2教训): 静态T18在前(要干净数值), 动态T19在后(会改数值)——断言间污染也是机制问题
	var foe19 = null
	for u19 in sc.units_all:
		if u19 != sc.player and String(u19.data.get("id", "")) == "shanzei":
			foe19 = u19
			break
	if foe19 != null:
		var cam19: Camera3D = sc.cam
		var hp19 = foe19.get_node("HpBar")
		var pw_before: float = foe19.poise
		var r_before: float = hp19.material_override.get_shader_parameter("ratio")
		foe19.take_hit(25.0, 0.0)
		await sc.get_tree().process_frame
		var r_after: float = hp19.material_override.get_shader_parameter("ratio")
		_check(r_after < r_before - 0.05, "T19a 攻击后血条ratio必须下降(%.2f→%.2f)" % [r_before, r_after])
		foe19.take_hit(0.0, pw_before)
		_check(foe19.poise <= 0.01, "T19b 韧性砍空进僵直")
		for w19 in range(120):
			await sc.get_tree().physics_frame
		_check(absf(foe19.poise - foe19.poise_max) < 0.01, "T19c 僵直结束韧性直接回满(R5甲案)")
		var hud_w: float = sc.corner_fills[0].size.x if sc.corner_fills.size() == 3 else -1
		var pr: float = sc.player.hp / maxf(1.0, float(sc.player.data["resources"]["hp"]["max"]))
		_check(absf(hud_w - 118.0 * pr) < 1.0, "T19d 玩家HUD宽与血ratio同源")
	print("RESULT ", "PASS" if fail == 0 else "FAIL")
	quit(0 if fail == 0 else 1)