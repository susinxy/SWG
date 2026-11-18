extends SceneTree
func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 10:
		await process_frame
	var fk := InputEventKey.new()
	fk.pressed = true
	fk.physical_keycode = KEY_T
	sc._unhandled_input(fk)
	var shot := false
	for i in 600:
		await physics_frame
		if not shot and sc.hud.visible:
			await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = sc.get_viewport().get_texture().get_image()
			img.save_png("res://shots/freecap_hud.png")
			shot = true
	print("FREECAP shot=", shot, " text=", sc.hud_label.text)
	quit()
