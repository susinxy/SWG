class_name UiInventory
extends CanvasLayer
# W2-B段(主人11:04点名"标准背包/属性界面"): Tab开合角色面板=装备5槽+背包+属性六元。
# 管线纪律复用: 挂根视口layer4(色板管线外=稀有度真色不吸, E39h同法); 尺寸随k39同比(E27i);
# 字体: fusion12全量CJK(下载中, 缺则回落ui.woff2子集=可能豆腐, 表检外再加一条字覆自检在闸里)。
# 打开即暂停树(get_tree().paused), 面板自身PROCESS_ALWAYS——业界单机标配(Diablo/WoW)。

var host = null
var panel: Control = null
var open := false
const FONT_FUSION := "res://fonts/ui_fusion12.ttf"

func _ustyle() -> Dictionary:
	# E42: exe旁ui_style.json优先(调参房出厂路), pck内兜底
	var side: String = host._ext_table("ui_style.json")
	var f := FileAccess.open(side if side != "" else "res://data/config/ui_style.json", FileAccess.READ)
	assert(f != null, "UIST ui_style.json 读不到(发布路径零静默)")
	return JSON.parse_string(f.get_as_text())

func _font() -> Font:
	var fp := String(_ustyle()["text"].get("font", ""))
	if fp != "" and ResourceLoader.exists(fp):
		return load(fp) as Font
	if ResourceLoader.exists(FONT_FUSION):
		return load(FONT_FUSION) as Font
	return load("res://fonts/ui.woff2") as Font

func setup(h) -> void:
	host = h
	layer = 4  # dmg_hud(3)之上: 面板永远浮最前
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(ev: InputEvent) -> void:
	# Tab开合(业界背包惯键; 主人禁的是F功能键, Tab不在此列)。面板PROCESS_MODE_ALWAYS=暂停中也收得到
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_TAB:
		toggle()

func toggle() -> void:
	if open:
		_close()
	else:
		_open()

func _open() -> void:
	if panel != null and is_instance_valid(panel):
		panel.visible = true
		_refill()
		get_tree().paused = true
		open = true
		return
	_build()
	_refill()
	get_tree().paused = true
	open = true

func _close() -> void:
	if panel != null and is_instance_valid(panel):
		panel.visible = false
	get_tree().paused = false
	open = false

func _fnt() -> Font:
	return _font()

func _k39() -> float:
	return float(host.get_viewport().get_visible_rect().size.x) / 480.0

func _arr_col(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))

func _col(rar: String) -> Color:
	var c: Array = EquipDB.rules()["rarity"].get(rar, {}).get("color", [0.92, 0.92, 0.95])
	return Color(float(c[0]), float(c[1]), float(c[2]))

func _build() -> void:
	var k := _k39()
	var st: Dictionary = _ustyle()
	var pn: Dictionary = st["panel"]
	var tx: Dictionary = st["text"]
	panel = Control.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	panel.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	cc.add_child(box)
	box.custom_minimum_size = Vector2(float(pn["width"]), float(pn["height"])) * k  # 画布系尺寸(表), 同比放大后仍居中
	var bg := StyleBoxFlat.new()
	var bc: Array = pn["bg_color"]
	bg.bg_color = Color(float(bc[0]), float(bc[1]), float(bc[2]), float(bc[3]))
	var ec: Array = pn["border_color"]
	bg.border_color = Color(float(ec[0]), float(ec[1]), float(ec[2]))
	bg.set_border_width_all(int(float(pn["border_width"]) * k))
	bg.set_content_margin_all(float(pn["padding"]) * k)
	box.add_theme_stylebox_override("panel", bg)
	var bgimg := String(pn.get("bg_image", ""))
	if bgimg != "" and ResourceLoader.exists(bgimg):
		var spr := Sprite2D.new()
		spr.texture = load(bgimg)
		spr.centered = false
		spr.z_index = -1
		panel.add_child(spr)
		spr.set_anchors_preset(Control.PRESET_CENTER)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", int(float(pn["col_gap"]) * k))
	box.add_child(hrow)
	# 三列
	for colname in ["EQUIP", "BAG", "STATS"]:
		var col := VBoxContainer.new()
		col.name = "COL_" + colname
		col.add_theme_constant_override("separation", int(float(pn["row_gap"]) * k))
		hrow.add_child(col)

