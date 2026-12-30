class_name UnitRuntime
extends CharacterBody3D
# 统一单位运行时（蓝图一+二+四）：玩家与敌人同一台机，差异只在数据与操作源
# 可脱离场景树跑（step(delta,false)），供无头自检

enum { IDLE, MOVE, ATTACK, HITLIGHT, STAGGER, KNOCKDOWN, DEAD, MOBILITY }
const STOP_DIST := 0.3

const GRP_PROP := 0   # 布景道具(木桩类)
const GRP_HERO := 1   # 玩家侧
const GRP_FOE := 2    # 敌侧
var visuals: UnitVisuals = null
var ai: UnitAI = null
var data: Dictionary = {}
var hp := 100.0
var hp_max := 100.0  # E36-W1: 管线化生命上限(表max×等级曲线×装备)
var level := 1
var exp := 0
var stats = preload("res://scripts/core/stat_engine.gd").new()  # E37属性引擎(唯一数值底座)
var _stats_ready := false
var weapon_element := "none"  # W2: 装备武器五行覆盖层(none=用招式表)
var last_attacker = null  # E36-W1: 击杀归属(take_hit调用处回填)
signal leveled(unit, new_level: int)
var poise := 0.0

var poise_max := 0.0
var inner := 0.0
var inner_max := 0.0
var speed := 4.2
var click_radius := 0.6  # 可攻击点击半径(体型感知, _make_unit按网格实算)
var state: int = IDLE
var prev_state: int = IDLE
var state_t := 0.0
var move_target := Vector3.ZERO
var facing := Vector2(0.0, 1.0)  # E34b(主人指令): 开局默认朝南=面向镜头(验证看正面图; 游戏开场人物面向玩家)
var visual_root: Node3D = null  # 骨骼场景整体旋转用(骨+皮+武器锚点同步转), 缺省回退 body_mesh
var visual_yaw_offset := 0.0    # 资产前向轴补丁(表域 visual_yaw 传入)
var velocity2 := Vector2.ZERO
var kb := Vector2.ZERO
var statuses := {}
static var wstatus_static: Dictionary = {}  # E45五行附效表(静态一次载入, 同wuxing套路)

# AI 控制器(⑤): 只发指令, 与玩家同一台机同一接口
var is_ai := false
var ai_target = null
var _ai_t := 0.0
var _ai_rng := RandomNumberGenerator.new()

var runner = null
var attack_target = null
var swing_open := false
# E11连招链上下文(零新状态, 主人11-17批准: 命中自动推进/落空断链/2帧呼吸)
var chain_active := false
var chain_base: Dictionary = {}
var chain_idx := 0
var chain_armed := false
var chain_pending := false
var chain_pending_t := 0.0
var _knocked := false
var _hitstop_t := 0.0
var _flash_t := 0.0  # E2"叠加表现"补全(11-17主人抓洞): 受击闪光不依赖状态, 出招中挨打也闪
var _flash_dur := 0.12  # E48.1(主人"改闪白没差别"案之二): 强度归一化分母必须=本次表值(旧焊0.12=duration>0.12时前段全程饱和, 衰减曲线不吃表)
var _flash_col := Color(1, 1, 1)  # E50(主人批B): 闪色进词典(默认纯白=业界hit flash语义; 旧粉红是名实不符)
var _flash_mats: Array = []  # E50修2: 角色全部渲染材质缓存(glb多mesh节点, 只写body_mesh=半白)
var textured_hit := false  # 真3D角色走emission脉冲闪, 方块人走albedo lerp
var swing_hit_ids := {}
var cooldowns := {}
var body_mesh: MeshInstance3D = null
var base_color := Color(1, 1, 1)
var bar_fill: MeshInstance3D = null
var bar_mat: ShaderMaterial = null  # E17b: 单quad血条材质(黑框/红条/白闪shader内算)
var bar2_mat: ShaderMaterial = null
var bar3_mat: ShaderMaterial = null
var bar2_fill: MeshInstance3D = null
var bar3_fill: MeshInstance3D = null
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
static func impulse_cfg() -> Dictionary:
	return GameCfg.impulse_cfg()

# 轻功状态
var mob_move: Dictionary = {}
var mob_from := Vector3.ZERO
var mob_dir := Vector2.ZERO
var mob_total := 0.0
var mob_perp := Vector2.ZERO
var mob_amp := 0.5
var mob_freq := 2.0
var mob_bounced := false
var block_retry_t := 0.0  # E67(12-30"原地奔跑"案): 顶墙停步后短暂不再重申追击令, 防 engage 每帧把 IDLE 扳回永顶墙
var mob_qte_t := 0.0

signal hit_landed(unit, dmg)
signal died(unit)
signal bleed_tick(unit)
signal status_changed(unit, key: String, applied: bool)  # E47a: bound特效生命周期源(首次挂上=applied, 消亡=removed, 刷新不发)

