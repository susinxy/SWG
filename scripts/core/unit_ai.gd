class_name UnitAI
# v16审计拆分(P1): AI决策(优先级清单选招)独立模块; 决策与执行分离——本模块只经 u 的指令入口下令, 不碰内部状态
extends RefCounted

var u  # unit_runtime 宿主

func think(delta: float) -> void:
	u._ai_t -= delta
	if u._ai_t > 0.0:
		return
	if OS.get_environment("AI_DEBUG") != "":
		print("AI_THINK id=", u.data.get("id", "?"), " state=", u.state, " ai_t0=", u._ai_t + delta)
	var prefs: Array = u.data.get("ai", {}).get("prefs", [])
	u._ai_t = float(u.data.get("ai", {}).get("think_interval_s", 0.4))
	if u.ai_target == null:
		return
	if u.ai_target.state == u.DEAD:
		u.ai_target = null  # 目标阵亡即弃(主人13:53规则)
		return
	if u.state in [u.DEAD, u.STAGGER, u.KNOCKDOWN, u.HITLIGHT, u.ATTACK, u.MOBILITY]:
		return  # 忙时不决策(状态机自身接管)
	var d3: Vector3 = u.ai_target.position - u.position
	d3.y = 0.0
	var dist := d3.length()
	for p in prefs:
		var w := String(p.get("when", ""))
		if w == "target_stagger" and u.ai_target.state == u.ai_target.STAGGER:
			if not u.start_attack(String(p.get("move", ""))):
				continue
			return
		elif w == "out_of_range" and dist > u.attack_range():
			u.move_to(u.ai_target.position, "ai")
			return
		elif w == "in_range" and dist <= u.attack_range():
			var roll: Dictionary = p.get("roll", {})
			var keys := roll.keys()
			if keys.is_empty():
				continue
			var pick: String = String(keys[0])
			var total := 0.0
			for k in keys:
				total += float(roll[k])
			var r: float = u._ai_rng.randf() * total
			var acc := 0.0
			for k in keys:
				acc += float(roll[k])
				if r <= acc:
					pick = k
					break
			# 11-17连招冒烟门逮案: AI出招前校正朝向(玩家_check_engage有此步,AI缺=统一单位动词不对称)
			var fd: Vector2 = Vector2(u.ai_target.position.x - u.position.x, u.ai_target.position.z - u.position.z)
			if fd.length() > 0.01:
				u.facing = fd.normalized()
			var okp: bool = u.start_attack(String(pick))
			if OS.get_environment("AI_DEBUG") != "":
				print("AI_ROLL pick=", pick, " ok=", okp, " u.cooldowns=", u.cooldowns)
			if okp:
				return
