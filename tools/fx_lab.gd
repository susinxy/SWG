extends Control
# E40b (主人 2026-12-01 批 B): fx_numbers 可视化调参房——美术三层契约"预览层"首个样板。
# 读 data/config/fx_numbers.json → 按 schema 生成控件(滑条/颜色/贴图槽) → 实时预览三态飘字 → 写回 JSON。
# 宪法②纪律: 控件表与 fx_numbers 字段一一对应; 表检 check_tables 仍独立执法, 本房只负责"改得动+看得见"。
# 启动: Godot 打开本场景按 F6, 或命令行 --scene scenes/fx_lab.tscn。发布 exe 不含(纯开发工具)。

const LAB_VER := "v267"  # 房身版本自报: 顶栏可见, 主人截图即知跑的哪代码(防旧解压夹白测)
const TABLE := "res://data/config/fx_numbers.json"
const TABLE2 := "res://data/config/ui_style.json"
const TABLE3 := "res://data/config/equip_rules.json"  # E42终(主人"装备显示色不是我设置的"): 稀有度色在这张表, mock此前用stat_color画装备名=假镜子  # E41 B1: 页签2=UI主题表(主人12-02批"凡美术相关UI都要伤害数字式工具")
# 宪法①表=单一事实源: 调参房是开发工具(编辑器内 res:// 可写), 直接写回原表, 严禁另立 user:// 第二源

var data: Dictionary = {}
var edits: Dictionary = {}          # 路径串 → 当前值
var edits2: Dictionary = {}         # 页签2 ui_style 编辑态
var edits3: Dictionary = {}         # equip_rules(稀有度色)编辑态
var preview_nodes: Array = []       # 三态预览组合体
var _stage: Control = null          # E40b修: 缓存stage引用, 每帧按实际尺寸摆位(随窗口同比)
var _stage2: Control = null
var _u2_nodes: Array = []
var anim_t: float = 0.0
var anim_running: bool = false
var status_lbl: Label = null
var dirty: bool = false

func _ready() -> void:
	# E40b修3(主人v262"可操作画面应跟着缩放 live preview看见更多"): 整屏同比缩放≠布局重排
	# canvas_items=Godot标准UI随窗同比(业界编辑器zoom同义) 设计基准1280x720 窗大全大窗小全小
	# 只设本房窗口运行时模式——不碰主工程全局display(开关随职责, m0的E27i整数缩放逻辑不受影响)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_size = Vector2i(1280, 720)
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_build_ui()
	_load_and_fill()

# ---------- 数据加载 ----------
func _sidecar() -> String:
	# 独立exe模式: 表放exe同目录(可写); 编辑器模式: 直接res://表
	var exe_dir := OS.get_executable_path().get_base_dir()
	var cand := exe_dir.path_join("fx_numbers.json")
	if DirAccess.dir_exists_absolute(exe_dir) and OS.get_name() in ["Windows", "Linux", "macOS"] and (not OS.is_debug_build() or OS.get_environment("FXLAB_FORCE_SIDECAR") == "1"):  # E42修: has_feature("Linux")大小写坑(4.7实为小写"linux"), 换OS.get_name()权威判定
		return cand
	return ""

func _load_and_fill() -> void:
	var side := _sidecar()
	var raw := ""
	if side != "" and FileAccess.file_exists(side):
		raw = FileAccess.get_file_as_string(side)
	else:
		raw = FileAccess.get_file_as_string(TABLE)
	if raw == "":
		status_lbl.text = "ERR: fx_numbers.json not found"
		return
	data = JSON.parse_string(raw)
	edits = data.duplicate(true)  # 深拷一份编辑
	var sdir := side.get_base_dir() if side != "" else ""
	var raw2 := FileAccess.get_file_as_string(sdir + "/ui_style.json") if sdir != "" else ""
	if raw2 == "" or raw2 == null:
		raw2 = FileAccess.get_file_as_string(TABLE2)
	edits2 = JSON.parse_string(raw2) if raw2 != "" and raw2 != null else {}
	var raw3 := FileAccess.get_file_as_string(sdir + "/equip_rules.json") if sdir != "" else ""
	if raw3 == "" or raw3 == null:
		raw3 = FileAccess.get_file_as_string(TABLE3)
	edits3 = JSON.parse_string(raw3) if raw3 != "" and raw3 != null else {}
	_refresh_all_controls()
	_rebuild_preview()
	_rebuild_u2_preview()

