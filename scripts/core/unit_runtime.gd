class_name UnitRuntime
extends CharacterBody3D
# 统一单位运行时（蓝图一+二）：玩家与敌人同一台机，差异只在数据与操作源
# 可脱离场景树跑（step(delta,false)），供无头自检

enum { IDLE, MOVE, ATTACK, HITLIGHT, STAGGER, DEAD }
const STOP_DIST := 0.3

var data: Dictionary = {}
var hp := 100.0
var poise := 0.0
var poise_max := 0.0
var inner := 0.0
var inner_max := 0.0
var speed := 4.2
var state: int = IDLE
var prev_state: int = IDLE
var state_t := 0.0
var move_target := Vector3.ZERO
var facing := Vector2(0.0, -1.0)
var velocity2 := Vector2.ZERO

var runner = null
var attack_target = null
var swing_open := false
var swing_hit_ids := {}
var cooldowns := {}
var body_mesh: MeshInstance3D = null
var base_color := Color(1, 1, 1)
var kb := Vector2.ZERO
var statuses := {}
var bar_fill: MeshInstance3D = null
var bar2_fill: MeshInstance3D = null
var sword_mesh: MeshInstance3D = null
var swing_pivot: Node3D = null
var wedge_mesh: MeshInstance3D = null

signal hit_landed(unit, dmg)
signal died(unit)
signal bleed_tick(unit)

func setup(d: Dictionary) -> void:
	data = d
	hp = float(d["resources"]["hp"]["max"])
	poise_max = float(d["resources"].get("poise", {}).get("max", 0))
	poise = poise_max
	inner_max = float(d["resources"].get("inner", {}).get("max", 0))
	inner = inner_max
	runner = preload("res://scripts/core/move_runner.gd").new()
	runner.phase_changed.connect(_on_phase)

func apply_status(key: String, dps: float, duration: float, nocleanse := false, mods := {}) -> void:
	if statuses.has(key):
		statuses[key]["remaining"] = duration
		statuses[key]["dps"] = dps
		statuses[key]["mods"] = mods
	else:
		statuses[key] = {"dps": dps, "remaining": duration, "tick_t": 0.5, "nocleanse": nocleanse, "mods": mods}

func has_status(key: String) -> bool:
	return statuses.has(key)

func purge_status(key: String) -> void:
	if statuses.has(key) and not statuses[key]["nocleanse"]:
		statuses.erase(key)

func stat_mult(attr: String, base: float) -> float:
	var m := base
	for k in statuses:
		var mods: Dictionary = statuses[k]["mods"]
		if mods.has(attr):
			m *= float(mods[attr])
	return m

func _tick_statuses(delta: float) -> void:
	if state == DEAD:
		return
	var dead_now := false
	for k in statuses.keys():
		var st = statuses[k]
		st["remaining"] -= delta
		if float(st["dps"]) > 0.0:
			st["tick_t"] -= delta
			if st["tick_t"] <= 0.0:
				st["tick_t"] += 0.5
				hp = maxf(0.0, hp - float(st["dps"]) * 0.5)
				bleed_tick.emit(self)
				if hp <= 0.0:
					dead_now = true
		if st["remaining"] <= 0.0:
			statuses.erase(k)
	if dead_now:
		state = DEAD
		died.emit(self)

func move_def(mid: String) -> Dictionary:
	for m in data.get("moves", []):
		if String(m.get("id", "")) == mid:
			return m
	return {}

func basic_attack_id() -> String:
	for m in data.get("moves", []):
		if String(m.get("type", "")) == "attack":
			return String(m["id"])
	return ""

func attack_range() -> float:
	var m := move_def(basic_attack_id())
	return float(m.get("hitbox", {}).get("radius", 1.5)) - 0.2

func move_to(p: Vector3) -> void:
	if state == DEAD or state == STAGGER:
		return
	attack_target = null
	move_target = p
	state = MOVE

func order_attack(target) -> void:
	if state == DEAD or state == STAGGER or target == null:
		return
	attack_target = target

func start_attack(mid: String) -> bool:
	var m := move_def(mid)
	if m.is_empty() or state == DEAD:
		return false
	var cost := float(m.get("cost", {}).get("inner", 0))
	if cost > inner:
		return false
	if float(cooldowns.get(mid, 0.0)) > 0.0:
		return false
	inner -= cost
	cooldowns[mid] = float(m.get("cost", {}).get("cooldown_s", 0.8))
	state = ATTACK
	swing_hit_ids.clear()
	swing_open = false
	runner.start(m)
	return true