func setup(d: Dictionary) -> void:
	data = d
	visuals = UnitVisuals.new()
	visuals.u = self
	ai = UnitAI.new()
	ai.u = self
	speed = float(d.get("speed", 4.2))  # 表域: 单位身份速度(铁塔汉慢/夜煞快), 缺省回退
	hp = float(d["resources"]["hp"]["max"])
	hp_max = hp
	poise_max = float(d["resources"].get("poise", {}).get("max", 0))
	poise = poise_max
	inner_max = float(d["resources"].get("inner", {}).get("max", 0))
	inner = inner_max
	knock_resist_max = float(d.get("knock_resist", 80))
	knock_resist = knock_resist_max
	group = int(d.get("group", 0))
	wuxing = String(d.get("wuxing", "none"))  # E39
	stats.set_base("defense", float(d.get("defense", 0)))  # E39-T3修: setup时序在resolve后, 单位表值权威入基值
	_anim_map = d.get("anim_map", {})
	_ai_rng.randomize()
	runner = preload("res://scripts/core/move_runner.gd").new()
	runner.phase_changed.connect(_on_phase)
	# E37: 属性引擎接管——注册表+基础值解析(唯一事实源=stats.json+单位表)
	stats.load_registry()
	stats._resolve_bases(d)
	_stats_ready = true
	_sync_level_mods()

# ---------- 状态系统（S1刷新/S2乘法/S3共用） ----------
func apply_status(key: String, dps: float, duration: float, nocleanse := false, mods := {}, hidden := false) -> void:
	if statuses.has(key):
		statuses[key]["remaining"] = duration
		statuses[key]["dps"] = dps
		statuses[key]["mods"] = mods
	else:
		statuses[key] = {"dps": dps, "remaining": duration, "tick_t": 0.5, "nocleanse": nocleanse, "mods": mods, "hidden": hidden}
		status_changed.emit(self, key, true)  # E47a: bound特效出生(刷新走上面分支不发)
	# E37: 状态=修改器提供者(业界GAS: effect→modifier); 刷新走同src替换, 到期由引擎自动撤
	if _stats_ready:
		stats.remove_modifiers_by_src("status:" + key)
		for attr in mods:
			stats.add_modifier("status:" + key, String(attr), "mult_total", float(mods[attr]) - 1.0, duration)

# E47a: 表现管线动作的执行入口(动作=词典登记, 时长等参数全来自表)
func _apply_flash_visual() -> void:
	# E50修2(终验图: 只有头变白): glb角色有多个mesh节点(body_mesh只是其一)——闪要写遍visual_root全部材质
	if _flash_mats.is_empty():
		var rootn: Node = visual_root if visual_root != null else body_mesh
		if rootn == null:
			return
		var stackf: Array = [rootn]
		while not stackf.is_empty():
			var ndf = stackf.pop_back()
			stackf.append_array(ndf.get_children())
			if ndf is MeshInstance3D and ndf.material_override != null and String(ndf.name) != "OLPX_" + String(ndf.name):
				# 描边壳(名字OLPX前缀)闪时同步染白=剪影完整
				_flash_mats.append(ndf.material_override)
		if body_mesh != null and body_mesh.material_override != null and not _flash_mats.has(body_mesh.material_override):
			_flash_mats.append(body_mesh.material_override)
	var ms: Array = _flash_mats
	for mi in ms:
		_flash_one_mat(mi)

func _flash_one_mat(m) -> void:
	if m == null:
		return
	if m is StandardMaterial3D:
		if _flash_t > 0.0:
			var k: float = clampf(_flash_t / _flash_dur, 0.0, 1.0)
			m.emission_enabled = true
			m.emission = _flash_col * k * 2.2
			# 贴图角色albedo是乘法器(1,1,1=原样): 向闪色推=提亮; 方块人从base_color混
			if textured_hit:
				m.albedo_color = Color(1, 1, 1).lerp(_flash_col, k * 0.5)
			else:
				m.albedo_color = base_color.lerp(_flash_col, k * 0.9)
		else:
			m.emission = Color(0, 0, 0)
			if textured_hit:
				m.albedo_color = Color(1, 1, 1)
	elif m is ShaderMaterial:
		if _flash_t > 0.0:
			var kf: float = clampf(_flash_t / _flash_dur, 0.0, 1.0)
			m.set_shader_parameter("hit_flash", kf * 0.92)
			m.set_shader_parameter("hit_color", Vector3(_flash_col.r, _flash_col.g, _flash_col.b))
		else:
			m.set_shader_parameter("hit_flash", 0.0)

func pres_flash(dur: float, col := Color(1, 1, 1)) -> void:
	_flash_t = dur
	_flash_dur = maxf(dur, 0.01)
	_flash_col = col

