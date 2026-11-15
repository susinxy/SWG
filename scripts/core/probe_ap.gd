extends SceneTree
func _initialize():
	var ap := AnimationPlayer.new()
	get_root().add_child(ap)
	var m: Array = []
	for e in ap.get_method_list():
		var nmn := String(e["name"])
		if "anim" in nmn.to_lower():
			m.append(nmn)
	print("AP_METHODS: ", m)
	print("IS_ANIMPLAYER: ", ap is AnimationPlayer, " CLASS: ", ap.get_class())
	ap.free()
	quit()
