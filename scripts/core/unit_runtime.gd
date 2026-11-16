class_name UnitRuntime
extends CharacterBody3D
# 统一单位运行时（蓝图一+二+四）：玩家与敌人同一台机，差异只在数据与操作源
# 可脱离场景树跑（step(delta,false)），供无头自检

enum { IDLE, MOVE, ATTACK, HITLIGHT, STAGGER, KNOCKDOWN, DEAD, MOBILITY }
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
var visual_root: Node3D = null  # 骨骼场景整体旋转用(骨+皮+武器锚点同步转), 缺省回退 body_mesh
var visual_yaw_offset := 0.0    # 资产前向轴补丁(表域 visual_yaw 传入)
var velocity2 := Vector2.ZERO
var kb := Vector2.ZERO
var statuses := {}

# AI 控制器(⑤): 只发指令, 与玩家同一台机同一接口
var is_ai := false
var ai_target = null
var _ai_t := 0.0
var _ai_rng := RandomNumberGenerator.new()

var runner = null
var attack_target = null
var swing_open := false
var _knocked := false
var _hitstop_t := 0.0
var swing_hit_ids := {}
var cooldowns := {}
var body_mesh: MeshInstance3D = null
var base_color := Color(1, 1, 1)
var bar_fill: MeshInstance3D = null
var bar2_fill: MeshInstance3D = null
var bar3_fill: MeshInstance3D = null
var sword_mesh: MeshInstance3D = null
var swing_pivot: Node3D = null
var wedge_mesh: MeshInstance3D = null
var body_box_mesh: MeshInstance3D = null

# E5 两槽: 抗击槽(单位) + 击打槽(本次攻击实例)
var group := 0

func set_group(g: int) -> void:
	group = g
	if scene_ref != null and OS.get_environment("AI_DEBUG") != "":
		print("GROUP_SET id=", data.get("id", "?"), " -> ", g)

var knock_resist := 80.0
var knock_resist_max := 80.0
var _kr_wait := 0.0
var kb_pool := 0.0
var scene_ref = null
var _ap = null
var _anim_map := {}
var _anim_now := ""
var _anim_locked := false
static var IMPULSE = null

static func impulse_cfg() -> Dictionary:
	if IMPULSE == null:
		var f := FileAccess.open("res://data/config/impulse.json", FileAccess.READ)
		IMPULSE = JSON.parse_string(f.get_as_text())
	return IMPULSE

# 轻功状态
var mob_move: Dictionary = {}
var mob_from := Vector3.ZERO
var mob_dir := Vector2.ZERO
var mob_total := 0.0
var mob_perp := Vector2.ZERO
var mob_amp := 0.5
var mob_freq := 2.0
var mob_bounced := false
var mob_qte_t := 0.0

signal hit_landed(unit, dmg)
signal died(unit)
signal bleed_tick(unit)

func setup(d: Dictionary) -> void:
	data = d
	speed = float(d.get("speed", 4.2))  # 表域: 单位身份速度(铁塔汉慢/夜煞快), 缺省回退
	hp = float(d["resources"]["hp"]["max"])
	poise_max = float(d["resources"].get("poise", {}).get("max", 0))
	poise = poise_max
	inner_max = float(d["resources"].get("inner", {}).get("max", 0))
	inner = inner_max
	knock_resist_max = float(d.get("knock_resist", 80))
	knock_resist = knock_resist_max
	group = int(d.get("group", 0))
	_anim_map = d.get("anim_map", {})
	_ai_rng.randomize()
	runner = preload("res://scripts/core/move_runner.gd").new()
	runner.phase_changed.connect(_on_phase)

# ---------- 状态系统（S1刷新/S2乘法/S3共用） ----------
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

# ---------- 招式查询 ----------
func attach_anim(ap, amap: Dictionary) -> void:
	_ap = ap
	_anim_map = amap

func _set_anim(state_key: String) -> void:
	if _ap == null:
		return
	var clip := String(_anim_map.get(state_key, ""))
	if clip != "" and clip != _anim_now:
		_anim_now = clip
		_ap.play(clip)

func _on_phase(p: String) -> void:
	swing_open = (p == "active")
	if swing_open:
		swing_hit_ids.clear()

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

var weapon_anchor: Node3D = null  # 真武器挂点(hitbox anchor=weapon 消费; 11-16盘点雷②焊响)

# ---------- 指令层(11-16 v11 业界重构) ----------
# 指令入口统一带来源标签; input_source 运行时执法(雷①焊响); 替换规则集中一处
const ORDER_SOURCES := {"human": ["human", "script"], "ai": ["ai", "script"], "none": []}

