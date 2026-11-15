extends SceneTree
func _initialize():
	var scene := load("res://art/units/maria_scene.tscn") as PackedScene
	var r := scene.instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := r.get_node("Skeleton3D") as Skeleton3D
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
		print("FAIL no sword")
		quit(1)
		return
	var aabb: AABB = sw_src.mesh.get_aabb()
	print("SWORD_AABB pos=", aabb.position, " size=", aabb.size)
	var sword := MeshInstance3D.new()
	sword.name = "Maria_sword"
	sword.mesh = sw_src.mesh
	sword.material_override = sw_src.material_override
	var att := BoneAttachment3D.new()
	att.name = "RightHandAnchor"
	att.bone_name = "mixamorig_RightHand"
	att.owner = r          # ← pack收录的关键
	sword.owner = r        # ← 同上
	sk.add_child(att)
	att.add_child(sword)
	# 握柄: 沿最长轴, 把柄端挪到手骨原点
	var ax := 1
	if aabb.size.x >= aabb.size.y and aabb.size.x >= aabb.size.z:
		ax = 0
	elif aabb.size.z >= aabb.size.x and aabb.size.z >= aabb.size.y:
		ax = 2
	var grip: Vector3 = aabb.position
	if ax == 0:
		grip = Vector3(aabb.position.x, aabb.get_center().y, aabb.get_center().z)
	elif ax == 2:
		grip = Vector3(aabb.get_center().x, aabb.get_center().y, aabb.position.z)
	sword.transform = Transform3D(Basis.IDENTITY, -grip)
	print("GRIP axis=", ax, " local_org=", sword.transform.origin)
	var ps := PackedScene.new()
	print("PACK err=", ps.pack(r), " SAVE err=", ResourceSaver.save(ps, "res://art/units/maria_scene.tscn"))
	r.free()
	raw.free()
	quit()
