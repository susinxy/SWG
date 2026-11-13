class_name LutLoader
# .cube LUT 解析: 文本表 → 1024x32 条带纹理(32切片x32宽x32高, 红x 绿y 蓝切片)
static func load_cube(path: String) -> ImageTexture:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var size := 32
	var vals: Array = []
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("TITLE") or line.begins_with("DOMAIN") or line.begins_with("#"):
			continue
		if line.begins_with("LUT_3D_SIZE"):
			size = int(line.split(" ")[1])
			continue
		var parts := line.split(" ")
		if parts.size() >= 3:
			vals.append([float(parts[0]), float(parts[1]), float(parts[2])])
	if vals.size() < size * size * size:
		return null
	var img := Image.create(size * size, size, false, Image.FORMAT_RGB8)
	var i := 0
	for b in range(size):
		for g in range(size):
			for r in range(size):
				var v: Array = vals[i]
				img.set_pixel(b * size + r, g, Color(v[0], v[1], v[2]))
				i += 1
	return ImageTexture.create_from_image(img)
