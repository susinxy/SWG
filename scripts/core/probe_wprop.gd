extends SceneTree
func _initialize():
	var r := (load("res://art/raw/maria.fbx") as PackedScene).instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := _fs(r)
	var names: Array = []
	for bi in sk.get_bone_count():
		var nm := String(sk.get_bone_name(bi))
		if not nm.begins_with("mixamorig"):
			names.append(nm)
	print("EXTRA_BONES: ", names)
	print("HAS_RIGHTHAND: ", sk.find_bone("mixamorig_RightHand"))
	r.free()
	quit()
func _fs(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var x := _fs(c)
		if x != null:
			return x
	return null
