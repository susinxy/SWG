class_name TrajectoryMath
# E8 轨迹单一评估器: 新轻功只需提供"轨迹是什么"(primitive+参数或注册新函数)
# 预览/反弹探测/飞行推进/自检 全部消费这一个函数, 系统保证其余一切
# 契约: position_at(md, t, total) -> Vector2(沿前进方向的推进量, 垂直侧移量), t∈[0,1]

const PRIMITIVES := ["line", "s_curve"]  # 新轨迹型 = 加一个分支函数, 全链路自动生效

static func position_at(md: Dictionary, t: float, total: float) -> Vector2:
	var traj: Dictionary = md.get("trajectory", {})
	var prim := String(traj.get("primitive", "line"))
	if prim == "s_curve":
		# 蛇灵族: 匀速推进 + 正弦侧摆
		var adv := total * t
		var lat := float(traj.get("amp", 0.5)) * sin(PI * 2.0 * float(traj.get("freq", 2.0)) * t)
		return Vector2(adv, lat)
	# line族(默认): easeOut 先快后慢
	var e := 1.0 - pow(1.0 - t, 3.0)
	return Vector2(total * e, 0.0)

static func supports(md: Dictionary) -> bool:
	return String(md.get("trajectory", {}).get("primitive", "line")) in PRIMITIVES
