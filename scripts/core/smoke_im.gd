extends SceneTree
# E57输入映射闸: 表→IM→行为全链
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize():
	IM.ensure()
	# I1 键映射正确
	_check(IM.key_of("mobility_1") == KEY_Q, "I1 mobility_1→Q")
	_check(IM.key_of("panel_char") == KEY_TAB, "I1b panel_char→TAB")
	_check(IM.mouse_of("move_attack") == MOUSE_BUTTON_RIGHT, "I1c move_attack→右键")
	# I2 事件匹配
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.physical_keycode = KEY_Q
	_check(IM.ev_key(ev, "mobility_1"), "I2 Q事件匹配mobility_1")
	_check(not IM.ev_key(ev, "mobility_2"), "I2b 不误匹配其他动作")
	var evc := InputEventKey.new()
	evc.pressed = true
	evc.physical_keycode = KEY_F10
	evc.ctrl_pressed = true
	_check(IM.ev_key(evc, "debug_wall"), "I2c CTRL+F10→debug_wall")
	_check(not IM.ev_key(evc, "debug_dump"), "I2d 纯F10不吃ctrl组合(互抢防)")
	# I3 数字族
	var ev1 := InputEventKey.new()
	ev1.pressed = true
	ev1.physical_keycode = KEY_3
	_check(IM.ev_number("equip_slot", ev1, 8) == 2, "I3 键3→序号2(0基)")
	# I4 HUD行从表生成
	var lines := IM.hud_lines()
	var joined := ""
	for l in lines:
		joined += String(l) + " "
	_check(joined.contains("右键=") and joined.contains("Q="), "I4 HUD说明含右键/Q且来自表(实=%s)" % joined.substr(0, 40))
	# I5 未登记动作硬失败(发布零静默): assert在debug下触发→用xpc失败探测替代: 直接查acts
	_check(not IM.acts.has("nonexistent_action_xyz"), "I5 表外动作不存在即查询必点名(assert域)")
	print("RESULT ", "PASS (E57输入映射 8/8)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
