extends SceneTree
# 合并 Mixamo 动画进角色 → art/units/maria_scene.tscn
func _initialize():
	var char_root := (load("res://art/raw/maria.fbx") as PackedScene).instantiate()
	get_root().add_child(char_root)
	await process_frame
	var ap := _find_ap(char_root)
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		char_root.add_child(ap)
	var lib: AnimationLibrary = null
	var jobs := {
		"Idle": "res://art/raw/a_idle.fbx",
		"Slash": "res://art/raw/a_slash.fbx",
		"Run": "res://art/raw/a_run.fbx",
		"Reaction": "res://art/raw/a_reaction.fbx",
		"Death": "res://art/raw/a_death.fbx",
	}
	# 角色骨架节点表: 骨名→相对路径
	var bone_rel := {}
	var bstack: Array = [char_root]
	while not bstack.is_empty():
		var nd = bstack.pop_back()
		if not bone_rel.has(String(nd.name)):
			bone_rel[String(nd.name)] = char_root.get_path_to(nd)
		for c in nd.get_children():
			bstack.append(c)
	for clip_name in jobs:
		var aroot := (load(jobs[clip_name]) as PackedScene).instantiate()
		get_root().add_child(aroot)
		await process_frame
		var aap := _find_ap(aroot)
		if aap == null:
			continue
		var lst := aap.get_animation_list()
		if lst.is_empty():
			continue
		if lib == null:
			lib = ap.get_animation_library(&"") if ap.has_animation_library(&"") else null
			if lib == null:
				lib = AnimationLibrary.new()
				ap.add_animation_library(&"", lib)
		var dst: Animation = aap.get_animation(lst[0]).duplicate()
		# 轨道重写: 按骨名对齐角色树
		var fixed_n := 0
		for ti in dst.get_track_count():
			var op: NodePath = dst.track_get_path(ti)
			var leaf := String(op.get_name(op.get_name_count() - 1))
			if bone_rel.has(leaf):
				dst.track_set_path(ti, bone_rel[leaf])
				fixed_n += 1
		lib.add_animation(StringName(clip_name), dst)
		print("CLIP ", clip_name, " tracks=", dst.get_track_count(), " remapped=", fixed_n, " len=", dst.get_length())
		aroot.free()
	await process_frame
	var saved := PackedScene.new()
	if saved.pack(char_root) == OK:
		print("MERGE_DONE save=", ResourceSaver.save(saved, "res://art/units/maria_scene.tscn"))
	quit()

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null