func pres_emit_number(dmg: float, kind: String, elem: String) -> void:
	damage_number.emit(self, dmg, kind, elem)

func pres_hitstop(sec: float) -> void:
	if sec > 0.0:
		_hitstop_t = sec

func has_status(key: String) -> bool:
	return statuses.has(key)

func purge_status(key: String) -> void:
	if statuses.has(key) and not statuses[key]["nocleanse"]:
		statuses.erase(key)
		status_changed.emit(self, key, false)  # E47a: 驱散=bound退场
		if _stats_ready:
			stats.remove_modifiers_by_src("status:" + key)

func stat_mult(attr: String, base: float) -> float:
	# E37: 委托属性引擎(签名冻结=消费方零改动)。乘区类属性(attack/damage_taken)base=1.0注册, 结果逐位等价旧管线
	if _stats_ready:
		return base * float(stats.get_final(attr))
	var m := base
	m *= _level_mult(attr)
	for k in statuses:
		var mods: Dictionary = statuses[k]["mods"]
		if mods.has(attr):
			m *= float(mods[attr])
	return m

func set_equip_mods(d: Dictionary) -> void:
	# E37契约: 装备系统(W2)唯一入口——换装=换修改器, 永不直接写属性
	if not _stats_ready:
		return
	stats.remove_modifiers_by_src("equip")
	for attr in d:
		stats.add_modifier("equip", String(attr), "mult_base", float(d[attr]) - 1.0)

static var growth_cfg: Dictionary = {}
func _level_mult(attr: String) -> float:
	if growth_cfg.is_empty():
		var gj = TableIO.load_json("res://data/config/growth.json")
		if gj != null:
			growth_cfg = gj
	var curve: Array = growth_cfg.get("player", {}).get("curve", {}).get(attr, [])
	if curve.is_empty() or level < 1 or level > curve.size():
		return 1.0
	return float(curve[level - 1])

func add_exp(n: int) -> void:
	# E36-W1: 经验入账+升级(玩家专用; 敌人暂留Lv1)
	if n <= 0:
		return
	exp += n
	var thresholds: Array = growth_cfg.get("player", {}).get("exp_to_level", [])
	while thresholds.size() >= 10 and level < thresholds.size() and exp >= int(thresholds[level]):
		level += 1
		_recalc_stats()
		leveled.emit(self, level)

func _sync_level_mods() -> void:
	# E37: 等级=一组永久修改器(升/降=替换, 业界GAS infinite effect语义)
	if not _stats_ready:
		return
	stats.remove_modifiers_by_src("level")
	var pairs := {"attack": "attack", "hp_max": "hp", "poise_max": "poise", "speed": "speed"}
	for attr in pairs:
		var v := _level_mult(pairs[attr])
		if absf(v - 1.0) > 0.0001:
			stats.add_modifier("level", String(attr), "mult_base", v - 1.0)

func _recalc_stats() -> void:
	_sync_level_mods()
	if _stats_ready:
		var new_max: float = stats.get_final("hp_max")
		if new_max > hp_max:
			hp += new_max - hp_max  # 升级补足增量(不满血回, 手感连续)
		hp_max = new_max
		poise_max = stats.get_final("poise_max")
		poise = minf(poise, poise_max)
		speed = stats.get_final("speed")
		return
	var new_max2 := float(data["resources"]["hp"]["max"]) * _level_mult("hp")
	if new_max2 > hp_max:
		hp += new_max2 - hp_max
	hp_max = new_max2
	poise_max = float(data["resources"].get("poise", {}).get("max", 0)) * _level_mult("poise")
	poise = minf(poise, poise_max)
	speed = float(data.get("speed", 4.2)) * _level_mult("speed")

func _tick_statuses(delta: float) -> void:
	if _stats_ready:
		stats.tick(delta)  # E37: 计时修改器到期自动撤(状态生命周期归引擎管)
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
				# E45: DoT跳伤走take_hit(受防减/闪白/死亡结算/飘字全复用, 零击退零韧性)
				take_hit(float(st["dps"]) * 0.5, 0.0, Vector2.ZERO, 0.0, "none")
				bleed_tick.emit(self)
				if hp <= 0.0:
					dead_now = true
				if hp <= 0.0:
					dead_now = true
		if st["remaining"] <= 0.0:
			statuses.erase(k)
			status_changed.emit(self, k, false)  # E47a: 到期=bound退场
	if dead_now:
		state = DEAD
		died.emit(self)

# ---------- 招式查询 ----------
func attach_anim(ap, amap: Dictionary) -> void:
	_ap = ap
	_anim_map = amap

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
	var hb: Dictionary = m.get("hitbox", {})
	if String(hb.get("shape", "")) == "rect":
		return float((hb.get("size", [2.0, 0.5]) as Array)[0]) - 0.2
	return float(hb.get("radius", 1.5)) - 0.2

