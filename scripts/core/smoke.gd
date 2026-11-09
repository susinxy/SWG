extends SceneTree
# 无头冒烟测试：校验全部单位数据（模板§6第6条的兑现）
func _init():
	var UD = preload("res://scripts/core/unit_data.gd")
	var dir := DirAccess.open("res://data/units")
	if dir == null:
		print("SMOKE FAIL: res://data/units 不存在")
		quit(1)
		return
	var failed := 0
	var total := 0
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		total += 1
		var r = UD.load_unit("res://data/units/" + f)
		if r.get("ok", false):
			print("  OK   ", f, " -> ", r.get("id"))
		else:
			failed += 1
			print("  FAIL ", f, " -> ", r.get("error"))
	print("SMOKE %s: %d/%d 通过" % ["PASS" if failed == 0 else "FAIL", total - failed, total])
	quit(0 if (failed == 0 and total >= 3) else 1)
