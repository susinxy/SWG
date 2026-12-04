class_name UiInventory
extends CanvasLayer
# W2-B/E46: 角色面板——业界对标重构(主人12-04批: 装备页签=纸娃娃+分类背包, 属性独立页签)。
# 范式: 暗黑2纸娃娃(槽位环绕立绘) + D4/PoE背包网格 + 悬停对比(绿升红降)。
# 全部视觉参数在 ui_style.json(bag/paperdoll/text节), 美术槽: portrait立绘/件icon图标——填路径即显。
# 管线纪律: 根视口layer4(色板外真色) + k39同比 + 中文fusion12。

var host = null
var panel: Control = null
var open := false
var tab_root: TabContainer = null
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

func _ustyle() -> Dictionary:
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

func _k39() -> float:
	return float(host.get_viewport().get_visible_rect().size.x) / 480.0

func _col(rar: String) -> Color:
	var c: Array = EquipDB.rules()["rarity"].get(rar, {}).get("color", [0.92, 0.92, 0.95])
	return Color(float(c[0]), float(c[1]), float(c[2]))

func _arr_col(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))

func _build() -> void:
	var st := _ustyle()
	var pn: Dictionary = st["panel"]
	var k := _k39()
	panel = Control.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	panel.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	cc.add_child(box)
	box.custom_minimum_size = Vector2(float(pn["width"]) * 1.35, float(pn["height"]) * 1.25) * k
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
	tab_root = TabContainer.new()
	box.add_child(tab_root)
	# E46修(截图: 页签标题豆腐块): TabContainer页签名吃主题默认字体, 显式fusion12
	var _tf := _font()
	if _tf != null:
		tab_root.add_theme_font_override("font", _tf)
	# --- 页签1: 装备(纸娃娃+背包网格) ---
	var tab_eq := HBoxContainer.new()
	tab_eq.name = "装备"
	tab_root.add_child(tab_eq)
	var pd := Control.new()
	pd.name = "Paperdoll"
	pd.custom_minimum_size = Vector2(150, 200) * k
	tab_eq.add_child(pd)
	var bagv := VBoxContainer.new()
	bagv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_eq.add_child(bagv)
	var catt := TabContainer.new()
	catt.name = "CatTabs"
	if _tf != null:
		catt.add_theme_font_override("font", _tf)
	catt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bagv.add_child(catt)
	# --- 页签2: 属性 ---
	var tab_st := VBoxContainer.new()
	tab_st.name = "属性"
	tab_root.add_child(tab_st)

