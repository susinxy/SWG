extends Node
# 握持候选渲染器: 特写相机对准右手, 每候选出2帧(idle+slash中段)
var cands := [
	["A", Vector3(0.02, -0.10, 0.05), Vector3(90, 0, 0)],
	["B", Vector3(0.02, -0.10, 0.05), Vector3(90, 0, 180)],
	["C", Vector3(0.0, -0.05, 0.0), Vector3(0, 0, 0)],
	["D", Vector3(0.0, -0.05, 0.0), Vector3(180, 0, 0)],
]
func _ready():
	DirAccess.make_dir_recursive_absolute("res://shots/grip")
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(1.2, 1.2, 0.8)
	cam.look_at(Vector3(0.2, 1.1, 0.0), Vector3(0, 1, 0))
	cam.current = true
	for c in cands:
		var r := (load("res://art/units/maria_scene.tscn") as PackedScene).instantiate()
		add_child(r)
		await get_tree().process_frame
		var sk := r.get_node("Skeleton3D") as Skeleton3D
		var ap := r.get_node("AnimationPlayer") as AnimationPlayer
		var sword := sk.get_node("RightHandAnchor/Maria_sword") as MeshInstance3D
		var xf := Transform3D(Basis.from_euler(Vector3(c[2].x, c[2].y, c[2].z).deg_to_rad()), c[1])
		sword.transform = xf
		var lib: AnimationLibrary = ap.get_animation_library("")
		for clip in ["Idle", "Slash"]:
			var a: Animation = lib.get_animation(clip)
			ap.play(clip)
			ap.seek(a.length * (0.5 if clip == "Slash" else 0.3), false)
			ap.advance(0.0)
			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("res://shots/grip/%s_%s.png" % [c[0], clip])
		r.queue_free()
		await get_tree().process_frame
	print("GRIP_RENDER_DONE")
	get_tree().quit()
