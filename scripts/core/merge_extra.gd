extends SceneTree
# 向已有角色场景追加动画clip(交叉复用池): -s merge_extra.gd -- 场景 res://a.fbx@Name res://b.fbx@Name2
func _initialize():
	var args := OS.get_cmdline_user_args()
	var path := String(args[0])
	var scene := load(path) as PackedScene
	var r := scene.instantiate()
	get_root().add_child(r)
	await process_frame
	var ap := _fa(r)
	var sk := _fs(r)
	var bone_idx := {}
	for bi in sk.get_bone_count():
		bone_idx[String(sk.get_bone_name(bi))] = bi
	var dst_prefix := "mixamorig_"
	for bn in bone_idx:
		var bs := String(bn)
		if bs.ends_with("Hips"):
			dst_prefix = bs.substr(0, bs.length() - 4)
			break
	var lib: AnimationLibrary = ap.get_animation_library(&"")
	for i in range(1, args.size()):
		var pair := String(args[i]).split("@")
		var src := pair[0]
		var clip_name := pair[1]
		var aroot := (load(src) as PackedScene).instantiate()
		get_root().add_child(aroot)
		await process_frame
		var aap := _fa(aroot)
		var lst := aap.get_animation_list()
		var dst: Animation = aap.get_animation(lst[0]).duplicate()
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
					else:
						bad.append(ti)
				else:
					bad.append(ti)
		bad.sort()
		for k in range(bad.size() - 1, -1, -1):
			dst.remove_track(bad[k])
		if lib.has_animation(StringName(clip_name)):
			lib.remove_animation(StringName(clip_name))
		lib.add_animation(StringName(clip_name), dst)
		print("EXTRA ", path.get_file(), " ", clip_name, " tracks=", dst.get_track_count())
		aroot.free()
	var ps := PackedScene.new()
	print("SAVE=", ResourceSaver.save(ps, path) if ps.pack(r) == OK else -1)
	r.free()
	quit()
func _fa(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var x := _fa(c)
		if x != null:
			return x
	return null
func _fs(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var x := _fs(c)
		if x != null:
			return x
	return null
