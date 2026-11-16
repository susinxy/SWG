extends SceneTree
func _initialize():
	for f in ["res://art/units/barbarian_scene.tscn", "res://art/raw/a_run.fbx"]:
		var r := (load(f) as PackedScene).instantiate()
		get_root().add_child(r)
		await process_frame
		var sk := _fs(r)
		if sk == null:
			print("FMT ", f, " 无骨骼")
		else:
			var names: Array = []
			for bi in min(4, sk.get_bone_count()):
				names.append(String(sk.get_bone_name(bi)))
			print("FMT ", f.get_file(), " bones=", sk.get_bone_count(), " ", names)
		var ap := _fa(r)
		if ap != null:
			var lib: AnimationLibrary = ap.get_animation_library(&"") if ap.has_animation_library(&"") else null
			if lib != null and lib.has_animation(&"Attack"):
				var a: Animation = lib.get_animation(&"Attack")
				print("  Attack track0=", String(a.track_get_path(0)))
			elif lib != null:
				print("  clips=", lib.get_animation_list())
		r.free()
	quit()
func _fs(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _fs(c)
		if r != null:
			return r
	return null
func _fa(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _fa(c)
		if r != null:
			return r
	return null
