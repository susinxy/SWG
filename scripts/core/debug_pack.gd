extends SceneTree
func _initialize():
	var scene := load("res://art/units/maria_scene.tscn") as PackedScene
	var r := scene.instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := r.get_node("Skeleton3D") as Skeleton3D
	var att := BoneAttachment3D.new()
	att.name = "TestAnchor"
	att.bone_name = "mixamorig_RightHand"
	att.owner = r
	sk.add_child(att)
	var mi := MeshInstance3D.new()
	mi.name = "TestSword"
	mi.owner = r
	att.add_child(mi)
	var ps := PackedScene.new()
	print("PACK err=", ps.pack(r))
	# 立即从ps再实例化看结构
	var t := ps.instantiate()
	var found: Array = []
	var st: Array = [t]
	while not st.is_empty():
		var c = st.pop_back()
		if "Test" in String(c.get_name()):
			found.append(String(c.get_path()))
		for cc in c.get_children():
			st.append(cc)
	print("ROUNDTRIP found=", found)
	print("CHILDREN_OF_SK=", t.get_node("Skeleton3D").get_child_count())
	t.free()
	r.free()
	quit()
