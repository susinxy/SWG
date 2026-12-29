class_name PlayerUnit
extends CharacterBody3D
# 队列①会走路的小人：点地走到，8向朝向，程序化占位动画（蓝图二：移动态+速度参数）

const SPEED := 4.2
const STOP_DIST := 0.18
enum { IDLE, MOVE }

var state: int = IDLE
var target := Vector3.ZERO
var facing := Vector2(0.0, -1.0)
signal state_changed(s: int)

func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 1.6, 0.5)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.35, 0.8)
	mi.material_override = mat
	mi.position = Vector3(0, 0.8, 0)
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(0.7, 1.6, 0.5)
	cs.shape = shp
	add_child(cs)

func move_to(p: Vector3) -> void:
	target = p
	if state != MOVE:
		state = MOVE
		state_changed.emit(state)

func stop_move() -> void:
	state = IDLE
	state_changed.emit(state)

func snap8(d: Vector2) -> Vector2:
	var a := atan2(d.y, d.x)
	var step := PI / 4.0
	a = round(a / step) * step
	return Vector2(cos(a), sin(a))

func _physics_process(delta: float) -> void:
	step(delta, true)

func step(delta: float, in_tree: bool) -> void:
	if in_tree and not is_on_floor():
		velocity.y -= 22.0 * delta
	match state:
		IDLE:
			var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, SPEED * 10.0 * delta)
			velocity.x = hv.x
			velocity.z = hv.z
		MOVE:
			var to := target - position
			to.y = 0.0
			if to.length() <= STOP_DIST:
				stop_move()
			else:
				var dir2 := Vector2(to.x, to.z).normalized()
				velocity.x = dir2.x * SPEED
				velocity.z = dir2.y * SPEED
				facing = snap8(dir2)
	if in_tree:
		move_and_slide()
		# E66v324(主人12-29判"边缘卡住"): 移动目标被墙挡=贴墙顶墙抖→撞墙即停(玩家自行重新指路), 不追 unreachable 目标
		if state == MOVE and is_on_wall():
			stop_move()
		_visual(delta)
	else:
		position += velocity * delta

func _visual(delta: float) -> void:
	var body := get_node_or_null("Body") as MeshInstance3D
	if body == null:
		return
	var yaw := atan2(-facing.x, -facing.y)
	body.rotation.y = lerp_angle(body.rotation.y, yaw, minf(1.0, 12.0 * delta))
	var moving := state == MOVE
	var t := float(Time.get_ticks_msec()) * 0.012
	body.position.y = 0.8 + (0.05 * sin(t) if moving else 0.0)
	body.rotation.x = lerp_angle(body.rotation.x, 0.14 if moving else 0.0, minf(1.0, 10.0 * delta))
