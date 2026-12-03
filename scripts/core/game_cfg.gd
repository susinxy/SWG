class_name GameCfg
extends RefCounted
# v16审计拆分: 配置访问单一入口(style/impulse), DEMO覆写=深拷贝(P0-1永久化)
static var STYLE = null
static var IMPULSE = null

static func style_cfg() -> Dictionary:
	# E13 look-dev: LOOKDEV=raw|pixel|lut|full 同机四档对比, 只在截片进程生效不落表
	var ld := OS.get_environment("LOOKDEV")
	if ld != "":
		var c: Dictionary = _style_cache().duplicate(true)
		c["debug_visuals"] = false
		c["frame_hud"] = false
		c["aim_preview"] = false
		if ld == "raw":
			c["pixel_scale"] = 1
			c["lut"] = ""
			c["time_of_day"] = "day"
		elif ld == "pixel":
			c["lut"] = ""
			c["time_of_day"] = "day"
		elif ld == "lut":
			c["lut"] = "res://art/luts/quarantine.cube"
			c["time_of_day"] = "day"
		elif ld == "full":
			c["lut"] = "res://art/luts/quarantine.cube"
			c["time_of_day"] = "night"
		elif ld in ["fine", "q12", "night3", "night4", "night5", "night6"]:
			# E13v3(主人令颗粒更细腻): HD档 ps=2
			c["pixel_scale"] = 2
			c["lut"] = "res://art/luts/quarantine.cube"
			c["time_of_day"] = "night" if (ld in ["night3", "night4", "night5", "night6"]) else "day"
			if ld != "fine":
				var g2: Dictionary = c.get("grade", {}).duplicate(true)
				g2["quantize"] = 16
				g2["dither"] = 0.6
				c["grade"] = g2
		elif ld == "flat" or ld == "n2":
			# E13v2: 2D感=色阶量化+有序抖动 (flat=白天档, n2=夜档全开)
			c["lut"] = "res://art/luts/quarantine.cube"
			c["time_of_day"] = "day" if ld == "flat" else "night"
			var gg: Dictionary = c.get("grade", {}).duplicate(true)
			gg["quantize"] = 8
			gg["dither"] = 1.0
			c["grade"] = gg
		if ld in ["hd1", "hd2", "hdday", "hdday1"]:
			# E13v8(主人令"更细腻"): 贴图密度PPU64(1m/块); hd1=画布ps1, hd2=画布ps2
			c["ground_tile"] = "res://art/tiles/grass64.png"
			c["ground_tiles"] = 44.0
			c["lut"] = "res://art/luts/quarantine.cube"
			c["time_of_day"] = "night"
			c["pixel_scale"] = 1 if (ld == "hd1" or ld == "hdday1") else 2
			if ld == "hdday" or ld == "hdday1":
				c["time_of_day"] = "day"
			var lp0: Dictionary = c.get("light_presets", {})
			var p0: Dictionary = lp0.get("night", {}).duplicate(true)
			p0["flicker"] = true
			var fs0: Array = []
			for f0 in p0.get("fires", []):
				var fd0: Dictionary = f0.duplicate(true)
				fd0["energy"] = float(fd0.get("energy", 2.0)) * 0.55
				fd0["range"] = float(fd0.get("range", 5.0)) * 0.6
				fd0["attenuation"] = 2.0
				fs0.append(fd0)
			p0["fires"] = fs0
			lp0["night"] = p0
			c["light_presets"] = lp0
		if ld == "daytile" or ld == "redplane":
			# 诊断档: 白天+贴图, 排除"夜里太黑看不见草地"假象
			c["ground_tile"] = "res://art/tiles/grass64.png"
			c["lut"] = "res://art/luts/quarantine.cube"
			c["time_of_day"] = "day"
		if ld == "night7":
			# E13v7(主人判D/E"布艺粗糙"根因=场景最大面是背景纯色): 像素草地贴图+连续色光照, 零噪点零量化零抖动
			c["ground_tile"] = "res://art/tiles/grass64.png"
			c["lut"] = "res://art/luts/quarantine.cube"
			c["time_of_day"] = "night"
			var g7: Dictionary = c.get("grade", {}).duplicate(true)
			g7["quantize"] = 0
			g7["dither"] = 0
			c["grade"] = g7
			var lp7: Dictionary = c.get("light_presets", {})
			var p7: Dictionary = lp7.get("night", {}).duplicate(true)
			p7["flicker"] = true
			var fs7: Array = []
			for f7 in p7.get("fires", []):
				var fd7: Dictionary = f7.duplicate(true)
				fd7["energy"] = float(fd7.get("energy", 2.0)) * 0.55
				fd7["range"] = float(fd7.get("range", 5.0)) * 0.6
				fd7["attenuation"] = 2.0
				fs7.append(fd7)
			p7["fires"] = fs7
			lp7["night"] = p7
			c["light_presets"] = lp7
		if ld == "night6":
			# E13v6: 光池硬环=8bit色带, 药方=衰减5.0→2.0调缓 + 亚色阶噪点1.5
			ld = "night5"
			var g6: Dictionary = c.get("grade", {}).duplicate(true)
			g6["noise"] = 1.5
			c["grade"] = g6
			var lp6: Dictionary = c.get("light_presets", {})
			var p6: Dictionary = lp6.get("night", {}).duplicate(true)
			var fs6: Array = []
			for f6 in p6.get("fires", []):
				var fd6: Dictionary = f6.duplicate(true)
				fd6["attenuation"] = 2.0
				fs6.append(fd6)
			p6["fires"] = fs6
			lp6["night"] = p6
			c["light_presets"] = lp6
		if ld == "night5":
			# E13v5(主人13:35两点判回配方原文"平涂底层+连续色光照"): 光池禁量化禁抖动=自然渐变, 只留颗粒+LUT+篝火
			ld = "night4"
			var g5: Dictionary = c.get("grade", {}).duplicate(true)
			g5["quantize"] = 0
			g5["dither"] = 0
			c["grade"] = g5
		if ld == "night4":
			# E13v4(主人13:31判"光晕太明显"): 火=能量x0.55/半径x0.6, 色阶环加密到24级弱化圈感
			var key4 := String(c.get("time_of_day", "night"))
			var lp4: Dictionary = c.get("light_presets", {})
			if lp4.has(key4):
				var p4: Dictionary = lp4[key4].duplicate(true)
				p4["flicker"] = true
				var fs: Array = []
				for f0 in p4.get("fires", []):
					var fd: Dictionary = f0.duplicate(true)
					fd["energy"] = float(fd.get("energy", 2.0)) * 0.55
					fd["range"] = float(fd.get("range", 5.0)) * 0.6
					fs.append(fd)
				p4["fires"] = fs
				lp4[key4] = p4
				c["light_presets"] = lp4
			var g4: Dictionary = c.get("grade", {}).duplicate(true)
			g4["quantize"] = 24
			g4["dither"] = 0.6
			c["grade"] = g4
		var key := String(c.get("time_of_day", "day"))
		var lp: Dictionary = c.get("light_presets", {})
		if lp.has(key):
			var p: Dictionary = lp[key].duplicate(true)
			p["flicker"] = (ld == "full" or ld == "n2" or ld == "night3")
			lp[key] = p
			c["light_presets"] = lp
		return c
	# 闸门(主人11-16定): 调试可视化默认关; DEMO 渲染环境显式开启(验收片需要判定探针)
	if OS.get_environment("DEMO") != "":
		var c: Dictionary = _style_cache().duplicate(true)
		c["debug_visuals"] = true
		return c
	return _style_cache()

static func _style_cache() -> Dictionary:
	if STYLE == null:
		var f := FileAccess.open(TableIO.resolve_path("res://data/config/style.json"), FileAccess.READ)
		STYLE = JSON.parse_string(f.get_as_text())
	return STYLE

static func impulse_cfg() -> Dictionary:
	if IMPULSE == null:
		var f := FileAccess.open(TableIO.resolve_path("res://data/config/impulse.json"), FileAccess.READ)
		IMPULSE = JSON.parse_string(f.get_as_text())
	return IMPULSE