# 把 edits 里某路径的值写回(供控件回调)
func _put(path: String, val: Variant) -> void:
	dirty = true
	if path.begins_with("2/"):
		_put2(path.substr(2), val)
		return
	var keys := path.split("/")
	var cur: Dictionary = edits
	for i in range(keys.size() - 1):
		if not cur.has(keys[i]) or not (cur[keys[i]] is Dictionary):
			cur[keys[i]] = {}
		cur = cur[keys[i]]
	cur[keys[keys.size() - 1]] = val
	_rebuild_preview()

func _put2(path: String, val: Variant) -> void:
	var keys := path.split("/")
	var cur: Dictionary = edits2
	for i in range(keys.size() - 1):
		if not cur.has(keys[i]) or not (cur[keys[i]] is Dictionary):
			cur[keys[i]] = {}
		cur = cur[keys[i]]
	cur[keys[keys.size() - 1]] = val
	_rebuild_u2_preview()

func _pick(path: String) -> Variant:
	if path.begins_with("2/"):
		return _pick2(path.substr(2))
	var keys := path.split("/")
	var cur: Variant = edits
	for k in keys:
		if cur is Dictionary and cur.has(k):
			cur = cur[k]
		else:
			return null
	return cur

# ---------- UI 骨架 ----------
func _build_ui() -> void:
	var tc := TabContainer.new()
	tc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tc)
	_apply_dark_theme(tc)
	var root := HBoxContainer.new()
	root.name = "FX Numbers"
	tc.add_child(root)

	# 左: 滚动控件列
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	var ver := Label.new()
	ver.text = "FX LAB " + LAB_VER + "  TABLES: " + (_sidecar().get_base_dir() if _sidecar() != "" else "pck")
	ver.modulate = Color(0.5, 1.0, 0.6)
	col.add_child(ver)

	col.add_child(_hdr("FONT / OUTLINE"))
	_num(col, "font_size", "font_size", 6, 48, 1)
	_num(col, "outline_size", "outline_size", 0, 20, 1)
	_color(col, "outline_color", "outline_color")

	col.add_child(_hdr("MOTION"))
	_num(col, "life_s", "life_s", 0.2, 2.0, 0.05)
	_num(col, "fade_s", "fade_s", 0.0, 1.5, 0.05)
	_num(col, "jitter_px", "jitter_px", 0, 24, 1)
	_num(col, "max_on_screen", "max_on_screen", 5, 80, 1)
	col.add_child(_sub("pop (bounce)"))
	_num(col, "pop/overshoot", "overshoot", 0.0, 1.0, 0.05)
	_num(col, "pop/settle_s", "settle_s", 0.02, 0.5, 0.01)
	col.add_child(_sub("rise (float-up)"))
	_num(col, "rise/height_m", "height_m", 0.0, 2.0, 0.05)
	_num(col, "rise/ease_rate", "ease_rate", 1.0, 15.0, 0.5)

	col.add_child(_hdr("KINDS ke/kebei/normal"))
	for kind in ["ke", "kebei", "normal"]:
		col.add_child(_sub(kind_name(kind)))
		_color(col, "kinds/%s/color" % kind, "color")
		_num(col, "kinds/%s/scale" % kind, "scale", 0.4, 3.0, 0.05)

	col.add_child(_hdr("ICONS (kind 2nd slot)"))
	_num(col, "icon_scale", "icon_scale x8px", 1.0, 6.0, 0.5)
	for kind in ["ke", "kebei", "normal"]:
		_tex(col, "kind_icons/%s" % kind, "%s icon" % kind)

	col.add_child(_hdr("LAYOUT OFFSET (canvas px)"))
	for part in ["icon", "number", "kind_icon"]:
		col.add_child(_sub(part))
		_num(col, "layout/%s/x" % part, "x", -40, 60, 1)
		_num(col, "layout/%s/y" % part, "y", -40, 60, 1)

	col.add_child(_hdr("LEGEND"))
	_num(col, "legend/x", "legend.x", 100, 480, 1)
	_num(col, "legend/y", "legend.y", 0, 60, 1)
	_num(col, "legend/gap", "gap", 0, 30, 1)
	_num(col, "legend/alpha", "alpha", 0.0, 1.0, 0.05)
	_color(col, "legend/color", "color")

	# 底部按钮
	var btnrow := HBoxContainer.new()
	col.add_child(btnrow)
	var replay := Button.new(); replay.text = "REPLAY anim"; replay.pressed.connect(_replay); btnrow.add_child(replay)
	var save := Button.new(); save.text = "SAVE ALL (3 tables)"; save.pressed.connect(_save); btnrow.add_child(save)
	var reset := Button.new(); reset.text = "RELOAD"; reset.pressed.connect(_load_and_fill); btnrow.add_child(reset)
	status_lbl = Label.new(); status_lbl.text = "ready"; btnrow.add_child(status_lbl)

	# 右: 预览区
	var prev := VBoxContainer.new()
	prev.custom_minimum_size = Vector2(200, 0)
	prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # E40b修(主人"有效画面不随窗口变"): 预览列吃满剩余宽度
	root.add_child(prev)
	prev.add_child(_hdr("LIVE PREVIEW (3 kinds)"))
	var stage := Control.new()
	stage.name = "Stage"
	stage.custom_minimum_size = Vector2(200, 300)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	prev.add_child(stage)
	_stage = stage  # E40b修: 建时即缓存(改名回归的结构性免疫)

	# ---- 页签2: UI Style(E41 B1) ----
	var t2 := HBoxContainer.new()
	t2.name = "UI Style"
	tc.add_child(t2)
	var scroll2 := ScrollContainer.new()
	scroll2.custom_minimum_size = Vector2(430, 0)
	scroll2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t2.add_child(scroll2)
	var col2 := VBoxContainer.new()
	col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll2.add_child(col2)
	col2.add_child(_hdr("PANEL"))
	_num2(col2, "panel/width", "width", 200, 800, 5)
	_num2(col2, "panel/height", "height", 120, 500, 5)
	_num2(col2, "panel/border_width", "border_width", 0, 8, 1)
	_num2(col2, "panel/padding", "padding", 0, 40, 1)
	_num2(col2, "panel/col_gap", "col_gap", 0, 40, 2)
	_num2(col2, "panel/row_gap", "row_gap", 0, 20, 1)
	_color2(col2, "panel/bg_color", "bg_color")
	_color2(col2, "panel/border_color", "border_color")
	col2.add_child(_hdr("TEXT"))
	_num2(col2, "text/title_size", "title_size", 8, 32, 1)
	_num2(col2, "text/body_size", "body_size", 6, 24, 1)
	_num2(col2, "text/hint_size", "hint_size", 6, 24, 1)
	_color2(col2, "text/title_color", "title_color")
	_color2(col2, "text/hint_color", "hint_color")
	_color2(col2, "text/empty_slot_color", "empty_slot_color")
	_color2(col2, "text/stat_color", "stat_color")
	_color2(col2, "text/wuxing_color", "wuxing_color")
	col2.add_child(_hdr("RARITY COLORS (装备名显示色)"))
	_col3(col2, "rarity/common", "common")
	_col3(col2, "rarity/rare", "rare")
	_col3(col2, "rarity/epic", "epic")
	col2.add_child(_hdr("ASSET SLOTS"))
	_tex2(col2, "panel/bg_image", "bg_image")
	_tex2(col2, "text/font", "font")
	var prev2 := VBoxContainer.new()
	prev2.custom_minimum_size = Vector2(360, 0)
	prev2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t2.add_child(prev2)
	prev2.add_child(_hdr("PANEL PREVIEW (mock)"))
	var stage2 := Control.new()
	stage2.name = "Stage2"
	stage2.custom_minimum_size = Vector2(360, 420)
	stage2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage2.clip_contents = true
	prev2.add_child(stage2)
	_stage2 = stage2
	var btnrow2 := HBoxContainer.new()
	col2.add_child(btnrow2)
	var save2 := Button.new(); save2.text = "SAVE ALL (fx + ui_style + equip_rules)"; save2.pressed.connect(_save); btnrow2.add_child(save2)
	var reload2 := Button.new(); reload2.text = "RELOAD"; reload2.pressed.connect(_load_and_fill); btnrow2.add_child(reload2)

