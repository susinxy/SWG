class_name SaveMgr
extends RefCounted
# E61存档(主人12-15批): JSON+版本号+原子写+坏档不吞。
# 业界对齐: 先写tmp再改名(断电不坏档); 损坏=明确报错保留坏档(发布零静默); schema_version第一天就写。
# 槽位: 灰盒期单槽+autosave(升级/击杀精英/退出触发)。W5加多槽。

const SAVE_VER := 1

static func save_dir() -> String:
	var base := OS.get_executable_path().get_base_dir()
	# 编辑器模式(-s脚本/工程运行)=工程目录
	if base == "" or not base.contains("/") and not base.contains("\\"):
		base = "."
	var d := base.path_join("saves")
	DirAccess.make_dir_recursive_absolute(d)
	# 12-29(pck复验揪出的出厂真bug): exe目录只读(只读介质/权限)时存档曾静默失败——写探针验证, 不可写退user://
	var probe := FileAccess.open(d.path_join(".wtest"), FileAccess.WRITE)
	if probe == null:
		var du := "user://saves"
		DirAccess.make_dir_recursive_absolute(du)
		return du
	probe.close()
	DirAccess.remove_absolute(d.path_join(".wtest"))
	return d

static func _path(slot: String) -> String:
	return save_dir().path_join(slot + ".json")

static func collect(m0) -> Dictionary:
	# 状态快照: 只存"玩家造成的改变", 静态定义全在表里不重复存(单一真源)
	var p = m0.player
	var em = m0.equip_mgr
	var mods := {}
	for m in p.stats.all_mods_for_save() if p.stats.has_method("all_mods_for_save") else []:
		mods[String(m.get("src", ""))] = m
	return {
		"schema_version": SAVE_VER,
		"ts": Time.get_datetime_string_from_system(),
		"player": {
			"level": p.level,
			"exp": p.exp,
			"hp": p.hp,
			"inner": p.inner,
			"kills": m0._save_kills(),
			"map": m0._scene_id,  # E65(W4同批): 在哪个图+站哪(宪法2字段与实现同批)
			"pos": [m0.player.global_position.x, m0.player.global_position.z],
		},
		"equip": {
			"equipped": em.equipped.duplicate(true),
			"bag": em.bag.duplicate(true),
		},
		"settings": m0._save_settings(),
	}

static func save(m0, slot := "save1") -> bool:
	var data := collect(m0)
	var json_str := JSON.stringify(data, "\t")
	var target := _path(slot)
	var tmp := target + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("存档失败: 写不了 " + tmp + " (" + error_string(FileAccess.get_open_error()) + ")")
		return false
	f.store_string(json_str)
	f.flush()
	f.close()
	# 原子替换: 先备份旧档→改名就位(中途断电最多丢本次, 不丢上次)
	if FileAccess.file_exists(target):
		var bak := target + ".bak"
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(target, bak)
	DirAccess.rename_absolute(tmp, target)
	m0.ir.show_feedback("已存档")
	return true

