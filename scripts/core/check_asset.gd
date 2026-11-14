extends SceneTree
# 美术资产验货工具: godot --headless --path . -s scripts/core/check_asset.gd res://art/units/xxx.glb
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("用法: -s check_asset.gd <glb路径>")
		quit(1)
		return
	var ps := load(args[0]) as PackedScene
	if ps == null:
		print("CHECK_FAIL 加载失败")
		quit(1)
		return
	var inst := ps.instantiate()
	get_root().add_child(inst)
	await process_frame
	await process_frame
	var stack: Array = [inst]
	var aabb_total := AABB()
	var first := true
	var anims := PackedStringArray()
	while not stack.is_empty():
		var nd = stack.pop_back()
		if nd is MeshInstance3D:
			var a: AABB = nd.global_transform * nd.get_aabb()
			if first:
				aabb_total = a
				first = false
			else:
				aabb_total = aabb_total.merge(a)
		if nd is AnimationPlayer:
			for an in nd.get_animation_list():
				if not anims.has(an):
					anims.append(an)
		for c in nd.get_children():
			stack.append(c)
	print("CHECK_SIZE ", aabb_total.size)
	print("CHECK_ANIMS ", anims)
	print("CHECK_HINT 站立高度看y值; 若y远小于x则可能Z-up或躺姿资产")
	quit()
