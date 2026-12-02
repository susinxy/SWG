class_name EquipMgr
extends Node
# W2装备管理(主人12-02定: 5槽/地上留存拾取/更优自动穿/键1-8换装)。
# 装备效果=E37修改器栈带来源标签("equip:<id>")——穿加脱减精确对账, 天然防幽灵加成。
# 灰盒段: 无背包UI(数据先行), 拾取=碰触(主人"走过去捡"的字面实现)。

var host = null                 # m0_main
var equipped := {}              # slot -> item_id
var bag: Array = []             # item_id 列表(灰盒不设上限, 主人②批)
var ground: Array = []          # {"id":String, "node":Node3D, "pos":Vector3, "t":float}
var pity := {}                  # enemy_id -> 连续未出rare+计数(保底表驱动)
var _bob_mat_cache := {}

func setup(h) -> void:
	host = h
	EquipDB.load_all()
	for slot in EquipDB.rules()["slots"]:
		equipped[slot] = ""

# ---------- 掉落(击杀钩) ----------
func roll_drop(enemy) -> void:
	var eid := String(enemy.data.get("id", ""))
	var dt := EquipDB.drop_table(eid)
	if dt.is_empty():
		return
	var items: Array = dt["items"]
	var total := 0
	for it in items:
		total += int(it["weight"])
	var every := int(dt.get("pity", {}).get("rare_plus_every", 0))
	pity[eid] = int(pity.get(eid, 0)) + 1
	var picked := ""
	# 保底触发: 从池内rare+子集重抽(池无rare+则不保底, 如实)
	if every > 0 and pity[eid] >= every:
		var ups: Array = []
		for it in items:
			if String(EquipDB.item(String(it["item"])).get("rarity", "common")) != "common":
				ups.append(it)
		if not ups.is_empty():
			picked = _pick_weighted(ups)
	if picked == "":
		picked = _pick_weighted(items)
	if String(EquipDB.item(picked).get("rarity", "common")) != "common":
		pity[eid] = 0  # 出rare+才清零; common继续累积(闸T5b断言保底必兑现)
	spawn_ground(picked, enemy.global_position + Vector3(0, 0.4, 0))

func _pick_weighted(items: Array) -> String:
	var total := 0
	for it in items:
		total += int(it["weight"])
	var r: int = host.drop_rng.randi_range(1, total)  # 种子在m0(闸T5可复现)
	var acc := 0
	for it in items:
		acc += int(it["weight"])
		if r <= acc:
			return String(it["item"])
	return String(items[0]["item"])

# ---------- 地上件 ----------
func spawn_ground(item_id: String, pos: Vector3) -> void:
	var it := EquipDB.item(item_id)
	if it.is_empty():
		return
	var n := Node3D.new()
	n.position = pos
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.28, 0.28)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	var col: Array = EquipDB.rules()["rarity"].get(String(it["rarity"]), {}).get("color", [1, 1, 1])
	mat.albedo_color = Color(float(col[0]), float(col[1]), float(col[2]))
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.7
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	n.add_child(mi)
	host.sv.add_child(n)  # 单位同容器(sv): 拾取件与敌人同层坐标同系
	ground.append({"id": item_id, "node": n, "pos": pos, "t": randf() * TAU})

func tick(delta: float) -> void:
	var pp: Vector3 = host.player.global_position
	var radius := float(EquipDB.rules()["pickup"].get("radius_m", 0.9))
	for i in range(ground.size() - 1, -1, -1):
		var g: Dictionary = ground[i]
		if not is_instance_valid(g["node"]):
			ground.remove_at(i)
			continue
		g["t"] += delta * 3.0
		(g["node"] as Node3D).position.y = g["pos"].y + sin(g["t"]) * 0.08
		(g["node"] as Node3D).rotation.y += delta * 1.5
		if Vector2(pp.x - g["pos"].x, pp.z - g["pos"].z).length() <= radius:
			var id := String(g["id"])
			ground.remove_at(i)
			g["node"].queue_free()
			collect(id)

# ---------- 拾取决策(规则表驱动) ----------
func collect(item_id: String) -> void:
	var it := EquipDB.item(item_id)
	var slot := String(it["slot"])
	var nm := String(it["name"])
	var cur := String(equipped.get(slot, ""))
	if bool(EquipDB.rules()["pickup"].get("auto_equip_if_better", true)) and (cur == "" or EquipDB.score(item_id) > EquipDB.score(cur)):
		_equip_internal(item_id)
		host.ir.show_feedback("拾取并穿上 %s [%s]" % [nm, it["rarity"]])
	else:
		bag.append(item_id)
		host.ir.show_feedback("拾取 %s → 背包位%d (按%d可穿)" % [nm, bag.size(), bag.size()])

# ---------- 穿脱(修改器来源标签执法) ----------
func _equip_internal(item_id: String) -> void:
	var it := EquipDB.item(item_id)
	var slot := String(it["slot"])
	var cur := String(equipped.get(slot, ""))
	if cur == item_id:
		return
	if cur != "":
		_unequip_slot(slot)
	equipped[slot] = item_id
	for m in it["modifiers"]:
		host.player.stats.add_modifier("equip:" + item_id, String(m["stat"]), String(m["op"]), float(m["value"]))
	if slot == "weapon":
		host.player.weapon_element = String(it.get("element", "none"))

func _unequip_slot(slot: String) -> void:
	var cur := String(equipped.get(slot, ""))
	if cur == "":
		return
	host.player.stats.remove_modifiers_by_src("equip:" + cur)
	equipped[slot] = ""
	if slot == "weapon":
		host.player.weapon_element = "none"

# 对外: 从背包穿第i件(键1-8), 旧件回包
func equip_from_bag(i: int) -> void:
	if i < 0 or i >= bag.size():
		return
	var item_id := String(bag[i])
	bag.remove_at(i)
	var slot := String(EquipDB.item(item_id)["slot"])
	var cur := String(equipped.get(slot, ""))
	_equip_internal(item_id)
	if cur != "":
		bag.append(cur)
	host.ir.show_feedback("穿上 %s" % String(EquipDB.item(item_id)["name"]))

# 启动预装(测试/开局用): 直接穿不进包
func start_equip(item_id: String) -> void:
	_equip_internal(item_id)