func _accept(source: String) -> bool:
	var allowed: Array = ORDER_SOURCES.get(String(data.get("input_source", "none")), [])
	if allowed.has(source):
		return true
	push_warning("ORDER_REJECT id=%s input_source=%s 拒收来源=%s" % [data.get("id", "?"), data.get("input_source", "none"), source])
	return false

# ---------- 指令 ----------
func move_to(p: Vector3, source := "script") -> bool:
	if not _accept(source):
		return false
	if state == DEAD or state == STAGGER or state == KNOCKDOWN or state == MOBILITY:
		return false
	# 雷④焊响: 打断规则表域化 cancelable(轻攻可断/重攻锁定, 缺省可断)
	if state == ATTACK and runner != null and not bool(runner.move.get("cancelable", true)):
		return false
	attack_target = null
	move_target = p
	state = MOVE
	return true

func order_attack(target, source := "script") -> bool:
	if not _accept(source):
		return false
	if state == DEAD or state == STAGGER or state == KNOCKDOWN or target == null:
		return false
	attack_target = target
	return true

func start_attack(mid: String) -> bool:
	var m := move_def(mid)
	if m.is_empty() or state == DEAD or state == MOBILITY or state == STAGGER or state == KNOCKDOWN:
		return false
	var cost := float(m.get("cost", {}).get("inner", 0))
	if cost > inner:
		return false
	if float(cooldowns.get(mid, 0.0)) > 0.0:
		return false
	inner -= cost
	cooldowns[mid] = float(m.get("cost", {}).get("cooldown_s", 0.8))
	kb_pool = float(m.get("knockback", 0))
	state = ATTACK
	swing_hit_ids.clear()
	swing_open = false
	runner.start(m)
	return true

func start_mobility(mid: String, to_point: Vector3) -> bool:
	var m := move_def(mid)
	if m.is_empty() or String(m.get("type", "")) != "mobility":
		return false
	if state == DEAD or state == STAGGER or state == KNOCKDOWN or state == MOBILITY:
		return false
	var cost: float = float(m.get("cost", {}).get("inner", 0))
	if cost > inner:
		return false
	if float(cooldowns.get(mid, 0.0)) > 0.0:
		return false
	var dist3: float = (to_point - position).length()
	if dist3 < 1.0:
		return false
	inner -= cost
	cooldowns[mid] = float(m.get("cost", {}).get("cooldown_s", 1.0))
	kb_pool = float(m.get("knockback", 0))
	mob_move = m
	mob_from = position
	mob_bounced = false
	mob_qte_t = 0.0
	var dvec := Vector2(to_point.x - position.x, to_point.z - position.z)
	mob_dir = dvec.normalized()
	var range_max: float = float(m.get("trajectory", {}).get("distance", 4.0))
	mob_total = minf(dvec.length(), range_max)
	mob_perp = Vector2(-mob_dir.y, mob_dir.x)
	mob_amp = float(m.get("trajectory", {}).get("amp", 0.5))
	mob_freq = float(m.get("trajectory", {}).get("freq", 2.0))
	state = MOBILITY
	runner.start(m)
	return true

func respond(source := "script") -> void:
	if not _accept(source):
		return
	if state == MOBILITY and mob_qte_t > 0.0:
		mob_qte_t = 0.0

# ---------- 受击 ----------
func take_hit(dmg: float, poise_dmg: float, from_dir := Vector2.ZERO, kb_amount := 0.0) -> float:
	if state == DEAD:
		return kb_amount
	var remain_kb := kb_amount
	var mult := stat_mult("damage_taken", 1.0)
	hp = maxf(0.0, hp - dmg * mult)
	poise -= poise_dmg
	# E5: 击打量 vs 抗击槽, 一条减法
	_kr_wait = float(impulse_cfg()["recover_delay_s"])
	if kb_amount > knock_resist:
		var excess: float = kb_amount - knock_resist
		remain_kb = excess
		knock_resist = 0.0
		if from_dir.length() > 0.01:
			kb = from_dir.normalized() * excess * float(impulse_cfg()["meter_per_point"]) * float(impulse_cfg()["kb_decay"])
		if state == MOBILITY:
			_mob_knock()
	else:
		remain_kb = 0.0
		knock_resist -= kb_amount
	if poise <= 0.0 and state != STAGGER and state != MOBILITY:
		poise = 0.0
		state = STAGGER
		state_t = 0.8
		var pob: Dictionary = data.get("poise_on_break", {})
		var bd := float(pob.get("bleed_dps", 0.0))
		if bd > 0.0:
			apply_status("bleed", bd, 1.5, true, {})
		apply_status("stagger_vuln", 0.0, 0.8, false, {"damage_taken": float(pob.get("damage_taken_mult", 1.25))})
	elif state != STAGGER and state != KNOCKDOWN and state != MOBILITY:
		if state == IDLE or state == MOVE:
			prev_state = state
			state = HITLIGHT
			state_t = 0.12
	if hp <= 0.0:
		state = DEAD
		state_t = 0.0
		died.emit(self)
	return remain_kb

