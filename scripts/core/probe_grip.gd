extends SceneTree
func _initialize():
	var r := (load("res://art/raw/maria.fbx") as PackedScene).instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := _fs(r)
	# 找剑网格与手骨
	for n in _allmesh(r):
		var mi := n as MeshInstance3D
		if "sword" not in String(mi.get_name()).to_lower():
			continue
		var m := mi.mesh as ArrayMesh
		var aabb: AABB = m.get_aabb()
		print("SWORD_NODE=", mi.get_path(), " node_xf_org=", mi.transform.origin, " mesh_aabb_pos=", aabb.position, " aabb_size=", aabb.size)
		# 蒙皮权重: 顶点绑在哪根骨
		var idx := m.surface_get_array_len(0)
		var arr := m.surface_get_arrays(0)
		var wts: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var hist := {}
		for i in range(0, wts.size(), 4):
			var b := wts[i]
			hist[b] = hist.get(b, 0) + 1
		var top: Array = hist.keys()
		top.sort()
		var names: Array = []
		for b in top.slice(0, 4):
			names.append(String(sk.get_bone_name(b)) + ":" + str(hist[b]))
		print("SWORD_WEIGHTS top=", names)
	# 手骨静止全局
	var hand := sk.find_bone("mixamorig_RightHand")
	print("HAND_REST_GLOBAL=", sk.get_bone_global_rest_pose(hand).origin)
	r.free()
	quit()
func _allmesh(n: Node) -> Array:
	var out: Array = []
	var st: Array = [n]
	while not st.is_empty():
		var c = st.pop_back()
		if c is MeshInstance3D:
			out.append(c)
		for cc in c.get_children():
			st.append(cc)
	return out
func _fs(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var x := _fs(c)
		if x != null:
			return x
	return null
