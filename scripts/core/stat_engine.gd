extends RefCounted
# E37 属性引擎(StatEngine) — 对齐业界标准:
#   概念映射: Modifier=GameplayEffectModifier/GAS Aggregator; ops=add/mult_base/mult_total/override
#   (Minecraft AttributeModifier 三运算 + GAS MetaAdd/MetaMultiply 聚合); 重算=dirty-driven lazy recompute
# 契约(长期一致): 生产方只 add/remove_modifier, 消费方只 get_final/breakdown; 永不直接写属性
# 持久化原则: 只存来源(等级/装备/状态), 最终值永远是派生状态, 不落盘

var registry: Dictionary = {}          # attr_id -> 定义
var bases: Dictionary = {}             # attr_id -> 基础值(从单位数据解析)
var mods: Array = []                   # 修改器: {src, attr, op, value, ttl(<=0=无限), order}
var _dirty := true
var _finals: Dictionary = {}
var _order_i := 0
var _time := 0.0
var _next_expire := 0.0  # 群怪规模优化(主人11-28定标50-80单位): 最近到期时刻, 未到即整帧免扫

const OPS := ["add", "mult_base", "mult_total", "override"]

func load_registry(path := "res://data/config/stats.json") -> void:
	path = TableIO.resolve_path(path)
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "stats.json 读不到(发布路径零静默)")
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	assert(d != null and d.has("attributes"), "stats.json 解析失败")
	for a in d["attributes"]:
		registry[String(a["id"])] = a

func set_base(attr: String, v: float) -> void:
	bases[attr] = v
	_dirty = true

func _resolve_bases(unit_data: Dictionary) -> void:
	# base_from 解析: resources.hp.max 等点路径
	for id in registry:
		var def: Dictionary = registry[id]
		if def.has("base"):
			set_base(id, float(def["base"]))
		elif def.has("base_from"):
			var cur: Variant = unit_data
			var ok := true
			for seg in String(def["base_from"]).split("."):
				if cur is Dictionary and cur.has(seg):
					cur = cur[seg]
				else:
					ok = false
					break
			set_base(id, float(cur) if ok else float(def.get("default", 0.0)))
		else:
			set_base(id, 0.0)

# ---------- 修改器生命周期(唯一写入口) ----------
func add_modifier(src: String, attr: String, op: String, value: float, duration := 0.0) -> void:
	assert(registry.has(attr), "未注册属性: " + attr + " (宪法2: 先注册再使用)")
	assert(op in OPS, "未知运算: " + op)
	# 同源同属性同运算=替换(MC UUID语义/GAS tag替换: 刷新不叠层)
	for m in mods:
		if m["src"] == src and m["attr"] == attr and m["op"] == op:
			mods.erase(m)
			break
	_order_i += 1
	var exp_t := (_time + duration) if duration > 0.0 else 0.0
	mods.append({"src": src, "attr": attr, "op": op, "value": value, "expire": exp_t, "order": _order_i})
	if exp_t > 0.0 and (_next_expire <= 0.0 or exp_t < _next_expire):
		_next_expire = exp_t
	_dirty = true

func remove_modifiers_by_src(src: String) -> void:
	var before := mods.size()
	for i in range(mods.size() - 1, -1, -1):
		if String(mods[i]["src"]) == src:
			mods.remove_at(i)
	if mods.size() != before:
		_dirty = true
		_rebuild_next_expire()

func tick(delta: float) -> void:
	# 计时修改器到期自动撤(状态系统只登记, 不各自管失效)
	# 群怪规模档(主人定标50-80单位): 快路径——无到期项或未到最近时刻, O(1)返回
	if _next_expire <= 0.0:
		return
	_time += delta
	if _time < _next_expire:
		return
	var changed := false
	_next_expire = 0.0
	for i in range(mods.size() - 1, -1, -1):
		var m: Dictionary = mods[i]
		var ex: float = m["expire"]
		if ex <= 0.0:
			continue
		if _time >= ex:
			mods.remove_at(i)
			changed = true
		elif _next_expire <= 0.0 or ex < _next_expire:
			_next_expire = ex
	if changed:
		_dirty = true

func _rebuild_next_expire() -> void:
	_next_expire = 0.0
	for m in mods:
		var ex: float = m["expire"]
		if ex > 0.0 and (_next_expire <= 0.0 or ex < _next_expire):
			_next_expire = ex

# ---------- 消费接口(只读) ----------
func get_final(attr: String) -> float:
	if _dirty:
		_recompute()
	return float(_finals.get(attr, bases.get(attr, 0.0)))

func breakdown(attr: String) -> String:
	# 可解释性(专业条款): "1.24 = 1.0 ×(1+10%lv)(1+15%atk)(1-5%weak)"
	var parts: Array[String] = []
	var s_add := 0.0
	var s_mb := 0.0
	var s_mt := 0.0
	var ov := 0.0
	var ov_order := -1
	for m in mods:
		if String(m["attr"]) != attr:
			continue
		match String(m["op"]):
			"add":
				s_add += float(m["value"])
			"mult_base":
				s_mb += float(m["value"])
			"mult_total":
				s_mt += float(m["value"])
			"override":
				if int(m["order"]) > ov_order:
					ov = float(m["value"])
					ov_order = int(m["order"])
	if ov_order >= 0:
		return "%.3f = override(%.3f)" % [ov, ov]
	var b := float(bases.get(attr, 0.0))
	var f := (b + s_add) * (1.0 + s_mb) * (1.0 + s_mt)
	_finals[attr] = f
	parts.append("%.3f" % b)
	if absf(s_add) > 0.0001:
		parts.append("+%.3f" % s_add)
	if absf(s_mb) > 0.0001:
		parts.append("×(1%+.0f%%)" % [s_mb * 100.0])
	if absf(s_mt) > 0.0001:
		parts.append("×(1%+.0f%%)" % [s_mt * 100.0])
	return "%.3f = %s" % [f, " ".join(parts)]

func has_modifiers_from(src: String) -> bool:
	for m in mods:
		if String(m["src"]) == src:
			return true
	return false

func modifier_count() -> int:
	return mods.size()

func _recompute() -> void:
	_finals = {}
	for id in registry:
		var s_add := 0.0
		var s_mb := 0.0
		var s_mt := 0.0
		var ov := 0.0
		var ov_order := -1
		for m in mods:
			if String(m["attr"]) != id:
				continue
			match String(m["op"]):
				"add":
					s_add += float(m["value"])
				"mult_base":
					s_mb += float(m["value"])
				"mult_total":
					s_mt += float(m["value"])
				"override":
					if int(m["order"]) > ov_order:
						ov = float(m["value"])
						ov_order = int(m["order"])
		var base := float(bases.get(id, 0.0))
		var f: float = ov if ov_order >= 0 else (base + s_add) * (1.0 + s_mb) * (1.0 + s_mt)
		_finals[id] = f
	_dirty = false
