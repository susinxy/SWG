extends Control
# 调参房 fx_lab v268 —— 主人 2026-12-02 定性:"重要后续工具, 以正式程序对待: 美观/易用/健壮"。
# 本轮按"健壮>易用>美观"重写。命名协议保留(SL_/SP_/CP_/TX_/U2_/U3_)=既有探针闸不破。
# 出厂路: sidecar=exe旁三张裸名json(fx_numbers/ui_style/equip_rules), 与主游戏同夹共享。

const LAB_VER := "v271"
const TABLE := "res://data/config/fx_numbers.json"
const TABLE2 := "res://data/config/ui_style.json"
const TABLE3 := "res://data/config/equip_rules.json"
const FONT_FUSION := "res://fonts/ui_fusion12.ttf"
const SIDE_NAMES := ["fx_numbers.json", "ui_style.json", "equip_rules.json"]

var edits: Dictionary = {}
var edits2: Dictionary = {}
var edits3: Dictionary = {}
var load_ok := false          # 三表全读成才允许SAVE(空表覆盖好表=毁灭事故, 结构上不允许)
var dirty := false
var dirty_flags: Array = [false, false, false]  # E43: 逐表改动跟踪(本页签存了不抹别的页签的账)
var status_lbl: Label
var path_lbl: Label
var save_btn: Button
var preview_nodes: Array = []
var _stage: Control = null
var _stage2: Control = null
var _u2_nodes: Array = []
var schema: Dictionary = {}                 # E44通用壳: lab_schema.json
var schema_tables: Array = []               # [{data, res_path, label, dom}]  ti从3起
var schema_tab_nodes: Array = []            # [vbox_col, stage, dropdown]
var drops_sub := 0
var _refreshing := false  # 回填期间不记改动(载入≠修改)
var anim_t := 0.0
var anim_running := false
var _pix_font: Font = null
var _fxn_font_loaded := false

func _ready() -> void:
	DisplayServer.window_set_title("调参房 FX LAB " + LAB_VER)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_size = Vector2i(1280, 720)
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_build_ui()
	_build_schema_tabs()
	_load_all()
	# 正式程序纪律1: 有未存改动关窗必确认(主人案底: 无声丢失)
	get_window().close_requested.connect(_on_close_requested)

func _on_close_requested() -> void:
	if not dirty:
		get_tree().quit()
		return
	var dlg := AcceptDialog.new()
	dlg.dialog_text = "有未保存的改动。\n直接退出将丢失本次调整。"
	dlg.ok_button_text = "仍要退出"
	var cancel := Button.new()
	cancel.text = "回去保存"
	cancel.pressed.connect(func(): dlg.hide(); get_window().grab_focus())
	dlg.add_child(cancel)
	dlg.popup_centered()
	dlg.confirmed.connect(func(): get_tree().quit())

# ---------- sidecar(出厂路) ----------
func _sidecar_dir() -> String:
	var exe_dir := OS.get_executable_path().get_base_dir()
	if DirAccess.dir_exists_absolute(exe_dir) and OS.get_name() in ["Windows", "Linux", "macOS"] and (not OS.is_debug_build() or OS.get_environment("FXLAB_FORCE_SIDECAR") == "1"):
		return exe_dir
	return ""

func _read_table(side_dir: String, res_path: String, bare: String) -> String:
	if side_dir != "":
		var p := side_dir.path_join(bare)
		if FileAccess.file_exists(p):
			return FileAccess.get_file_as_string(p)
	return FileAccess.get_file_as_string(res_path)

func _load_all() -> void:
	load_ok = true
	var sd := _sidecar_dir()
	var raw := _read_table(sd, TABLE, SIDE_NAMES[0])
	var raw2 := _read_table(sd, TABLE2, SIDE_NAMES[1])
	var raw3 := _read_table(sd, TABLE3, SIDE_NAMES[2])
	var a = JSON.parse_string(raw) if raw != "" else null
	var b = JSON.parse_string(raw2) if raw2 != "" else null
	var c = JSON.parse_string(raw3) if raw3 != "" else null
	# 正式程序纪律2: 结构健全校验——缺关键段=拒绝SAVE(空/坏表覆盖好表的路彻底封死)
	if a == null or not (a is Dictionary) or not a.has("kinds"):
		load_ok = false
	else:
		edits = a
	if b == null or not (b is Dictionary) or not b.has("panel"):
		load_ok = false
	else:
		edits2 = b
	if c == null or not (c is Dictionary) or not c.has("rarity"):
		load_ok = false
	else:
		edits3 = c
	dirty = false
	if not load_ok:
		status_lbl.text = "读表失败: 三表必须结构完整才允许保存(防覆盖好表)。请检查/恢复 " + (sd if sd != "" else "工程内") + " 下 json"
		status_lbl.modulate = Color(1, 0.35, 0.3)
		save_btn.disabled = true
		dirty = false
		return
	save_btn.disabled = false
	status_lbl.text = "就绪"
	status_lbl.modulate = Color(0.5, 1, 0.6)
	_refresh_all_controls()
	_rebuild_preview()
	_rebuild_u2_preview()
	for di in schema_tables.size():
		_reload_schema_domain(di)

# ---------- 三表路由(命名协议保留) ----------
func _put(ti: int, path: String, val: Variant) -> void:
	if _refreshing:
		return
	dirty = true
	dirty_flags[ti] = true
	var target: Dictionary
	match ti:
		0: target = edits
		1: target = edits2
		2: target = edits3
		_: target = schema_tables[ti - 3]["data"]
	var keys := path.split("/")
	var cur: Variant = target
	for i in range(keys.size() - 1):
		cur = _descend_create(cur, keys[i])
	var leaf := keys[keys.size() - 1]
	if ti == 2 and (leaf == "color" or keys.size() == 2):
		# rarity/common={color,score_w}: 只写color子字段, 不毁结构(score_w=更优判定命根子)
		cur["color"] = val
	else:
		_set_leaf(cur, leaf, val)
	if ti == 0:
		_rebuild_preview()
	else:
		_rebuild_u2_preview()

