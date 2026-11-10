extends Node
# M0 试玩场景：草地+几块石头箱子，左键点地小人走过去，镜头30°斜俯视跟随
# DEMO=walk 环境变量：脚本化连走三点并逐帧截图（录视频用）

var player: CharacterBody3D
var cam: Camera3D
var _demo := false
var _frames := 0
var _shots := 0
const CAP_EVERY := 4
const CAP_TOTAL := 72

var sv: SubViewport

func _ready() -> void:
	sv = SubViewport.new()
	sv.size = Vector2i(640, 360)
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var blit := TextureRect.new()
	blit.set_anchors_preset(Control.PRESET_FULL_RECT)
	blit.stretch_mode = TextureRect.STRETCH_SCALE
	blit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	blit.texture = sv.get_texture()
	add_child(blit)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.65, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.6)
	env.ambient_light_energy = 0.7
	we.environment = env
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	sv.add_child(sun)
	_static_box(Vector3(0, -0.15, 0), Vector3(40, 0.3, 40), Color(0.34, 0.40, 0.28))
	_static_box(Vector3(-6, 0.9, -4), Vector3(3, 1.8, 3), Color(0.50, 0.45, 0.38))
	_static_box(Vector3(7, 1.2, -6), Vector3(2.5, 2.4, 2.5), Color(0.42, 0.46, 0.52))
	_static_box(Vector3(5, 0.7, 5), Vector3(2, 1.4, 2), Color(0.55, 0.40, 0.32))
	player = preload("res://scripts/core/player_unit.gd").new()
	player.name = "Player"
	sv.add_child(player)
	player.position = Vector3(0, 0.2, 0)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 11.0
	sv.add_child(cam)
	cam.current = true
	if OS.get_environment("DEMO") == "walk":
		_demo = true
		DirAccess.make_dir_recursive_absolute("res://shots/walk")
		_run_demo()

func _run_demo() -> void:
	await get_tree().create_timer(0.4).timeout
	for pt in [Vector3(4, 0, -3), Vector3(-4, 0, 3), Vector3(1, 0, 6)]:
		player.move_to(pt)
		await get_tree().create_timer(1.5).timeout
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func _physics_process(_d: float) -> void:
	var p: Vector3 = player.global_position
	cam.position = p + Vector3(0, 14.0, 8.1)
	cam.look_at(p + Vector3(0, 0.5, 0), Vector3.UP)
	if _demo:
		_frames += 1
		if _frames % CAP_EVERY == 0 and _shots < CAP_TOTAL:
			var img := get_window().get_texture().get_image()
			img.save_png("res://shots/walk/f%03d.png" % _shots)
			_shots += 1

func _unhandled_input(ev: InputEvent) -> void:
	if _demo:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		var pt := _ground_point(ev.position)
		if pt != Vector3.INF:
			player.move_to(pt)

func _ground_point(sp: Vector2) -> Vector3:
	var o: Vector3 = cam.project_ray_origin(sp)
	var d: Vector3 = cam.project_ray_normal(sp)
	if absf(d.y) < 0.0001:
		return Vector3.INF
	var t: float = -o.y / d.y
	if t < 0.0:
		return Vector3.INF
	return o + d * t

func _static_box(pos: Vector3, size: Vector3, col: Color) -> void:
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mi.material_override = mat
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = size
	cs.shape = shp
	sb.add_child(cs)
	sb.position = pos
	sv.add_child(sb)
