extends SceneTree
# 换装永久门(闸门2/5证据2): 任一 mixamo 场景 clip 播放期间髋骨 global x/z 必须钉在原点
# (root motion 未展平的资产会在这里现形, 不许只靠"我记得跑过展平脚本")
# 用法: godot --headless --path . -s scripts/core/smoke_skin_pin.gd -- res://art/units/xxx.tscn
#       不带参数 = 检查表域全部真资产单位
func _initialize():
	var args := OS.get_cmdline_user_args()
	var scenes: Array = []
	if args.is_empty():
		var dir := DirAccess.open("res://data/units")
		for f in dir.get_files():
			if not f.ends_with(".json"):
				continue
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/units/" + f))
			var v := String(d.get("visual", ""))
			if v != "" and ResourceLoader.exists(v):
				scenes.append(v)
	else:
		scenes = args
	var fails := 0
	for path in scenes:
		var r := (load(String(path)) as PackedScene).instantiate()
		get_root().add_child(r)
		await process_frame
		var ap: AnimationPlayer = r.find_child("AnimationPlayer", true, false)
		var sk: Skeleton3D = r.find_child("Skeleton3D", true, false)
		if ap == null or sk == null:
			print("PIN_SKIP ", path, " 无骨骼/动画器")
			r.free()
			continue
		var hip := _find_hip(sk)
		if hip < 0:
			print("PIN_SKIP ", path, " 无Hips骨(非mixamo资产?)")
			r.free()
			continue
		var lib: AnimationLibrary = ap.get_animation_library("")
		for clip in lib.get_animation_list():
			var a: Animation = lib.get_animation(clip)
			ap.play(String(clip))
			var mx := 0.0
			var steps: int = maxi(20, int(a.length * 20))
			for i in steps:
				ap.seek(float(i) / float(steps) * a.length, false)
				await process_frame
				var g := sk.get_bone_global_pose(hip).origin
				mx = maxf(mx, maxf(absf(g.x), absf(g.z)))
			var verdict := "ok"
			if mx > 0.10:
				verdict = "DRIFT_FAIL"
				fails += 1
			print("PIN ", path.get_file(), "/", clip, " max_xz=", mx, " ", verdict)
		r.free()
	print("SMOKE_SKIN_PIN ", "PASS" if fails == 0 else "FAIL(%d)" % fails)
	quit(0 if fails == 0 else 1)

func _find_hip(sk: Skeleton3D) -> int:
	for i in sk.get_bone_count():
		var n := String(sk.get_bone_name(i))
		if n.begins_with("mixamorig") and n.ends_with("Hips"):
			return i
	return -1
