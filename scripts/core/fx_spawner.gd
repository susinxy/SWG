class_name FxSpawner
# v16审计拆分(P1): 特效生成器独立模块, 宿主回引用 m(m0_main); 行为与拆分前逐字一致
# 职责边界: 只造视觉物(火花/血滴/残影/环/预览线), 不碰状态机不碰判定
# 开关分家: debug_visuals=调试探针(扇形/弧光/HUD), aim_preview=玩法UI(预览即承诺), 互不牵连
extends Node

var m  # m0_main 宿主
const URScript = preload("res://scripts/core/unit_runtime.gd")

func drip(unit) -> void:
	if unit == null or not (unit is Node3D):
		return
	var s := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.45, 0.45)
	s.mesh = pl
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.albedo_color = Color(0.85, 0.1, 0.1, 0.95)
	s.material_override = mm
	s.position = (unit as Node3D).global_position + Vector3(randf_range(-0.2, 0.2), 1.1, randf_range(-0.2, 0.2))
	s.rotation_degrees = Vector3(-35, 0, 0)
	m.sv.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "position:y", s.position.y - 0.6, 0.5)
	tw.parallel().tween_property(mm, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(s.queue_free)
func spark(target) -> void:
	# 分层定案(主人 11-15 22:46): 本弧光=判定生效时刻的调试可视化(与扇形wedge配对: 扇形=范围, 弧光=时机),
	# 随 debug_visuals 开关; 真剑光属美术VFX资产位, 将来走招式表 texture 字段接入, 不占此层。
	if not m.style_cfg().get("debug_visuals", true):
		return
	if target == null or not (target is Node3D):
		return
	if m.player.state == m.player.MOBILITY:
		mob_burst(target)
		return
	var tp: Vector3 = (target as Node3D).global_position
	var dir: Vector3 = tp - m.player.global_position
	if dir.length() < 0.2:
		return
	var yaw := atan2(dir.x, dir.z)
	var mi := MeshInstance3D.new()
	var am := ArrayMesh.new()
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var segs := 12
	var a0 := yaw - deg_to_rad(55.0)
	var a1 := yaw + deg_to_rad(55.0)
	for i2 in segs + 1:
		var a: float = lerp(a0, a1, float(i2) / float(segs))
		verts.append(Vector3(sin(a) * 1.0, 0.0, cos(a) * 1.0))
		verts.append(Vector3(sin(a) * 1.42, 0.0, cos(a) * 1.42))
	for i2 in segs:
		var b := i2 * 2
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 2, b + 1, b + 3]))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.albedo_color = Color(1, 1, 0.94, 0.95)
	mi.material_override = mm
	mi.position = m.player.global_position
	mi.position.y = 0.1
	m.sv.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.18, 1.0, 1.18), 0.1)
	tw.parallel().tween_property(mm, "albedo_color:a", 0.0, 0.13)
	tw.tween_callback(mi.queue_free)
func mob_burst(target) -> void:
	# 轻功撞碰反馈: 贴靶身的青色短闪, 形状/颜色都区别于普攻新月弧光
	var tp: Vector3 = (target as Node3D).global_position
	var s := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.9, 0.5)
	s.mesh = bm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.unshaded = true
	mm.albedo_color = Color(0.2, 1.0, 1.0, 0.85)
	s.material_override = mm
	s.position = tp + Vector3(0, 0.8, 0)
	m.sv.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(mm, "albedo_color:a", 0.0, 0.12)
	tw.parallel().tween_property(s, "scale", Vector3(1.6, 1.2, 1.6), 0.12)
	tw.tween_callback(s.queue_free)
