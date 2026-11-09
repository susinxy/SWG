extends Node
# 相机倾角对比渲染: 同一场景在多个"离正顶角度"下各出一张图
const INTERNAL := Vector2i(640, 360)
var sv; var cam; var sun; var env
var shots := [[0,"orth"],[20,"orth"],[30,"orth"],[45,"orth"],[60,"orth"],[30,"persp"]]
var fi := 0
var warm := 0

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
	env.background_color = Color(0.55, 0.65, 0.72)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.7
	we.environment = env
	sv.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	sv.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gm.albedo_texture = _checker()
	ground.material_override = gm
	sv.add_child(ground)
	_box(Vector3(-4, 1.5, -3), Vector3(3, 3, 3), Color(0.55, 0.5, 0.42))
	_box(Vector3(5, 2.2, -5), Vector3(4, 4.4, 3), Color(0.42, 0.46, 0.52))
	_box(Vector3(2, 0.85, 3), Vector3(1.7, 1.7, 1.7), Color(0.5, 0.35, 0.3))
	_box(Vector3(0, 0.85, 0), Vector3(0.9, 1.7, 0.9), Color(0.2, 0.35, 0.8))
	var c := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.4
	cm.height = 1.8
	c.mesh = cm
	c.position = Vector3(1.8, 0.9, 1.2)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.8, 0.25, 0.2)
	c.material_override = dm
	sv.add_child(c)
	# 高杆: 视差/透视的标尺(正交下永远笔直, 透视下向灭点收敛)
	var p := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.12
	cy.bottom_radius = 0.15
	cy.height = 5.0
	p.mesh = cy
	p.position = Vector3(-1.5, 2.5, 2.5)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.35, 0.25, 0.15)
	p.material_override = bm
	sv.add_child(p)
	cam = Camera3D.new()
	sv.add_child(cam)

func _checker() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var col := Color(0.36, 0.42, 0.3) if ((x / 8) + (y / 8)) % 2 == 0 else Color(0.31, 0.37, 0.26)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func _box(pos: Vector3, size: Vector3, col: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	m.material_override = mt
	m.position = pos
	sv.add_child(m)

func _process(_d: float) -> void:
	if fi >= shots.size():
		get_tree().quit()
		return
	var tilt : float = float(shots[fi][0])
	var kind : String = shots[fi][1]
	var r := 17.0
	cam.position = Vector3(0.0, r * cos(deg_to_rad(tilt)), max(r * sin(deg_to_rad(tilt)), 0.001))
	cam.look_at(Vector3(0, 1, 0), Vector3.UP)
	if kind == "persp":
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 40.0
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 13.0
	warm += 1
	if warm < 8:
		return
	var img := get_window().get_texture().get_image()
	img.save_png("res://shots/cam_%s_t%02d.png" % [kind, int(tilt)])
	fi += 1
	warm = 0
