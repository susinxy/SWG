class_name IM
extends RefCounted
# E57(主人12-09定"键位不能硬编码"): 输入映射查询层——业务代码只说动作名, 物理键由 input_map.json 回答。
# 纪律: 业务代码裸写 KEY_*/MOUSE_BUTTON_* = 表检红灯(IM 自身除外)。

static var acts := {}
static var _loaded := false

static func ensure() -> void:
	if _loaded:
		return
	var j = TableIO.load_json("res://data/config/input_map.json")
	assert(j != null, "IM input_map.json 读不到(发布路径零静默)")
	acts = j["actions"]
	_loaded = true

static func _act(action: String) -> Dictionary:
	ensure()
	assert(acts.has(action), "IM 动作未登记: " + action + "(input_map.json=唯一真源)")
	return acts[action]

static var _ke: Dictionary = {}

static func key_of(action: String) -> Key:
	var a := _act(action)
	if not a.has("key"):
		return KEY_NONE
	if _ke.is_empty():
		# Godot4: 原生枚举无has/索引查询能力——显式表(项目实际用到的键域)
		for i in 26:
			_ke[char(65 + i)] = (Key.KEY_A + i)
		for i in 10:
			_ke[str(i)] = (Key.KEY_0 + i)
		_ke["TAB"] = KEY_TAB
		_ke["SPACE"] = KEY_SPACE
		for i in 13:
			if i >= 1:
				_ke["F%d" % i] = (Key.KEY_F1 + i - 1)
	return _ke.get(String(a["key"]), KEY_NONE)

static func mouse_of(action: String) -> MouseButton:
	var a := _act(action)
	match String(a.get("mouse", "")):
		"right":
			return MOUSE_BUTTON_RIGHT
		"left":
			return MOUSE_BUTTON_LEFT
	return MOUSE_BUTTON_NONE

# 事件匹配(替代 ev.physical_keycode == KEY_X)
static func ev_key(ev: InputEvent, action: String) -> bool:
	if not (ev is InputEventKey) or not (ev as InputEventKey).pressed or (ev as InputEventKey).echo:
		return false
	if (ev as InputEventKey).physical_keycode != key_of(action):
		return false
	var a := _act(action)
	if bool(a.get("ctrl", false)) and not (ev as InputEventKey).ctrl_pressed:
		return false
	if not bool(a.get("ctrl", false)) and (ev as InputEventKey).ctrl_pressed:
		return false  # 无ctrl声明的动作不吃ctrl组合(防F10与CTRL+F10互抢)
	if a.has("mouse_hold") and not mouse_held_by_name(String(a["mouse_hold"])):
		return false
	return true

static func mouse_held_by_name(n: String) -> bool:
	match n:
		"left":
			return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		"right":
			return Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	return false

static func ev_key_released(ev: InputEvent, action: String) -> bool:
	return ev is InputEventKey and not (ev as InputEventKey).pressed and (ev as InputEventKey).physical_keycode == key_of(action)

static func ev_mouse(ev: InputEvent, action: String) -> bool:
	return ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == mouse_of(action)

static func ev_mouse_pressed(ev: InputEvent, action: String) -> bool:
	return ev_mouse(ev, action) and (ev as InputEventMouseButton).pressed

static func ev_mouse_released(ev: InputEvent, action: String) -> bool:
	return ev_mouse(ev, action) and not (ev as InputEventMouseButton).pressed

# 持续按住(替代 is_physical_key_pressed)
static func held(action: String) -> bool:
	var a := _act(action)
	if a.has("key"):
		return Input.is_physical_key_pressed(key_of(action))
	return false

static func mouse_held(action: String) -> bool:
	return Input.is_mouse_button_pressed(mouse_of(action))

# 数字族(1-8穿戴): 匹配返回0基序号, 不匹配返-1
static func ev_number(action: String, ev: InputEvent, count: int) -> int:
	_act(action)  # 动作经表登记校验(消费者接线)
	if not (ev is InputEventKey) or not (ev as InputEventKey).pressed:
		return -1
	var base := int(KEY_1)
	var kc := int((ev as InputEventKey).physical_keycode)
	if kc >= base and kc < base + count:
		return kc - base
	return -1

# HUD 操作说明行从表生成(文字与实际键位永不分家)
static func hud_lines() -> Array:
	ensure()
	var out: Array = []
	for id in acts:
		var a: Dictionary = acts[id]
		if bool(a.get("hide_hud", false)):
			continue
		out.append("%s=%s" % [String(a.get("label", id)), String(a.get("desc", ""))])
	return out