func _descend_create(cur: Variant, k: String) -> Variant:
	if cur is Dictionary:
		if not cur.has(k) or not (cur[k] is Dictionary or cur[k] is Array):
			cur[k] = {}
		return cur[k]
	if cur is Array and k.is_valid_int() and int(k) < cur.size():
		return cur[int(k)]
	return {}

func _set_leaf(cur: Variant, leaf: String, val: Variant) -> void:
	if cur is Dictionary:
		cur[leaf] = val
	elif cur is Array and leaf.is_valid_int() and int(leaf) < cur.size():
		cur[int(leaf)] = val

func _pick(ti: int, path: String) -> Variant:
	var target: Variant
	match ti:
		0: target = edits
		1: target = edits2
		2: target = edits3
		_: target = schema_tables[ti - 3]["data"]
	for k in path.split("/"):
		if target is Dictionary and target.has(k):
			target = target[k]
		elif target is Array and k.is_valid_int() and int(k) < target.size():
			target = target[int(k)]
		else:
			return null
	return target

# ---------- 顶栏(状态常驻, 不再藏列表底) ----------
func _build_ui() -> void:
	var th := Theme.new()
	var fj := load(FONT_FUSION) as Font
	if fj != null:
		th.default_font = fj
		th.default_font_size = 14
	var rootv := VBoxContainer.new()
	rootv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rootv.add_theme_constant_override("separation", 4)
	add_child(rootv)
	theme = th  # E42修(截图自验): 主题必须设到根控件——只给tc则顶栏/底栏仍用默认字体=豆腐块

	# 顶栏两行: 版本/路径自证 + 状态
	var top := VBoxContainer.new()
	rootv.add_child(top)
	path_lbl = Label.new()
	path_lbl.text = "FX LAB " + LAB_VER
	top.add_child(path_lbl)
	status_lbl = Label.new()
	status_lbl.text = "..."
	top.add_child(status_lbl)

	var tc := TabContainer.new()
	tc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rootv.add_child(tc)
	_apply_dark_theme(tc, th)

	# ===== 页签1: 伤害数字 =====
	var tab1 := HBoxContainer.new()
	tab1.name = "伤害数字"
	tc.add_child(tab1)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab1.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	col.add_child(_hdr("字体 / 描边"))
	_num(col, 0, "font_size", "字号", 6, 48, 1)
	_num(col, 0, "outline_size", "描边粗细", 0, 20, 1)
	_color(col, 0, "outline_color", "描边颜色")
	col.add_child(_hdr("动效曲线"))
	_num(col, 0, "life_s", "寿命(秒)", 0.2, 2.0, 0.05)
	_num(col, 0, "fade_s", "淡出(秒)", 0.0, 1.5, 0.05)
	_num(col, 0, "jitter_px", "防叠抖动(px)", 0, 24, 1)
	_num(col, 0, "track_gap", "轨道间距(px)", 0, 60, 1)
	_num(col, 0, "max_on_screen", "同屏上限", 5, 80, 1)
	col.add_child(_sub("弹跳"))
	_num(col, 0, "pop/overshoot", "过冲倍率", 0.0, 1.0, 0.05)
	_num(col, 0, "pop/settle_s", "回弹时长(秒)", 0.02, 0.5, 0.01)
	col.add_child(_sub("上浮"))
	_num(col, 0, "rise/height_m", "上浮高度", 0.0, 2.0, 0.05)
	_num(col, 0, "rise/ease_rate", "减速率", 1.0, 15.0, 0.5)
	col.add_child(_hdr("三态(克制 / 被克 / 普通)"))
	for kind in ["ke", "kebei", "normal"]:
		col.add_child(_sub({"ke": "克制·金大字", "kebei": "被克·灰小字", "normal": "普通·白中字"}[kind]))
		_color(col, 0, "kinds/%s/color" % kind, "颜色")
		_num(col, 0, "kinds/%s/scale" % kind, "大小倍率", 0.4, 3.0, 0.05)
	col.add_child(_hdr("图标"))
	_num(col, 0, "icon_scale", "图标缩放(×8px)", 1.0, 6.0, 0.5)
	for kind in ["ke", "kebei", "normal"]:
		_tex(col, 0, "kind_icons/%s" % kind, {"ke": "克制图标", "kebei": "被克图标", "normal": "普通图标"}[kind])
	col.add_child(_hdr("布局偏移(画布px)"))
	for part in ["icon", "number", "kind_icon"]:
		col.add_child(_sub({"icon": "第一图标", "number": "数字", "kind_icon": "第二图标"}[part]))
		_num(col, 0, "layout/%s/x" % part, "横向", -40, 60, 1)
		_num(col, 0, "layout/%s/y" % part, "纵向", -40, 60, 1)
	col.add_child(_hdr("图例"))
	_num(col, 0, "legend/x", "锚点x", 100, 480, 1)
	_num(col, 0, "legend/y", "锚点y", 0, 60, 1)
	_num(col, 0, "legend/gap", "组间距", 0, 30, 1)
	_num(col, 0, "legend/alpha", "透明度", 0.0, 1.0, 0.05)
	_color(col, 0, "legend/color", "图例颜色")

	var prev := VBoxContainer.new()
	prev.custom_minimum_size = Vector2(360, 0)
	prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab1.add_child(prev)
	prev.add_child(_hdr("实时预览(三态飘字)"))
	var br1 := HBoxContainer.new()
	col.add_child(br1)
	save_btn = Button.new()
	save_btn.text = "保存本页签(伤害数字表)"
	save_btn.pressed.connect(func(): _save_scoped([0]))
	br1.add_child(save_btn)
	var rl1 := Button.new()
	rl1.text = "重载入本页签表"
	rl1.pressed.connect(_load_all)
	br1.add_child(rl1)
	var rp1 := Button.new()
	rp1.text = "重播动画"
	rp1.pressed.connect(func(): anim_running = true; anim_t = 0.0)
	br1.add_child(rp1)

	var stage := Control.new()
	stage.name = "Stage"
	stage.custom_minimum_size = Vector2(360, 420)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	prev.add_child(stage)
	_stage = stage

	# ===== 页签2: UI 主题 =====
	var t2 := HBoxContainer.new()
	t2.name = "UI 主题"
	tc.add_child(t2)
	var scroll2 := ScrollContainer.new()
	scroll2.custom_minimum_size = Vector2(430, 0)
	scroll2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t2.add_child(scroll2)
	var col2 := VBoxContainer.new()
	col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll2.add_child(col2)
	col2.add_child(_hdr("面板"))
	_num(col2, 1, "panel/width", "宽度", 200, 800, 5)
	_num(col2, 1, "panel/height", "高度", 120, 500, 5)
	_num(col2, 1, "panel/border_width", "边框粗细", 0, 8, 1)
	_num(col2, 1, "panel/padding", "内边距", 0, 40, 1)
	_num(col2, 1, "panel/col_gap", "列间距", 0, 40, 2)
	_num(col2, 1, "panel/row_gap", "行间距", 0, 20, 1)
	_color(col2, 1, "panel/bg_color", "背景色")
	_color(col2, 1, "panel/border_color", "边框色")
	col2.add_child(_hdr("文字"))
	_num(col2, 1, "text/title_size", "标题字号", 8, 32, 1)
	_num(col2, 1, "text/body_size", "正文字号", 6, 24, 1)
	_num(col2, 1, "text/hint_size", "提示字号", 6, 24, 1)
	_color(col2, 1, "text/title_color", "标题色")
	_color(col2, 1, "text/hint_color", "提示色")
	_color(col2, 1, "text/empty_slot_color", "空槽色")
	_color(col2, 1, "text/stat_color", "属性色")
	_color(col2, 1, "text/wuxing_color", "五行色")
	col2.add_child(_hdr("稀有度色(装备名显示色)"))
	_color(col2, 2, "rarity/common", "普通")
	_color(col2, 2, "rarity/rare", "稀有")
	_color(col2, 2, "rarity/epic", "史诗")
	col2.add_child(_hdr("资产槽"))
	_tex(col2, 1, "panel/bg_image", "背景贴图")
	_tex(col2, 1, "text/font", "字体文件")
	var btnrow2 := HBoxContainer.new()
	col2.add_child(btnrow2)

	var br2 := HBoxContainer.new()
	col2.add_child(br2)
	var sv2 := Button.new()
	sv2.text = "保存本页签(UI主题+稀有度色)"
	sv2.pressed.connect(func(): _save_scoped([1, 2]))
	br2.add_child(sv2)
	var rl2 := Button.new()
	rl2.text = "重载入本页签表"
	rl2.pressed.connect(_load_all)
	br2.add_child(rl2)

	var prev2 := VBoxContainer.new()
	prev2.custom_minimum_size = Vector2(360, 0)
	prev2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t2.add_child(prev2)
	prev2.add_child(_hdr("面板预览(真镜像取色)"))
	var stage2 := Control.new()
	stage2.name = "Stage2"
	stage2.custom_minimum_size = Vector2(360, 420)
	stage2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage2.clip_contents = true
	prev2.add_child(stage2)
	_stage2 = stage2

	# E43(主人12-03两问): 按钮跟页签走——每页签只管/只存自己涉及的表, 功能按钮各归各
	path_lbl.text = "FX LAB " + LAB_VER + "    读写目录: " + (_sidecar_dir() if _sidecar_dir() != "" else "(编辑器模式=工程内)")

