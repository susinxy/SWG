extends SceneTree
# E40c 主人条件(2026-12-01): "保证存放位置和格式正确, 就不用全量包验证"。
# 本闸把口头保证升级为可证伪断言:
# R1 路径同构: 调参房TABLE常量与主工程消费路径逐字一致(合并=同路径文件拷贝)
# R2 格式往返无损: 原表→parse→stringify(调参房存法)→再parse, 深比较全等(含int/float类型)
# R3 出厂兼容: 调参房格式写出的文件顶替主表后, check_tables 表检必须 PASS
# R4 编辑语义: 模拟调参房改值(font_size/scale/贴图路径)→存→读回, 改动精准落位且结构段齐全
const RT_TMP := "user://lab_roundtrip.json"

var fails := 0
func _check(ok: bool, msg: String) -> void:
	if ok:
		print("OK ", msg)
	else:
		fails += 1
		print("FAIL ", msg)

func _deep_eq(a: Variant, b: Variant, path: String) -> bool:
	# 数值: 容差1e-9且int/float类型须一致(防16→16.0静默换型)
	if (a is int or a is float) and (b is int or b is float):
		if (a is int) != (b is int):
			print("  型变: ", path, " ", a, "(", typeof(a), ") vs ", b, "(", typeof(b), ")")
			return false
		return absf(float(a) - float(b)) < 1e-9
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in range(a.size()):
			if not _deep_eq(a[i], b[i], path + "/" + str(i)):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			print("  键数变: ", path)
			return false
		for k in a:
			if not b.has(k):
				print("  键丢: ", path, "/", k)
				return false
			if not _deep_eq(a[k], b[k], path + "/" + String(k)):
				return false
		return true
	return typeof(a) == typeof(b) and a == b

func _initialize() -> void:
	# R1 路径同构
	var lab_src := FileAccess.get_file_as_string("res://tools/fx_lab.gd")
	_check(lab_src.contains('const TABLE := "res://data/config/fx_numbers.json"'), "R1 调参房写回路径=主工程表路径(逐字)")
	var m0 := FileAccess.get_file_as_string("res://scripts/core/m0_main.gd")
	_check(m0.contains("_ext_table") and m0.contains("fx_numbers.json"), "R1 主工程消费路=sidecar优先+pck兜底(E42出厂路)")

	# R2 格式往返无损(调参房的存法: JSON.stringify(v, "\t"))
	var raw := FileAccess.get_file_as_string("res://data/config/fx_numbers.json")
	var a = JSON.parse_string(raw)
	_check(a != null, "R2 原表可解析")
	var js := JSON.stringify(a, "\t")
	var b = JSON.parse_string(js)
	_check(_deep_eq(a, b, "$"), "R2 存法往返无损(深比较含类型)")

	# R4 编辑语义: 模拟调参房_put改三处→存tmp→读回
	var edits = a.duplicate(true)
	edits["font_size"] = 22
	edits["kinds"]["ke"]["scale"] = 1.9
	edits["kind_icons"]["ke"] = "res://art/fx/icon_crit.png"
	var f := FileAccess.open(RT_TMP, FileAccess.WRITE)
	_check(f != null, "R4 临时文件可写")
	f.store_string(JSON.stringify(edits, "\t"))
	f.close()
	var back = JSON.parse_string(FileAccess.get_file_as_string(RT_TMP))
	_check(int(back["font_size"]) == 22, "R4 改font_size落位=22")
	_check(absf(float(back["kinds"]["ke"]["scale"]) - 1.9) < 1e-9, "R4 改嵌套kinds/ke/scale落位=1.9")
	_check(String(back["kind_icons"]["ke"]).ends_with("icon_crit.png"), "R4 改贴图路径落位")
	var segs_ok := true
	for seg in ["kinds", "pop", "rise", "layout", "legend", "icons", "kind_icons"]:
		if not back.has(seg):
			segs_ok = false
	_check(segs_ok, "R4 结构段齐全(宪法2表检执法前提)")

	# R3 出厂兼容: 顶替主表跑check_tables, 完必还原(备份断言)
	var tbl := "res://data/config/fx_numbers.json"
	var backup_raw := raw
	var real_path := ProjectSettings.globalize_path(tbl)
	var rt_real := ProjectSettings.globalize_path(RT_TMP)
	var dir := DirAccess.open("res://")
	_check(dir != null, "R3 DirAccess可用")
	# check_tables是SceneTree脚本无法直调→子进程bash重定向捕获
	dir.copy(rt_real, real_path)
	var proj := ProjectSettings.globalize_path("res://")
	OS.execute("bash", PackedStringArray(["-c", "%s --headless --path %s -s res://scripts/core/check_tables.gd > /tmp/ct_rt.txt 2>&1" % [OS.get_executable_path(), proj]]))
	var pass_line := FileAccess.get_file_as_string("/tmp/ct_rt.txt").contains("RESULT PASS")
	# 还原
	var rf := FileAccess.open(real_path, FileAccess.WRITE)
	rf.store_string(backup_raw)
	rf.close()
	var now_raw := FileAccess.get_file_as_string(tbl)
	_check(now_raw.replace("\r\n", "\n") == backup_raw.replace("\r\n", "\n"), "R3 主表已原样还原")
	_check(pass_line, "R3 调参房格式文件过主工程表检(check_tables PASS)")

	print("RESULT ", "PASS (E40c调参房合并保证 4/4)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
