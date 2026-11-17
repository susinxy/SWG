extends SceneTree
func _initialize():
	var UR = preload("res://scripts/core/unit_runtime.gd")
	var pj = JSON.parse_string(FileAccess.open("res://data/units/zhujiao.json", FileAccess.READ).get_as_text())
	var sj = JSON.parse_string(FileAccess.open("res://data/units/shanzei.json", FileAccess.READ).get_as_text())
	var p = UR.new(); p.setup(pj)
	var a = UR.new(); a.setup(sj)
	a.position = Vector3(0, 0, -1.0)
	p.order_attack(a, "script")
	a.order_attack(p, "script")
	var hit_anim_frames := 0
	var attack_frames := 0
	var hits_on_p := 0
	var prev_flash := 0.0
	for i in 300:
		prev_flash = p._flash_t
		p.step(1.0/60.0, false)
		a.step(1.0/60.0, false)
		if p._flash_t > prev_flash:
			hits_on_p += 1
		if p.state == p.ATTACK:
			attack_frames += 1
			if p._anim_now == "Reaction" and p._flash_t > 0.0:
				hit_anim_frames += 1
	print("DEBUG 挨打次数=", hits_on_p, " 挨打时状态样本=", p.state, " anim_now=", p._anim_now)
	print("PROBE 主角出招帧=", attack_frames, " 其中挨打切受击动画帧=", hit_anim_frames)
	print("PROBE ", "PASS" if hit_anim_frames > 0 else "FAIL")
	quit()