# ---------- E44 通用壳: schema驱动页签 ----------
func _build_schema_tabs() -> void:
	var raw := FileAccess.get_file_as_string("res://tools/lab_schema.json")
	if raw == "":
		return
	schema = JSON.parse_string(raw)
	var tc := _find_tabcontainer(self)
	var di := 0
	for dom in schema["domains"]:
		var ti: int = 3 + di
		dirty_flags.append(false)
		var init_path := String(dom["table"])
		if dom.has("subtables"):
			init_path = init_path + String(dom["subtables"][0]) + ".json"  # E44修: 子表域初始加载首表(此前拿目录当文件读=页签全0)
		var st := {"data": {}, "res_path": init_path, "label": String(dom["label"]), "dom": dom, "mode": String(dom.get("mode", "fields"))}
		schema_tables.append(st)
		var tab := HBoxContainer.new()
		tab.name = String(dom["label"])
		tc.add_child(tab)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(430, 0)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_child(scroll)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(col)
		# drops子表下拉
		if dom.has("subtables"):
			var dd := OptionButton.new()
			for stn in dom["subtables"]:
				dd.add_item(String(stn))
			dd.item_selected.connect(func(idx: int):
				drops_sub = idx
				st["res_path"] = "res://data/drops/" + String(dom["subtables"][idx]) + ".json"
				_reload_schema_domain(di))
			col.add_child(dd)
		col.add_child(_hdr("字段"))
		if String(dom.get("mode", "fields")) == "pipeline":
			# E47c: 管线域=从actions.json词典自动生成控件(一本词典四方消费实证: 控件即schema)
			_build_pipeline_fields(col, ti)
		else:
			for fld in dom["fields"]:
				var fpath := String(fld["path"])
				match String(fld["type"]):
					"num":
						_num(col, ti, fpath, String(fld["label"]), float(fld["min"]), float(fld["max"]), float(fld["step"]), String(fld.get("hint", "")))
					"color":
						_color(col, ti, fpath, String(fld["label"]), String(fld.get("hint", "")))
		var btnr := HBoxContainer.new()
		col.add_child(btnr)
		var sv := Button.new()
		sv.text = "保存本页签(" + String(dom["label"]) + ")"
		sv.pressed.connect(func(): _save_scoped([ti]))
		btnr.add_child(sv)
		var prev := VBoxContainer.new()
		prev.custom_minimum_size = Vector2(360, 0)
		prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_child(prev)
		prev.add_child(_hdr("预览(" + String(dom["preview"]) + ")"))
		var stage := Control.new()
		stage.custom_minimum_size = Vector2(360, 420)
		stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.clip_contents = true
		prev.add_child(stage)
		schema_tab_nodes.append({"col": col, "stage": stage, "dom_i": di})
		di += 1

