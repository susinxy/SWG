extends SceneTree
# E45五行附效闸: 表完整/挂附效/DoT掉血/刷新语义/属性乘数精确/到期无幽灵/活表值贯通。
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize() -> void:
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	var URScript = load("res://scripts/core/unit_runtime.gd")
	var foe = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "shanzei":
			foe = u
			break
	foe.state = 0

	# T2 火克金→灼烧: 挂状态+DoT真掉血
	foe.wuxing = "metal"
	foe.statuses.clear()
	foe.hp = 100.0
	var hp0: float = foe.hp
	foe.take_hit(10.0, 0.0, Vector2.ZERO, 0.0, "fire")
	# T1 表载入+五态齐全(懒加载已由上面take_hit触发, 此处查才有值)
	var sj = URScript.wstatus_static
	_check(sj.has("statuses") and sj["statuses"].size() == 5, "T1 附效表五态齐全")
	_check(foe.has_status("灼烧"), "T2 火打金挂灼烧")
	for i in 40:
		await physics_frame
	_check(foe.hp < hp0 - 4.0, "T2b 灼烧DoT掉血(%.1f→%.1f)" % [hp0, foe.hp])

	# T3 刷新不叠层(E6-Q1)
	var n0: int = foe.statuses.size()
	foe.take_hit(10.0, 0.0, Vector2.ZERO, 0.0, "fire")
	_check(foe.statuses.size() == n0 and float(foe.statuses["灼烧"]["remaining"]) > 4.5, "T3 重复命中=刷新时长不叠实例")

	# T4 金克木→破甲: defense final ×0.8 精确
	var foe2 = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "tiezhang":
			foe2 = u
			break
	foe2.state = 0
	foe2.wuxing = "wood"
	foe2.statuses.clear()
	var d0: float = foe2.stats.get_final("defense")
	foe2.take_hit(10.0, 0.0, Vector2.ZERO, 0.0, "metal")
	var d1: float = foe2.stats.get_final("defense")
	_check(foe2.has_status("破甲") and absf(d1 - d0 * 0.8) < 0.01, "T4 破甲defense×0.8精确 (%.2f→%.2f)" % [d0, d1])

	# T5 到期撤销(幽灵加成=红灯)
	for i in 620:
		await physics_frame
	_check(not foe2.has_status("破甲"), "T5 破甲到期状态移除")
	var d2: float = foe2.stats.get_final("defense")
	_check(absf(d2 - d0) < 0.01, "T5b 到期modifier撤净无幽灵(%.2f≈%.2f)" % [d2, d0])

	# T6 活表值贯通: 改表dps→新挂即新值
	URScript.wstatus_static["statuses"]["fire"]["dps"] = 20.0
	foe.wuxing = "metal"
	foe.statuses.clear()
	foe.take_hit(10.0, 0.0, Vector2.ZERO, 0.0, "fire")
	var hp1: float = foe.hp
	for i in 50:
		await physics_frame
	_check(foe.hp < hp1 - 8.0, "T6 表dps改20→跳伤随之(%.1f→%.1f)" % [hp1, foe.hp])
	URScript.wstatus_static["statuses"]["fire"]["dps"] = 6.0

	print("RESULT ", "PASS (E45附效 8/8)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