func _mob_knock() -> void:
	state = KNOCKDOWN
	state_t = 0.4
	mob_qte_t = 0.0
	runner.active = false

# ---------- 主步 ----------
func step(delta: float, in_tree: bool) -> void:
	# B: hitstop 命中定格(动画与推进冻结, 其余照常)
	if _hitstop_t > 0.0:
		_hitstop_t -= delta
		if in_tree:
			_visual(0.0)
		return
	state_t = maxf(0.0, state_t - delta)
	if is_ai:
		_ai_think(delta)
	# E9-B铁律①: 攻击/轻功期间动画进度锁死招式进度(整段clip映射招式时长, 拳头必落判定窗)
	var busy := state == ATTACK or state == MOBILITY
	if busy and _ap != null and _anim_now != "" and runner != null and OS.get_environment("NOLOCK") == "":
		var clip: Animation = _ap.get_animation(_anim_now)
		if clip != null and clip.length > 0.01:
			var f: Dictionary = runner.move.get("frames", {})
			var tot := (float(f.get("startup", 4)) + float(f.get("active", 3)) + float(f.get("recovery", 8))) / 60.0
			_ap.seek(clip.length * clampf(runner._t / maxf(tot, 0.01), 0.0, 0.999))
			_anim_locked = true
	elif _anim_locked and not busy:
		_anim_locked = false
		if _ap != null:
			_ap.play(_anim_now)
	# E9-B: 状态→动画映射
	match state:
		DEAD: _set_anim("dead")
		KNOCKDOWN: _set_anim("dead")
		STAGGER: _set_anim("hit")
		ATTACK: _set_anim("attack")
		MOVE: _set_anim("move")
		MOBILITY: _set_anim("move")
		_: _set_anim("idle")
	# E5 抗击槽恢复
	if knock_resist < knock_resist_max:
		if _kr_wait > 0.0:
			_kr_wait -= delta
		else:
			knock_resist = minf(knock_resist_max, knock_resist + knock_resist_max * delta / maxf(0.1, float(impulse_cfg()["recover_full_s"])))
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, float(cooldowns[k]) - delta)
	_tick_statuses(delta)
	match state:
		DEAD:
			velocity2 = Vector2.ZERO
		KNOCKDOWN:
			velocity2 = Vector2.ZERO
			if state_t <= 0.0:
				state = IDLE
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
		MOBILITY:
			velocity2 = Vector2.ZERO
			runner.advance(delta)
			if swing_open:
				_try_hits()
			if runner.phase == "active":
				_mob_advance()
			elif runner.phase == "done" and mob_qte_t <= 0.0:
				state = IDLE
			if mob_qte_t > 0.0:
				mob_qte_t -= delta
				if mob_qte_t <= 0.0:
					if runner.phase == "done":
						state = KNOCKDOWN
						state_t = 0.4
					else:
						_mob_knock()
		MOVE:
			_step_move(delta, in_tree)
			_check_engage()
		IDLE:
			velocity2 = Vector2.ZERO
			_check_engage()
	if kb.length() > 1.0:
		position += Vector3(kb.x, 0.0, kb.y) * delta
		_knocked = true
		kb = kb * exp(-float(impulse_cfg()["kb_decay"]) * delta)
	elif kb != Vector2.ZERO:
		kb = Vector2.ZERO
	if in_tree:
		velocity.x = velocity2.x
		velocity.z = velocity2.y
		if not is_on_floor():
			velocity.y -= 22.0 * delta
		move_and_slide()
		_visual(delta)
	else:
		position += Vector3(velocity2.x, 0.0, velocity2.y) * delta

