extends SceneTree
func _initialize():
	var n := preload("res://scripts/core/grip_render.gd").new()
	root.add_child(n)
