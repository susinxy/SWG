extends SceneTree
func _initialize():
	var scene := load("res://art/units/maria_scene.tscn") as PackedScene
	var r := scene.instantiate()
	get_root().add_child(r)
	var ap := r.get_node("AnimationPlayer") as AnimationPlayer
	var lib: AnimationLibrary = ap.get_animation_library("")
	var done: Array = []
	for nm in ["Idle", "Run"]:
		var a: Animation = lib.get_animation(nm)
		a.loop_mode = Animation.LOOP_LINEAR
		done.append(nm + "=" + str(a.loop_mode))
	var ps := PackedScene.new()
	print("LOOP set: ", done, " PACK=", ps.pack(r), " SAVE=", ResourceSaver.save(ps, "res://art/units/maria_scene.tscn"))
	r.free()
	quit()
