class_name SettingsMenu
extends CanvasLayer
# 主菜单与设置系统 P1(主人11-21批准): 设置页=渲染模式(兼容/高配)+光影档+全屏; 渲染模式变更→写盘→带参重启→10秒看门狗确认(Windows式, 保不住自动回退)
# 事实依据: --rendering-method 启动参数实测可换后端(容器验证 adapter=mobile/driver=vulkan); 引擎不支持运行时热切, 重启是唯一正解

signal light_stage_changed(stage: int)

var host = null  # m0_main(取settings.cfg与字体)
var panel: Control = null
var _rm_opt: OptionButton = null
var _ls_opt: OptionButton = null
var _sc_opt: OptionButton = null
var _cv_opt: OptionButton = null
var _fs_chk: CheckBox = null
var _apply_btn: Button = null
var _close_btn: Button = null
var _info: Label = null
var _confirm_layer: Control = null  # mobile启动成功后的10秒看门狗
var _confirm_t := 0.0

const RM_NAMES := ["gl_compatibility", "mobile"]
const RM_LABELS := ["兼容·低配(稳定)", "高配·真点光阴影(Mobile)"]

func _ready() -> void:
	layer = 10
	visible = false
	panel = PanelContainer.new()
	panel.position = Vector2(120, 40)
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(240, 0)
	panel.add_child(box)
	var title := Label.new()
	title.text = "设置"
	box.add_child(title)
	box.add_child(_mk_label("渲染模式(重启生效):"))
	_rm_opt = OptionButton.new()
	for i in RM_LABELS.size():
		_rm_opt.add_item(RM_LABELS[i], i)
	box.add_child(_rm_opt)
	box.add_child(_mk_label("引擎实际渲染: %s" % RenderingServer.get_current_rendering_method()))
	box.add_child(_mk_label("视野(人物大小):"))
	_cv_opt = OptionButton.new()
	# E31e修(主人实机抓到): 旧索引表达式int((15-cvi)/3)把10m档算成1=重复"12m·推荐"且丢10m——改循环位直取, 索引错配结构性不可能
	var cv_labels := ["15m·原(角色31px)", "12m·推荐(38px)", "10m·精致(46px)", "8m·超大(57px)"]
	var cvi := 0
	for cvm2 in [15.0, 12.0, 10.0, 8.0]:
		_cv_opt.add_item(cv_labels[cvi], cvi)
		cvi += 1
	_cv_opt.item_selected.connect(_on_cv_pick)
	box.add_child(_cv_opt)
	box.add_child(_mk_label("场景(即时切换):"))
	_sc_opt = OptionButton.new()
	var si := 0
	for scf in ["training", "bamboo"]:
		_sc_opt.add_item(["训练场", "竹林"][si], si)
		si += 1
	_sc_opt.item_selected.connect(_on_scene_pick)
	box.add_child(_sc_opt)
	box.add_child(_mk_label("光影档:"))
	_ls_opt = OptionButton.new()
	for i in 5:
		_ls_opt.add_item(["原3D", "像素·白天·投影影", "像素·夜景·篝火·投影影", "像素·白天·无投影影", "像素·夜景·无投影影"][i], i)
	box.add_child(_ls_opt)
	_fs_chk = CheckBox.new()
	_fs_chk.text = "全屏"
	box.add_child(_fs_chk)
	_apply_btn = Button.new()
	_apply_btn.text = "应用并重启"
	_apply_btn.pressed.connect(_on_apply)
	box.add_child(_apply_btn)
	_close_btn = Button.new()
	_close_btn.text = "关闭(F2)"
	_close_btn.pressed.connect(close)
	box.add_child(_close_btn)
	_info = Label.new()
	_info.text = ""
	box.add_child(_info)
	for c in [title, _rm_opt, _cv_opt, _sc_opt, _ls_opt, _fs_chk, _apply_btn, _close_btn, _info]:
		host._ui_in(c)

func _mk_label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _sync_from_reality() -> void:
	# E34f终正(主人v183"货不对版还在"三案): 此块曾误插进_on_cv_pick(open()里根本没有它)=四轮"修了个没被调用的函数"; 现抽为独立函数, open()必调
	var cur_rm: String = RenderingServer.get_current_rendering_method()
	_rm_opt.select(0 if cur_rm == "gl_compatibility" else 1)
	_ls_opt.select(clampi(int(host._light_stage), 0, 4))
	_cv_opt.select(0 if float(host.cam.size) >= 14.0 else (1 if float(host.cam.size) >= 11.0 else (2 if float(host.cam.size) >= 9.0 else 3)))
	_sc_opt.select(1 if String(host._scene_id) == "bamboo" else 0)
	_fs_chk.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN

func _on_cv_pick(idx: int) -> void:
	# E35n(主人v184: 选12m后重开F2仍显示15m): 本函数曾被E34f块误插三行"用旧cam.size回写下拉"——选12m时回调先按15m旧值把下拉拨回, 显示永远停在上一档; 残留删除, 下拉显示唯一归_sync_from_reality管
	var vm: float = float([15.0, 12.0, 10.0, 8.0][idx])
	var sc: Dictionary = host.load_settings()
	sc["cam_view_m"] = vm
	host.save_settings(sc)
	host.cam.size = vm

