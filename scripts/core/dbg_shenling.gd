extends SceneTree
func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var f := FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ)
	var u = UR.new()
	u.setup(JSON.parse_string(f.get_as_text()))
	u.position = Vector3(4.2, 0, 3.4)
	print("move_def=", u.move_def("shenling").is_empty())
	var m: Dictionary = u.move_def("shenling")
	print("type=", m.get("type"), " traj=", m.get("trajectory"))
	print("inner=", u.inner, " max=", u.inner_max)
	var ok := u.start_mobility("shenling", Vector3(6.5, 0, 3.5))
	print("ok=", ok, " state=", u.state, " total=", u.mob_total, " amp=", u.mob_amp)
	for i in 40:
		u.step(1.0/60.0, false)
	print("pos=", u.position, " state=", u.state)
	quit()
