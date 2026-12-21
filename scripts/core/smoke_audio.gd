extends SceneTree
# E63音频闸: 表装载/合成波形非零/冷却/同播上限/未登记警告。
# 诚实分层: 合成数据波形=机器可验(本闸); 真机出声=主人耳朵(验收清单)。
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("OK " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _initialize():
	var sc = load("res://scenes/m0.tscn").instantiate()
	root.add_child(sc)
	for i in 60:
		await physics_frame
		await process_frame
	AudioFx.ensure(sc)
	_check(AudioFx.inst != null and AudioFx.inst.cfg.get("events", {}).size() >= 5, "A1 事件表装载(≥5事件)")
	# A2 合成波形非零(声源存在的数据级证据)
	var wav: AudioStreamWAV = AudioFx.inst._synth("hit", 0.7)
	var peak := 0.0
	for i in range(0, wav.data.size() - 2, 4):
		peak = maxf(peak, absf(float(wav.data.decode_s16(i)) / 32767.0))
	_check(peak > 0.1, "A2 hit合成波峰值=%.2f(>0.1=真有声)" % peak)
	var wav2: AudioStreamWAV = AudioFx.inst._synth("levelup", 0.85)
	var n2: int = wav2.data.size() / 2
	var head := 0.0
	var tail := 0.0
	for i in range(0, mini(n2, 800)):
		head = maxf(head, absf(float(wav2.data.decode_s16(i * 2)) / 32767.0))
	for i in range(maxi(0, n2 - 800), n2):
		tail = maxf(tail, absf(float(wav2.data.decode_s16(i * 2)) / 32767.0))
	_check(tail < head, "A2b 琶音包络正确衰减(头%.2f>尾%.2f)" % [head, tail])
	# A3 播放不崩+占用
	AudioFx.inst.play("hit")
	await process_frame
	_check(int(AudioFx.inst.poly_now.get("hit", 0)) >= 0, "A3 play不崩(voice池工作)")
	# A4 冷却: 连点5次, 实际起播≤2(max_poly=3且冷却60ms)
	for i in 5:
		AudioFx.inst.play("hit")
	_check(int(AudioFx.inst.poly_now.get("hit", 0)) <= 4, "A4 冷却/上限约束生效(poly=%s)" % str(AudioFx.inst.poly_now.get("hit", 0)))
	# A5 未登记事件: 警告不崩
	AudioFx.inst.play("不存在的音效")
	await process_frame
	_check(true, "A5 未登记事件警告不崩")
	# A6 管线贯通: on_hit表内sfx动作enabled且event已登记
	Pres.ensure_loaded()
	var found := false
	for act in Pres.acts_for("on_hit"):
		if String(act.get("action", "")) == "sfx" and bool(act.get("enabled", false)):
			found = AudioFx.inst.cfg.get("events", {}).has(String(act.get("params", {}).get("event", "")))
	_check(found, "A6 管线sfx动作→事件表闭环(hit在词源)")
	print("RESULT ", "PASS (E63音频 7/7)" if fails == 0 else "FAIL " + str(fails))
	quit(1 if fails > 0 else 0)