func trail(p: Vector3) -> void:
	var s := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(0.5, 0.5)
	s.mesh = pl
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.albedo_color = Color(0.75, 0.9, 1.0, 0.5)
	s.material_override = mm
	s.position = p + Vector3(0, 0.05, 0)
	s.rotation_degrees = Vector3(-90, 0, 0)
	m.sv.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(mm, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(s.queue_free)
func click_ring(pt: Vector3) -> void:
	# 点击落点反馈(主人12:50点名, 业界SC2/暗黑标配): 精确感=看得见"我要去哪"
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.30
	mi.mesh = tm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = Color(0.35, 0.9, 1.0, 0.85)
	mi.material_override = mm
	mi.position = pt + Vector3(0, 0.06, 0)
	m.sv.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.45, 1.0, 0.45), 0.45)
	tw.parallel().tween_property(mm, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(mi.queue_free)
func clear_aim() -> void:
	if m._aim_mesh != null and is_instance_valid(m._aim_mesh):
		m._aim_mesh.queue_free()
	m._aim_mesh = null
func update_aim_preview(mid: String, dest: Vector3) -> void:
	# 开关分家(11-16 v13): 预览线=玩法UI(预览即承诺), 走自己的 aim_preview, 不随调试开关死
	if not m.style_cfg().get("aim_preview", true):
		return
	var md: Dictionary = m.player.move_def(mid)
	if md.is_empty():
		return
	var pts := traj_points(m.player.global_position, dest, md)
	var cost := float(md.get("cost", {}).get("inner", 0))
	var ok: bool = pts.size() >= 2 and m.player.inner >= cost and float(m.player.cooldowns.get(mid, 0.0)) <= 0.0
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	if pts.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for p in pts:
			im.surface_add_vertex(p)
		im.surface_end()
	mi.mesh = im
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.unshaded = true
	mm.albedo_color = Color(0.15, 0.95, 1.0, 0.9) if ok else Color(1.0, 0.3, 0.2, 0.9)
	mi.material_override = mm
	m.sv.add_child(mi)
	if m._aim_mesh != null and is_instance_valid(m._aim_mesh):
		m._aim_mesh.queue_free()
	m._aim_mesh = mi
func traj_points(from: Vector3, dest: Vector3, md: Dictionary) -> Array:
	# 唯一轨迹数学源: 招式数据 -> 采样点列(含撞墙反弹), 瞄准预览与出手验证共用
	var dvec := Vector2(dest.x - from.x, dest.z - from.z)
	if dvec.length() < 0.05:
		return []
	var dir2 := dvec.normalized()
	var total := minf(dvec.length(), float(md.get("trajectory", {}).get("distance", 4.0)))
	var pts: Array = []
	var rem := total
	var cur := from
	var guard := 0
	while rem > 0.05 and guard < 3:
		guard += 1
		var perp := Vector2(-dir2.y, dir2.x)
		var seg := 40
		var hit_k := seg + 1
		for k in range(1, seg + 1):
			var e := float(k) / float(seg)
			var dv: Vector2 = m.URScript.traj_pos(md, e, rem)
			var p2: Vector2 = Vector2(cur.x, cur.z) + dir2 * dv.x + perp * dv.y
			var b := Vector3(p2.x, cur.y + 0.9, p2.y)
			var q := PhysicsRayQueryParameters3D.create(Vector3(cur.x, cur.y + 0.9, cur.z), b)
			q.collision_mask = 2
			q.exclude = [m.player.get_rid()]
			var h = m.sv.find_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty():
				hit_k = k - 1
				var nrm: Vector3 = h["normal"]
				dir2 = m.URScript.reflect2(dir2, Vector2(nrm.x, nrm.z))
				cur = Vector3(h["position"].x, cur.y, h["position"].z)
				rem = rem * (1.0 - float(k) / float(seg))
				break
		for k2 in range(mini(hit_k, seg) + 1):
			var e2 := float(k2) / float(seg)
			var dv2: Vector2 = m.URScript.traj_pos(md, e2, rem)
			var p3: Vector2 = Vector2(cur.x, cur.z) + dir2 * dv2.x + perp * dv2.y
			pts.append(Vector3(p3.x, 0.12, p3.y))
		if hit_k > seg:
			break
	return pts