func _build_pipeline_fields(col: Node, ti: int) -> void:
	# 词典路径从schema顶层读
	var dict_path := "res://data/config/actions.json"
	if schema is Dictionary and schema.has("action_dict"):
		dict_path = String(schema["action_dict"])
	var dj: Variant = TableIO.load_json(dict_path)
	if dj == null:
		col.add_child(_hdr("!! 动作词典读不到"))
		return
	var pl: Dictionary = schema_tables[ti - 3]["data"].get("pipeline", {})
	for ev in pl:
		col.add_child(_sub(String(ev)))
		for act in pl[ev]:
			var an := String(act.get("action", ""))
			var spec: Dictionary = (dj["actions"] as Dictionary).get(an, {})
			if spec.is_empty():
				col.add_child(_hdr("!! 未登记动作 " + an))
				continue
			# enabled开关
			var row := HBoxContainer.new()
			col.add_child(row)
			var lab := Label.new(); lab.text = String(spec.get("desc", an)).substr(0, min(18, String(spec.get("desc", an)).length())); lab.custom_minimum_size = Vector2(110, 0); row.add_child(lab)
			var tog := CheckBox.new(); tog.name = "S%d_CB_%s__%s__enabled" % [ti, String(ev), an]
			tog.button_pressed = bool(act.get("enabled", true))
			tog.tooltip_text = "%s.%s.enabled" % [ev, an]
			var evn := String(ev); var an2 := an
			tog.toggled.connect(func(on: bool):
				var a2 = schema_tables[ti - 3]["data"]["pipeline"][evn]
				for act2 in a2:
					if String(act2.get("action", "")) == an2:
						act2["enabled"] = on)
			row.add_child(tog)
			# 参数滑条(从词典schema长出来)
			for pk in spec.get("params", {}):
				var pspec: Dictionary = (spec["params"] as Dictionary)[pk]
				if String(pspec.get("type", "")) != "num":
					continue
				var row2 := HBoxContainer.new()
				col.add_child(row2)
				var lab2 := Label.new(); lab2.text = "  " + String(pspec.get("note", pk)); lab2.custom_minimum_size = Vector2(110, 0); row2.add_child(lab2)
				var sl := HSlider.new(); sl.min_value = float(pspec["min"]); sl.max_value = float(pspec["max"]); sl.step = float(pspec.get("step", 0.05))
				sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sl.name = "S%d_SL_%s__%s__%s" % [ti, String(ev), an, String(pk)]
				row2.add_child(sl)
				var sp := SpinBox.new(); sp.min_value = float(pspec["min"]); sp.max_value = float(pspec["max"]); sp.step = float(pspec.get("step", 0.05))
				sp.name = "S%d_SP_%s__%s__%s" % [ti, String(ev), an, String(pk)]
				row2.add_child(sp)
				var evn3 := String(ev); var an3 := an; var pk3 := String(pk)
				sl.value_changed.connect(func(v: float):
					sp.value = v
					for act3 in schema_tables[ti - 3]["data"]["pipeline"][evn3]:
						if String(act3.get("action", "")) == an3:
							if not act3.has("params"):
								act3["params"] = {}
							act3["params"][pk3] = v)
				sp.value_changed.connect(func(v: float):
					sl.value = v
					for act3 in schema_tables[ti - 3]["data"]["pipeline"][evn3]:
						if String(act3.get("action", "")) == an3:
							if not act3.has("params"):
								act3["params"] = {}
							act3["params"][pk3] = v)

func _find_tabcontainer(n: Node) -> TabContainer:
	if n is TabContainer:
		return n
	for c in n.get_children():
		var r := _find_tabcontainer(c)
		if r != null:
			return r
	return null

func _reload_schema_domain(di: int) -> void:
	var st: Dictionary = schema_tables[di]
	var v = TableIO.load_json(String(st["res_path"]))
	st["data"] = v if v is Dictionary else {}
	if String(st.get("mode", "")) == "pipeline":
		# 管线域控件是动态生成(依赖载入数据): 载入后重建该页签, 静态域走回填
		_rebuild_pipeline_tab(di)
	_refresh_all_controls()
	_refresh_schema_preview(di)

func _rebuild_pipeline_tab(di: int) -> void:
	var tn: Dictionary = schema_tab_nodes[di]
	var col: VBoxContainer = tn["col"]
	for c in col.get_children():
		c.queue_free()
	var ti: int = 3 + di
	col.add_child(_hdr("字段"))
	_build_pipeline_fields(col, ti)

