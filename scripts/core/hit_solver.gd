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

func begin_swing() -> void:
	_hit_ids.clear()

func try_hit(target_id: int, from: Vector3, facing: Vector3, radius: float, angle_deg: float, target_pos: Vector3) -> bool:
	if _hit_ids.has(target_id):
		return false
	if point_in_arc(from, facing, radius, angle_deg, target_pos):
		_hit_ids[target_id] = true
		return true
	return false
