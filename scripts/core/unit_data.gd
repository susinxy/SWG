class_name UnitData
extends RefCounted
# 单位数据加载与schema校验（模板v1.0 §6扩展规约：未知命名空间警告不报错）

const REQUIRED_TOP := ["schema_version", "id", "kind", "display_name", "input_source", "resources", "moves"]
const KINDS := ["player", "enemy", "elite", "boss", "prop"]
const SOURCES := ["human", "ai", "none"]
const MOVE_TYPES := ["attack", "mobility"]   # 开放枚举注册表：新类型=注册处理器(§6)
const MOVE_REQUIRED := ["id", "type", "name", "frames"]

static func load_unit(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "cannot open: " + path}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "not a json object"}
	return validate(data)

static func validate(d: Dictionary) -> Dictionary:
	for k in REQUIRED_TOP:
		if not d.has(k):
			return {"ok": false, "error": "missing top field: " + k}
	if not KINDS.has(String(d["kind"])):
		return {"ok": false, "error": "bad kind: " + str(d["kind"])}
	if not SOURCES.has(String(d["input_source"])):
		return {"ok": false, "error": "bad input_source: " + str(d["input_source"])}
	var res = d["resources"]
	if typeof(res) != TYPE_DICTIONARY or not res.has("hp"):
		return {"ok": false, "error": "resources must be dict containing hp (字典化§6)"}
	var moves = d["moves"]
	if typeof(moves) != TYPE_ARRAY:
		return {"ok": false, "error": "moves must be array"}
	if String(d["kind"]) != "prop" and moves.size() == 0:
		return {"ok": false, "error": "non-prop unit needs at least 1 move"}
	for m in moves:
		if typeof(m) != TYPE_DICTIONARY:
			return {"ok": false, "error": "move entry must be object"}
		for k in MOVE_REQUIRED:
			if not m.has(k):
				return {"ok": false, "error": "move missing field: " + k}
		if not MOVE_TYPES.has(String(m["type"])):
			return {"ok": false, "error": "unregistered move type: " + str(m["type"]) + " (§6: 新动词需注册处理器)"}
		var fr = m["frames"]
		if typeof(fr) != TYPE_DICTIONARY or not fr.has("startup") or not fr.has("active") or not fr.has("recovery"):
			return {"ok": false, "error": "move " + str(m["id"]) + " frames need startup/active/recovery"}
	return {"ok": true, "id": String(d["id"])}