var weapon_anchor: Node3D = null  # 真武器挂点(hitbox anchor=weapon 消费; 11-16盘点雷②焊响)
var anchors := {}  # E52b挂点公约(主人12-08): 名字→纯定位节点(三不: 不渲染/不碰撞/不响应射线); 招式anchor字段按名索引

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
	# 打断=分类取消矩阵(蓝图二原案"白名单按分类, 禁逐招手配"; 11-17安检门逮出category无主后归位)
	if state == ATTACK and runner != null:
		var cat := String(runner.move.get("category", ""))
		var cm: Dictionary = GameCfg.style_cfg().get("cancel_matrix", {})
		if cat in cm and not bool(cm[cat]):
			return false
	attack_target = null
	move_target = p
	state = MOVE
	chain_active = false
	return true

func order_attack(target, source := "script") -> bool:
	if not _accept(source):
		return false
	if state == DEAD or state == STAGGER or state == KNOCKDOWN or target == null:
		return false
	if target.state == target.DEAD:
		return false  # 第三层补洞(14:05): 死亡目标不进命令槽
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
	if m.get("combo", []) is Array and (m.get("combo", []) as Array).size() > 1:
		chain_active = true
		chain_base = m
		chain_idx = 0
		chain_armed = false
		chain_pending = false
		_begin_segment(m, 0)
		return true
	runner.start(m)
	return true

func _begin_segment(base: Dictionary, idx: int) -> void:
	# 段数据=基础招式+combo[idx]覆盖(frames逐键覆盖), 交给runner当有效move(_try_hits读runner.move)
	var seg: Dictionary = base.duplicate(true)
	var combo: Array = base.get("combo", [])
	if idx < combo.size():
		var ov: Dictionary = combo[idx]
		for k in ov:
			if k == "frames":
				var fr: Dictionary = seg.get("frames", {}).duplicate()
				for fk in ov[k]:
					fk = String(fk)
					fr[fk] = ov[k][fk]
				seg["frames"] = fr
			else:
				seg[k] = ov[k]
	kb_pool = float(seg.get("knockback", 0))
	swing_hit_ids.clear()
	runner.start(seg)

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
	chain_active = false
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

func respond(source := "script") -> bool:
	if not _accept(source):
		return false
	if state == MOBILITY and mob_qte_t > 0.0:
		mob_qte_t = 0.0
		return true
	return false

# ---------- 受击 ----------
signal damage_number(unit, amount: float, kind: String, elem: String)  # E39i: 带攻击五行(徽记图标)
var wuxing := "none"
var wuxing_cfg: Dictionary = {}

static var wuxing_static: Dictionary = {}

func _wuxing_mult(atk_elem: String) -> float:
	# E39.2五行倍率: 查表O(1)(克+30/被克-25/其余1.0), 表=wuxing.json
	# E39b修复(全闸复跑逮住): 敌人AI调用take_hit不传element(默认none)→旧版惰性加载永不触发, 结算静默走100/100默认——静态加载一次, 全员共享
	if wuxing_static.is_empty():
		var wj = TableIO.load_json("res://data/config/wuxing.json")
		if wj != null:
			wuxing_static = wj
	wuxing_cfg = wuxing_static
	var ke: Dictionary = wuxing_cfg.get("ke", {})
	if atk_elem == "none" or wuxing == "none" or atk_elem == wuxing:
		return float(wuxing_cfg.get("mult_neutral", 1.0))
	if String(ke.get(atk_elem, "")) == wuxing:
		return float(wuxing_cfg.get("mult_ke", 1.3))  # 我克它
	if String(ke.get(wuxing, "")) == atk_elem:
		return float(wuxing_cfg.get("mult_kebei", 0.75))  # 它克我
	return float(wuxing_cfg.get("mult_neutral", 1.0))

