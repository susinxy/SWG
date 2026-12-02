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
	if ResourceLoader.exists(FONT_FUSION):
		return load(FONT_FUSION) as Font
	return load("res://fonts/ui.woff2") as Font

func _k39() -> float:
	return float(host.get_viewport().get_visible_rect().size.x) / 480.0

func _col(rar: String) -> Color:
	var c: Array = EquipDB.rules()["rarity"].get(rar, {}).get("color", [0.92, 0.92, 0.95])
	return Color(float(c[0]), float(c[1]), float(c[2]))

func _build() -> void:
	var k := _k39()
	panel = Control.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	panel.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	cc.add_child(box)
	box.custom_minimum_size = Vector2(430, 245) * k  # 画布系尺寸<480x270安全区, 同比放大后仍居中
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.07, 0.10, 0.96)
	bg.border_color = Color(0.55, 0.5, 0.3)
	bg.set_border_width_all(int(2 * k))
	bg.set_content_margin_all(14.0 * k)
	box.add_theme_stylebox_override("panel", bg)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", int(18 * k))
	box.add_child(hrow)
	# 三列
	for colname in ["EQUIP", "BAG", "STATS"]:
		var col := VBoxContainer.new()
		col.name = "COL_" + colname
		col.add_theme_constant_override("separation", int(4 * k))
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
	for cname in ["COL_EQUIP", "COL_BAG", "COL_STATS"]:
		var col: Node = panel.find_child(cname, true, false)
		for c in col.get_children():
			c.queue_free()
	# 列1: 装备5槽
	var ce: Node = panel.find_child("COL_EQUIP", true, false)
	_lbl(ce, "装 备", 16, Color(1, 0.88, 0.5))
	for slot in rules["slots"]:
		var cur := String(em.equipped.get(slot, ""))
		var slot_cn := String(rules["slot_names"].get(slot, slot))
		if cur == "":
			_btn(ce, "%s: —" % slot_cn, 12, Color(0.55, 0.55, 0.6), func(): pass)
		else:
			var it := EquipDB.item(cur)
			var idd := cur
			_btn(ce, "%s: %s" % [slot_cn, String(it["name"])], 12, _col(String(it["rarity"])), func(): em._unequip_slot(idd); _refill())
	# 列2: 背包
	var cb2: Node = panel.find_child("COL_BAG", true, false)
	_lbl(cb2, "背 包", 16, Color(1, 0.88, 0.5))
	if em.bag.is_empty():
		_lbl(cb2, "(空)", 12, Color(0.5, 0.5, 0.55))
	for i: int in em.bag.size():
		var it2 := EquipDB.item(String(em.bag[i]))
		var ii: int = i
		_btn(cb2, "%d. %s" % [ii + 1, String(it2["name"])], 12, _col(String(it2["rarity"])), func(): em.equip_from_bag(ii); _refill())
	# 列3: 属性
	var cs: Node = panel.find_child("COL_STATS", true, false)
	_lbl(cs, "属 性", 16, Color(1, 0.88, 0.5))
	var st = host.player.stats
	var stat_cn := {"attack": "攻击", "defense": "防御", "hp_max": "生命", "poise_max": "韧性", "speed": "速度", "damage_taken": "受伤"}
	for attr in ["attack", "defense", "hp_max", "poise_max", "speed", "damage_taken"]:
		var v: float = st.get_final(attr)
		var txt := "%s: %.2f" % [String(stat_cn.get(attr, attr)), v]
		if attr == "damage_taken":
			txt = "受伤: %d%%" % int(roundf((v - 1.0) * 100.0))
		_lbl(cs, txt, 12, Color(0.9, 0.9, 0.93))
	var we := String(host.player.weapon_element)
	if we != "none":
		_lbl(cs, "武器五行: " + String({"metal":"金","wood":"木","water":"水","fire":"火","earth":"土"}.get(we, we)), 12, Color(0.6, 0.9, 1.0))
	_lbl(cs, "Tab 关闭", 11, Color(0.5, 0.5, 0.55))