func _apply_dark_theme(tc: TabContainer) -> void:
	# E42(主人报①"不够现代美观"): 深色主题——统一底/面板/按钮/页签样式(简化版: 引擎Theme能力, 无外部资源)
	var th := Theme.new()
	var panel_bg := StyleBoxFlat.new()
	panel_bg.bg_color = Color(0.11, 0.12, 0.15)
	panel_bg.set_content_margin_all(6)
	th.set_stylebox("panel", "TabContainer", panel_bg)
	var btn_n := StyleBoxFlat.new()
	btn_n.bg_color = Color(0.17, 0.18, 0.23)
	btn_n.set_corner_radius_all(3)
	btn_n.set_content_margin_all(5)
	var btn_h := StyleBoxFlat.new()
	btn_h.bg_color = Color(0.24, 0.26, 0.34)
	btn_h.set_corner_radius_all(3)
	btn_h.set_content_margin_all(5)
	th.set_stylebox("normal", "Button", btn_n)
	th.set_stylebox("hover", "Button", btn_h)
	th.set_stylebox("pressed", "Button", btn_h)
	var scr := StyleBoxFlat.new()
	scr.bg_color = Color(0.10, 0.11, 0.13)
	scr.set_corner_radius_all(4)
	th.set_stylebox("panel", "ScrollContainer", scr)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.14, 0.18)
	sb.set_corner_radius_all(3)
	th.set_stylebox("slider", "HSlider", sb)
	th.set_color("font_color", "Label", Color(0.85, 0.86, 0.9))
	th.set_color("font_color", "Button", Color(0.9, 0.9, 0.94))
	var tab_s := StyleBoxFlat.new()
	tab_s.bg_color = Color(0.15, 0.16, 0.2)
	tab_s.set_corner_radius_all(3)
	tab_s.set_content_margin_all(6)
	var tab_a := StyleBoxFlat.new()
	tab_a.bg_color = Color(0.28, 0.32, 0.45)
	tab_a.set_corner_radius_all(3)
	tab_a.set_content_margin_all(6)
	th.set_stylebox("tab_selected", "TabContainer", tab_a)
	th.set_stylebox("tab", "TabContainer", tab_s)
	# 全局底色
	var bgrect := ColorRect.new()
	bgrect.color = Color(0.09, 0.10, 0.12)
	bgrect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgrect.z_index = -10
	bgrect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # E42修(主人"界面冰冻"): ColorRect默认STOP+后添加置顶=吞掉全部输入, 装饰层必IGNORE
	tc.theme = th

