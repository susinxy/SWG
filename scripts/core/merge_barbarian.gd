extends SceneTree
# 山贼换装(E10流程): Barbarian 角色+idle/attack 合并 → art/units/barbarian_scene.tscn
# 由 merge_mixamo.gd 同款骨名重映射逻辑移植; 一次性脚本, 用法:
#   ~/godot/godot --headless --path . -s scripts/core/merge_barbarian.gd
func _initialize():
	var char_root := (load("res://art/raw/b_char.fbx") as PackedScene).instantiate()
	get_root().add_child(char_root)
	await process_frame
	var ap := _find_ap(char_root)
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "AnimationPlayer"
		char_root.add_child(ap)
	var char_skel := _find_skel(char_root)
	if char_skel == null:
		print("MERGE_FAIL 角色无骨骼")
		quit(1)
		return
	var char_bone_idx := {}
	for bi in char_skel.get_bone_count():
		char_bone_idx[String(char_skel.get_bone_name(bi))] = bi
	var jobs := {
		"Idle": "res://art/raw/b_idle.fbx",
		"Attack": "res://art/raw/b_attack.fbx",
	}
	var lib: AnimationLibrary = null
	for clip_name in jobs:
		var aroot := (load(jobs[clip_name]) as PackedScene).instantiate()
		get_root().add_child(aroot)
		await process_frame
		var aap := _find_ap(aroot)
		var askel := _find_skel(aroot)
		if aap == null or askel == null:
			aroot.free()
			continue
		var lst := aap.get_animation_list()
		if lst.is_empty():
			aroot.free()
			continue
		var dst: Animation = aap.get_animation(lst[0]).duplicate()
		# 骨名两边一致(mixamorig_*)→ 轨道路径原样可用, 只验证角色骨骼存在该骨
		var bad: Array = []
		for ti in dst.get_track_count():
			var full := String(dst.track_get_path(ti))
			var cpos := full.find(":")
			if cpos < 0:
				bad.append(ti)
				continue
			var bone := full.substr(cpos + 1).split(".")[0]
			if not char_bone_idx.has(bone):
				bad.append(ti)
		bad.sort()
		for k in range(bad.size() - 1, -1, -1):
			dst.remove_track(bad[k])
		if lib == null:
			if ap.has_animation_library(&""):
				lib = ap.get_animation_library(&"")
			else:
				lib = AnimationLibrary.new()
				ap.add_animation_library(&"", lib)
		if lib.has_animation(StringName(clip_name)):
			lib.remove_animation(StringName(clip_name))
		if clip_name == "Idle":
			dst.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(StringName(clip_name), dst)
		print("CLIP ", clip_name, " tracks=", dst.get_track_count(), " len=", dst.length)
		aroot.free()
	await process_frame
	var saved := PackedScene.new()
	if saved.pack(char_root) == OK:
		print("MERGE_DONE save=", ResourceSaver.save(saved, "res://art/units/barbarian_scene.tscn"))
	quit()

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null:
			return r
	return null