func _refresh_schema_preview(di: int) -> void:
	var tn: Dictionary = schema_tab_nodes[di]
	var stage: Control = tn["stage"]
	for c in stage.get_children():
		c.queue_free()
	var st: Dictionary = schema_tables[di]
	var dom: Dictionary = st["dom"]
	match String(dom["preview"]):
		"card":
			var tv := VBoxContainer.new()
			tv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			stage.add_child(tv)
			for fld in dom["fields"]:
				var l := Label.new()
				var val = _pick(3 + di, String(fld["path"]))
				l.text = "%s = %s" % [String(fld["label"]), str(val)]
				tv.add_child(l)
		"curve":
			var pts: Array = []
			var atk_curve: Array = st["data"].get("player", {}).get("curve", {}).get("attack", [])
			for i in range(mini(atk_curve.size(), 10)):
				pts.append(Vector2(20 + i * 32.0, 200.0 - float(atk_curve[i]) * 40.0))
			if pts.size() >= 2:
				var line := Line2D.new()
				line.points = PackedVector2Array(pts)
				line.width = 3.0
				line.default_color = Color(0.55, 0.7, 1.0)
				stage.add_child(line)
				var lbl := Label.new()
				lbl.text = "攻成长曲线(出厂≈线性+5%/级)\n当前: " + str(atk_curve)
				stage.add_child(lbl)
		"bar":
			var items: Array = st["data"].get("items", [])
			var total := 0.0
			for it in items:
				total += float(it["weight"])
			var y := 10.0
			for it in items:
				var frac: float = (float(it["weight"]) / total) if total > 0.0 else 0.0
				var bar := ColorRect.new()
				bar.color = Color(0.42, 0.56, 0.85)
				bar.position = Vector2(10, y)
				bar.size = Vector2(frac * 300.0, 16)
				stage.add_child(bar)
				var l2 := Label.new()
				l2.text = "%s %d%%" % [String(it["item"]), int(roundf(frac * 100))]
				l2.position = Vector2(315, y)
				stage.add_child(l2)
				y += 22.0

func _apply_dark_theme(tc: TabContainer, th: Theme) -> void:
	var panel_bg := StyleBoxFlat.new()
	panel_bg.bg_color = Color(0.11, 0.12, 0.15)
	panel_bg.set_content_margin_all(6)
	th.set_stylebox("panel", "TabContainer", panel_bg)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.17, 0.18, 0.23) if state == "normal" else Color(0.24, 0.26, 0.34)
		sb.set_corner_radius_all(3)
		sb.set_content_margin_all(6)
		th.set_stylebox(state, "Button", sb)
	var scr := StyleBoxFlat.new()
	scr.bg_color = Color(0.10, 0.11, 0.13)
	scr.set_corner_radius_all(4)
	th.set_stylebox("panel", "ScrollContainer", scr)
	# E43.1修2: 轨道高度用expand_margin内缩(content_margin负值会压塌=上一版隐形病根); grabber是贴图槽不吃StyleBox, 白圆点保留
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(0.30, 0.32, 0.40)
	sl.set_corner_radius_all(3)
	sl.expand_margin_top = -7.0
	sl.expand_margin_bottom = -7.0
	th.set_stylebox("slider", "HSlider", sl)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.42, 0.56, 0.85)
	fill.set_corner_radius_all(3)
	fill.expand_margin_top = -7.0
	fill.expand_margin_bottom = -7.0
	th.set_stylebox("grabber_area", "HSlider", fill)
	var fill_h := StyleBoxFlat.new()
	fill_h.bg_color = Color(0.55, 0.7, 1.0)
	fill_h.set_corner_radius_all(3)
	fill_h.expand_margin_top = -7.0
	fill_h.expand_margin_bottom = -7.0
	th.set_stylebox("grabber_area_highlight", "HSlider", fill_h)
	th.set_color("font_color", "Label", Color(0.85, 0.86, 0.9))
	th.set_color("font_color", "Button", Color(0.9, 0.9, 0.94))
	for st2 in ["tab", "tab_selected"]:
		var ts := StyleBoxFlat.new()
		ts.bg_color = Color(0.15, 0.16, 0.2) if st2 == "tab" else Color(0.28, 0.32, 0.45)
		ts.set_corner_radius_all(3)
		ts.set_content_margin_all(7)
		th.set_stylebox(st2, "TabContainer", ts)
	var bgrect := ColorRect.new()
	bgrect.color = Color(0.09, 0.10, 0.12)
	bgrect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bgrect.z_index = -10
	add_child(bgrect)
	tc.theme = th

# ---------- 控件工厂(中文标签+改动标记dot+单项恢复默认↺) ----------
func _hdr(t: String) -> Label:
	var l := Label.new()
	l.text = "══ " + t + " ══"
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(1, 0.88, 0.5))
	return l

func _sub(t: String) -> Label:
	var l := Label.new()
	l.text = "· " + t
	l.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))
	return l

func _dot(row: HBoxContainer) -> Label:
	var d := Label.new()
	d.text = "  "
	d.name = "DOT"
	row.add_child(d)
	return d