func take_hit(dmg: float, poise_dmg: float, from_dir := Vector2.ZERO, kb_amount := 0.0, atk_elem := "none") -> float:
	if state == DEAD:
		return kb_amount
	var remain_kb := kb_amount
	# E39.1防御减伤(比值型, 业界标准收益递减): mit=def/(def+K), K=100表配
	var defv: float = stats.get_final("defense") if _stats_ready else 0.0
	_wuxing_mult("none")  # 确保静态表已加载
	var Kv: float = float(wuxing_cfg.get("defense_K", 100.0))
	var mit := defv / maxf(1.0, defv + Kv)
	var wm := _wuxing_mult(atk_elem)
	var final_dmg := dmg * (1.0 - mit) * wm * stat_mult("damage_taken", 1.0)
	var kind := "ke" if wm > 1.05 else ("kebei" if wm < 0.95 else "normal")
	# E45(主人12-04): 克制命中挂攻方五行状态(灼烧/中毒/迟缓/破甲/虚弱), 参数全表驱动
	if kind == "ke" and atk_elem != "none":
		if wstatus_static.is_empty():
			var sj = TableIO.load_json("res://data/config/wuxing_status.json")
			if sj != null:
				wstatus_static = sj
		var sd: Dictionary = wstatus_static.get("statuses", {}).get(atk_elem, {})
		if not sd.is_empty():
			apply_status(String(sd["key"]), float(sd.get("dps", 0.0)), float(sd.get("dur_s", 3.0)), false, sd.get("mod", {}))
	# E47a(主人批): 表现管线——闪白/飘字/音效由presentation.json注册, 逻辑不再直接演
	Pres.trigger(null, "on_hit", {"unit": self, "dmg": final_dmg, "kind3": kind, "elem": atk_elem})
	if not is_ai:
		Pres.trigger(null, "on_player_hurt", {"unit": self})  # E63: 玩家受击独立事件(闷响; 玩家=非AI单位)
	hp = maxf(0.0, hp - final_dmg)
	if dmg > 0.0 or poise_dmg > 0.0:
		pass  # E47a: 闪白/飘字表现已迁presentation.json(on_hit管线), 见下trigger
	poise -= poise_dmg
	# E5: 击打量 vs 抗击槽, 一条减法
	_kr_wait = float(impulse_cfg()["recover_delay_s"])
	if kb_amount > knock_resist:
		var excess: float = kb_amount - knock_resist
		remain_kb = excess
		knock_resist = 0.0
		if from_dir.length() > 0.01:
			kb = from_dir.normalized() * excess * float(impulse_cfg()["meter_per_point"]) * float(impulse_cfg()["kb_launch_gain"])  # P0-2: 起飞倍率与衰减率分家
		if state == MOBILITY:
			_mob_knock()
	else:
		remain_kb = 0.0
		knock_resist -= kb_amount
	if poise <= 0.0 and state != STAGGER and state != MOBILITY:
		poise = 0.0
		state = STAGGER
		chain_active = false
		state_t = 0.8
		var pob: Dictionary = data.get("poise_on_break", {})
		var bd := float(pob.get("bleed_dps", 0.0))
		if bd > 0.0:
			apply_status("出血", bd, 1.5, true, {})
		apply_status("易伤", 0.0, 0.8, false, {"damage_taken": float(pob.get("damage_taken_mult", 1.25))}, true)  # E45.2(主人"stagger value正常吗"): 内部窗口状态hidden=true不显形; key中文化
		Pres.trigger(null, "on_poise_break", {"unit": self})  # E47a: 破韧表现(闪0.25)进表
	elif state != STAGGER and state != KNOCKDOWN and state != MOBILITY:
		if state == IDLE or state == MOVE:
			prev_state = state
			state = HITLIGHT
			state_t = 0.12
	if hp <= 0.0:
		chain_active = false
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
	_flash_t = maxf(0.0, _flash_t - delta)
	# E26G1: 乙案再生已删(违R5终案, 主人11-22批复A=僵直结束直接回满, 见STAGGER收尾)
	if is_ai:
		_ai_think(delta)
	# E9-B铁律①: 攻击/轻功期间动画进度锁死招式进度(整段clip映射招式时长, 拳头必落判定窗)
	var busy := state == ATTACK or state == MOBILITY
	if busy and _ap != null and _anim_now != "" and runner != null and OS.get_environment("NOLOCK") == "" and _flash_t <= 0.0:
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
		HITLIGHT: _set_anim("hit")  # E53(主人12-08真机逮住): 轻受击态动画映射缺席→落default idle=挨打没反应; 玩家高抗击常停此态=最明显
		ATTACK:
			var sa := ""
			if chain_active and runner != null and _flash_t <= 0.0:
				sa = String(runner.move.get("anim", ""))
			if sa != "" and _anim_map.has(sa):
				_set_anim(sa)
			else:
				_set_anim("attack")
		MOVE: _set_anim("move")
		MOBILITY: _set_anim("move")
		_: _set_anim("idle")
	# E2"叠加表现"补全(11-17主人第二刀): 出招中挨打→动画层临时切受击clip, 逻辑帧照常=不夺权
	if state == ATTACK and _flash_t > 0.0:
		_set_anim("hit")
	# v19(主人14:17): 击飞滑行全程放受击动画(Reaction), 治"站着滑翔"; KNOCKDOWN/DEAD/MOBILITY自有动画不抢
	if kb.length() > 1.0 and state != KNOCKDOWN and state != DEAD and state != MOBILITY:
		_set_anim("hit")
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
			if chain_active:
				if chain_pending:
					chain_pending_t -= delta
					if chain_pending_t <= 0.0:
						chain_pending = false
						chain_armed = false
						_begin_segment(chain_base, chain_idx)
				elif runner.phase == "done":
					# 11-17延伸: 链中途目标阵亡→段边界即断(链不为尸体续航, 正在挥的段=承诺保留)
					var ctgt = attack_target if attack_target != null else ai_target
					if ctgt != null and ctgt.state == ctgt.DEAD:
						attack_target = null
						chain_active = false
						state = IDLE
					var cnum: Array = chain_base.get("combo", [])
					if chain_active and chain_armed and chain_idx + 1 < cnum.size():
						chain_idx += 1
						chain_pending = true
						chain_pending_t = 2.0 / 60.0  # 待判②定案: 2帧呼吸
					else:
						chain_active = false  # 尾段完成或落空断链(待判①)
						state = IDLE
			elif runner.phase == "done":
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
	block_retry_t = maxf(0.0, block_retry_t - delta)
	if kb.length() > 1.0:
		# E67(12-30): 击退直赋position同样穿墙(与滑步同病)——前方4帧探量有墙则击退被墙吃掉
		var _kb_hit := false
		if is_inside_tree():
			var qk := PhysicsRayQueryParameters3D.create(position + Vector3(0, 0.5, 0), position + Vector3(kb.x, 0.0, kb.y) * delta * 4.0 + Vector3(0, 0.5, 0))
			qk.collision_mask = 1
			qk.exclude = [get_rid()]
			_kb_hit = not get_world_3d().direct_space_state.intersect_ray(qk).is_empty()
		if _kb_hit:
			kb = Vector2.ZERO
		else:
			position += Vector3(kb.x, 0.0, kb.y) * delta
			_knocked = true
			kb = kb * exp(-float(impulse_cfg()["kb_decay"]) * delta)
	elif kb != Vector2.ZERO:
		kb = Vector2.ZERO
	if in_tree:
		var _before := global_position
		velocity.x = velocity2.x
		velocity.z = velocity2.y
		if not is_on_floor():
			velocity.y -= 22.0 * delta
		move_and_slide()
		# E67(主人12-30判"原地奔跑"): 顶墙停步——v324此修复写进了player_unit.gd, 但玩家实体是UnitRuntime=死文件修复从未生效.
		# 判据=实际位移远小于指令位移(顶墙; 贴墙滑行位移正常不误伤)
		if state == MOVE and delta > 0.0:
			var _intended := Vector2(velocity2.x, velocity2.y).length() * delta
			var _moved := Vector2(global_position.x - _before.x, global_position.z - _before.z).length()
			if _intended > 0.02 and _moved < _intended * 0.25:
				state = IDLE
				block_retry_t = 0.4
		_visual(delta)
	else:
		position += Vector3(velocity2.x, 0.0, velocity2.y) * delta

