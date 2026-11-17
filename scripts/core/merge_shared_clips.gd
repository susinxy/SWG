extends SceneTree
# 把Maria通用三件套(Run/Reaction/Death)焊进任意Mixamo角色场景(骨名同为mixamorig_*)
# 用法: -s merge_shared_clips.gd -- res://art/units/xxx_scene.tscn
func _initialize():
	var args := OS.get_cmdline_user_args()
	var path := String(args[0])
	var scene := load(path) as PackedScene
	var r := scene.instantiate()
	get_root().add_child(r)
	await process_frame
	var ap := r.get_node("AnimationPlayer") as AnimationPlayer
	var skel := _find_skel(r)
	var bone_idx := {}
	for bi in skel.get_bone_count():
		bone_idx[String(skel.get_bone_name(bi))] = bi
	var lib: AnimationLibrary = ap.get_animation_library(&"")
	var jobs := {
		"Run": "res://art/raw/a_run.fbx",
		"Reaction": "res://art/raw/a_reaction.fbx",
		"Death": "res://art/raw/a_death.fbx",
	}
	for clip_name in jobs:
		var aroot := (load(jobs[clip_name]) as PackedScene).instantiate()
		get_root().add_child(aroot)
		await process_frame
		var aap := _find_ap(aroot)
		var lst := aap.get_animation_list()
		var dst: Animation = aap.get_animation(lst[0]).duplicate()
		# 骨名前缀自动适配: 不同Mixamo导出可能是 mixamorig_ / mixamorig1_ 等前缀
		var src_prefix := "mixamorig_"
		var dst_prefix := src_prefix
		for bn in bone_idx:
			var bs := String(bn)
			if bs.ends_with("Hips"):
				dst_prefix = bs.substr(0, bs.length() - 4)
				break
		var renamed := 0
		var bad: Array = []
		for ti in dst.get_track_count():
			var full := String(dst.track_get_path(ti))
			var cpos := full.find(":")
			if cpos < 0:
				bad.append(ti); continue
			var bone := full.substr(cpos + 1).split(".")[0]
			if not bone_idx.has(bone):
				var m2 := RegEx.create_from_string("^mixamorig\\d*_").search(bone)
				if m2 != null:
					var alt := dst_prefix + bone.substr(m2.strings[0].length())
					if bone_idx.has(alt):
						var prop := full.substr(full.find(".", cpos))
						dst.track_set_path(ti, NodePath("Skeleton3D:" + alt + prop))
						renamed += 1
					else:
						bad.append(ti)
				else:
					bad.append(ti)
		bad.sort()
		for k in range(bad.size() - 1, -1, -1):
			dst.remove_track(bad[k])
		if clip_name == "Run":
			dst.loop_mode = Animation.LOOP_LINEAR
		if lib.has_animation(StringName(clip_name)):
			lib.remove_animation(StringName(clip_name))
		lib.add_animation(StringName(clip_name), dst)
		print("SHARED_CLIP ", clip_name, " renamed=", renamed, " tracks=", dst.get_track_count(), " len=", dst.length)
		aroot.free()
	var ps := PackedScene.new()
	var pk: int = ps.pack(r)
	print("SAVE pk=", pk, " save=", ResourceSaver.save(ps, path))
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

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null:
			return r
	return null