func _ai_think(delta: float) -> void:
	_ai_t -= delta
	if _ai_t > 0.0:
		return
	if OS.get_environment("AI_DEBUG") != "":
		print("AI_THINK id=", data.get("id", "?"), " state=", state, " ai_t0=", _ai_t + delta)
	var prefs: Array = data.get("ai", {}).get("prefs", [])
	_ai_t = float(data.get("ai", {}).get("think_interval_s", 0.4))
	if ai_target == null or ai_target.state == DEAD:
		return
	if state in [DEAD, STAGGER, KNOCKDOWN, HITLIGHT, ATTACK, MOBILITY]:
		return  # 忙时不决策(状态机自身接管)
	var d3: Vector3 = ai_target.position - position
	d3.y = 0.0
	var dist := d3.length()
	for p in prefs:
		var w := String(p.get("when", ""))
		if w == "target_stagger" and ai_target.state == ai_target.STAGGER:
			if not start_attack(String(p.get("move", ""))):
				continue
			return
		elif w == "out_of_range" and dist > attack_range():
			move_to(ai_target.position, "ai")
			return
		elif w == "in_range" and dist <= attack_range():
			var roll: Dictionary = p.get("roll", {})
			var keys := roll.keys()
			if keys.is_empty():
				continue
			var pick: String = String(keys[0])
			var total := 0.0
			for k in keys:
				total += float(roll[k])
			var r := _ai_rng.randf() * total
			var acc := 0.0
			for k in keys:
				acc += float(roll[k])
				if r <= acc:
					pick = k
					break
			var okp := start_attack(String(pick))
			if OS.get_environment("AI_DEBUG") != "":
				print("AI_ROLL pick=", pick, " ok=", okp, " cd=", cooldowns)
			if okp:
				return

func _step_move(delta: float, in_tree: bool) -> void:
	var base := position if not in_tree else global_position
	var to := move_target - base
	to.y = 0.0
	if to.length() <= STOP_DIST:
		state = IDLE
		return
	var dir2 := Vector2(to.x, to.z).normalized()
	velocity2 = dir2 * speed
	facing = dir2.normalized()
	if not in_tree:
		position += Vector3(velocity2.x, 0.0, velocity2.y) * delta

func _check_engage() -> void:
	if attack_target == null or attack_target.state == DEAD:
		return
	var d3: Vector3 = attack_target.position - position
	var dist := Vector2(d3.x, d3.z).length()
	if dist <= attack_range():
		facing = Vector2(d3.x, d3.z).normalized()
		start_attack(basic_attack_id())
	else:
		move_target = attack_target.position
		state = MOVE

func _mob_advance() -> void:
	var su: float = float(mob_move["frames"]["startup"]) / 60.0
	var ac: float = float(mob_move["frames"]["active"]) / 60.0
	var t: float = clampf((runner._t - su) / maxf(ac, 0.001), 0.0, 1.0)
	var d2: Vector2 = preload("res://scripts/core/trajectory_math.gd").position_at(mob_move, t, mob_total)
	var p2: Vector2 = Vector2(mob_from.x, mob_from.z) + mob_dir * d2.x + mob_perp * d2.y
	var np := Vector3(p2.x, maxf(0.8, position.y), p2.y)
	var wall_bounce: bool = mob_move.get("trajectory", {}).get("wall_bounce", false)
	if (not mob_bounced) and wall_bounce and is_inside_tree():
		var vel := np - position
		if vel.length() > 0.001:
			var q := PhysicsRayQueryParameters3D.create(position + Vector3(0, 0.5, 0), np + Vector3(0, 0.5, 0) + vel.normalized() * 0.3)
			q.collision_mask = 2
			q.exclude = [get_rid()]
			var hit = get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				mob_bounced = true
				var n: Vector3 = hit["normal"]
				mob_dir = reflect2(mob_dir, Vector2(n.x, n.z))
				mob_perp = Vector2(-mob_dir.y, mob_dir.x)
				mob_from = position
				mob_total = mob_total * (1.0 - t)
	var fdelta := Vector2(np.x - position.x, np.z - position.z)
	if fdelta.length() > 0.001:
		facing = fdelta.normalized()
	position = np

static func traj_pos(md: Dictionary, t: float, total: float) -> Vector2:
	return preload("res://scripts/core/trajectory_math.gd").position_at(md, t, total)

static func reflect2(d: Vector2, n: Vector2) -> Vector2:
	var nn := n.normalized()
	return d - 2.0 * d.dot(nn) * nn

