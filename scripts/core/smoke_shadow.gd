extends SceneTree
# E65影子闸(12-26公司机案立): 方向投影影=视觉件里最易"结构性死亡"的一类——
# v218立面shader无光照环杀楼投影, 同批地面同罪, 死了30天无闸过问。
# 本闸双保险: 静态(源码结构)+动态(真像素面对比), 任一失效即红灯。
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize():
	# S1 静态: facet_shade 必须有 light() 环且无 unshaded(unshaded=不投不收, Godot语义)
	var sh: String = FileAccess.get_file_as_string("res://shaders/facet_shade.gdshader")
	_check(sh.contains("void light()"), "S1a facet_shade 有光照环(无环=影聋, v218血案原型)")
	_check(not sh.contains("render_mode unshaded"), "S1b facet_shade 无 unshaded(unshaded 杀投影+受影)")
	# S2 运行时: 档1太阳投影开
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 80:
		await physics_frame
		await process_frame
	sc._light_stage = 1
	sc._apply_light_stage()
	for i in 30:
		await physics_frame
		await process_frame
	_check(_sun_of(sc).shadow_enabled, "S2 档1 shadow_enabled=true")
	# S3 真像素: 楼西(影向)地面 vs 楼东地面, 亮度比<0.8=影在
	var img: Image = sc.sv.get_texture().get_image()
	_check(img != null and img.get_width() > 0, "S3a sv 画面可取")
	if img == null or img.get_width() == 0:
		print("RESULT " + ("FAIL" if fails > 0 else "PASS") + " (E65影子 %d/3)" % (3 - fails))
		quit(1 if fails > 0 else 0)
		return
	var cam: Camera3D = null
	var cq: Array = [sc]
	while not cq.is_empty():
		var nq: Node = cq.pop_back()
		for c in nq.get_children():
			cq.append(c)
		if nq is Camera3D and cam == null:
			cam = nq
	var blds: Array = []
	for n in get_nodes_in_group("scene_obj"):
		if n is MeshInstance3D and String(n.name) == "bld_box":
			blds.append(n.global_position)
	_check(not blds.is_empty(), "S3b 场景有楼(bld_box)")
	if cam == null or blds.is_empty():
		print("RESULT FAIL (E65影子 %d/5)" % (5 - fails))
		quit(1)
		return
	var best_ratio := 1.0
	for bp in blds:
		var lw := 0.0
		var le := 0.0
		for side in [-1.0, 1.0]:
			var wp: Vector3 = (bp as Vector3) + Vector3(side * 2.0, 0.05, 0.0)
			var sp: Vector2 = cam.unproject_position(wp)
			var px := int(sp.x)
			var py := int(sp.y)
			if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
				continue
			var lum := img.get_pixel(px, py).get_luminance()
			if side < 0.0:
				lw = lum
			else:
				le = lum
		if le > 0.01 and lw > 0.01:
			best_ratio = min(best_ratio, lw / le)
	print("DBG shadow W/E ratio=%.3f" % best_ratio)
	_check(best_ratio < 0.8, "S3 楼影向地面比背光面暗>20%(v205基准0.62, 阈值0.8宽裕)")
	# E66(12-28鬼影终案): 墙面篝火假影四连闸——结构出现/落位/像素变暗/撤离即消/开关独立
	sc.player.global_position = Vector3(5.17, 0.4, -4.3)
	sc.player.move_target = sc.player.global_position
	for w4 in range(24):
		await physics_frame
		await process_frame
	var q: MeshInstance3D = sc._fake_shadows.get(sc.player)
	_check(q != null and q.visible, "S4 玩家入火线=假影quad出现")
	_check(q != null and q.global_position.x > 5.55 and q.global_position.x < 5.9, "S4b 假影落在楼西面(x≈5.75)")
	if q != null and q.visible:
		var img2: Image = sc.sv.get_texture().get_image()
		var W2 := img2.get_width()
		var H2 := img2.get_height()
		var spb: Vector2 = cam.unproject_position(q.global_position)
		var spc: Vector2 = cam.unproject_position(q.global_position + Vector3(0, 0, 1.7))
		var bx := int(spb.x)
		var by := int(spb.y)
		var cx := int(spc.x)
		var cy := int(spc.y)
		if bx > 1 and by > 1 and bx < W2 - 2 and by < H2 - 2 and cx > 1 and cy > 1 and cx < W2 - 2 and cy < H2 - 2:
			var lb := img2.get_pixel(bx, by).get_luminance()
			var lc := img2.get_pixel(cx, cy).get_luminance()
			print("DBG blob/control=%.2f/%.2f" % [lb, lc])
			_check(lc > 0.01 and lb < lc * 0.9, "S4c 假影位比墙面对照暗(像素实证)")
		else:
			_check(false, "S4c 假影/对照点出屏(采样不可得)")
	# S7 E66地面假影: 出现+像素变暗+撤离即消(引擎点光影已全关, 地面影只有假影一条路)
	# 像素比对前冻结火光: flicker逐帧抖动会给blob/对照注入噪声(负载下假FAIL, 12-28案)
	sc._fire_lights.clear()
	sc._cf_fire.light_energy = 2.4
	# 站位改火西侧: 地面影朝西拖=镜头方向=不被角色自身遮挡(12-28案: 火线位影尖投影撞角色亮衣)
	sc.player.global_position = Vector3(2.7, 0.4, -3.5)
	sc.player.move_target = sc.player.global_position
	for w7 in range(16):
		await physics_frame
		await process_frame
	var gq: MeshInstance3D = sc._fake_shadows_g.get(sc.player)
	_check(gq != null and gq.visible, "S7 玩家在内=地面假影出现")
	if gq != null and gq.visible:
		var img3: Image = sc.sv.get_texture().get_image()
		var W3 := img3.get_width()
		var H3 := img3.get_height()
		# 采样=影尖(basis.x=火→人方向, 长度=leng; 中心点会撞人物剪影亮衣=0.77假亮, 12-28案)
		var tip7: Vector3 = gq.global_position + (gq.global_transform.basis.x * 0.30)
		var spg: Vector2 = cam.unproject_position(tip7)
		# 对照=沿"火→人"垂向平移(与光源等距=基础亮度同, 差异只剩影)
		var d7: Vector3 = (gq.global_position - sc._cf_fire.global_position) * Vector3(1, 0, 1)
		if d7.length_squared() < 0.0001:
			d7 = Vector3.FORWARD
		d7 = d7.normalized()
		var perp7: Vector3 = Vector3.UP.cross(d7) * 1.35
		var spg2: Vector2 = cam.unproject_position(tip7 + perp7)
		var gx := int(spg.x)
		var gy := int(spg.y)
		var hx := int(spg2.x)
		var hy := int(spg2.y)
		if gx > 1 and gy > 1 and gx < W3 - 2 and gy < H3 - 2:
			# 时间对照: 同像素, 影off vs on(空间对照撞草地纹理噪声=0.77/0.51假亮假暗随机, 12-28案)
			var lum7 := func(im: Image) -> float:
				var acc := 0.0
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						acc += im.get_pixel(clampi(gx + dx, 1, im.get_width() - 2), clampi(gy + dy, 1, im.get_height() - 2)).get_luminance()
				return acc / 25.0
			var lg: float = lum7.call(img3)
			# off态走独立开关(tick每帧会重摆visible, 手动false活不过一帧——12-28案)
			GameCfg.STYLE["fire_wall_fake_shadow"] = 0
			for w7b in range(8):
				await physics_frame
				await process_frame
			var img4: Image = sc.sv.get_texture().get_image()
			var lh: float = lum7.call(img4)
			GameCfg.STYLE["fire_wall_fake_shadow"] = 1
			print("DBG ground on/off=%.3f/%.3f" % [lg, lh])
			_check(lh > 0.01 and lg < lh * 0.9, "S7c 地面假影像素变暗(时间对照)")
		else:
			_check(false, "S7c 地面假影出屏")
	sc.player.global_position = Vector3(14.0, 0.4, 10.0)
	sc.player.move_target = sc.player.global_position
	for w5 in range(24):
		await physics_frame
		await process_frame
	_check(q != null and not q.visible, "S5 撤离光池=假影即消(结构上不可能滞留)")
	_check(gq != null and not gq.visible, "S7b 撤离=地面假影即消")
	GameCfg.STYLE["fire_wall_fake_shadow"] = 0
	sc.player.global_position = Vector3(5.17, 0.4, -4.3)
	sc.player.move_target = sc.player.global_position
	for w6 in range(24):
		await physics_frame
		await process_frame
	_check(q != null and not q.visible, "S6 独立开关关=假影不出现(开关随职责)")
	GameCfg.STYLE["fire_wall_fake_shadow"] = 1
	print("RESULT " + ("FAIL" if fails > 0 else "PASS") + " (E65影子 %d/12)" % (12 - fails))
	quit(1 if fails > 0 else 0)

func _sun_of(sc) -> DirectionalLight3D:
	var q: Array = [sc]
	while not q.is_empty():
		var n: Node = q.pop_back()
		for c in n.get_children():
			q.append(c)
		if n is DirectionalLight3D:
			return n
	return null
