class_name InputRouter
# v16审计拆分(P1): 输入→指令→反馈 一条线独立模块(坐标换算/意图解析/按住追逐/反馈条), 宿主回引用 m
extends Node

var m  # m0_main 宿主
const URScript = preload("res://scripts/core/unit_runtime.gd")
var _fb_t := 0.0


func sv_mouse(win_pos: Vector2) -> Vector2:
	# v15地基修复(主人12:55): cam在sv子视口(窗口÷pixel_scale), 射线取点必须先把窗口像素换算成sv像素
	# 旧bug: 直接喂窗口坐标→地面点从中心向外放大~3倍, 离中心越远偏差越大(方向对量错, 被"能走"掩盖)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if vs.x < 1.0 or vs.y < 1.0:
		return win_pos
	return Vector2(win_pos.x * m.sv.size.x / vs.x, win_pos.y * m.sv.size.y / vs.y)
func ground_point(o: Vector3, d: Vector3) -> Vector3:
	if absf(d.y) < 0.0001:
		return Vector3.INF
	var t: float = -o.y / d.y
	if t < 0.0:
		return Vector3.INF
	return o + d * t
func resolve_order(pt: Vector3) -> void:
	# 指令意图解析(SC2/MOBA点容差): 地面点0.5m内有可攻击活体=攻击令, 否则移动令(永远响应=明确取消)
	# v9教训回滚: 不用"攻击令粘住"保护攻击意图, 那牺牲移动控制感
	var best = null
	var bestd := 9999.0
	for node in m.sv.get_children():
		if "state" in node and node != m.player and node.state != node.DEAD and node.group != m.player.group:
			var dd: float = Vector2(node.position.x - pt.x, node.position.z - pt.z).length()
			var rr: float = m._click_r(node)
			if dd <= rr and dd < bestd:
				bestd = dd
				best = node
	if best != null:
		if not m.player.order_attack(best, "human"):
			show_feedback("目标无效")
	else:
		if m.player.move_to(pt, "human"):
			m.fx.click_ring(pt)
		else:
			show_feedback("招式锁定中…")
func rmb_follow(delta: float) -> void:
	# 主人11-16定: 按住右键=持续追最新光标地面点(免点击点击点击)
	# v14瞄准优先(主人12:50): 进Q/E选向即停移动追逐, 否则角色吞光标, 方向不跟手
	if not m._rmb_held or m._demo or m.player == null or m._aiming != "":
		return
	var mfc := sv_mouse(m._mouse_pos)
	var o: Vector3 = m.cam.project_ray_origin(mfc)
	var d: Vector3 = m.cam.project_ray_normal(mfc)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 60.0)
	q.collision_mask = 1
	var hit = m.sv.find_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit["collider"] is URScript:
		m.player.order_attack(hit["collider"], "human")
		return
	var pt := ground_point(o, d)
	if pt != Vector3.INF:
		resolve_order(pt)  # 逐帧重定向(v12跟手: 0.15s节流=台阶感来源, 业界按住=每帧)
func show_feedback(txt: String) -> void:
	# P0-4 拒绝不再静默: 玩法级反馈条, 不搭debug车
	if m.feedback_label == null:
		return
	m.feedback_label.text = txt
	m.feedback_label.modulate.a = 1.0
	_fb_t = 0.9
func fade_feedback(delta: float) -> void:
	if _fb_t > 0.0:
		_fb_t -= delta
		if _fb_t <= 0.0 and m.feedback_label != null:
			m.feedback_label.modulate.a = 0.0
