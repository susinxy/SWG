extends Node
# 阶段0 技术demo: 3D场景→低分辨率画布→最近邻2x放大=像素化管线
# 内容: 方块人行走+火把逐帧抖动+昼夜过渡+正交斜俯视环绕镜头
const INTERNAL := Vector2i(640, 360)
const TOTAL := 48
var sv: SubViewport
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var torch: OmniLight3D
var player: MeshInstance3D
var frame_i := 0

func _ready() -> void:
	sv = SubViewport.new()
	sv.size = INTERNAL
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
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment = env
	sv.add_child(we)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 13.0
	sv.add_child(cam)
	sun = DirectionalLight3D.new()
	sv.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gm.albedo_texture = _checker_tex()
	ground.material_override = gm
	sv.add_child(ground)
	_box(Vector3(-4, 1.5, -3), Vector3(3, 3, 3), Color(0.55, 0.5, 0.42))
	_box(Vector3(5, 2.2, -5), Vector3(4, 4.4, 3), Color(0.42, 0.46, 0.52))
	_box(Vector3(3, 1, 4), Vector3(2, 2, 2), Color(0.6, 0.45, 0.35))
	player = _box(Vector3.ZERO, Vector3(0.9, 1.7, 0.9), Color(0.2, 0.35, 0.8))
	var dummy := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.8
	dummy.mesh = cm
	dummy.position = Vector3(2, 0.9, 1)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.8, 0.25, 0.2)
	dummy.material_override = dm
	sv.add_child(dummy)
	torch = OmniLight3D.new()
	torch.position = Vector3(-1.5, 2.3, 2.5)
	torch.light_color = Color(1.0, 0.62, 0.3)
	torch.omni_range = 9.0
	sv.add_child(torch)
	_box(Vector3(-1.5, 1.2, 2.5), Vector3(0.15, 2.4, 0.15), Color(0.3, 0.22, 0.12))
	print("DEMO_READY")

func _checker_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var c := Color(0.36, 0.42, 0.3) if ((x / 8) + (y / 8)) % 2 == 0 else Color(0.31, 0.37, 0.26)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _box(pos: Vector3, size: Vector3, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material_override = mat
	m.position = pos
	sv.add_child(m)
	return m

func _process(_d: float) -> void:
	if player == null:
		return
	var t := float(frame_i) / float(TOTAL)
	var ang := t * TAU
	cam.position = Vector3(cos(ang) * 15.0, 14.0, sin(ang) * 15.0)
	cam.look_at(Vector3(0, 1, 0), Vector3.UP)
	var day := 1.0 - smoothstep(0.3, 0.7, t)
	sun.rotation_degrees = Vector3(-20.0 - (1.0 - day) * 45.0, 35.0, 0.0)
	sun.light_energy = 0.9 * day + 0.02
	env.background_color = Color(0.55, 0.65, 0.72).lerp(Color(0.02, 0.03, 0.07), 1.0 - day)
	env.ambient_light_color = Color(0.55, 0.65, 0.72).lerp(Color(0.08, 0.1, 0.2), 1.0 - day)
	env.ambient_light_energy = 0.7 * day + 0.05
	torch.light_energy = 2.2 + sin(frame_i * 1.7) * 0.35 + (randf() - 0.5) * 0.3
	player.position = Vector3(cos(t * TAU * 2) * 2.2 - 1.0, 0.85, sin(t * TAU * 2) * 2.2)
	var img := get_window().get_texture().get_image()
	img.save_png("res://shots/f%03d.png" % frame_i)
	frame_i += 1
	if frame_i >= TOTAL:
		get_tree().quit()
