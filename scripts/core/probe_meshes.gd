extends SceneTree
func _initialize():
	var r := (load("res://art/units/maria_scene.tscn") as PackedScene).instantiate()
	get_root().add_child(r)
	await process_frame
	_walk(r, 0)
	r.free()
	quit()
func _walk(n: Node, d: int):
	var ind := "  ".repeat(d)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var aabb: AABB = mi.global_aabb
		print("MESH ", ind, n.get_path(), " pos=", mi.global_position, " size=", aabb.size)
	elif n is Node3D:
		print("NODE ", ind, String(n.get_name()))
	for c in n.get_children():
		if c is Node3D:
			_walk(c, d + 1)
