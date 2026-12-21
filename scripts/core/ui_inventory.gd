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

func _input(ev: InputEvent) -> void:
	# E47(主人③"再按Tab关不掉"): 面板打开后焦点在按钮上, Tab被"焦点导航"吃掉到不了unhandled——改_input(先于GUI消费)+吞掉事件; 按钮同步关focus
	if IM.ev_key(ev, "panel_char"):
		toggle()
		get_viewport().set_input_as_handled()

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
	box.custom_minimum_size = Vector2(float(pn["width"]) * 1.35, float(pn["height"]) * 1.32) * k
	var wg: Dictionary = st.get("widget", {})
	var bg := StyleBoxFlat.new()
	var bc: Array = wg.get("panel_bg", pn["bg_color"])
	bg.bg_color = Color(float(bc[0]), float(bc[1]), float(bc[2]), float(bc[3]))
	var ec: Array = wg.get("panel_border", pn["border_color"])
	bg.border_color = Color(float(ec[0]), float(ec[1]), float(ec[2]))
	bg.set_border_width_all(int(float(wg.get("panel_border_w", pn["border_width"])) * k))
	bg.set_content_margin_all(float(pn["padding"]) * k)
	box.add_theme_stylebox_override("panel", bg)
	# (E46c修: 底图此前挂Sprite2D到panel原点=错位隐形; 正确姿势=TextureRect塞进box最前层, 铺满面板)
	var bgimg := String(pn.get("bg_image", ""))
	if bgimg != "" and ResourceLoader.exists(bgimg):
		var btr := TextureRect.new()
		btr.texture = load(bgimg)
		btr.stretch_mode = TextureRect.STRETCH_SCALE
		btr.show_behind_parent = true
		btr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		box.add_child(btr)
	var mainv := VBoxContainer.new()
	box.add_child(mainv)
	var title := Label.new()
	title.text = String(wg.get("title_text", "角色"))
	title.add_theme_font_override("font", _font())
	title.add_theme_font_size_override("font_size", int(16 * k))
	title.add_theme_color_override("font_color", Color(1, 0.88, 0.5))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mainv.add_child(title)
	var oldbox := box  # 页签挂进mainv
	tab_root = TabContainer.new()
	mainv.add_child(tab_root)
	# E46修(截图: 页签标题豆腐块): TabContainer页签名吃主题默认字体, 显式fusion12
	var _tf := _font()
	if _tf != null:
		tab_root.add_theme_font_override("font", _tf)
		tab_root.add_theme_font_size_override("font_size", int(float(wg.get("main_tab_font", 14)) * k))
	# --- 页签1: 装备(纸娃娃+背包网格) ---
	var tab_eq := HBoxContainer.new()
	tab_eq.name = "装备"
	tab_root.add_child(tab_eq)
	# E46e修3(探针TREE实锤: move_child跨父无效被静默吞): 正确姿势=直接按目标树形add_child(add_child自带reparent)
	var pdv0 := VBoxContainer.new()
	pdv0.name = "PDV"
	tab_eq.add_child(pdv0)
	var pd := Control.new()
	pd.name = "Paperdoll"
	pd.custom_minimum_size = Vector2(168, 208) * k
	pdv0.add_child(pd)
	var bagv := VBoxContainer.new()
	bagv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_eq.add_child(bagv)
	var catt := TabContainer.new()
	catt.name = "CatTabs"
	if _tf != null:
		catt.add_theme_font_override("font", _tf)
		catt.add_theme_font_size_override("font_size", int(float(wg.get("cat_tab_font", 12)) * k))
	catt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bagv.add_child(catt)
	# --- 页签2: 属性 ---
	var tab_st := VBoxContainer.new()
	tab_st.name = "属性"
	tab_root.add_child(tab_st)
	# --- 页签3: 存档(E61.1) ---
	var sv_cfg: Dictionary = _ustyle().get("save_tab", {})  # E61.2(主人12-21): 存档UI全表驱动
	var tab_sv := VBoxContainer.new()
	tab_sv.name = "存档"
	tab_root.add_child(tab_sv)
	tab_sv.add_theme_constant_override("separation", int(sv_cfg.get("btn_gap", 6)))
	_slot_rows = []
	for sl in SaveMgr.list_slots():
		var row := HBoxContainer.new()
		tab_sv.add_child(row)
		var lb := Label.new()
		lb.custom_minimum_size = Vector2(float(sv_cfg.get("row_label_w", 220)) * k, 0)
		lb.add_theme_font_size_override("font_size", int(sv_cfg.get("font_size", 12)))
		row.add_child(lb)
		var bl: Array = sv_cfg.get("btn_labels", ["存", "读", "删"])
		var b_save := Button.new(); b_save.text = String(bl[0]); b_save.focus_mode = Control.FOCUS_NONE
		var b_load := Button.new(); b_load.text = String(bl[1]); b_load.focus_mode = Control.FOCUS_NONE
		var b_del := Button.new(); b_del.text = String(bl[2]); b_del.focus_mode = Control.FOCUS_NONE
		var slot_name: String = String(sl)
		b_save.pressed.connect(func():
			if slot_name.begins_with("auto"):
				SaveMgr.rotate_auto(host)
			else:
				SaveMgr.save(host, slot_name)
			_refill())
		b_load.pressed.connect(func():
			var r: int = SaveMgr.load_into(host, slot_name)
			if r == 0:
				host.ir.show_feedback("该槽无档")
			_refill())
		b_del.pressed.connect(func():
			SaveMgr.del(slot_name)
			_refill())
		row.add_child(b_save)
		row.add_child(b_load)
		row.add_child(b_del)
		_slot_rows.append([lb, slot_name])