func _num(parent: Node, ti: int, path: String, label: String, lo: float, hi: float, step: float, tip := "") -> void:
	var row := HBoxContainer.new()
	row.name = "ROW_" + ("T%d_" % ti) + path.replace("/", "__")
	parent.add_child(row)
	var d := _dot(row)
	d.set_meta("path", "%d|%s" % [ti, path])
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(110, 0); row.add_child(lab)
	if tip != "":
		lab.tooltip_text = tip  # E45.1(主人③): 字段意义悬停即显
		row.tooltip_text = tip
	var sl := HSlider.new(); sl.min_value = lo; sl.max_value = hi; sl.step = step
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.name = ("SL_" if ti == 0 else "U2_SL_" if ti == 1 else "U3_SL_" if ti == 2 else "S%d_SL_" % ti) + path.replace("/", "__")
	row.add_child(sl)
	var sp := SpinBox.new(); sp.min_value = lo; sp.max_value = hi; sp.step = step
	sp.custom_minimum_size = Vector2(90, 0)
	sp.name = ("SP_" if ti == 0 else "U2_SP_" if ti == 1 else "U3_SP_" if ti == 2 else "S%d_SP_" % ti) + path.replace("/", "__")
	row.add_child(sp)
	sl.value_changed.connect(func(v: float): sp.value = v; _put(ti, path, v); _mark(d, ti))
	sp.value_changed.connect(func(v: float): sl.value = v; _put(ti, path, v); _mark(d, ti))
	var rst := Button.new(); rst.text = "↺"; rst.tooltip_text = "恢复出厂值"
	rst.custom_minimum_size = Vector2(30, 0)
	rst.pressed.connect(func():
		var dv: float = _default_val(ti, path)
		sl.value = dv; sp.value = dv
		_put(ti, path, dv); d.text = "  ")
	row.add_child(rst)

func _color(parent: Node, ti: int, path: String, label: String, tip := "") -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var d := _dot(row)
	d.set_meta("path", "%d|%s" % [ti, path])
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(110, 0); row.add_child(lab)
	if tip != "":
		lab.tooltip_text = tip
	var cp := ColorPickerButton.new()
	cp.name = ("CP_" if ti == 0 else "U2_CP_" if ti == 1 else "U3_CP_" if ti == 2 else "S%d_CP_" % ti) + path.replace("/", "__")
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp.custom_minimum_size = Vector2(0, 26)
	row.add_child(cp)
	cp.color_changed.connect(func(c: Color): _put(ti, path, [c.r, c.g, c.b]); _mark(d, ti))

func _mark(d: Label, ti: int) -> void:
	if _refreshing or not dirty_flags[ti]:
		return
	d.text = "●"
	d.add_theme_color_override("font_color", Color(1, 0.7, 0.2))

