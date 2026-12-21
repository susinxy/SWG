class_name AudioFx
extends Node
# E63音频引擎: 事件→播放(表驱动+程序占位音+voice池+冷却+同播上限)。
# 全项目唯一发声入口: AudioFx.play("hit")。美术期files填真音效即替换。

static var inst: AudioFx = null

var pool: Array = []
var cfg := {}
var last_play := {}
var poly_now := {}
var _gen := AudioStreamGenerator.new()
var _gen_player: AudioStreamPlayer = null

const RATE := 32000.0

static func ensure(host: Node) -> void:
	if inst != null and is_instance_valid(inst):
		return
	inst = AudioFx.new()
	inst.name = "AudioFx"
	host.add_child(inst)
	inst._setup()

func _setup() -> void:
	var j = TableIO.load_json("res://data/config/audio.json")
	assert(j != null, "E63 audio.json 读不到(零静默)")
	cfg = j
	# 总线
	for bname in ["Master", "SFX", "BGM"]:
		if AudioServer.get_bus_index(bname) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bname)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master" if bname != "Master" else "")
	var bv: Dictionary = cfg.get("bus_vol", {})
	_set_bus_vol("Master", float(bv.get("master", 0.8)))
	_set_bus_vol("SFX", float(bv.get("sfx", 1.0)))
	_set_bus_vol("BGM", float(bv.get("bgm", 0.6)))
	# voice池
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.finished.connect(func(): poly_now[String(p.get_meta("ev", ""))] = maxi(0, int(poly_now.get(String(p.get_meta("ev", "")), 1)) - 1))
		add_child(p)
		pool.append(p)

func _set_bus_vol(bname: String, v: float) -> void:
	var bi := AudioServer.get_bus_index(bname)
	if bi >= 0:
		AudioServer.set_bus_volume_db(bi, linear_to_db(maxf(v, 0.0001)))

func play(ev: String) -> void:
	if cfg.is_empty():
		return
	var e: Dictionary = cfg.get("events", {}).get(ev, {})
	if e.is_empty():
		push_warning("E63: 音频事件未登记: " + ev + "(audio.json=唯一词源)")
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - int(last_play.get(ev, -9999)) < int(e.get("cooldown_ms", 0)):
		return  # 冷却
	if int(poly_now.get(ev, 0)) >= int(e.get("max_poly", 3)):
		return  # 同播上限
	var stream: AudioStream = null
	var files: Array = e.get("files", [])
	if not files.is_empty():
		var picks := files.filter(func(f): return ResourceLoader.exists(String(f)))
		if picks.is_empty():
			push_warning("E63: 事件 " + ev + " 的files全不存在: " + str(files))
		else:
			stream = load(String(picks[randi() % picks.size()]))
	if stream == null:
		stream = _synth(ev, float(e.get("vol", 0.7)))
	if stream == null:
		return
	# 找一个空闲voice
	for p in pool:
		if not p.playing:
			p.stream = stream
			p.set_meta("ev", ev)
			poly_now[ev] = int(poly_now.get(ev, 0)) + 1
			last_play[ev] = now_ms
			p.play()
			return

func _synth(ev: String, vol: float) -> AudioStreamWAV:
	# 程序占位音(灰盒): 按事件合成短波形。美术期被files替换。
	var samples := PackedFloat32Array()
	var dur := 0.12
	var freq := 220.0
	var decay := 18.0
	var noise := 0.0
	match ev:
		"hit":
			freq = 180.0; decay = 28.0; dur = 0.09; noise = 0.35
		"heavy":
			freq = 90.0; decay = 14.0; dur = 0.22; noise = 0.5
		"hurt":
			freq = 300.0; decay = 20.0; dur = 0.14; noise = 0.2
		"pickup":
			freq = 880.0; decay = 30.0; dur = 0.08; noise = 0.0
		"levelup":
			dur = 0.5; noise = 0.0  # 琶音特判
	var n := int(dur * RATE)
	var t := 0.0
	for i in n:
		t = float(i) / RATE
		var f2 := freq
		if ev == "levelup":
			f2 = 440.0 * pow(1.26, floor(t / 0.12))  # 三音上行
		var v: float = sin(TAU * f2 * t) * exp(-decay * t) * vol
		if noise > 0.0:
			v += (randf() * 2.0 - 1.0) * noise * exp(-decay * 1.4 * t) * vol
		samples.append(clampf(v, -1.0, 1.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var s16 := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, s16)
	wav.data = bytes
	return wav
