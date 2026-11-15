extends SceneTree
func _initialize():
	var r := (load("res://art/units/maria_scene.tscn") as PackedScene).instantiate()
	get_root().add_child(r)
	await process_frame
	var sk := r.get_node("Skeleton3D")
	for mn in ["Maria_J_J_Ong", "Maria_sword"]:
		var mi := sk.get_node(mn) as MeshInstance3D
		var s := mi.skin
		var bound: Array = []
		if s != null:
			for bi in s.get_bind_count():
				var bidx := s.get_bind_bone(bi)
				if bidx >= 0:
					bound.append(String(sk.get_bone_name(bidx)))
				else:
					bound.append("NODE:" + String(s.get_bind_name(bi)))
		print("SKIN ", mn, " binds=", bound.size(), " ", bound.slice(0, 6), " mat=", mi.material_override, " surf0mat=", (mi.mesh as ArrayMesh).surface_get_material(0) if mi.mesh != null else null)
	# 髋骨轨迹幅度
	var a: Animation = r.get_node("AnimationPlayer").get_animation("Run")
	for ti in a.get_track_count():
		if String(a.track_get_path(ti)) == "Skeleton3D:mixamorig_Hips" and a.track_get_type(ti) == Animation.TYPE_POSITION_3D:
			var minx := 999.0; var maxx := -999.0; var minz := 999.0; var maxz := -999.0
			for ki in a.track_get_key_count(ti):
				var v: Vector3 = a.track_get_key_value(ti, ki)
				minx = minf(minx, v.x); maxx = maxf(maxx, v.x); minz = minf(minz, v.z); maxz = maxf(maxz, v.z)
			print("ROOTMOTION Run hips x[", minx, ",", maxx, "] z[", minz, ",", maxz, "]")
	r.free()
	quit()
