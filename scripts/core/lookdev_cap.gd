extends SceneTree
# E13 look-dev 截片: LOOKDEV=raw|pixel|lut|full, 同一灰盒同一镜头同帧距
func _initialize():
	var stage := OS.get_environment("LOOKDEV")
	if stage == "":
		print("LOOKDEV unset"); quit(1); return
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)

	for i in 150:
		await physics_frame
	if sc.legend_label != null:
		sc.legend_label.visible = false  # E13: 布局牌在 physics 循环里懒建, 建好才藏(判图不穿戏服)
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sc.get_viewport().get_texture().get_image()
	img.save_png("res://shots/lookdev_" + stage + ".png")
	print("LOOKDEV done stage=", stage, " size=", img.get_width(), "x", img.get_height())
	quit()
