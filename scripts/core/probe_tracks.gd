extends SceneTree
func _initialize():
	var aroot := (load("res://art/raw/a_slash.fbx") as PackedScene).instantiate()
	get_root().add_child(aroot)
	await process_frame
	var ap := _find_ap(aroot)
	var lst := ap.get_animation_list()
	var a: Animation = ap.get_animation(lst[0])
	print("TRACKS=", a.get_track_count())
	for ti in min(6, a.get_track_count()):
		var p: NodePath = a.track_get_path(ti)
		print("T", ti, " type=", a.track_get_type(ti), " full=[", String(p), "] names=", p.get_name_count(), " subs=", p.get_subname_count())
	quit()
func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null