func _lbl(parent: Node, text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	var f := _fnt()
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", int(size * _k39()))
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _btn(parent: Node, text: String, size: int, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	var f := _fnt()
	if f != null:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", int(size * _k39()))
	b.add_theme_color_override("font_color", col)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# 每次打开重灌数据(面板常开状态不存在, 不做增量刷新——简化=少bug)
func _refill() -> void:
	var k := _k39()
	var em = host.equip_mgr
	var rules := EquipDB.rules()
	var tx: Dictionary = _ustyle()["text"]
	for cname in ["COL_EQUIP", "COL_BAG", "COL_STATS"]:
		var col: Node = panel.find_child(cname, true, false)
		for c in col.get_children():
			c.queue_free()
	# 列1: 装备5槽
	var ce: Node = panel.find_child("COL_EQUIP", true, false)
	_lbl(ce, "装 备", int(tx["title_size"]), _arr_col(tx["title_color"]))
	for slot in rules["slots"]:
		var cur := String(em.equipped.get(slot, ""))
		var slot_cn := String(rules["slot_names"].get(slot, slot))
		if cur == "":
			_btn(ce, "%s: —" % slot_cn, int(tx["body_size"]), _arr_col(tx["empty_slot_color"]), func(): pass)
		else:
			var it := EquipDB.item(cur)
			var idd := cur
			_btn(ce, "%s: %s" % [slot_cn, String(it["name"])], int(tx["body_size"]), _col(String(it["rarity"])), func(): em._unequip_slot(idd); _refill())
	# 列2: 背包
	var cb2: Node = panel.find_child("COL_BAG", true, false)
	_lbl(cb2, "背 包", int(tx["title_size"]), _arr_col(tx["title_color"]))
	if em.bag.is_empty():
		_lbl(cb2, "(空)", int(tx["body_size"]), _arr_col(tx["hint_color"]))
	for i: int in em.bag.size():
		var it2 := EquipDB.item(String(em.bag[i]))
		var ii: int = i
		_btn(cb2, "%d. %s" % [ii + 1, String(it2["name"])], int(tx["body_size"]), _col(String(it2["rarity"])), func(): em.equip_from_bag(ii); _refill())
	# 列3: 属性
	var cs: Node = panel.find_child("COL_STATS", true, false)
	_lbl(cs, "属 性", int(tx["title_size"]), _arr_col(tx["title_color"]))
	var st = host.player.stats
	var stat_cn := {"attack": "攻击", "defense": "防御", "hp_max": "生命", "poise_max": "韧性", "speed": "速度", "damage_taken": "受伤"}
	for attr in ["attack", "defense", "hp_max", "poise_max", "speed", "damage_taken"]:
		var v: float = st.get_final(attr)
		var txt := "%s: %.2f" % [String(stat_cn.get(attr, attr)), v]
		if attr == "damage_taken":
			txt = "受伤: %d%%" % int(roundf((v - 1.0) * 100.0))
		_lbl(cs, txt, int(tx["body_size"]), _arr_col(tx["stat_color"]))
	var we := String(host.player.weapon_element)
	if we != "none":
		_lbl(cs, "武器五行: " + String({"metal":"金","wood":"木","water":"水","fire":"火","earth":"土"}.get(we, we)), int(tx["body_size"]), _arr_col(tx["wuxing_color"]))
	_lbl(cs, "Tab 关闭", int(tx["hint_size"]), _arr_col(tx["hint_color"]))
	var src: String = host._ext_table("ui_style.json")
	_lbl(cs, ("表源: 活表 " + src) if src != "" else "表源: 包内默认(没找到旁置json!)", int(tx["hint_size"]), _arr_col(tx["hint_color"]) if src != "" else Color(1.0, 0.35, 0.3))
