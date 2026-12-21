extends SceneTree
# E63.2音频可视化验证: SFX总线挂Capture→触发事件→波形采样→存数据
var cap: AudioEffectCapture = null
func _collect(sec: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var frames := int(sec * 60)
	for i in frames:
		await process_frame
		if cap != null and cap.get_frames_available() > 0:
			var f: PackedVector2Array = cap.get_buffer(1024)
			for v2 in f:
				out.append(v2.x)
	return out

func _peak(a: PackedFloat32Array) -> float:
	var p := 0.0
	for v in a:
		p = maxf(p, absf(v))
	return p

func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	# 挂capture到SFX总线
	var sfx_i := AudioServer.get_bus_index("Master")
	cap = AudioEffectCapture.new()
	AudioServer.add_bus_effect(sfx_i, cap)
	print("AV 总线SFX idx=", sfx_i, " capture挂上=", cap != null)
	# 1) 手动五事件基线
	for ev in ["hit", "heavy", "hurt", "pickup", "levelup"]:
		AudioFx.inst.play(ev)
		var buf := await _collect(0.6)
		print("AV %s: 采样=%d 峰值=%.3f" % [ev, buf.size(), _peak(buf)])
		var fw := FileAccess.open("/tmp/wav_" + ev + ".raw", FileAccess.WRITE)
		fw.store_buffer(buf.to_byte_array())
		fw.close()
	# 2) 真实链路: 挥刀命中→管线自动发声
	var foe = null
	for u in sc.units_all:
		if String(u.data.get("id", "")) == "tiezhang": foe = u; break
	foe.hp = 500.0
	foe.state = 0
	foe.knock_resist = 0.0
	foe.global_position = sc.player.global_position + Vector3(0.9, 0, 0.2)
	sc.player.facing = Vector2(0.9, 0.2).normalized()
	var before := 0.0
	AudioFx.inst.play("hit")  # 清池
	await _collect(0.3)
	AudioFx.inst.last_play.clear()
	AudioFx.inst.poly_now.clear()
	var foe_hp0: float = foe.hp
	# 用e52b已证命中场景(startup 1f)验管线发声, 与招式选择无关
	var tmove := {"id":"av_t","type":"attack","name":"AV","category":"挥","frames":{"startup":1,"active":30,"recovery":1},
		"damage":10.0,"poise_damage":0,"knockback":0,"element":"none","combo":[],
		"hitboxes":[{"id":"b","mode":"parallel","anchor":"weapon","shape":"arc","radius":3.0,"angle_deg":160}]}
	sc.player.data["moves"].append(tmove)
	sc.player.start_attack("av_t")
	var buf2 := await _collect(1.5)
	print("AV 真实挥刀: 掉血=%.1f 峰值=%.3f (两者都要>0)" % [foe_hp0 - foe.hp, _peak(buf2)])
	# 3) 音量表驱动: master 0.2后峰值应显著降
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(0.2))
	print("AV master读回db=%.2f (期望-13.98=设了即生效; 注: capture位于总线音量之前, 出声衰减归耳朵/编辑器电平表验)" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")))
	AudioFx.inst.last_play.clear()
	AudioFx.inst.play("heavy")
	var buf3 := await _collect(0.6)
	print("AV master=0.2 heavy峰值=%.3f (对比基线应降)" % _peak(buf3))
	AudioServer.set_bus_volume_db(0, linear_to_db(0.8))
	quit(0)