func _on_phase(p: String) -> void:
	swing_open = (p == "active")
	if swing_open:
		swing_hit_ids.clear()

func take_hit(dmg: float, poise_dmg: float, from_dir := Vector2.ZERO, kb_speed := 0.0) -> void:
	if state == DEAD:
		return
	var mult := stat_mult("damage_taken", 1.0)
	hp = maxf(0.0, hp - dmg * mult)
	if kb_speed > 0.0 and from_dir.length() > 0.01:
		var w := maxf(0.2, float(data.get("weight", 1.0)))
		kb = from_dir.normalized() * kb_speed / w * (1.6 if state == STAGGER else 1.0)
	poise -= poise_dmg
	if hp <= 0.0:
		state = DEAD
		state_t = 0.0
		died.emit(self)
		return
	if poise <= 0.0 and state != STAGGER:
		poise = 0.0
		state = STAGGER
		state_t = 0.8
		var pob: Dictionary = data.get("poise_on_break", {})
		var bd := float(pob.get("bleed_dps", 0.0))
		if bd > 0.0:
			apply_status("bleed", bd, 1.5, true, {})
		apply_status("stagger_vuln", 0.0, 0.8, false, {"damage_taken": float(pob.get("damage_taken_mult", 1.25))})
	elif state != STAGGER:
		if state == IDLE or state == MOVE:
			prev_state = state
			state = HITLIGHT
			state_t = 0.12

func step(delta: float, in_tree: bool) -> void:
	state_t = maxf(0.0, state_t - delta)
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, float(cooldowns[k]) - delta)
	match state:
		DEAD:
			velocity2 = Vector2.ZERO
		STAGGER:
			velocity2 = Vector2.ZERO
			if state_t <= 0.0:
				poise = poise_max
				state = IDLE
		HITLIGHT:
			if state_t <= 0.0:
				state = prev_state
		ATTACK:
			velocity2 = Vector2.ZERO
			runner.advance(delta)
			if swing_open:
				_try_hits()
			if runner.phase == "done":
				state = IDLE
		MOVE:
			_step_move(delta, in_tree)
			_check_engage()
		IDLE:
			velocity2 = Vector2.ZERO
			_check_engage()
	_tick_statuses(delta)
	if kb.length() > 1.0:
		var push := Vector3(kb.x, 0.0, kb.y) * delta
		if in_tree:
			position += push
		else:
			position += push
		kb = kb * exp(-7.0 * delta)
	elif kb != Vector2.ZERO:
		kb = Vector2.ZERO
	if in_tree:
		velocity.x = velocity2.x
		velocity.z = velocity2.y
		if not is_on_floor():
			velocity.y -= 22.0 * delta
		move_and_slide()
		_visual(delta)

func _step_move(delta: float, in_tree: bool) -> void:
	var base := position if not in_tree else global_position
	var to := move_target - base
	to.y = 0.0
	if to.length() <= STOP_DIST:
		state = IDLE
		return
	var dir2 := Vector2(to.x, to.z).normalized()
	velocity2 = dir2 * speed
	facing = snap8(dir2)
	if not in_tree:
		position += Vector3(velocity2.x, 0.0, velocity2.y) * delta

func _check_engage() -> void:
	if attack_target == null or attack_target.state == DEAD:
		return
	var d3: Vector3 = attack_target.position - position
	var dist := Vector2(d3.x, d3.z).length()
	if dist <= attack_range():
		facing = snap8(Vector2(d3.x, d3.z))
		start_attack(basic_attack_id())
	else:
		move_target = attack_target.position
		state = MOVE

func _try_hits() -> void:
	if attack_target == null or attack_target.state == DEAD:
		return
	if swing_hit_ids.has(attack_target.get_instance_id()):
		return
	var m := move_def(String(runner.move.get("id", "")))
	var hb: Dictionary = m.get("hitbox", {})
	var radius := float(hb.get("radius", 1.4))
	var ang := float(hb.get("angle_deg", 120.0))
	var HS = preload("res://scripts/core/hit_solver.gd")
	var from := global_position if is_inside_tree() else position
	var tgt: Vector3 = attack_target.global_position if attack_target.is_inside_tree() else attack_target.position
	if HS.point_in_arc(from, Vector3(facing.x, 0.0, facing.y), radius, ang, tgt):
		swing_hit_ids[attack_target.get_instance_id()] = true
		var dmg := float(m.get("damage", 1.0))
		var pd := float(m.get("poise_damage", 3))
		var d3: Vector3 = attack_target.position - position
		attack_target.take_hit(dmg, pd, Vector2(d3.x, d3.z), float(m.get("knockback", 60.0)) * 0.06)
		inner = minf(inner_max, inner + float(m.get("refund_inner", 8)))
		hit_landed.emit(attack_target, dmg)

