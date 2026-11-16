class_name GameCfg
extends RefCounted
# v16审计拆分: 配置访问单一入口(style/impulse), DEMO覆写=深拷贝(P0-1永久化)
static var STYLE = null
static var IMPULSE = null

static func style_cfg() -> Dictionary:
	# 闸门(主人11-16定): 调试可视化默认关; DEMO 渲染环境显式开启(验收片需要判定探针)
	if OS.get_environment("DEMO") != "":
		var c: Dictionary = _style_cache().duplicate(true)
		c["debug_visuals"] = true
		return c
	return _style_cache()

static func _style_cache() -> Dictionary:
	if STYLE == null:
		var f := FileAccess.open("res://data/config/style.json", FileAccess.READ)
		STYLE = JSON.parse_string(f.get_as_text())
	return STYLE

static func impulse_cfg() -> Dictionary:
	if IMPULSE == null:
		var f := FileAccess.open("res://data/config/impulse.json", FileAccess.READ)
		IMPULSE = JSON.parse_string(f.get_as_text())
	return IMPULSE
