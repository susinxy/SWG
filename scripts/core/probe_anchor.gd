extends SceneTree
func _initialize():
	var r := (load("res://art/units/maria_scene.tscn") as PackedScene).instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := r.get_node("Skeleton3D") as Skeleton3D
	var ap := r.get_node("AnimationPlayer") as AnimationPlayer
	var att := sk.get_node_or_null("RightHandAnchor")
	print("ATT_EXISTS=", att != null, " active=", att.active if att else "-", " bone=", att.bone_name if att else "-")
	var hand := sk.find_bone("mixamorig_RightHand")
	var lib: AnimationLibrary = ap.get_animation_library("")
	var a: Animation = lib.get_animation("Slash")
	for frac in [0.0, 0.3, 0.6, 0.9]:
		ap.play("Slash")
		ap.seek(a.length * frac, true)
		# 手动把pose应用到骨骼: 用animation player advance
		ap.advance(0.0)
		await process_frame
		var hg: Transform3D = sk.get_bone_global_pose(hand)
		var ag: Transform3D = att.global_transform if att else Transform3D.IDENTITY
		var sg: Transform3D = sk.get_node("Maria_sword").global_transform if att == null else att.get_node("Maria_sword").global_transform
		print("T", frac, " hand=", hg.origin, " att=", ag.origin, " sword=", sg.origin)
	r.free()
	quit()
