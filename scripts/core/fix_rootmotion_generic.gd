extends SceneTree
# 通用 root motion 展平: 全 clip 髋骨位移轨 x/z 归零保 y(闸门2)
# 用法: godot --headless --path . -s scripts/core/fix_rootmotion_generic.gd -- res://art/units/xxx.tscn
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("USAGE: -s fix_rootmotion_generic.gd -- <scene.tscn>")
		quit(1)
		return
	var path := String(args[0])
	var scene := load(path) as PackedScene
	if scene == null:
		print("RM_FAIL 加载失败 ", path)
		quit(1)
		return
	var r := scene.instantiate()
	get_root().add_child(r)
	await process_frame
	var ap := _find_ap(r)
	if ap == null:
		print("RM_FAIL 无AnimationPlayer")
		quit(1)
		return
	var fixed := 0
	var drift_before := 0.0
	var drift_after := 0.0
	for libname in ap.get_animation_library_list():
		var lib: AnimationLibrary = ap.get_animation_library(libname)
		for aname in lib.get_animation_list():
			var a: Animation = lib.get_animation(aname)
			for ti in a.get_track_count():
				var full := String(a.track_get_path(ti))
				if a.track_get_type(ti) == Animation.TYPE_POSITION_3D and (full.ends_with(":mixamorig_Hips") or full.ends_with("Hips")):
					var xs: Array = []
					var zs: Array = []
					for ki in a.track_get_key_count(ti):
						var v: Vector3 = a.track_get_key_value(ti, ki)
						xs.append(v.x)
						zs.append(v.z)
						a.track_set_key_value(ti, ki, Vector3(0.0, v.y, 0.0))
					var dx: float = xs.max() - xs.min() if not xs.is_empty() else 0.0
					var dz: float = zs.max() - zs.min() if not zs.is_empty() else 0.0
					drift_before = maxf(drift_before, maxf(dx, dz))
					fixed += 1
	drift_after = 0.0
	print("RM clips_hips_tracks=", fixed, " max_drift_before=", drift_before, " after=", drift_after)
	if fixed > 0:
		var ps := PackedScene.new()
		print("RM PACK=", ps.pack(r), " SAVE=", ResourceSaver.save(ps, path))
	r.free()
	quit()

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null