func _visual(delta: float) -> void:
	visuals.tick(delta)
	_apply_flash_visual()  # E50(主人批B): 闪渲染独立末层——unit_visuals旧闪码埋在嵌套条件里从未执行(probe_mat2实锤emission恒0), 不再考古, 直写材质=最后覆盖层

func _set_anim(state_key: String) -> void:
	visuals.set_anim(state_key)

func _ai_think(delta: float) -> void:
	ai.think(delta)

func _step_move(delta: float, in_tree: bool) -> void:
	# E28h调试钩子(DIAG_NO_MOVE=冻结推进只留动画, 沸腾案定位用, 不影响正常出厂)
	if OS.get_environment("DIAG_NO_MOVE") != "":
		return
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
	if attack_target == null:
		return
	if attack_target.state == attack_target.DEAD:
		# 主人13:53规则: 目标阵亡=指令作废(清令停追, 不再押着旧目标走向尸体)
		attack_target = null
		state = IDLE
		return
	var d3: Vector3 = attack_target.position - position
	var dist := Vector2(d3.x, d3.z).length()
	if dist <= attack_range():
		facing = Vector2(d3.x, d3.z).normalized()
		start_attack(basic_attack_id())
	else:
		if block_retry_t > 0.0:
			return  # E67: 刚顶过墙=0.4s内不再重申追击(否则每帧被扳回MOVE=永顶墙死循环)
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
	var halted := false
	if is_inside_tree():
		var vel := np - position
		if vel.length() > 0.001:
			# E67(主人12-30二判边缘案): 射线对**所有**轻功滑步恒开——旧逻辑只对有wall_bounce字段的招式才查,
			# 一苇(Q,最常用)没配该字段=零检查=position直赋穿墙坠界. 主人看到的"边缘反弹"=出界保护拉回, "地图下方"=穿墙坠落
			var q := PhysicsRayQueryParameters3D.create(position + Vector3(0, 0.5, 0), np + Vector3(0, 0.5, 0) + vel.normalized() * 0.3)
			q.collision_mask = 1  # 12-29大案: 旧值2=场景里根本没有碰撞层2的物体! 射线永远空手
			q.exclude = [get_rid()]
			var hit = get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var n: Vector3 = hit["normal"]
				var hp: Vector3 = hit["position"]
				var col = hit.get("collider")
				var boundary: bool = col != null and (col as Node).is_in_group("boundary")
				if boundary or mob_bounced or not wall_bounce:
					# 界墙=贴脸即停(主人裁定: 边缘不许反弹不许出图); 内墙二次撞/无反弹招式=停
					position = Vector3(hp.x + n.x * 0.35, position.y, hp.z + n.z * 0.35)
					mob_from = position
					mob_total = 0.0
					halted = true
				else:
					mob_bounced = true
					mob_dir = reflect2(mob_dir, Vector2(n.x, n.z))
					mob_perp = Vector2(-mob_dir.y, mob_dir.x)
					position = Vector3(hp.x + n.x * 0.35, position.y, hp.z + n.z * 0.35)  # v326: 反弹帧也钳到墙面, 旧版直赋np=半截卡进墙里=后续"卡住"
					mob_from = position
					mob_total = mob_total * (1.0 - t)
					# E66v324(主人12-29判"反弹后卡住"): 反弹改向后新方向仍撞墙(贴角/平行墙)=立即停, 不连环反弹
					var q2 := PhysicsRayQueryParameters3D.create(position + Vector3(0, 0.5, 0), position + Vector3(mob_dir.x, 0, mob_dir.y) * 0.6 + Vector3(0, 0.5, 0))
					q2.collision_mask = 1
					q2.exclude = [get_rid()]
					if not get_world_3d().direct_space_state.intersect_ray(q2).is_empty():
						mob_total = 0.0
					# W4-A(E12窄巷机制): 区内反弹后距离加成(rebound_dist, 表驱动, 巷外=0不受影响)
					if scene_ref != null and scene_ref.has_method("region_bonus_at"):
						var rb: float = float(scene_ref.region_bonus_at(position, "rebound_dist"))
						if rb > 0.0:
							mob_total *= 1.0 + rb
	var fdelta := Vector2(np.x - position.x, np.z - position.z)
	if not halted and fdelta.length() > 0.001:
		facing = fdelta.normalized()
	if not halted:
		position = np