func kind_name(k: String) -> String:
	return {"ke": "ke gold-big", "kebei": "kebei gray-small", "normal": "normal white-mid"}.get(k, k)

# ---------- 控件工厂 ----------
func _num2(parent: Node, path: String, label: String, lo: float, hi: float, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(120, 0); row.add_child(lab)
	var sl := HSlider.new(); sl.min_value = lo; sl.max_value = hi; sl.step = step
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sl.name = "U2_SL_" + path.replace("/", "__"); row.add_child(sl)
	var sp := SpinBox.new(); sp.min_value = lo; sp.max_value = hi; sp.step = step
	sp.custom_minimum_size = Vector2(90, 0); sp.name = "U2_SP_" + path.replace("/", "__"); row.add_child(sp)
	sl.value_changed.connect(func(v: float): sp.value = v; _put("2/" + path, v))
	sp.value_changed.connect(func(v: float): sl.value = v; _put("2/" + path, v))

func _color2(parent: Node, path: String, label: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(120, 0); row.add_child(lab)
	var cp := ColorPickerButton.new(); cp.name = "U2_CP_" + path.replace("/", "__")
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(cp)
	cp.color_changed.connect(func(c: Color): _put("2/" + path, [c.r, c.g, c.b]))

func _tex2(parent: Node, path: String, label: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(120, 0); row.add_child(lab)
	var le := LineEdit.new(); le.name = "U2_TX_" + path.replace("/", "__")
	le.placeholder_text = "res://... (empty = off)"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(le)
	le.text_changed.connect(func(t: String): _put("2/" + path, t))

func _col3(parent: Node, path: String, label: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(120, 0); row.add_child(lab)
	var cp := ColorPickerButton.new(); cp.name = "U3_CP_" + path.replace("/", "__")
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(cp)
	cp.color_changed.connect(func(c: Color):
		# rarity/common={color,score_w}字典——只写color子字段(score_w是更优判定消费者, 毁=结构事故)
		var cur: Dictionary = edits3
		for k in path.split("/"):
			cur = cur[k]
		cur["color"] = [c.r, c.g, c.b]
		_rebuild_u2_preview())

func _rebuild_u2_preview() -> void:
	if _stage2 == null or not is_instance_valid(_stage2):
		return
	for n in _u2_nodes:
		n.queue_free()
	_u2_nodes.clear()
	if edits2.is_empty():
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
	# E42终: mock=真镜像——装备/背包件名用稀有度色(与游戏同逻辑), 属性行用stat_color, 不再假镜子
	var rar: Dictionary = edits3.get("rarity", {})
	var mock2 := [["EQUIP", ["Weapon: Qingfeng", "common"], ["Armuse: --", ""]], ["BAG", ["1. Lihuo Blade", "rare"], ["2. Yunwen Armor", "rare"]], ["STATS", ["atk 1.15", "stat"], ["def 8.0", "stat"], ["Tab close", "hint"]]]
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
					_: cc = rar.get(String(txt[1]), {}).get("color", [0.92, 0.92, 0.95])
			l.add_theme_color_override("font_color", Color(float(cc[0]), float(cc[1]), float(cc[2])))
			col.add_child(l)
			ri += 1

func _hdr(t: String) -> Label:
	var l := Label.new(); l.text = "══ " + t + " ══"
	l.add_theme_font_size_override("font_size", 15)
	l.modulate = Color(1, 0.9, 0.5)
	return l
func _sub(t: String) -> Label:
	var l := Label.new(); l.text = "· " + t
	l.modulate = Color(0.7, 0.85, 1.0)
	return l

func _num(parent: Node, path: String, label: String, lo: float, hi: float, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(120, 0); row.add_child(lab)
	var sl := HSlider.new(); sl.min_value = lo; sl.max_value = hi; sl.step = step
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sl.name = "SL_" + path.replace("/", "__"); row.add_child(sl)
	var sp := SpinBox.new(); sp.min_value = lo; sp.max_value = hi; sp.step = step
	sp.custom_minimum_size = Vector2(90, 0); sp.name = "SP_" + path.replace("/", "__"); row.add_child(sp)
	sl.value_changed.connect(func(v: float): sp.value = v; _put(path, v))
	sp.value_changed.connect(func(v: float): sl.value = v; _put(path, v))

func _color(parent: Node, path: String, label: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(120, 0); row.add_child(lab)
	var cp := ColorPickerButton.new(); cp.name = "CP_" + path.replace("/", "__")
	cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(cp)
	cp.color_changed.connect(func(c: Color): _put(path, [c.r, c.g, c.b]))

func _tex(parent: Node, path: String, label: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lab := Label.new(); lab.text = label; lab.custom_minimum_size = Vector2(120, 0); row.add_child(lab)
	var le := LineEdit.new(); le.name = "TX_" + path.replace("/", "__")
	le.placeholder_text = "res://... 或留空=不挂"
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(le)
	le.text_changed.connect(func(t: String): _put(path, t))

# ---------- 控件回填 ----------
func _pick2(path: String) -> Variant:
	var keys := path.split("/")
	var cur: Variant = edits2
	for k in keys:
		if cur is Dictionary and cur.has(k):
			cur = cur[k]
		else:
			return null
	return cur

func _refresh_all_controls() -> void:
	_walk(self, _fill_one)

func _fill_one(n: Node) -> void:
	var nm := String(n.name)
	if nm.begins_with("U3_CP_"):
		var keys := nm.substr(6).replace("__", "/").split("/")
		var cur3: Variant = edits3
		for k in keys:
			cur3 = cur3[k] if (cur3 is Dictionary and cur3.has(k)) else null
		var colv: Variant = cur3.get("color") if (cur3 is Dictionary and cur3.has("color")) else null
		if colv is Array and colv.size() >= 3:
			n.color = Color(float(colv[0]), float(colv[1]), float(colv[2]))
		return
	var is2 := nm.begins_with("U2_")
	var path := (nm.substr(6) if is2 else nm.substr(3)).replace("__", "/")
	if is2:
		if nm.begins_with("U2_SL_") or nm.begins_with("U2_SP_"):
			var v2 = _pick2(path)
			if v2 != null and (v2 is float or v2 is int):
				n.value = float(v2)
		elif nm.begins_with("U2_CP_"):
			var arr2 = _pick2(path)
			if arr2 is Array and arr2.size() >= 3:
				n.color = Color(float(arr2[0]), float(arr2[1]), float(arr2[2]))
		elif nm.begins_with("U2_TX_"):
			var s2 = _pick2(path)
			n.text = String(s2) if s2 != null else ""
		return
	if nm.begins_with("SL_") or nm.begins_with("SP_"):
		var v = _pick(path)
		if v != null and v is float or (v != null and v is int):
			n.value = float(v)
	elif nm.begins_with("CP_"):
		var arr = _pick(path)
		if arr is Array and arr.size() >= 3:
			n.color = Color(float(arr[0]), float(arr[1]), float(arr[2]))
	elif nm.begins_with("TX_"):
		var s = _pick(path)
		n.text = String(s) if s != null else ""

func _walk(n: Node, f: Callable) -> void:
	f.call(n)
	for c in n.get_children():
		_walk(c, f)

# ---------- 预览 ----------
func _rebuild_preview() -> void:
	if _stage == null or not is_instance_valid(_stage):
		_stage = _find_stage(self)
	if _stage == null:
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
	var kd: Dictionary = _pick("kinds/" + kind)
	var box := Control.new()
	box.position = at
	stage.add_child(box)
	var isc := float(_pick("icon_scale"))
	var lay: Dictionary = _pick("layout")
	# 第二图标(kind_icons)
	var kpath := String(_pick("kind_icons/" + kind))
	if kpath != "":
		var tex := load(kpath) as Texture2D
		if tex != null:
			var ic := TextureRect.new()
			ic.texture = tex
			ic.size = Vector2(8.0 * isc, 8.0 * isc)
			ic.stretch_mode = TextureRect.STRETCH_SCALE
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var ip: Dictionary = lay.get("icon", {})
			ic.position = Vector2(float(ip.get("x", 0)), float(ip.get("y", 0)))
			box.add_child(ic)
	var lbl := Label.new()
	var np: Dictionary = lay.get("number", {})
	lbl.position = Vector2(float(np.get("x", 20)), float(np.get("y", 0)))
	var pf := load(String(_pick("font"))) as Font
	if pf != null:
		lbl.add_theme_font_override("font", pf)
	lbl.add_theme_font_size_override("font_size", int(_pick("font_size")))
	lbl.text = str(25 + (1 if kind == "ke" else 0))
	var col: Array = kd.get("color", [1, 1, 1])
	lbl.add_theme_color_override("font_color", Color(float(col[0]), float(col[1]), float(col[2])))
	var oc: Array = _pick("outline_color")
	if oc is Array and oc.size() >= 3:
		lbl.add_theme_color_override("font_outline_color", Color(float(oc[0]), float(oc[1]), float(oc[2])))
	lbl.add_theme_constant_override("outline_size", int(_pick("outline_size")))
	box.add_child(lbl)
	preview_nodes.append(box)
	box.set_meta("base", float(kd.get("scale", 1.0)))
	box.set_meta("num_x", float(np.get("x", 20)))

func _find_stage(n: Node) -> Control:
	if n.name == "Stage":
		return n as Control
	for c in n.get_children():
		var r := _find_stage(c)
		if r != null:
			return r
	return null

func _replay() -> void:
	anim_running = true
	anim_t = 0.0

func _process(delta: float) -> void:
	if _stage == null or not is_instance_valid(_stage) or preview_nodes.is_empty():
		return
	# E40b修(主人报①②): 三列等分stage实际宽, 预览缩放随stage同比——窗口怎么开都显示全
	var sw: float = _stage.size.x
	var sh: float = maxf(_stage.size.y, 200.0)
	var ps: float = maxf(1.0, sw / 300.0)
	for box in preview_nodes:
		if not is_instance_valid(box):
			continue
		var idx := int(box.get_meta("idx"))
		var bs := float(box.get_meta("base"))
		var est_w: float = (float(box.get_meta("num_x")) + 2.0 * float(_pick("font_size"))) * bs * ps
		box.position = Vector2(sw * (idx + 0.5) / 3.0 - est_w * 0.5, sh * 0.5)
	if not anim_running:
		for box in preview_nodes:
			if is_instance_valid(box):
				box.modulate.a = 1.0
				var bs2 := float(box.get_meta("base"))
				box.scale = Vector2(bs2 * ps, bs2 * ps)
		return
	anim_t += delta
	var life := float(_pick("life_s"))
	var pop_o := float(_pick("pop/overshoot"))
	var pop_t := float(_pick("pop/settle_s"))
	var rise_h := float(_pick("rise/height_m"))
	var ease_r := float(_pick("rise/ease_rate"))
	var fade_t := float(_pick("fade_s"))
	for box in preview_nodes:
		if not is_instance_valid(box):
			continue
		var t := anim_t
		if t > life:
			box.modulate.a = 1.0
			var bs0 := float(box.get_meta("base"))
			box.scale = Vector2(bs0 * ps, bs0 * ps)
			continue
		var pop := 1.0 + pop_o * maxf(0.0, 1.0 - t / maxf(pop_t, 0.001))
		var rise := rise_h * (1.0 - exp(-t * ease_r))
		var bs := float(box.get_meta("base"))
		box.scale = Vector2(bs * pop * ps, bs * pop * ps)
		box.position.y = sh * 0.5 - rise * 40.0 * ps
		box.modulate.a = clampf((life - t) / maxf(fade_t, 0.001), 0.0, 1.0)

# ---------- 写回 ----------
func _save() -> void:
	var side := _sidecar()
	var target := side if side != "" else TABLE
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		status_lbl.text = "SAVE FAIL: res:// read-only outside editor; run in Godot editor"
		return
	f.store_string(JSON.stringify(edits, "\t"))
	f.close()
	var side2 := _sidecar()
	var t2path := (side2.get_base_dir() + "/ui_style.json") if side2 != "" else TABLE2
	var f2 := FileAccess.open(t2path, FileAccess.WRITE)
	if f2 != null:
		f2.store_string(JSON.stringify(edits2, "\t"))
		f2.close()
	var t3path := (side2.get_base_dir() + "/equip_rules.json") if side2 != "" else TABLE3
	var f3 := FileAccess.open(t3path, FileAccess.WRITE)
	if f3 != null:
		f3.store_string(JSON.stringify(edits3, "\t"))
		f3.close()
	dirty = false
	status_lbl.text = "SAVED → " + target.get_base_dir()
	var da := DirAccess.open(target.get_base_dir())
	var found_game := false
	if da != null:
		for f0 in da.get_files():
			if f0.begins_with("jianghu_") and f0.ends_with(".exe"):
				found_game = true
	if not found_game:
		status_lbl.text = "SAVED但!! 同文件夹没有主游戏exe: 请把调参房移到游戏所在夹再SAVE(否则游戏读不到)"
		status_lbl.modulate = Color(1, 0.4, 0.3)
	else:
		status_lbl.modulate = Color(0.5, 1, 0.6)
