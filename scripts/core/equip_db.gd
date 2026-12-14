class_name EquipDB
# W2装备表加载器: data/equipment/**.json 一物一档 + equip_rules + drops。
# 宪法①表=单一事实源; 发布路径零静默: 缺表=硬失败(主人健壮性条款)。
extends RefCounted

static var _items: Dictionary = {}
static var _rules: Dictionary = {}
static var _drops: Dictionary = {}
static var _loaded := false

static func load_all() -> void:
	if _loaded:
		return
	_items = {}
	var fa := FileAccess.open(TableIO.resolve_path("res://data/config/equip_rules.json"), FileAccess.READ)  # E49统一镜像路
	assert(fa != null, "EQP equip_rules.json 读不到(发布路径零静默)")
	_rules = JSON.parse_string(fa.get_as_text())
	assert(_rules.has("slots") and _rules.has("rarity") and _rules.has("pickup"), "EQP equip_rules 缺关键段")
	var valid_slots: Array = _rules["slots"]
	var valid_ops: Array = ["add", "mult_base", "mult_total", "override"]
	var valid_stats: Array = []
	var sfa := FileAccess.open(TableIO.resolve_path("res://data/config/stats.json"), FileAccess.READ)
	for a in JSON.parse_string(sfa.get_as_text())["attributes"]:
		valid_stats.append(String(a["id"]))
	for dir in ["weapons", "armuses", "gloves", "boots", "trinkets"]:
		var da := DirAccess.open("res://data/equipment/" + dir)
		if da == null:
			continue
		for f in da.get_files():
			if not f.ends_with(".json"):
				continue
			var it: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/equipment/" + dir + "/" + f))
			# 结构安检(表检之外的运行期第二道): 槽/运算/属性/稀有度全须合法
			assert(it.has("id") and it.has("slot") and it.has("modifiers"), "EQP 装备结构缺件: " + f)
			assert(String(it["slot"]) in valid_slots, "EQP 非法槽位: " + String(it["id"]))
			assert(String(it["rarity"]) in _rules["rarity"], "EQP 非法稀有度: " + String(it["id"]))
			for m in it["modifiers"]:
				assert(String(m["stat"]) in valid_stats, "EQP 未注册属性(宪法2): " + String(m["stat"]) + " in " + String(it["id"]))
				assert(String(m["op"]) in valid_ops, "EQP 非法运算: " + String(m["op"]))
			_items[String(it["id"])] = it
	var dda := DirAccess.open(TableIO.resolve_path("res://data/drops"))
	if dda == null:
		dda = DirAccess.open("res://data/drops")
	if dda != null:
		for f in dda.get_files():
			if f.ends_with(".json"):
				_drops[f.trim_suffix(".json")] = JSON.parse_string(FileAccess.get_file_as_string("res://data/drops/" + f))
	_loaded = true

static func rarity_order() -> Array:
	# E46b: 稀有度序=表rarity定义顺序(common/rare/epic...)
	return (rules().get("rarity", {}) as Dictionary).keys()

static func item(id: String) -> Dictionary:
	load_all()
	return _items.get(id, {})

static func all_ids() -> Array:
	load_all()
	return _items.keys()

static func rules() -> Dictionary:
	load_all()
	return _rules

static func drop_table(enemy_id: String) -> Dictionary:
	load_all()
	return _drops.get(enemy_id, {})

# 装备分=Σ(modifier数值×稀有度score_w)——"更优"判定的单一实现(拾取/换装/闸T共用)
static func score(id: String) -> float:
	var it := item(id)
	if it.is_empty():
		return 0.0
	var sw: float = float(_rules["rarity"].get(String(it["rarity"]), {}).get("score_w", 1.0))
	var s := 0.0
	for m in it["modifiers"]:
		s += absf(float(m["value"])) * sw
	return s
