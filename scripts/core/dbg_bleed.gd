extends SceneTree
func _init():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var f := FileAccess.open("res://data/units/muzhuang.json", FileAccess.READ)
	var raw = JSON.parse_string(f.get_as_text())
	var u = UR.new()
	u.setup(raw)
	var hits := [0]
	u.bleed_tick.connect(func(_x): hits[0] += 1)
	u.take_hit(0.0, 25.0)
	u.take_hit(0.0, 25.0)
	print("state=", u.state, " has_bleed=", u.has_status("bleed"))
	for i in 120:
		u.step(1.0 / 60.0, false)
	print("出血tick回调次数=", hits[0], " hp=", u.hp)
	quit(0)
