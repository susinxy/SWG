extends SceneTree
func _initialize():
	for f in ["res://art/raw/maria.fbx", "res://art/raw/a_slash.fbx"]:
		var r := (load(f) as PackedScene).instantiate()
		get_root().add_child(r)
		await process_frame
		var sk := _fs(r)
		var names: Array = []
		for bi in min(6, sk.get_bone_count()):
			names.append(String(sk.get_bone_name(bi)))
		print("BONES ", f.get_file(), " count=", sk.get_bone_count(), " ", names)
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
