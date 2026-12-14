extends Node3D
## Orthographic camera. Every coordinate on the physical sheet projects
## to a known base-resolution canvas pixel, including at other window sizes.
const Ship = preload("res://game/ship.gd")
const Surface = preload("res://game/surface.gdshader")
const COS := 0.89
const VIEW := Vector2(1600, 1000)
const SHEET := Rect2(48, 112, 1096, 605)
var boat: Node3D
var viewport: SubViewport
var _grain := NoiseTexture2D.new()
var _motion: Tween


func _at(pixel: Vector2, height: float) -> Vector3:
	return Vector3(pixel.x - 800, height, (pixel.y - 500 + sqrt(1.0 - COS * COS) * height) / COS)


func build(ink: Node2D) -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW.y
	camera.far = 5000
	camera.position = Vector3(0, COS, sqrt(1.0 - COS * COS)) * 2000
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff7ec")
	env.environment.ambient_light_energy = 0.42
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-57, 46, 0)
	sun.light_energy = 0.46
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3400
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 0.4
	add_child(sun)
	var noise := FastNoiseLite.new()
	noise.seed = 114
	noise.frequency = 0.044
	noise.fractal_octaves = 5
	_grain.width = 1024
	_grain.height = 1024
	_grain.noise = noise
	_grain.seamless = true
	viewport = SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(SHEET.size)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	viewport.add_child(ink)
	_plane(Rect2(-20, -20, 1640, 1040), -8.0, false)
	_plane(SHEET, 0.0, true)
	for x in [44, 1148]:
		_roller(x, 10, 615, "dbb578")
		_roller(x, 5, 635, "623217")
		for y in [105, 724]:
			_roller(x, 12, 10, "9e5a27", y)
			_roller(x, 13, 3, "edb961", y - 3)
			_roller(x, 8, 8, "55301a", y + (-7 if y < 400 else 7))
	boat = Ship.new()
	add_child(boat)


func _plane(rect: Rect2, h: float, paper: bool) -> void:
	var plane := PlaneMesh.new()
	plane.size = rect.size / Vector2(1, COS)
	var mat := ShaderMaterial.new()
	mat.shader = Surface
	mat.set_shader_parameter("fiber", _grain)
	mat.set_shader_parameter("paper", paper)
	if paper:
		mat.set_shader_parameter("chart", viewport.get_texture())
	plane.material = mat
	var obj := MeshInstance3D.new()
	obj.mesh = plane
	obj.position = _at(rect.get_center(), h)
	add_child(obj)


func _roller(x: float, r: float, length_y: float, color: String, y := 414.5) -> void:
	var obj := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = length_y / COS
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .66
	mesh.material = mat
	obj.mesh = mesh
	obj.rotation.x = PI / 2
	obj.position = _at(Vector2(x, y), 6.0)
	add_child(obj)


func redraw() -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func face(course: Vector2) -> void:
	if course.length() > .01:
		boat.rotation.y = -course.angle()


func place(at: Vector2, animated := true) -> void:
	var goal := _at(at + SHEET.position, 0.2)
	if _motion:
		_motion.kill()
	if animated:
		_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_motion.tween_property(boat, "position", goal, 0.46)
	else:
		boat.position = goal
