extends Control
# E40b (主人 2026-12-01 批 B): fx_numbers 可视化调参房——美术三层契约"预览层"首个样板。
# 读 data/config/fx_numbers.json → 按 schema 生成控件(滑条/颜色/贴图槽) → 实时预览三态飘字 → 写回 JSON。
# 宪法②纪律: 控件表与 fx_numbers 字段一一对应; 表检 check_tables 仍独立执法, 本房只负责"改得动+看得见"。
# 启动: Godot 打开本场景按 F6, 或命令行 --scene scenes/fx_lab.tscn。发布 exe 不含(纯开发工具)。

const LAB_VER := "v263c"  # 房身版本自报: 顶栏可见, 主人截图即知跑的哪代码(防旧解压夹白测)
const TABLE := "res://data/config/fx_numbers.json"
# 宪法①表=单一事实源: 调参房是开发工具(编辑器内 res:// 可写), 直接写回原表, 严禁另立 user:// 第二源

var data: Dictionary = {}
var edits: Dictionary = {}          # 路径串 → 当前值
var preview_nodes: Array = []       # 三态预览组合体
var _stage: Control = null          # E40b修: 缓存stage引用, 每帧按实际尺寸摆位(随窗口同比)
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
	if DirAccess.dir_exists_absolute(exe_dir) and (OS.has_feature("Windows") or OS.has_feature("Linux")) and not OS.is_debug_build():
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
	_refresh_all_controls()
	_rebuild_preview()

# 把 edits 里某路径的值写回(供控件回调)
func _put(path: String, val: Variant) -> void:
	dirty = true
	var keys := path.split("/")
	var cur: Dictionary = edits
	for i in range(keys.size() - 1):
		if not cur.has(keys[i]) or not (cur[keys[i]] is Dictionary):
			cur[keys[i]] = {}
		cur = cur[keys[i]]
	cur[keys[keys.size() - 1]] = val
	_rebuild_preview()

func _pick(path: String) -> Variant:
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
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# 左: 滚动控件列
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	var ver := Label.new()
	ver.text = "FX LAB " + LAB_VER + "  CS=" + str(get_window().content_scale_mode) + " (1=缩放生效 0=没生效)"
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
	var save := Button.new(); save.text = "SAVE to JSON"; save.pressed.connect(_save); btnrow.add_child(save)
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

func kind_name(k: String) -> String:
	return {"ke": "ke gold-big", "kebei": "kebei gray-small", "normal": "normal white-mid"}.get(k, k)

# ---------- 控件工厂 ----------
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
func _refresh_all_controls() -> void:
	_walk(self, _fill_one)

func _fill_one(n: Node) -> void:
	var nm := String(n.name)
	var path := nm.substr(3).replace("__", "/")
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
	dirty = false
	status_lbl.text = "SAVED: " + target + " (拖此文件回00-inbox即出厂)"
