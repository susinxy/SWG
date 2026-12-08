class_name UnitVisuals
# v16审计拆分(P1): 视觉表现(转身/翻滚/闪色/挥剑/判定扇/血条)独立模块; 只读状态不改状态
extends RefCounted

var u  # unit_runtime 宿主

func tick(delta: float) -> void:
	if u.body_mesh != null:
		var rn: Node3D = u.visual_root if u.visual_root != null else u.body_mesh
		# E27模糊源①(主人v141"人物模糊"主因): 3D模型水平转身→斜视角下身体呈45°斜对相机=像素网格上锯齿+AA灰边糊团
		# 像素游戏标准做法: 模型永不水平转——朝向由"8方向选面"实现(此处先立骨架: yaw锁定最近45°方向)
		var yaw: float = atan2(-u.facing.x, -u.facing.y) + u.visual_yaw_offset
		# E27e(主人v143"正面朝镜头仍糊"定案): 45°斜对角线边是AA救不了的几何锯齿——8方向量化, 身体永远正/侧/背对相机
		# 旧回滚原因(侧身被拧成正身)是量化基准没对齐模型主面: 加face_base偏移=模型当前主面朝相机时的yaw为0点
		# E29c(主人v152: 4向量化致斜走侧滑体验差): 8方向量化——45°斜向在像素网格上是规则1px阶梯(关AA后不糊), 兼顾清晰与斜向移动表现; 量化基准含offset(模型主面对齐网格)
		var yaw8: float = roundf((yaw - u.visual_yaw_offset) / (PI / 4.0)) * (PI / 4.0) + u.visual_yaw_offset
		rn.rotation.y = yaw8
		# 击退翻滚: 绕飞行轴向侧滚(俯视可读), 停稳缓起回正
		# v19(主人14:17): 侧滚只给占位方块人(俯视可读性设计); 真人翻滚=翻跟斗, 表现改由受击动画承担
		if u.kb.length() > 1.0 and u.visual_root == null:
			rn.rotation.z += minf(3.5, u.kb.length()) * delta * 1.1
		elif u._knocked:
			u._knocked = false
		if not u._knocked and u.kb.length() <= 1.0 and u.state != u.KNOCKDOWN and u.state != u.DEAD and absf(rn.rotation.z) > 0.02 and u.state != u.STAGGER:
			rn.rotation.z = lerp_angle(rn.rotation.z, 0.0, minf(1.0, 2.5 * delta))
		var m = u.body_mesh.material_override
		if m is StandardMaterial3D:
			if u.state == u.HITLIGHT:
				var hk := clampf(u.state_t / 0.12, 0.0, 1.0)
				if hk > 0.66:
					m.albedo_color = u.base_color.lerp(Color(1.0, 1.0, 1.0), 0.85)
				else:
					m.albedo_color = u.base_color.lerp(Color(1.0, 0.3, 0.3), hk * 1.4)
			elif u.state == u.STAGGER:
				var blink := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.02)
				m.albedo_color = u.base_color.lerp(Color(1.0, 1.0, 1.0), blink)
				rn.rotation.z = sin(float(Time.get_ticks_msec()) * 0.03) * 0.16
			elif u.state == u.KNOCKDOWN:
				m.albedo_color = u.base_color.lerp(Color(0.6, 0.6, 0.6), 0.5)
				rn.rotation.z = lerp_angle(rn.rotation.z, 0.7, minf(1.0, 8.0 * delta))
			elif u.state == u.DEAD:
				m.albedo_color = u.base_color.lerp(Color(0.35, 0.35, 0.35), 0.85)
				u.body_mesh.scale = u.body_mesh.scale.lerp(Vector3(1.25, 0.22, 1.25), minf(1.0, 6.0 * delta))
			else:
				m.albedo_color = m.albedo_color.lerp(u.base_color, minf(1.0, 10.0 * delta))
				rn.rotation.z = lerp_angle(rn.rotation.z, 0.0, minf(1.0, 10.0 * delta))
		# 叠加受击闪光(11-17洞①深层修复): 任何状态挨打都闪; 真3D=emission脉冲(保贴图), 方块人=albedo lerp
		if m is StandardMaterial3D:
			if u._flash_t > 0.0 and u.state != u.HITLIGHT:
				# E50(主人批B): 白剪影闪——emission HDR×2.2+albedo向白双保险(旧粉红emission在色板管线下不可见=名实不符占位)
				var k: float = u._flash_t / u._flash_dur
				if u.textured_hit:
					m.emission = u._flash_col * k * 2.2
					m.albedo_color = u.base_color.lerp(u._flash_col, k * 0.9)
				else:
					m.albedo_color = u.base_color.lerp(u._flash_col, k * 0.9)
			elif u.textured_hit and u.state != u.HITLIGHT:
				m.emission = Color(0, 0, 0)
		# E50(主人批B): 像素化ShaderMaterial受击白剪影闪(旧StandardMaterial3D分支对真资产是死码=名实两空)
		elif m is ShaderMaterial:
			if u._flash_t > 0.0:
				var kf: float = clampf(u._flash_t / u._flash_dur, 0.0, 1.0)
				m.set_shader_parameter("hit_flash", kf * 0.92)
				m.set_shader_parameter("hit_color", Vector3(u._flash_col.r, u._flash_col.g, u._flash_col.b))
			else:
				m.set_shader_parameter("hit_flash", 0.0)
		var swn: Node3D = u.swing_pivot
		if swn != null and u.runner != null:
			var ph: String = u.runner.phase if (u.state == u.ATTACK or u.state == u.MOBILITY) else ""
			var f: Dictionary = u.runner.move.get("frames", {}) if (u.state == u.ATTACK or u.state == u.MOBILITY) else {}
			var su: float = float(f.get("startup", 4)) / 60.0
			var ac: float = float(f.get("active", 3)) / 60.0
			var rc: float = float(f.get("recovery", 8)) / 60.0
			if ph == "startup":
				var k1 := clampf(u.runner._t / maxf(su, 0.01), 0.0, 1.0)
				swn.rotation.y = lerpf(0.45, 1.35, k1)
				swn.rotation.x = lerpf(0.85, -0.8, k1)
			elif ph == "active":
				var k2 := clampf((u.runner._t - su) / maxf(ac, 0.01), 0.0, 1.0)
				swn.rotation.y = lerpf(1.35, -1.25, k2)
				swn.rotation.x = lerpf(-0.8, 0.15, k2)
			elif ph == "recovery":
				var k3 := clampf((u.runner._t - su - ac) / maxf(rc, 0.01), 0.0, 1.0)
				swn.rotation.y = lerpf(-1.25, 0.45, k3)
				swn.rotation.x = lerpf(0.15, 0.85, k3)
			else:
				swn.rotation.y = lerp_angle(swn.rotation.y, 0.45, minf(1.0, 10.0 * delta))
				swn.rotation.x = lerp_angle(swn.rotation.x, 0.85, minf(1.0, 10.0 * delta))
	if u.wedge_mesh != null:
		u.wedge_mesh.rotation.y = atan2(-u.facing.x, -u.facing.y)
		var wm = u.wedge_mesh.material_override
		var ph3: String = u.runner.phase if (u.state == u.ATTACK or u.state == u.MOBILITY) and u.runner != null else ""
		if u.state == u.MOBILITY:
			# 轻功与普攻展示彻底分离: 扇形(普攻命中域形状)全程隐藏, 改用贴身青方块=撞碰判定体
			u.wedge_mesh.visible = false
			if u.body_box_mesh != null:
				u.body_box_mesh.visible = ph3 == "startup" or ph3 == "active"
		elif u.body_box_mesh != null:
			u.body_box_mesh.visible = false
		elif ph3 == "startup" and wm is StandardMaterial3D:
			u.wedge_mesh.visible = true
			wm.albedo_color = Color(0.2, 0.45, 1.0, 0.55)
		elif ph3 == "active" and wm is StandardMaterial3D:
			u.wedge_mesh.visible = true
			wm.albedo_color = Color(1.0, 0.25, 0.2, 0.6)
		else:
			u.wedge_mesh.visible = false
	if u.bar_mat != null:
		var ratio := clampf(u.hp / maxf(1.0, float(u.data["resources"]["hp"]["max"])), 0.0, 1.0)
		if true:
			u.bar_mat.set_shader_parameter("ratio", ratio)  # E17b: 单quad直喂比例——scale/position两quad错位时代结束
			u.bar_mat.set_shader_parameter("flash", clampf(u._flash_t / 0.12, 0.0, 1.0) * 0.8 if u._flash_t > 0.0 else 0.0)  # 受击白闪进shader
	if u.bar3_mat != null:
		u.bar3_mat.set_shader_parameter("ratio", clampf(u.inner / maxf(1.0, u.inner_max), 0.0, 1.0))
		if u.bar3_mat.get_shader_parameter("bar_color") == null:
			u.bar3_mat.set_shader_parameter("bar_color", Color(0.3, 0.9, 0.45))  # 兜底(工厂已设, 双保险)
	if u.bar2_mat != null:
		u.bar2_mat.set_shader_parameter("ratio", clampf(u.poise / maxf(1.0, u.poise_max), 0.0, 1.0))

func set_anim(state_key: String) -> void:
	if u._ap == null:
		return
	var clip := String(u._anim_map.get(state_key, ""))
	if clip != "" and clip != u._anim_now:
		u._anim_now = clip
		u._ap.play(clip)