func _tex(parent: Node, ti: int, path: String, label: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(110, 0); row.add_child(lab)
	var le := LineEdit.new()
	le.name = ("U2_TX_" if ti == 1 else "TX_") + path.replace("/", "__")
	le.placeholder_text = "res://... 留空=不挂"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(le)
	var chk := Label.new(); chk.text = "  "; row.add_child(chk)
	le.text_changed.connect(func(t: String):
		_put(ti, path, t)
		if t == "":
			chk.text = "  "
		elif ResourceLoader.exists(t):
			chk.text = " ✓"; chk.add_theme_color_override("font_color", Color(0.5, 1, 0.6))
		else:
			chk.text = " ✗不存在"; chk.add_theme_color_override("font_color", Color(1, 0.4, 0.3)))

# 出厂默认值(恢复用): 从pck内表读(与sidecar活表分离)
func _default_val(ti: int, path: String) -> float:
	var raw := FileAccess.get_file_as_string([TABLE, TABLE2, TABLE3][ti])
	var d = JSON.parse_string(raw)
	if d == null:
		return 0.0
	for k in path.split("/"):
		if d is Dictionary and d.has(k):
			d = d[k]
		else:
			return 0.0
	return float(d) if (d is float or d is int) else 0.0

# ---------- 回填(命名协议保留: SL_/SP_/CP_/TX_ + U2_/U3_) ----------
func _refresh_all_controls() -> void:
	_refreshing = true
	_walk(self, _fill_one)
	_refreshing = false

func _fill_one(n: Node) -> void:
	var nm := String(n.name)
	var ti := 0
	var prefix := ""
	if nm.length() >= 3 and nm[0] == "S" and nm[2] == "_" and nm[1].is_valid_int() and int(nm[1]) >= 3:
		ti = int(nm[1]); prefix = "S%d_" % ti
	elif nm.begins_with("U2_"):
		ti = 1; prefix = "U2_"
	elif nm.begins_with("U3_"):
		ti = 2; prefix = "U3_"
	if prefix != "":
		var kind := nm.substr(prefix.length())
		if not (kind.begins_with("SL_") or kind.begins_with("SP_") or kind.begins_with("CP_") or kind.begins_with("TX_")):
			return
		var path := kind.substr(3).replace("__", "/")
		if kind.begins_with("CB_"):
			# 管线域开关回填: CB_{ev}__{act}_enabled
			var rest := kind.substr(3)
			var parts := rest.split("__")
			if parts.size() == 2:
				var pipe: Array = schema_tables[ti - 3]["data"].get("pipeline", {}).get(parts[0], [])
				for act9 in pipe:
					if String(act9.get("action", "")) == parts[1].replace("__", "/"):
						n.button_pressed = bool(act9.get("enabled", true))
			return
		if kind.begins_with("SL_") or kind.begins_with("SP_"):
			var v2 = _pick(ti, path)
			if v2 == null and String(schema_tables[ti - 3].get("mode", "")) == "pipeline":
				# 管线参数回填: path=ev__act__param
				var pp := path.split("__")
				if pp.size() == 3:
					for act10 in schema_tables[ti - 3]["data"].get("pipeline", {}).get(pp[0], []):
						if String(act10.get("action", "")) == pp[1]:
							v2 = act10.get("params", {}).get(pp[2], null)
			if v2 != null and (v2 is float or v2 is int):
				n.value = float(v2)
		elif kind.begins_with("CP_"):
			var arr2 = _pick(ti, path)
			if ti == 2:
				var dic: Variant = arr2
				if dic is Dictionary and dic.has("color"):
					arr2 = dic["color"]
			if arr2 is Array and arr2.size() >= 3:
				n.color = Color(float(arr2[0]), float(arr2[1]), float(arr2[2]))
		elif kind.begins_with("TX_"):
			var s2 = _pick(ti, path)
			n.text = String(s2) if s2 != null else ""
		return
	if nm.begins_with("SL_") or nm.begins_with("SP_"):
		var v = _pick(0, nm.substr(3).replace("__", "/"))
		if v != null and (v is float or v is int):
			n.value = float(v)
	elif nm.begins_with("CP_"):
		var arr = _pick(0, nm.substr(3).replace("__", "/"))
		if arr is Array and arr.size() >= 3:
			n.color = Color(float(arr[0]), float(arr[1]), float(arr[2]))
	elif nm.begins_with("TX_"):
		var s = _pick(0, nm.substr(3).replace("__", "/"))
		n.text = String(s) if s != null else ""

func _walk(n: Node, f: Callable) -> void:
	f.call(n)
	for c in n.get_children():
		_walk(c, f)

# ---------- 预览1: 三态飘字 ----------
func _rebuild_preview() -> void:
	if _stage == null or not is_instance_valid(_stage):
		return
	for pn in preview_nodes:
		pn.queue_free()
	preview_nodes.clear()
	var i := 0
	for kind in ["ke", "kebei", "normal"]:
		_make_composite(_stage, kind, Vector2.ZERO)
		preview_nodes[-1].set_meta("idx", i)
		i += 1
	anim_running = true
	anim_t = 0.0

func _make_composite(stage: Node, kind: String, at: Vector2) -> void:
	var kd: Dictionary = _pick(0, "kinds/" + kind)
	var box := Control.new()
	box.position = at
	stage.add_child(box)
	var isc := float(_pick(0, "icon_scale"))
	var lay: Dictionary = _pick(0, "layout")
	var kpath := String(_pick(0, "kind_icons/" + kind))
	if kpath != "":
		var ktex := load(kpath) as Texture2D
		if ktex != null:
			var ki := TextureRect.new()
			ki.texture = ktex
			ki.size = Vector2(8.0 * isc, 8.0 * isc)
			ki.stretch_mode = TextureRect.STRETCH_SCALE
			ki.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var kp: Dictionary = lay.get("kind_icon", {})
			ki.position = Vector2(float(kp.get("x", 0)), float(kp.get("y", -10)))
			box.add_child(ki)
	var lbl := Label.new()
	var np: Dictionary = lay.get("number", {})
	lbl.position = Vector2(float(np.get("x", 20)), float(np.get("y", 0)))
	if not _fxn_font_loaded:
		_pix_font = load(String(_pick(0, "font"))) as Font
		_fxn_font_loaded = true
	if _pix_font != null:
		lbl.add_theme_font_override("font", _pix_font)
	lbl.add_theme_font_size_override("font_size", int(_pick(0, "font_size")))
	lbl.text = "25" if kind != "ke" else "26"
	var col: Array = kd.get("color", [1, 1, 1])
	lbl.add_theme_color_override("font_color", Color(float(col[0]), float(col[1]), float(col[2])))
	var oc: Array = _pick(0, "outline_color")
	if oc is Array and oc.size() >= 3:
		lbl.add_theme_color_override("font_outline_color", Color(float(oc[0]), float(oc[1]), float(oc[2])))
	lbl.add_theme_constant_override("outline_size", int(_pick(0, "outline_size")))
	box.add_child(lbl)
	preview_nodes.append(box)
	box.set_meta("base", float(kd.get("scale", 1.0)))
	box.set_meta("num_x", float(np.get("x", 20)))

func _process(delta: float) -> void:
	if _stage == null or not is_instance_valid(_stage) or preview_nodes.is_empty():
		return
	var sw: float = _stage.size.x
	var sh: float = maxf(_stage.size.y, 200.0)
	var ps: float = maxf(1.0, sw / 300.0)
	for box in preview_nodes:
		if not is_instance_valid(box):
			continue
		var idx := int(box.get_meta("idx"))
		var bs := float(box.get_meta("base"))
		var est_w: float = (float(box.get_meta("num_x")) + 2.0 * float(_pick(0, "font_size"))) * bs * ps
		box.position = Vector2(sw * (idx + 0.5) / 3.0 - est_w * 0.5, sh * 0.5)
	if not anim_running:
		return
	anim_t += delta
	var life := float(_pick(0, "life_s"))
	var pop_o := float(_pick(0, "pop/overshoot"))
	var pop_t := float(_pick(0, "pop/settle_s"))
	var rise_h := float(_pick(0, "rise/height_m"))
	var ease_r := float(_pick(0, "rise/ease_rate"))
	var fade_t := float(_pick(0, "fade_s"))
	for box in preview_nodes:
		if not is_instance_valid(box):
			continue
		var t := anim_t
		var bs2 := float(box.get_meta("base"))
		if t > life:
			box.modulate.a = 1.0
			box.scale = Vector2(bs2 * ps, bs2 * ps)
			continue
		var pop := 1.0 + pop_o * maxf(0.0, 1.0 - t / maxf(pop_t, 0.001))
		var rise := rise_h * (1.0 - exp(-t * ease_r))
		box.scale = Vector2(bs2 * pop * ps, bs2 * pop * ps)
		box.position.y = sh * 0.5 - rise * 40.0 * ps
		box.modulate.a = clampf((life - t) / maxf(fade_t, 0.001), 0.0, 1.0)

# ---------- 预览2: 真镜像mock(稀有度色取活表, 与游戏同逻辑) ----------
func _rebuild_u2_preview() -> void:
	if _stage2 == null or not is_instance_valid(_stage2):
		return
	for n in _u2_nodes:
		n.queue_free()
	_u2_nodes.clear()
	if edits2.is_empty() or edits3.is_empty():
		return
	var box := PanelContainer.new()
	box.name = "U2Box"
	_stage2.add_child(box)
	_u2_nodes.append(box)
	var pn: Dictionary = edits2.get("panel", {})
	var tx: Dictionary = edits2.get("text", {})
	box.custom_minimum_size = Vector2(float(pn.get("width", 430)) * 0.7, float(pn.get("height", 245)) * 0.7)
	box.position = Vector2(10, 10)
	var bg := StyleBoxFlat.new()
	var bc: Array = pn.get("bg_color", [0.07, 0.07, 0.1, 0.96])
	bg.bg_color = Color(float(bc[0]), float(bc[1]), float(bc[2]), float(bc[3]))
	var ec: Array = pn.get("border_color", [0.55, 0.5, 0.3])
	bg.border_color = Color(float(ec[0]), float(ec[1]), float(ec[2]))
	bg.set_border_width_all(int(pn.get("border_width", 2)))
	bg.set_content_margin_all(float(pn.get("padding", 14)) * 0.7)
	box.add_theme_stylebox_override("panel", bg)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", int(pn.get("col_gap", 18) * 0.7))
	box.add_child(hrow)
	var rar: Dictionary = edits3.get("rarity", {})
	var mock2 := [["装 备", ["武器: 青锋剑", "common"], ["护甲: —", ""]], ["背 包", ["1. 离火刀", "rare"], ["2. 云纹铠", "rare"], ["3. 寒露玉佩", "epic"]], ["属 性", ["攻击: 1.15", "stat"], ["防御: 8.0", "stat"], ["Tab 关闭", "hint"]]]
	for colmock in mock2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", int(pn.get("row_gap", 4) * 0.7))
		hrow.add_child(col)
		var ri := 0
		for line in colmock:
			var l := Label.new()
			var txt: Array = line if line is Array else [line, ""]
			l.text = String(txt[0])
			var is_title := ri == 0
			l.add_theme_font_size_override("font_size", int(tx.get("title_size", 16) if is_title else tx.get("body_size", 12)))
			var cc: Array = tx.get("title_color", [1, 0.88, 0.5])
			if not is_title:
				match String(txt[1]):
					"stat": cc = tx.get("stat_color", [0.9, 0.9, 0.93])
					"hint": cc = tx.get("hint_color", [0.5, 0.5, 0.55])
					"": cc = tx.get("empty_slot_color", [0.55, 0.55, 0.6])
					_:
						var rv: Variant = rar.get(String(txt[1]))
						cc = rv["color"] if (rv is Dictionary and rv.has("color")) else [0.92, 0.92, 0.95]
			l.add_theme_color_override("font_color", Color(float(cc[0]), float(cc[1]), float(cc[2])))
			col.add_child(l)
			ri += 1

# ---------- 保存(备份+逐表计账+同夹检测) ----------
func _save_scoped(scope: Array) -> void:
	if not load_ok:
		return
	var sd := _sidecar_dir()
	var results: Array = []
	var oks := 0
	var eds := [edits, edits2, edits3]
	for i in scope:
		var target: String
		var content: Variant
		if i < 3:
			target = (sd.path_join(SIDE_NAMES[i])) if sd != "" else [TABLE, TABLE2, TABLE3][i]
			content = eds[i]
		else:
			var st: Dictionary = schema_tables[i - 3]
			# 壳域写回: 活表镜像路径(exe旁data/...), 无sidecar环境写res://对应文件
			var rel := String(st["res_path"]).trim_prefix("res://")
			target = (sd.path_join(rel)) if sd != "" and rel.begins_with("data/") else String(st["res_path"])
			content = st["data"]
		# 正式程序纪律3: 写前先备份旧表(backups/, 留最近10份)
		if sd != "" and FileAccess.file_exists(target):  # 备份对壳域同样生效
			var bdir := sd.path_join("backups")
			DirAccess.make_dir_recursive_absolute(bdir)
			var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-")
			DirAccess.copy_absolute(target, bdir.path_join(SIDE_NAMES[i] + "." + stamp + ".bak"))
			_prune_backups(bdir, SIDE_NAMES[i])
		var f := FileAccess.open(target, FileAccess.WRITE)
		if f == null:
			results.append("%s ✗写入失败" % SIDE_NAMES[i])
		else:
			f.store_string(JSON.stringify(content, "\t"))
			f.close()
			results.append("%s ✓" % (SIDE_NAMES[i] if i < 3 else target.get_file()))
			oks += 1
			dirty_flags[i] = false
	for i in scope:
		if i >= 3:
			_refresh_schema_preview(i - 3)
	dirty = dirty_flags.has(true)
	status_lbl.text = "已保存 %d/%d → %s  [%s]" % [oks, scope.size(), sd if sd != "" else "工程内", ", ".join(results)]
	status_lbl.modulate = Color(0.5, 1, 0.6) if oks == 3 else Color(1, 0.4, 0.3)
	# 同夹主游戏检测(两张皮预警)
	if sd != "":
		var da := DirAccess.open(sd)
		var found_game := false
		if da != null:
			for f0 in da.get_files():
				if f0.begins_with("jianghu_") and f0.ends_with(".exe"):
					found_game = true
		if not found_game:
			status_lbl.text += "  ⚠同夹无主游戏exe: 请把调参房放进游戏所在文件夹"
			status_lbl.modulate = Color(1, 0.4, 0.3)

func _prune_backups(bdir: String, base: String) -> void:
	var da := DirAccess.open(bdir)
	if da == null:
		return
	var olds: Array = []
	for f in da.get_files():
		if f.begins_with(base + "."):
			olds.append(f)
	olds.sort()
	while olds.size() > 10:
		da.remove(bdir.path_join(olds.pop_front()))
