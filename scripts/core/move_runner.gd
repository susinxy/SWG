class_name MoveRunner
extends RefCounted
# 工单3核心：按招式数据驱动相位(startup→active→recovery→done)。
# 职责边界(E2§4)：只管计时与开关事件——不做命中结算(E1)、不做状态迁移(E2)。

signal phase_changed(phase: String)
signal hitbox_open(move_id: String)
signal hitbox_close(move_id: String)

var move: Dictionary = {}
var fps: float = 60.0
var phase: String = ""
var active: bool = false
var _t: float = 0.0

func start(m: Dictionary) -> void:
	if m.is_empty():
		return
	move = m
	_t = 0.0
	active = true
	_enter("startup")

func advance(delta: float) -> void:
	if not active:
		return
	_t += delta
	var f: Dictionary = move["frames"]
	var t1: float = float(f["startup"]) / fps
	var t2: float = t1 + float(f["active"]) / fps
	var t3: float = t2 + float(f["recovery"]) / fps
	# 边界容差：浮点累积误差不得卡相位切换(冒烟抓出的真bug)
	if _t + 1e-6 < t1:
		if phase != "startup":
			_enter("startup")
	elif _t + 1e-6 < t2:
		if phase != "active":
			_enter("active")
	elif _t + 1e-6 < t3:
		if phase != "recovery":
			_enter("recovery")
	else:
		_enter("done")
		active = false

func can_cancel_into(next_id: String) -> bool:
	# E2-Q2定案：仅recovery期、且在cancels_into白名单内
	if phase != "recovery":
		return false
	return next_id in move.get("cancels_into", [])

func remaining() -> float:
	if not active:
		return 0.0
	var f: Dictionary = move["frames"]
	var t3: float = (float(f["startup"]) + float(f["active"]) + float(f["recovery"])) / fps
	return maxf(0.0, t3 - _t)

func _enter(p: String) -> void:
	var prev: String = phase
	phase = p
	if p == "active" and prev != "active":
		hitbox_open.emit(String(move.get("id", "?")))
	if prev == "active" and p != "active":
		hitbox_close.emit(String(move.get("id", "?")))
	phase_changed.emit(p)