static func traj_pos(md: Dictionary, t: float, total: float) -> Vector2:
	return preload("res://scripts/core/trajectory_math.gd").position_at(md, t, total)

static func reflect2(d: Vector2, n: Vector2) -> Vector2:
	var nn := n.normalized()
	return d - 2.0 * d.dot(nn) * nn

func _resolve_zone_anchor(hb: Dictionary) -> Dictionary:
	# E52b(主人12-08批): 判定区定位四值域——body(身)/挂点名(weapon等)/static(偏移)/path预留; 三不红线: 锚点必须纯定位节点
	var a := String(hb.get("anchor", "body"))
	var my_pos: Vector3 = global_position if is_inside_tree() else position
	var face_dir := Vector3(facing.x, 0.0, facing.y)
	if a == "body" or a == "":
		return {"pos": my_pos, "dir": face_dir}
	if a == "static":
		var off: Array = hb.get("offset", [0.0, 0.0, 1.5])
		var p := my_pos + face_dir * float(off[2]) + Vector3.UP * float(off[1]) + Vector3(face_dir.z, 0.0, -face_dir.x) * float(off[0])
		return {"pos": p, "dir": face_dir.rotated(Vector3.UP, deg_to_rad(float(hb.get("dir_angle", 0.0))))}
	# 挂点域: weapon=主挂点, 其余查anchors字典
	var nd: Node3D = weapon_anchor if a == "weapon" else anchors.get(a, null)
	if nd == null and a == "weapon" and anchors.has("weapon"):
		nd = anchors["weapon"]
	if nd == null:
		# 发布=硬失败(零静默); 开发/裸测=大声警告+身体兜底(测试单元无武器是合法形态, 红线不拦测试)
		push_warning("E52b锚点缺失: 单位'" + name + "'的招式引用锚点'" + a + "'无此挂点, 开发模式兜底用身体位")
		if not OS.is_debug_build():
			assert(false, "E52b硬失败: 锚点'" + a + "'缺失(发布路径零静默)")
		return {"pos": my_pos, "dir": face_dir}
	assert(not (nd is MeshInstance3D) and not (nd is CollisionObject3D) and not (nd is Decal), "E52b三不红线: 锚点必须纯定位节点(不渲染/不碰撞/不射线), 收到=" + nd.get_class())
	var dirv := face_dir
	if String(hb.get("follow", "facing")) == "basis":
		dirv = -nd.global_transform.basis.z  # 朝向全焊: 扇随挂点前向(-Z=刀刃约定向)
		dirv.y = 0.0
	return {"pos": nd.global_position if nd.is_inside_tree() else nd.position, "dir": dirv}