func _refill() -> void:
	var k := _k39()
	var em = host.equip_mgr
	var st := _ustyle()
	var tx: Dictionary = st["text"]
	var bagcfg: Dictionary = st.get("bag", {})
	var pd_cfg: Dictionary = st.get("paperdoll", {})
	var rules := EquipDB.rules()
	# E46修(闸T10逮住): 只清内容不清骨架——旧版把Paperdoll/bagv连根free, 下轮get_node全落空
	var tab_eq: HBoxContainer = tab_root.get_child(0)
	var pd: Control = tab_eq.get_node("Paperdoll")
	var bagv: VBoxContainer = tab_eq.get_child(1)
	var catt: TabContainer = bagv.get_node("CatTabs")
	var tab_st: VBoxContainer = tab_root.get_child(1)
	for c in pd.get_children():
		c.queue_free()
	for c in catt.get_children():
		c.queue_free()
	for c in tab_st.get_children():
		c.queue_free()
	# ===== 纸娃娃: 立绘槽 + 5装备槽环绕 =====
	var port := String(pd_cfg.get("portrait", ""))
	if port != "" and ResourceLoader.exists(port):
		var pt := TextureRect.new()
		pt.texture = load(port)
		pt.custom_minimum_size = Vector2(pd_cfg["portrait_size"][0], pd_cfg["portrait_size"][1]) * k
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pd.add_child(pt)
	else:
		var sil := ColorRect.new()
		sil.color = Color(0.16, 0.17, 0.22, 0.6)
		sil.position = Vector2(20 * k, 10 * k)
		sil.size = Vector2(100 * k, 150 * k)
		pd.add_child(sil)
		var sl := Label.new()
		sl.text = "立绘槽"
		sl.add_theme_font_override("font", _font())
		sl.add_theme_font_size_override("font_size", int(8 * k))
		sl.modulate = Color(0.5, 0.5, 0.6)
		sl.position = Vector2(40 * k, 80 * k)
		pd.add_child(sl)
	var sp: Dictionary = pd_cfg.get("slot_pos", {})
	for slot in rules["slots"]:
		var cur := String(em.equipped.get(slot, ""))
		var b := _item_button(cur, String(rules["slot_names"].get(slot, slot)), tx, k)
		var pos: Array = sp.get(slot, [6, 34])
		b.position = Vector2(float(pos[0]) * k, float(pos[1]) * k)
		if cur != "":
			var sl2 := String(slot)
			var cid2 := String(cur)
			b.pressed.connect(func():
				em._unequip_slot(sl2)
				em.bag["equip"].append(cid2)
				_refill())
		pd.add_child(b)
	# ===== 背包: 分类子页签 × 网格 =====
	var cats: Array = bagcfg.get("cats", [])
	for ci in cats.size():
		var catd: Dictionary = cats[ci]
		var cid := String(catd["id"])
		var grid_tab := ScrollContainer.new()
		grid_tab.name = String(catd["label"])
		catt.add_child(grid_tab)
		var grid := GridContainer.new()
		grid.columns = int(bagcfg.get("grid_cols", 6))
		grid.add_theme_constant_override("h_separation", int(float(bagcfg.get("cell_gap", 4)) * k))
		grid.add_theme_constant_override("v_separation", int(float(bagcfg.get("cell_gap", 4)) * k))
		grid_tab.add_child(grid)
		var items: Array = em.cat_items(cid)
		for i in items.size():
			var idd := String(items[i])
			var idx: int = i
			var b2 := _item_button(idd, "", tx, k)
			b2.pressed.connect(func(): em.equip_from_bag(cid, idx); _refill())
			grid.add_child(b2)
		# 空格子补齐(网格视觉完整=美术框架感)
		var cap := int(bagcfg.get("capacity_per_cat", 30))
		for e in range(items.size(), mini(cap, items.size() + 6)):
			var be := Button.new()
			be.custom_minimum_size = Vector2(float(bagcfg.get("cell_px", 38)) * k, float(bagcfg.get("cell_px", 38)) * k)
			be.disabled = true
			grid.add_child(be)
	# ===== 属性页签 =====
	var cs := tab_st
	_lbl(cs, "属 性", int(tx["title_size"]), _arr_col(tx["title_color"]), k)
	var stat_cn := {"attack": "攻击", "defense": "防御", "hp_max": "生命", "poise_max": "韧性", "speed": "速度", "damage_taken": "受伤"}
	var sst = host.player.stats
	for attr in ["attack", "defense", "hp_max", "poise_max", "speed", "damage_taken"]:
		var v: float = sst.get_final(attr)
		var txt := "%s: %.2f" % [String(stat_cn.get(attr, attr)), v]
		if attr == "damage_taken":
			txt = "受伤: %d%%" % int(roundf((v - 1.0) * 100.0))
		_lbl(cs, txt, int(tx["body_size"]), _arr_col(tx["stat_color"]), k)
	var we := String(host.player.weapon_element)
	if we != "none":
		_lbl(cs, "武器五行: " + String({"metal": "金", "wood": "木", "water": "水", "fire": "火", "earth": "土"}.get(we, we)), int(tx["body_size"]), _arr_col(tx["wuxing_color"]), k)
	_lbl(cs, "Tab 关闭", int(tx["hint_size"]), _arr_col(tx["hint_color"]), k)
	var src: String = host._ext_table("ui_style.json")
	_lbl(cs, ("表源: 活表 " + src) if src != "" else "表源: 包内默认(没找到旁置json!)", int(tx["hint_size"]), _arr_col(tx["hint_color"]) if src != "" else Color(1.0, 0.35, 0.3), k)

func _item_button(item_id: String, slot_label: String, tx: Dictionary, k: float) -> Button:
	# 件格=图标资产槽优先, 缺省=稀有度色块+首字占位; tooltip=悬停对比(升绿降红)
	var b := Button.new()
	var cell := float(_ustyle().get("bag", {}).get("cell_px", 38))
	b.custom_minimum_size = Vector2(cell * k, cell * k)
	b.add_theme_font_override("font", _font())
	b.add_theme_font_size_override("font_size", int(10 * k))
	if item_id == "":
		b.text = slot_label.substr(0, 1) if slot_label != "" else ""
		b.modulate = Color(0.45, 0.45, 0.52)
		return b
	var it := EquipDB.item(item_id)
	var rar := String(it["rarity"])
	var icon := String(it.get("icon", ""))
	if icon != "" and ResourceLoader.exists(icon):
		b.icon = load(icon)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", int(cell * k * 0.85))
	else:
		b.text = String(it["name"]).substr(0, 1)
		b.add_theme_color_override("font_color", _col(rar))
	b.tooltip_text = _cmp_text(item_id)
	return b

func _cmp_text(item_id: String) -> String:
	# 悬停对比(D4/PoE惯例): 名称+稀有度+desc+vs当前槽score升降
	var it := EquipDB.item(item_id)
	var slot := String(it["slot"])
	var cur := String(host.equip_mgr.equipped.get(slot, ""))
	var rar_cn: String = {"common": "普通", "rare": "稀有", "epic": "史诗"}.get(String(it["rarity"]), String(it["rarity"]))
	var t := "%s [%s]\n%s" % [String(it["name"]), rar_cn, String(it["desc"])]
	if cur == item_id:
		return t + "\n(已装备)"
	var cs := EquipDB.score(item_id)
	var os_: float = EquipDB.score(cur) if cur != "" else 0.0
	var arrow := "▲ 提升 +%.1f" % (cs - os_) if cs > os_ else ("▼ 下降 %.1f" % (cs - os_) if cs < os_ else "＝ 持平")
	return t + "\n对比当前: " + arrow

func _lbl(parent: Node, text: String, size: int, col: Color, k: float) -> Label:
	var l := Label.new()
	l.text = text
	var f := _font()
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", int(size * k))
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