func _try_hits() -> void:
	if kb_pool <= 0.0:
		if state == MOBILITY:
			state = IDLE
			runner.active = false
		return
	var mid := String(runner.move.get("id", "")) if runner != null else ""
	var m := move_def(mid)
	if m.is_empty():
		return
	var hb: Dictionary = m.get("hitbox", {})
	# B: 关键帧判定区表(有则按当前active进度取段)
	var hbs: Array = m.get("hitboxes", [])
	if not hbs.is_empty():
		var su0 := float(m.get("frames", {}).get("startup", 4)) / 60.0
		var ac0 := float(m.get("frames", {}).get("active", 3)) / 60.0
		var prog := clampf((runner._t - su0) / maxf(ac0, 0.001), 0.0, 0.999)
		for seg in hbs:
			if prog >= float(seg.get("t", 0)):
				hb = seg
	var HS = preload("res://scripts/core/hit_solver.gd")
	var cands: Array = []
	if scene_ref != null:
		for node in scene_ref.get_children():
			if "state" in node and node != self and node.state != node.DEAD and node.group != group and not swing_hit_ids.has(node.get_instance_id()):
				cands.append(node)
	else:
		if attack_target != null and attack_target.state != attack_target.DEAD and attack_target.group != group and not swing_hit_ids.has(attack_target.get_instance_id()):
			cands.append(attack_target)
		# 裸模拟补腿(11-16冒烟门抓到): AI敌人用 ai_target 不用 attack_target, 否则树外永远并不到人
		if ai_target != null and ai_target != attack_target and ai_target.state != ai_target.DEAD and ai_target.group != group and not swing_hit_ids.has(ai_target.get_instance_id()):
			cands.append(ai_target)
	for node in cands:
		var tgt: Vector3 = node.global_position if node.is_inside_tree() else node.position
		var me: Vector3 = global_position if is_inside_tree() else position
		# 雷②焊响: anchor=weapon 用真武器挂点当判定圆心(剑在哪从哪砍)
		if String(hb.get("anchor", "")) == "weapon" and weapon_anchor != null:
			me = weapon_anchor.global_position if weapon_anchor.is_inside_tree() else weapon_anchor.position
		var shape := String(hb.get("shape", "arc"))
		var dirv := Vector3(facing.x, 0.0, facing.y)
		var d3: Vector3 = tgt - me
		d3.y = 0.0
		var in_shape := false
		if shape == "rect":
			var sz: Array = hb.get("size", [2.0, 0.5])
			in_shape = HS.point_in_rect(me, dirv, float(sz[0]), float(sz[1]), tgt)
		else:
			if d3.length() <= float(hb.get("radius", 1.4)) + 0.4:
				in_shape = HS.point_in_arc(me, dirv, float(hb.get("radius", 1.4)) + 0.4, float(hb.get("angle_deg", 140.0)), tgt)
		if not in_shape:
			continue
		swing_hit_ids[node.get_instance_id()] = true
		var dmg := float(m.get("damage", 1.0))
		var pd := float(m.get("poise_damage", 3))
		kb_pool = node.take_hit(dmg, pd, Vector2(d3.x, d3.z), kb_pool)
		var hs := float(m.get("hitstop_frames", 0)) / 60.0
		if hs > 0.0:
			_hitstop_t = hs
			node._hitstop_t = hs
		if String(m.get("type", "")) == "attack":
			inner = minf(inner_max, inner + float(m.get("refund_inner", 8)))
		hit_landed.emit(node, dmg)
		if kb_pool <= 0.0:
			if state == MOBILITY:
				state = IDLE
				runner.active = false
			return

func snap8(d: Vector2) -> Vector2:
	var a := atan2(d.y, d.x)
	var step_a := PI / 4.0
	a = round(a / step_a) * step_a
	return Vector2(cos(a), sin(a))