var _slot_rows: Array = []

func _refresh_save_tab() -> void:
	# E61.1: 存档页签刷新(槽摘要: 时间/等级/击杀 或 空槽)
	for r in _slot_rows:
		var lb: Label = r[0]
		var m: Dictionary = SaveMgr.meta(String(r[1]))
		var sv_c: Dictionary = host._ustyle().get("save_tab", {}) if host != null else {}
		var slabel := String(sv_c.get("slot_labels", {}).get(String(r[1]), String(r[1])))
		if m.is_empty():
			lb.text = "%s: %s" % [slabel, String(sv_c.get("empty_text", "(空)"))]
		elif m.has("corrupt"):
			lb.text = "%s: %s" % [slabel, String(sv_c.get("corrupt_text", "⚠损坏"))]
		else:
			lb.text = "%s: Lv%s 杀%s %s" % [slabel, str(m.get("level", "?")), str(m.get("kills", "?")), String(m.get("ts", "")).substr(5, 11)]

func _refill() -> void:
	_refresh_save_tab()
	var k := _k39()
	var em = host.equip_mgr
	var st := _ustyle()
	var tx: Dictionary = st["text"]
	var bagcfg: Dictionary = st.get("bag", {})
	var pd_cfg: Dictionary = st.get("paperdoll", {})
	var wg: Dictionary = st.get("widget", {})
	var rules := EquipDB.rules()
	# E46修(闸T10逮住): 只清内容不清骨架——旧版把Paperdoll/bagv连根free, 下轮get_node全落空
	var tab_eq: HBoxContainer = tab_root.get_child(0)
	var pd: Control = tab_eq.get_node("PDV/Paperdoll")
	var bagv: VBoxContainer = tab_eq.get_child(1)
	var catt: TabContainer = bagv.get_node("CatTabs")
	var tab_st: VBoxContainer = tab_root.get_child(1)
	for c in pd.get_children():
		c.queue_free()
	for c in catt.get_children():
		c.queue_free()
	for c in tab_st.get_children():
		c.queue_free()
	# ===== 纸娃娃: 立绘=同管线渲染角色模型(主人12-06定"保持一个管线": 零新资产零维护) =====
	# 优先级: live(默认, 复制角色visual_root进SubViewport+复用像素化shader) > portrait手工资产槽(特例覆盖) > 剪影兜底
	var mode := String(pd_cfg.get("portrait_mode", "live"))
	var port := String(pd_cfg.get("portrait", ""))
	var pw := float(pd_cfg.get("portrait_size", [98, 150])[0])
	var ph := float(pd_cfg.get("portrait_size", [98, 150])[1])
	var live_ok := false
	if mode == "live":
		live_ok = _attach_live_model(pd, pw, ph, k)
	if not live_ok and port != "" and ResourceLoader.exists(port):
		var pt := TextureRect.new()
		pt.texture = load(port)
		pt.custom_minimum_size = Vector2(pw, ph) * k
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pt.position = Vector2(26 * k, 14 * k)
		pd.add_child(pt)
	elif not live_ok:
		var sil := ColorRect.new()
		var silc: Array = wg.get("silhouette", [0.1, 0.105, 0.14, 1.0])
		sil.color = Color(float(silc[0]), float(silc[1]), float(silc[2]), float(silc[3]) if silc.size() > 3 else 1.0)
		sil.position = Vector2(36 * k, 18 * k)
		sil.size = Vector2(pw * k, ph * k)
		pd.add_child(sil)
		sil.tooltip_text = "live渲染不可用→剪影兜底; 手工立绘可填portrait槽覆盖"

	var sp: Dictionary = pd_cfg.get("slot_pos", {})
	var slot_sz := float(wg.get("slot_size", 46))
	for slot in rules["slots"]:
		var cur := String(em.equipped.get(slot, ""))
		var b := _item_button(cur, String(rules["slot_names"].get(slot, slot)), tx, k)
		b.custom_minimum_size = Vector2(slot_sz * k, slot_sz * k)
		_style_slot(b, wg, k, cur != "")
		var pos: Array = sp.get(slot, [6, 34])
		b.position = Vector2(float(pos[0]) * k, float(pos[1]) * k)
		var nm5 := Label.new()
		nm5.text = String(rules["slot_names"].get(slot, slot))
		nm5.add_theme_font_override("font", _font())
		nm5.add_theme_font_size_override("font_size", int(float(wg.get("slot_label_size", 7)) * k))
		nm5.add_theme_color_override("font_color", _arr_col(wg.get("slot_label_color", [0.6, 0.62, 0.7])))
		nm5.position = Vector2(float(pos[0]) * k, (float(pos[1]) + slot_sz + 1) * k)
		pd.add_child(nm5)
		if cur != "":
			var sl2 := String(slot)
			var cid2 := String(cur)
			b.pressed.connect(func():
				em._unequip_slot(sl2)
				em.bag["equip"].append(cid2)
				_refill())
		pd.add_child(b)
	# ===== E46e属性条: D2人物区下排(探针: VBox把它压扁23px→改pd绝对定位, 本区就是绝对坐标系) =====
	var sb_cfg: Dictionary = st.get("statbar", {})
	var sb_cfg_y := float(sb_cfg.get("y", 200))
	var old_sb = pd.get_node_or_null("StatBar")
	if old_sb != null:
		old_sb.queue_free()
	var sbar := HBoxContainer.new()
	sbar.name = "StatBar"
	sbar.add_theme_constant_override("separation", int(8 * k))
	sbar.position = Vector2(0, float(sb_cfg_y) * k)
	pd.add_child(sbar)
	var sb_sz := int(sb_cfg.get("font_size", 9))
	var sb_col := _arr_col(sb_cfg.get("color", [0.85, 0.86, 0.9]))
	var pstats = host.player.stats
	var sb_items := [["攻", pstats.get_final("attack"), "%.2f"], ["防", pstats.get_final("defense"), "%.0f"], ["血", pstats.get_final("hp_max"), "%.0f"], ["韧", pstats.get_final("poise_max"), "%.0f"], ["速", pstats.get_final("speed"), "%.2f"]]
	for one in sb_items:
		var sl2 := Label.new()
		sl2.text = "%s %s" % [String(one[0]), String(one[2]) % float(one[1])]
		sl2.add_theme_font_override("font", _font())
		sl2.add_theme_font_size_override("font_size", int(sb_sz * k))
		sl2.add_theme_color_override("font_color", sb_col)
		sbar.add_child(sl2)
	# ===== 背包: 分类子页签 × 网格 =====
	var cats: Array = bagcfg.get("cats", [])
	for ci in cats.size():
		var catd: Dictionary = cats[ci]
		var cid := String(catd["id"])
		var grid_tab := ScrollContainer.new()
		grid_tab.name = String(catd["label"])
		catt.add_child(grid_tab)
		# E46b(扎实化): 整理按钮——按稀有度降序+同名聚堆, 规则表驱动(equip_rules.rarity序)
		if cid == "equip":
			var sort_row := HBoxContainer.new()
			grid_tab.add_child(sort_row)
			var sort_btn := Button.new()
			sort_btn.text = "整理"
			sort_btn.focus_mode = Control.FOCUS_NONE
			sort_btn.pressed.connect(_sort_equip_bag)
			sort_row.add_child(sort_btn)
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
			_style_slot(b2, wg, k, true)
			b2.pressed.connect(func(): em.equip_from_bag(cid, idx); _refill())
			grid.add_child(b2)
		# 空格子补齐(网格视觉完整=美术框架感)
		var cap := int(bagcfg.get("capacity_per_cat", 30))
		var cell_sz := float(bagcfg.get("cell_px", 38))
		for e in range(items.size(), cap):
			var be := Button.new()
			be.custom_minimum_size = Vector2(cell_sz * k, cell_sz * k)
			be.disabled = true
			var empty_sb := _box_style(wg.get("cell_bg", [0.1, 0.105, 0.15]), wg.get("cell_empty_border", [0.16, 0.17, 0.21]), int(1 * k))
			# E47(主人②"格子槽位要体现"): disabled态也要边框样式(此前吃主题默认=空格隐形)
			for stkey in ["normal", "hover", "pressed", "disabled"]:
				be.add_theme_stylebox_override(stkey, empty_sb)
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

