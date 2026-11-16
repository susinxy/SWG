class_name HitSolver
extends RefCounted
# "这一剑中没中"的纯数学：扇形区域 + 一刀一目标（E1a/E1b/E2规则的可测内核）

const EPS := 0.0001

static func point_in_arc(from: Vector3, facing: Vector3, radius: float, angle_deg: float, target: Vector3, max_y: float = 1.2) -> bool:
	var d := target - from
	if absf(d.y) > max_y:
		return false
	var flat := Vector2(d.x, d.z)
	var dist := flat.length()
	if dist <= EPS or dist > radius + EPS:
		return false
	var f2 := Vector2(facing.x, facing.z)
	if f2.length() <= EPS:
		return false
	var ang := absf(rad_to_deg(f2.angle_to(flat)))
	return ang <= angle_deg * 0.5 + EPS

var _hit_ids: Dictionary = {}

static func point_in_rect(from: Vector3, facing: Vector3, length: float, width: float, target: Vector3, max_y: float = 1.2) -> bool:
	# 矩形判定区(刺=窄长框): 沿面朝前伸 length, 横向宽 width —— shape=rect 消费者(11-16安检雷③: 表写了rect没人读, 刺被当扫)
	var d := target - from
	if absf(d.y) > max_y:
		return false
	var f2 := Vector2(facing.x, facing.z)
	if f2.length() <= EPS:
		return false
	f2 = f2.normalized()
	var flat := Vector2(d.x, d.z)
	var fwd := flat.dot(f2)
	var lat := flat.dot(Vector2(-f2.y, f2.x))
	return fwd >= -EPS and fwd <= length + EPS and absf(lat) <= width * 0.5 + EPS

func begin_swing() -> void:
	_hit_ids.clear()

func try_hit(target_id: int, from: Vector3, facing: Vector3, radius: float, angle_deg: float, target_pos: Vector3) -> bool:
	if _hit_ids.has(target_id):
		return false
	if point_in_arc(from, facing, radius, angle_deg, target_pos):
		_hit_ids[target_id] = true
		return true
	return false
