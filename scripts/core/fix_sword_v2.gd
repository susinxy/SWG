extends SceneTree
# 剑复位v2: 从raw FBX重新取剑, 挂RightHand锚点, 存盘后自验
func _initialize():
	var scene := load("res://art/units/maria_scene.tscn") as PackedScene
	var r := scene.instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := r.get_node("Skeleton3D") as Skeleton3D
	# 从原始FBX取剑网格
	var raw := (load("res://art/raw/maria.fbx") as PackedScene).instantiate()
	get_root().add_child(raw)
	await process_frame
	var sw_src: MeshInstance3D = null
	var st: Array = [raw]
	while not st.is_empty() and sw_src == null:
		var c = st.pop_back()
		if c is MeshInstance3D and "sword" in String(c.get_name()).to_lower():
			sw_src = c as MeshInstance3D
		for cc in c.get_children():
			st.append(cc)
	if sw_src == null:
		print("FAIL no sword in raw")
		quit(1)
		return
	var sword := MeshInstance3D.new()
	sword.name = "Maria_sword"
	sword.mesh = sw_src.mesh
	sword.skin = null
	sword.material_override = sw_src.material_override
	var hand := sk.find_bone("mixamorig_RightHand")
	var att := BoneAttachment3D.new()
	att.name = "RightHandAnchor"
	att.bone_name = "mixamorig_RightHand"
	sk.add_child(att)
	await process_frame
	att.add_child(sword)
	sword.transform = att.global_transform.affine_inverse() * sw_src.global_transform
	print("GRIP local_org=", sword.transform.origin)
	var ps := PackedScene.new()
	var pe := ps.pack(r)
	var err: int = ResourceSaver.save(ps, "res://art/units/maria_scene.tscn")
	print("PACK err=", pe, " SAVE err=", err)
	r.free()
	raw.free()
	quit()