static func load_into(m0, slot := "save1") -> int:
	# 返回: 0=无档 1=成功 -1=损坏(坏档保留现场并报错, 绝不静默开新档)
	var target := _path(slot)
	if not FileAccess.file_exists(target):
		return 0
	var raw := FileAccess.get_file_as_string(target)
	var j: Variant = JSON.parse_string(raw)
	if not (j is Dictionary) or not j.has("schema_version") or not j.has("player"):
		push_error("存档损坏: " + target + " 非法JSON/缺必要段——坏档已保留(改名 .corrupt), 本次以新档开始")
		var cor := target + ".corrupt"
		if FileAccess.file_exists(cor):
			DirAccess.remove_absolute(cor)
		DirAccess.rename_absolute(target, cor)
		if m0 != null and m0.has_method("ir") and m0.ir != null:
			m0.ir.show_feedback("存档损坏! 已保留为 .corrupt")
		return -1
	var v := int(j["schema_version"])
	if v > SAVE_VER:
		push_error("存档版本 " + str(v) + " 高于游戏版本 " + str(SAVE_VER) + "——拒绝读高版本档(防半读)")
		return -1
	# v1基线: 直接灌(未来版本在此挂迁移链)
	var pl: Dictionary = j["player"]
	var p = m0.player
	p.level = int(pl.get("level", 1))
	p.exp = int(pl.get("exp", 0))
	p.hp = float(pl.get("hp", p.hp))
	p.inner = float(pl.get("inner", p.inner))
	m0._load_kills(int(pl.get("kills", 0)))
	# E65: 跳回存档图(不同图则换场景)再落位
	var map_id := String(pl.get("map", ""))
	if map_id != "" and map_id != m0._scene_id:
		m0._load_scene(map_id)
		m0._scene_id = map_id
	if pl.has("pos"):
		var px := float(pl["pos"][0])
		var pz := float(pl["pos"][1])
		# E65r2(12-26案): 存档坐标出界=病态状态禁止复活——落回出生点. 12-30阈值校正0.8→0.2: 旧值把"贴墙合法位"(界墙停步位=half-0.35)当病态误杀
		if absf(px) < m0._scene_half.x - 0.2 and absf(pz) < m0._scene_half.y - 0.2:
			m0.player.global_position = Vector3(px, 0.0, pz)
		else:
			m0.player.global_position = m0._last_spawn_pos  # 12-30修: Node.has()是"含对象吗"不是"含属性吗", 旧写法每读必报错
	var eq: Dictionary = j.get("equip", {})
	var em = m0.equip_mgr
	for slot_k in eq.get("equipped", {}):
		pass
	em.equipped = eq.get("equipped", {}).duplicate(true)
	em.bag = eq.get("bag", {}).duplicate(true)
	# 重放装备修改器与武器外观(数字与视觉从存档状态重建)
	for slot2 in em.equipped.keys():
		var iid := String(em.equipped[slot2])
		var it: Dictionary = EquipDB.item(iid)
		for m2 in it.get("modifiers", []):
			p.stats.add_modifier("equip:" + iid, String(m2["stat"]), String(m2["op"]), float(m2["value"]))
		if String(slot2) == "weapon":
			p.weapon_element = String(it.get("element", "none"))
			m0._swap_weapon_mesh(String(it.get("mesh", "")))
	m0._load_settings(eq.get("settings", j.get("settings", {})))
	return 1

static func list_slots() -> Array:
	# 固定槽位表(业界三件套: quick覆盖/manual具名/auto滚动)
	return ["quick", "manual1", "manual2", "manual3", "auto1", "auto2", "auto3"]

static func meta(slot: String) -> Dictionary:
	# 槽位摘要(面板列表用): 只读头部字段, 档不存在=空
	var target := _path(slot)
	if not FileAccess.file_exists(target):
		return {}
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(target))
	if not (j is Dictionary) or not j.has("player"):
		return {"corrupt": true}
	return {"ts": String(j.get("ts", "")), "level": int(j["player"].get("level", 1)), "kills": int(j["player"].get("kills", 0))}

static func rotate_auto(m0) -> void:
	# autosave滚动: auto3<-auto2<-auto1<-新档(保留最近3份, 第4挤最旧)
	for i in range(3, 1, -1):
		var src := _path("auto%d" % (i - 1))
		var dst := _path("auto%d" % i)
		if FileAccess.file_exists(src):
			if FileAccess.file_exists(dst):
				DirAccess.remove_absolute(dst)
			DirAccess.rename_absolute(src, dst)
	save(m0, "auto1")

static func latest_slot() -> String:
	# 启动续档优先级: 最新auto1 > quick
	if FileAccess.file_exists(_path("auto1")):
		return "auto1"
	if FileAccess.file_exists(_path("quick")):
		return "quick"
	return ""

static func del(slot: String) -> void:
	var t := _path(slot)
	if FileAccess.file_exists(t):
		DirAccess.remove_absolute(t)