func _try_hits() -> void:
	if runner == null:
		return
	var m: Dictionary = runner.move  # E11: 有效段数据(含combo覆盖)
	if m.is_empty():
		return
	# E52b拆雷(主人"攻击招式不必有模型"逼出的结构墙): 击退预算耗尽只该关闭"有击退招"的判定窗,
	# 旧版kb_pool<=0一刀切return=零击退招(掌法/震波/剑气)永远打空——判定资格与击退预算解耦
	if kb_pool <= 0.0 and float(m.get("knockback", 0.0)) > 0.0:
		if state == MOBILITY:
			state = IDLE
			runner.active = false
		return
	# E52b(主人12-08批): 判定区列表化——hitboxes两种mode: evolve=按t取最后段(E9旧语义逐位不变) | parallel=所有到时段并列多区(各区独立防重/系数)
	var zones: Array = []
	var hbs: Array = m.get("hitboxes", [])
	if not hbs.is_empty():
		var su0 := float(m.get("frames", {}).get("startup", 4)) / 60.0
		var ac0 := float(m.get("frames", {}).get("active", 3)) / 60.0
		var prog := clampf((runner._t - su0) / maxf(ac0, 0.001), 0.0, 0.999)
		var live: Array = []
		var last: Dictionary = {}
		for zi in hbs.size():
			var seg: Dictionary = hbs[zi]
			if prog >= float(seg.get("t", 0)):
				if not seg.has("id"):
					seg = seg.duplicate(); seg["id"] = "hb%d" % zi
				live.append(seg)
				last = seg
		if String(hbs[0].get("mode", "evolve")) == "parallel":
			zones = live
		elif not last.is_empty():
			zones = [last]
	else:
		var hb0: Dictionary = m.get("hitbox", {})
		if not hb0.is_empty():
			hb0 = hb0.duplicate(); hb0["id"] = "main"
			zones = [hb0]
	if zones.is_empty():
		return
	var HS = preload("res://scripts/core/hit_solver.gd")
	var cands: Array = []
	if scene_ref != null:
		for node in scene_ref.get_children():
			if "state" in node and node != self and node.state != node.DEAD and node.group != group:
				cands.append(node)
	else:
		if attack_target != null and attack_target.state != attack_target.DEAD and attack_target.group != group:
			cands.append(attack_target)
		# 裸模拟补腿(11-16冒烟门抓到): AI敌人用 ai_target 不用 attack_target, 否则树外永远并不到人
		if ai_target != null and ai_target != attack_target and ai_target.state != ai_target.DEAD and ai_target.group != group:
			cands.append(ai_target)
	for zone in zones:
		var hb: Dictionary = zone
		for node in cands:
			if swing_hit_ids.has("%s|%d" % [String(hb.get("id", "main")), node.get_instance_id()]):
				continue  # E52b独立防重: 键=区id|敌id(剑扇一刀一次+震波一次)
			var tgt: Vector3 = node.global_position if node.is_inside_tree() else node.position
			var anchor_r: Dictionary = _resolve_zone_anchor(hb)
			var me: Vector3 = anchor_r["pos"]
			var shape := String(hb.get("shape", "arc"))
			var dirv: Vector3 = anchor_r["dir"]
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
			swing_hit_ids["%s|%d" % [String(hb.get("id", "main")), node.get_instance_id()]] = true
			if chain_active:
				chain_armed = true
			var dmg := float(m.get("damage", 1.0)) * float(hb.get("damage_mult", 1.0)) * stat_mult("attack", 1.0)  # E36-W1攻乘区 + E52b逐条系数
			var pd := float(m.get("poise_damage", 3)) * float(hb.get("poise_mult", 1.0))
			node.last_attacker = self  # E36-W1: 击杀归属回填
			var elem := String(m.get("element", "none"))
			if weapon_element != "none":
				elem = weapon_element  # W2: 武器五行覆盖招式五行(装备喂飘字图标链, 主人12-02)
			kb_pool = node.take_hit(dmg, pd, Vector2(d3.x, d3.z), kb_pool, elem)  # E39.2: 招式五行入结算
			var hs := float(m.get("hitstop_frames", 0)) / 60.0
			Pres.trigger(null, "on_attack_connected", {"attacker": self, "victim": node, "frames": hs})  # E55: 双向定格显式入ctx
			if hs > 0.0:
				pass  # E55: 目标定格由hitstop动作victim承担
			if String(m.get("type", "")) == "attack":
				inner = minf(inner_max, inner + float(m.get("refund_inner", 8)))
			hit_landed.emit(node, dmg)
			if kb_pool <= 0.0:
				if state == MOBILITY:
					state = IDLE
					runner.active = false
				return

