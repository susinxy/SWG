extends SceneTree
func _initialize():
	for path in ["res://art/units/barbarian_scene.tscn", "res://art/units/butcher_scene.tscn"]:
		var r := (load(path) as PackedScene).instantiate()
		get_root().add_child(r)
		await process_frame
		var st: Array = [r]
		var names: Array = []
		while not st.is_empty():
			var c = st.pop_back()
			if c is MeshInstance3D:
				names.append(String(c.get_name()))
			for cc in c.get_children():
				st.append(cc)
		print("MESHES ", path.get_file(), " ", names)
		r.free()
	quit()
