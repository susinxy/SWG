class_name TableIO
extends RefCounted
# E44(主人 2026-12-03 定"凡可调必有调参房入口"): 全项目表加载统一入口——
# 优先读 exe 旁 data/ 镜像目录的活表(调参房/手改即生效), 无则回落 pck 出厂表。
# 例外: fx_numbers/ui_style/equip_rules 三张走既有平铺 sidecar(已验收, 布局不动)。
# 纪律: 新增表加载必须走本入口, 直连 res:// 读数值表=表检红灯(反向执法)。

static func load_text(res_path: String) -> String:
	var rel := res_path.trim_prefix("res://")
	var p := resolve_path(res_path)
	return FileAccess.get_file_as_string(p)

static func resolve_path(res_path: String) -> String:
	var rel := res_path.trim_prefix("res://")
	if rel.begins_with("data/"):
		var side := OS.get_executable_path().get_base_dir().path_join(rel)
		if FileAccess.file_exists(side) or DirAccess.dir_exists_absolute(side):  # 目录域(drops)也算活表
			return side
	return res_path

static func load_json(res_path: String) -> Variant:
	var t := load_text(res_path)
	if t == "":
		return null
	return JSON.parse_string(t)