func _visual(delta: float) -> void:
	if body_mesh != null:
		var rn: Node3D = visual_root if visual_root != null else body_mesh
		var yaw := atan2(-facing.x, -facing.y) + visual_yaw_offset
		rn.rotation.y = lerp_angle(rn.rotation.y, yaw, minf(1.0, 20.0 * delta))
		# 击退翻滚: 绕飞行轴向侧滚(俯视可读), 停稳缓起回正
		if kb.length() > 1.0:
			rn.rotation.z += minf(3.5, kb.length()) * delta * 1.1
		elif _knocked:
			_knocked = false
		if not _knocked and kb.length() <= 1.0 and state != KNOCKDOWN and state != DEAD and absf(rn.rotation.z) > 0.02 and state != STAGGER:
			rn.rotation.z = lerp_angle(rn.rotation.z, 0.0, minf(1.0, 2.5 * delta))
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
					var blink := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.02)
					m.albedo_color = base_color.lerp(Color(1.0, 1.0, 1.0), blink)
					rn.rotation.z = sin(float(Time.get_ticks_msec()) * 0.03) * 0.16
				KNOCKDOWN:
					m.albedo_color = base_color.lerp(Color(0.6, 0.6, 0.6), 0.5)
					rn.rotation.z = lerp_angle(rn.rotation.z, 0.7, minf(1.0, 8.0 * delta))
				DEAD:
					m.albedo_color = base_color.lerp(Color(0.35, 0.35, 0.35), 0.85)
					body_mesh.scale = body_mesh.scale.lerp(Vector3(1.25, 0.22, 1.25), minf(1.0, 6.0 * delta))
				_:
					m.albedo_color = m.albedo_color.lerp(base_color, minf(1.0, 10.0 * delta))
					rn.rotation.z = lerp_angle(rn.rotation.z, 0.0, minf(1.0, 10.0 * delta))
		var swn: Node3D = sword_mesh if sword_mesh != null else swing_pivot
		if swn != null and runner != null:
			var ph: String = runner.phase if (state == ATTACK or state == MOBILITY) else ""
			var f: Dictionary = runner.move.get("frames", {}) if (state == ATTACK or state == MOBILITY) else {}
			var su: float = float(f.get("startup", 4)) / 60.0
			var ac: float = float(f.get("active", 3)) / 60.0
			var rc: float = float(f.get("recovery", 8)) / 60.0
			if ph == "startup":
				var k1 := clampf(runner._t / maxf(su, 0.01), 0.0, 1.0)
				swn.rotation.y = lerpf(0.45, 1.35, k1)
				swn.rotation.x = lerpf(0.85, -0.8, k1)
			elif ph == "active":
				var k2 := clampf((runner._t - su) / maxf(ac, 0.01), 0.0, 1.0)
				swn.rotation.y = lerpf(1.35, -1.25, k2)
				swn.rotation.x = lerpf(-0.8, 0.15, k2)
			elif ph == "recovery":
				var k3 := clampf((runner._t - su - ac) / maxf(rc, 0.01), 0.0, 1.0)
				swn.rotation.y = lerpf(-1.25, 0.45, k3)
				swn.rotation.x = lerpf(0.15, 0.85, k3)
			else:
				swn.rotation.y = lerp_angle(swn.rotation.y, 0.45, minf(1.0, 10.0 * delta))
				swn.rotation.x = lerp_angle(swn.rotation.x, 0.85, minf(1.0, 10.0 * delta))
	if wedge_mesh != null:
		wedge_mesh.rotation.y = atan2(-facing.x, -facing.y)
		var wm = wedge_mesh.material_override
		var ph3: String = runner.phase if (state == ATTACK or state == MOBILITY) and runner != null else ""
		if state == MOBILITY:
			# 轻功与普攻展示彻底分离: 扇形(普攻命中域形状)全程隐藏, 改用贴身青方块=撞碰判定体
			wedge_mesh.visible = false
			if body_box_mesh != null:
				body_box_mesh.visible = ph3 == "startup" or ph3 == "active"
		elif body_box_mesh != null:
			body_box_mesh.visible = false
		elif ph3 == "startup" and wm is StandardMaterial3D:
			wedge_mesh.visible = true
			wm.albedo_color = Color(0.2, 0.45, 1.0, 0.55)
		elif ph3 == "active" and wm is StandardMaterial3D:
			wedge_mesh.visible = true
			wm.albedo_color = Color(1.0, 0.25, 0.2, 0.6)
		else:
			wedge_mesh.visible = false
	if bar_fill != null:
		var ratio := clampf(hp / maxf(1.0, float(data["resources"]["hp"]["max"])), 0.0, 1.0)
		bar_fill.scale.x = maxf(0.001, ratio)
		bar_fill.position.x = -0.5 * (1.0 - ratio)
	if bar3_fill != null:
		var ir := clampf(inner / maxf(1.0, inner_max), 0.0, 1.0)
		bar3_fill.scale.x = maxf(0.001, ir)
		bar3_fill.position.x = -0.43 * (1.0 - ir)
	if bar2_fill != null:
		var pr := clampf(poise / maxf(1.0, poise_max), 0.0, 1.0)
		bar2_fill.scale.x = maxf(0.001, pr)
		bar2_fill.position.x = -0.43 * (1.0 - pr)
