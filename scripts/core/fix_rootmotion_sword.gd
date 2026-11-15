extends SceneTree
# 一次性修复: ①全clip髋骨位移x/z展平(去root motion漂移) ②剑改挂RightHand骨锚点
func _initialize():
	var scene := load("res://art/units/maria_scene.tscn") as PackedScene
	print("S1 load");
	var r := scene.instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := r.get_node("Skeleton3D") as Skeleton3D
	print("S2 inst");
	var ap := r.get_node("AnimationPlayer") as AnimationPlayer
	print("S3 await done");
	# ① root motion 展平
	var fixed := 0
	for libname in ap.get_animation_library_list():
		var lib: AnimationLibrary = ap.get_animation_library(libname)
		for aname in lib.get_animation_list():
			var a: Animation = lib.get_animation(aname)
			for ti in a.get_track_count():
				var full := String(a.track_get_path(ti))
				if a.track_get_type(ti) == Animation.TYPE_POSITION_3D and full.ends_with(":mixamorig_Hips"):
					for ki in a.track_get_key_count(ti):
						var v: Vector3 = a.track_get_key_value(ti, ki)
						a.track_set_key_value(ti, ki, Vector3(0.0, v.y, 0.0))
					fixed += 1
	print("FIX_HIPS tracks=", fixed)
	# ② 剑挂右手锚点
	var hand := sk.find_bone("mixamorig_RightHand")
	var sword := sk.get_node("Maria_sword") as MeshInstance3D
	var want_global := sword.global_transform
	sword.skin = null
	sk.remove_child(sword)
	var att := BoneAttachment3D.new()
	att.name = "RightHandAnchor"
	att.bone_name = "mixamorig_RightHand"
	sk.add_child(att)
	await process_frame  # 让锚点先同步到骨位姿
	att.add_child(sword)
	sword.transform = att.global_transform.affine_inverse() * want_global
	print("FIX_SWORD anchored local=", sword.transform.origin)
	print("S4 hips fixed");
	var ps := PackedScene.new()
	ps.pack(r)
	print("S5 packed");
	var err: int = ResourceSaver.save(ps, "res://art/units/maria_scene.tscn")
	print("SAVE err=", err)
	r.free()
	quit()