func snap8(d: Vector2) -> Vector2:
	var a := atan2(d.y, d.x)
	var step_a := PI / 4.0
	a = round(a / step_a) * step_a
	return Vector2(cos(a), sin(a))

func _visual(delta: float) -> void:
	var ticks := float(Time.get_ticks_msec())
	if body_mesh != null:
		var yaw := atan2(-facing.x, -facing.y)
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, yaw, minf(1.0, 12.0 * delta))
		var m = body_mesh.material_override
		if m is StandardMaterial3D:
			match state:
				HITLIGHT:
					var hk := clampf(state_t / 0.12, 0.0, 1.0)
					if hk > 0.66:
						m.albedo_color = base_color.lerp(Color(1.0, 1.0, 1.0), 0.85)
					else:
						m.albedo_color = base_color.lerp(Color(1.0, 0.3, 0.3), hk * 1.4)
				STAGGER:
					var blink := 0.5 + 0.5 * sin(ticks * 0.02)
					m.albedo_color = base_color.lerp(Color(1.0, 1.0, 1.0), blink)
					body_mesh.rotation.z = sin(ticks * 0.03) * 0.16
				DEAD:
					m.albedo_color = base_color.lerp(Color(0.35, 0.35, 0.35), 0.85)
					body_mesh.scale = body_mesh.scale.lerp(Vector3(1.25, 0.22, 1.25), minf(1.0, 6.0 * delta))
				_:
					m.albedo_color = m.albedo_color.lerp(base_color, minf(1.0, 10.0 * delta))
					body_mesh.rotation.z = lerp_angle(body_mesh.rotation.z, 0.0, minf(1.0, 10.0 * delta))
	if swing_pivot != null and runner != null:
		var ph: String = runner.phase if state == ATTACK else ""
		var f: Dictionary = runner.move.get("frames", {})
		var su: float = float(f.get("startup", 4)) / 60.0
		var ac: float = float(f.get("active", 3)) / 60.0
		var rc: float = float(f.get("recovery", 8)) / 60.0
		if ph == "startup":
			var k1 := clampf(runner._t / maxf(su, 0.01), 0.0, 1.0)
			swing_pivot.rotation.y = lerpf(0.45, 1.35, k1)
			swing_pivot.rotation.x = lerpf(0.85, -0.8, k1)
		elif ph == "active":
			var k2 := clampf((runner._t - su) / maxf(ac, 0.01), 0.0, 1.0)
			swing_pivot.rotation.y = lerpf(1.25, -1.25, k2)
			swing_pivot.rotation.x = lerpf(-0.75, 0.15, k2)
		elif ph == "recovery":
			var k3 := clampf((runner._t - su - ac) / maxf(rc, 0.01), 0.0, 1.0)
			swing_pivot.rotation.y = lerpf(-1.25, 0.0, k3)
			swing_pivot.rotation.x = lerpf(0.15, 0.0, k3)
		else:
			swing_pivot.rotation.y = lerp_angle(swing_pivot.rotation.y, 0.45, minf(1.0, 10.0 * delta))
			swing_pivot.rotation.x = lerp_angle(swing_pivot.rotation.x, 0.85, minf(1.0, 10.0 * delta))
	if wedge_mesh != null:
		wedge_mesh.rotation.y = atan2(-facing.x, -facing.y)
		var wm = wedge_mesh.material_override
		var ph3: String = runner.phase if (state == ATTACK and runner != null) else ""
		if ph3 == "startup" and wm is StandardMaterial3D:
			wedge_mesh.visible = true
			wm.albedo_color = Color(0.2, 0.45, 1.0, 0.55)
		elif ph3 == "active" and wm is StandardMaterial3D:
			wedge_mesh.visible = true
			wm.albedo_color = Color(1.0, 0.18, 0.12, 0.6)
		else:
			wedge_mesh.visible = false
	if bar_fill != null:
		var ratio := clampf(hp / maxf(1.0, float(data["resources"]["hp"]["max"])), 0.0, 1.0)
		bar_fill.scale.x = maxf(0.001, ratio)
		bar_fill.position.x = -0.5 * (1.0 - ratio)
	if bar2_fill != null:
		var pr := clampf(poise / maxf(1.0, poise_max), 0.0, 1.0)
		bar2_fill.scale.x = maxf(0.001, pr)
		bar2_fill.position.x = -0.43 * (1.0 - pr)