func _on_scene_pick(idx: int) -> void:
	# E30: 场景即时重载(表驱动: 清scene_obj→加载新表→光影/色板随表)
	var sid := "training" if idx == 0 else "bamboo"
	var sc: Dictionary = host.load_settings()
	sc["scene"] = sid
	host.save_settings(sc)
	host._clear_scene()
	host._load_scene(sid)
	var st: Dictionary = host.style_cfg()
	host._light_stage = 2 if sid == "bamboo" else int(sc.get("light_stage", 1))
	host._apply_light_stage()

func open() -> void:
	# E35j(主人v181"货不对板说了好几轮依然存在"真身): 本函数前半段读运行时真相(对), 后半段旧代码读配置默认值(错)且后执行覆盖——修了前半没修后半=四轮白修
	# 正解: 删配置覆盖块, 全控件唯一真相源=运行时(配置只在save时作重启参数用)
	_fs_chk.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_info.text = "当前后端: " + RenderingServer.get_current_rendering_method()
	_sync_from_reality()
	panel.position = Vector2(maxi(8, (480 - 250) / 2), 40)
	visible = true

func close() -> void:
	visible = false

func _on_apply() -> void:
	var sc: Dictionary = host.load_settings()
	var want_rm: String = RM_NAMES[_rm_opt.selected if _rm_opt.selected >= 0 else 0]
	sc["light_stage"] = _ls_opt.selected if _ls_opt.selected >= 0 else 1
	sc["fullscreen"] = _fs_chk.button_pressed
	var cur := RenderingServer.get_current_rendering_method()
	if want_rm != String(sc.get("rendering_mode", RM_NAMES[0])):
		sc["rendering_mode"] = want_rm
	if want_rm != cur:
		# 写pending标记+重启带参: mobile起不来时看门狗自动回退
		sc["pending_rm"] = want_rm
		host.save_settings(sc)
		var exe := OS.get_executable_path()
		var args: Array = []
		if exe != "" and exe != "godot":
			args = ["--rendering-method", want_rm]
			# E35n(主人v184: 切换渲染器后老窗口不关): OS.execute非阻塞=新进程起了但老进程继续跑(双开); 正解=先落盘, 起新进程立即quit
			# E35n双开根治(主人v184): 老进程quit在前、新进程2秒后起——时序隔离双窗
			# E35z11(主人v215复发案): quit()不可靠(Vulkan清理可卡死)——起新+延时+taskkill自我断后, 老窗口关闭不再依赖自觉
			var pid39 := OS.get_process_id()
			var inner := "start \"\" \"" + exe + "\" " + " ".join(args) + " -- --restart & ping 127.0.0.1 -n 6 > nul & taskkill /pid " + str(pid39) + " /f"
			var err := OS.execute("cmd", ["/c", "start", "", "cmd", "/c", inner], [], false)
			if err == OK or err == ERR_UNAUTHORIZED or err == ERR_CANT_CREATE:
				get_tree().quit()
				return
		_info.text = "此环境无法自重启, 请退出后手动带参数 --rendering-method " + want_rm
	else:
		host.save_settings(sc)
		host.apply_settings_now(sc)
		_info.text = "已应用(渲染模式未变, 无需重启)"

# —— mobile 看门狗确认(启动时若pending=mobile且已进游戏, 10秒不点保留则回退兼容) ——
func start_confirm_watch() -> void:
	var sc: Dictionary = host.load_settings()
	if String(sc.get("pending_rm", "")) != RM_NAMES[1]:
		return
	sc.erase("pending_rm")  # 能跑到这里=mobile已启动成功进入首帧
	host.save_settings(sc)
	_confirm_layer = Control.new()
	_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_confirm_layer)
	_confirm_layer.visible = true
	var box := PanelContainer.new()
	box.position = Vector2(110, 80)
	_confirm_layer.add_child(box)
	var vb := VBoxContainer.new()
	box.add_child(vb)
	var l := Label.new()
	l.text = "高配模式运行中\n保持此设置? 10秒后自动回退"
	vb.add_child(l)
	var keep := Button.new()
	keep.text = "保留高配模式"
	vb.add_child(keep)
	var back := Button.new()
	back.text = "回退兼容模式(重启)"
	vb.add_child(back)
	host._ui_in(l)
	host._ui_in(keep)
	host._ui_in(back)
	keep.pressed.connect(func(): _confirm_layer.visible = false)
	back.pressed.connect(_revert_compat)
	_confirm_t = 10.0

func _revert_compat() -> void:
	var sc: Dictionary = host.load_settings()
	sc["rendering_mode"] = RM_NAMES[0]
	host.save_settings(sc)
	var exe2 := OS.get_executable_path()
	if exe2 != "" and exe2 != "godot":
		var pid39b := OS.get_process_id()
		var inner2 := "start \"\" \"" + exe2 + "\" --rendering-method " + RM_NAMES[0] + " -- --restart & ping 127.0.0.1 -n 6 > nul & taskkill /pid " + str(pid39b) + " /f"
		OS.execute("cmd", ["/c", "start", "", "cmd", "/c", inner2], [], false)
	get_tree().quit()

func _process(delta: float) -> void:
	if _confirm_layer != null and _confirm_layer.visible:
		_confirm_t -= delta
		if _confirm_t <= 0.0:
			_revert_compat()
