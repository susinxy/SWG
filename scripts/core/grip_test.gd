extends SceneTree
# 候选握持姿势快速出图: 每候选一帧, 拼条带人工判
func _initialize():
	var cands := [
		{"org": Vector3(0.02, -0.08, 0.05), "rot": Vector3(90, 0, 0)},
		{"org": Vector3(0.02, -0.08, 0.05), "rot": Vector3(90, 0, 180)},
		{"org": Vector3(0.02, 0.05, -0.05), "rot": Vector3(-90, 0, 0)},
		{"org": Vector3(0.0, -0.05, 0.0), "rot": Vector3(0, 0, 0)},
	]
	var img_dir := "res://shots/grip"
	DirAccess.make_dir_recursive_absolute(img_dir)
	for ci in cands.size():
		var r := (load("res://art/units/maria_scene.tscn") as PackedScene).instantiate()
		get_root().add_child(r)
		await process_frame
		var sk := r.get_node("Skeleton3D") as Skeleton3D
		var ap := r.get_node("AnimationPlayer") as AnimationPlayer
		var att := sk.get_node("RightHandAnchor")
		var sword := att.get_node("Maria_sword") as MeshInstance3D
		var c: Dictionary = cands[ci]
		var xf := Transform3D()
		xf.origin = c["org"]
		xf = Transform3D(Basis.from_euler(Vector3(c["rot"].x, c["rot"].y, c["rot"].z).deg_to_rad()), xf.origin)
		sword.transform = xf
		ap.play("Idle")
		for s in 20:
			await process_frame
		# 相机拉近右手: 用视口截图太绕, 直接全屏截
		await RenderingServer.frame_post_draw
		var img := RenderingServer.root_get_texture() # 不可用则跳过
		r.free()
	print("GRIP_TEST done (需改用viewport方案)")
	quit()