func _sort_equip_bag() -> void:
	# E46b: 装备包排序=稀有度序(表rarity定义顺序)降序→同稀有度按id, 整理后refill
	var rar_order := {}
	var ro: Array = EquipDB.rarity_order()
	for ri in ro.size():
		rar_order[String(ro[ri])] = ri
	var bag: Array = host.equip_mgr.bag.get("equip", [])
	var keyed := []
	for itid in bag:
		var it: Dictionary = EquipDB.item(String(itid))
		keyed.append([rar_order.get(String(it.get("rarity", "common")), 0), String(itid)])
	keyed.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and String(a[1]) < String(b[1])))
	bag.clear()
	for kv in keyed:
		bag.append(kv[1])
	_refill()

func _item_button(item_id: String, slot_label: String, tx: Dictionary, k: float) -> Button:
	# 件格=图标资产槽优先, 缺省=稀有度色块+首字占位; tooltip=悬停对比(升绿降红)
	var b := Button.new()
	var cell := float(_ustyle().get("bag", {}).get("cell_px", 38))
	b.custom_minimum_size = Vector2(cell * k, cell * k)
	b.focus_mode = Control.FOCUS_NONE  # E47: 不吃Tab焦点导航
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

func _box_style(bg: Array, bor: Array, w: int, radius := 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(float(bg[0]), float(bg[1]), float(bg[2]), float(bg[3]) if bg.size() > 3 else 1.0)
	sb.border_color = Color(float(bor[0]), float(bor[1]), float(bor[2]))
	sb.set_border_width_all(w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(2)
	return sb

func _style_slot(b: Button, wg: Dictionary, k: float, has_item := false) -> void:
	# 槽位统一样式: 深底+亮边框+hover金边(无资产也像正经UI)
	b.add_theme_stylebox_override("normal", _box_style(wg["slot_bg"] if has_item else wg["cell_bg"], wg["slot_border"], int(1 * k)))
	b.add_theme_stylebox_override("hover", _box_style(wg["slot_bg"], wg["slot_hover"], int(2 * k)))
	b.add_theme_stylebox_override("pressed", _box_style(wg["slot_bg"], wg["panel_border"], int(2 * k)))

func _attach_live_model(pd: Control, pw: float, ph: float, k: float) -> bool:
	# 同管线原则: 复制角色模型(含像素化材质——dup携带shader参数)进独立SubViewport, 正机位截帧
	var src = host.player.visual_root if host.player.visual_root != null else host.player.body_mesh
	if src == null:
		return false
	var dup: Node3D = src.duplicate() as Node3D
	if dup == null:
		return false
	# E46d修(截图: 绿底块=blob阴影地面quad被拍进): 立绘只留角色本体
	# E46d修2(截图: 名字过滤没逮到绿块): 几何判据——水平扁且大的mesh=地面/阴影quad, 一律删; 顺带算角色AABB定机位
	var box := AABB()
	var kills: Array = []
	var stackd: Array = [dup]
	while not stackd.is_empty():
		var nd = stackd.pop_back()
		stackd.append_array(nd.get_children())
		if nd is MeshInstance3D:
			# E46e修4: dup未入树时global_transform无父级累积(几何判据失准根因)——QuadMesh大板直接杀(地面/阴影板本体类型)
			var mm: Mesh = (nd as MeshInstance3D).mesh
			var a: AABB = (nd as MeshInstance3D).global_transform * (nd as MeshInstance3D).get_aabb()
			var dims: Array = [a.size.x, a.size.y, a.size.z]
			dims.sort()
			# E46e修6(探针点名: 绿块=ArrayMesh板0.75x0.22x1.27, 旧判据0.2差0.02漏网): 薄轴<0.35且宽轴>0.7=板片通杀
			if dims[0] < 0.35 and dims[2] > 0.7:
				kills.append(nd)
				continue
			box = box.merge(a) if box.has_volume() else a
	for kk in kills:
		kk.queue_free()
	dup.position = Vector3.ZERO
	dup.rotation_degrees = Vector3(0, 0, 0)  # E46e实测: 模型正面=+Z, 180反而成背面
	var vp := SubViewport.new()
	vp.size = Vector2i(int(pw), int(ph))  # E47(主人①"live渲染要像素处理"): 低分辨率渲染+NEAREST放大=与主画面同像素颗粒(原2x高清=塑料感违像素管线)
	vp.world_3d = World3D.new()  # E46e修7(真凶): SubViewport默认继承父Window的world_3d=相机拍的是主场景(草地=主场景地面!), 独立World3D才隔离
	# E46e修5(探针实锤: dup内无绿板, "草地"=GL兼容模式transparent_bg失效时渲染目标未初始化残影): 不玩透明——env背景色=面板同色, 结构上不允许脏数据
	vp.transparent_bg = false
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	# 表检逮住(反向执法生效实锤): 背景色必须读表(widget.panel_bg), 不许硬编码
	var pbg: Array = _ustyle().get("widget", {}).get("panel_bg", [0.07, 0.075, 0.11, 1.0])
	env.background_color = Color(float(pbg[0]), float(pbg[1]), float(pbg[2]))
	we.environment = env
	vp.add_child(we)
	pd.add_child(vp)
	var cam := Camera3D.new()
	var hgt: float = maxf(box.size.y, 1.2)
	var ctr: Vector3 = box.get_center()
	cam.fov = 40.0
	cam.position = Vector3(ctr.x, ctr.y + hgt * 0.1, ctr.z + hgt * 1.9)
	cam.look_at(Vector3(ctr.x, ctr.y, ctr.z - hgt * 0.5), Vector3.UP)
	vp.add_child(cam)
	var dl := DirectionalLight3D.new()
	dl.rotation_degrees = Vector3(-45, -30, 0)
	dl.light_energy = 1.1
	vp.add_child(dl)
	vp.add_child(dup)
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.custom_minimum_size = Vector2(pw, ph) * k
	tr.position = Vector2((85 - pw / 2) * k, 18 * k)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pd.add_child(tr)
	return true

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
