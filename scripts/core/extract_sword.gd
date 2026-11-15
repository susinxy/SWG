extends SceneTree
func _initialize():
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
		print("FAIL")
		quit(1)
		return
	var arr := (sw_src.mesh as ArrayMesh).surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	# 极端点对(剑柄↔剑尖)
	var p0: Vector3 = verts[0]
	var p1: Vector3 = verts[0]
	for v in verts:
		if v.distance_to(p0) > p0.distance_to(p1):
			p1 = v
		if v.distance_to(p1) > p1.distance_to(p0):
			p0 = v
	print("EXTREME p0=", p0, " p1=", p1, " len=", p0.distance_to(p1))
	var err: int = ResourceSaver.save(sw_src.mesh, "res://art/units/maria_sword.mesh.res")
	print("SAVE_MESH err=", err)
	raw.free()
	quit()
