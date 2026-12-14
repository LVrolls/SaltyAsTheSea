extends Node3D
## Distant ports. Draft in metres and bake the whole skyline as a single mesh.
const CREAM := Color("#ffedc8")
const LIME := Color("#fff5db")
const TILE := Color("#d55630")
const RED := Color("#eb3723")
const INK := Color("#242838")
const WOOD := Color("#754635")
const ROCK := Color("#645663")
const GRASS := Color("#809044")
const LEAF := Color("#236058")
const LIGHT := Color("#ffbc47")

var _mesh := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()


func build(kind: String) -> void:
	_rng.seed = 4948
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "whiteport":
		_whiteport()
	else:
		_lighthouse()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var model := MeshInstance3D.new()
	model.mesh = _mesh.commit()
	model.material_override = mat
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.scale = Vector3.ONE * 1000
	add_child(model)
	_mesh = null


func _face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_mesh.set_color(color)
	_mesh.add_vertex(a)
	_mesh.add_vertex(b)
	_mesh.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_face(a, b, c, color)
	_face(c, d, a, color)


# Polygonal frustum, also used for timber beams and houses.
func _lathe(
	base: Vector3,
	height: float,
	width: float,
	top: float,
	color: Color,
	n := 12,
	depth := 1.0,
	cap := Color.TRANSPARENT
) -> void:
	var crown := base + Vector3.UP * height
	for i in n:
		var angle := (i + .5) * TAU / n
		var next := angle + TAU / n
		var a := Vector3(cos(angle), 0, sin(angle) * depth)
		var b := Vector3(cos(next), 0, sin(next) * depth)
		var shade := .19 + .20 * cos(angle + PI / n + .58)
		_quad(
			base + a * width, base + b * width, crown + b * top, crown + a * top, color.darkened(shade)
		)
		if top > 0:
			_face(crown, crown + a * top, crown + b * top, color if cap.a == 0 else cap)


func _box(p: Vector3, width: float, height: float, depth: float, color: Color) -> void:
	_lathe(p, height, width * .7071, width * .7071, color, 4, depth / width)


func _rock(x: float, z: float, h: float, radius: float, depth: float) -> void:
	var face := ROCK.lerp(Color("#a08674"), _rng.randf() * .7)
	_lathe(Vector3(x, -1, z), h + 1, radius, radius * .76, face, 7, depth, GRASS)
	_lathe(Vector3(x, h - .19, z), .31, radius * .78, radius * .68, GRASS, 7, depth)


func _tree(p: Vector3, h: float) -> void:
	_lathe(p, h * .33, h * .041, h * .035, WOOD, 5)
	var foliage := LEAF.lerp(Color("#506a28"), _rng.randf())
	_lathe(p + Vector3.UP * h * .19, h * .31, h * .081, h * .138, foliage, 7)
	_lathe(p + Vector3.UP * h * .50, h * .50, h * .138, .03, foliage, 7)


func _house(x: float, y: float, z: float, width: float, height: float) -> void:
	var body := Vector3(x, y, z)
	var tint := LIME.lerp(Color("#e9a860"), _rng.randf() * .7)
	_box(body, width, height, width * .76, tint)
	var roof := body + Vector3.UP * height
	var red := TILE.lerp(Color("#8c342a"), _rng.randf() * .6)
	_lathe(roof, width * .31, width * .79, width * .10, red, 4, .78)
	_box(roof + Vector3(width * .29, .06, 0), .19, .57, .24, tint)
	var facade := body + Vector3.BACK * width * .38
	_box(facade, width * .21, height * .46, .069, WOOD)
	for side in [-1, 1]:
		var pane := facade + Vector3(width * .268 * side, height * .55, 0)
		_box(pane, width * .17, height * .24, .08, INK)
		if _rng.randf() < .48:
			_box(pane + Vector3(0, .04, .05), width * .126, height * .17, .05, LIGHT)


func _quay(x: float, z: float, width: float) -> void:
	_box(Vector3(x, -.75, z), width, 1.35, .96, Color("#876853"))
	_box(Vector3(x, .6, z), width + .12, .17, 1.07, Color("#d0ad80"))
	for i in range(0, int(width) + 1, 2):
		_lathe(Vector3(x - width * .5 + i, -.5, z + .52), 1.6, .12, .13, WOOD, 6)


func _boat(p: Vector3, s: float) -> void:
	_lathe(p + Vector3.DOWN * .17, s * .66, 1.22 * s, 1.72 * s, WOOD, 8, .28)
	_lathe(p + Vector3.UP * s * .45, .14, 1.72 * s, 1.77 * s, LIGHT, 8, .28)
	_lathe(p, s * 4.5, .063, .044, INK, 5)
	_face(
		p + Vector3(0, .92, .06) * s, p + Vector3(-1.66, .69, 0) * s, p + Vector3(0, 4.47, 0) * s, LIME
	)
	_face(
		p + Vector3(.13, .96, .05) * s,
		p + Vector3(1.3, 1.04, 0) * s,
		p + Vector3(.13, 3.79, 0) * s,
		CREAM.darkened(.19)
	)


func _whiteport() -> void:
	_rock(-3, -2, 4.34, 9, .72)
	_rock(7, -1, 3.3, 6, .8)
	for i in 19:
		var x := -13.5 + 1.5 * i
		var height := 1.07 + sin(i * PI / 18.0) * 2.2 + _rng.randf() * .8
		_rock(x, _rng.randf_range(-.2, 1.6), height, 2.1, 1.2)
		_tree(Vector3(x, height - .2, 1.9), _rng.randf_range(1.4, 3.4))
	for i in 10:
		_house(-9.5 + i * 2.02, 3.38 + sin(i * .57) * .66, 1.02, 2.12, _rng.randf_range(1.43, 2.54))
	for i in 12:
		_house(-11 + i * 2, 1.31, 2.75, 2.03, _rng.randf_range(1.56, 2.61))
	_quay(-.9, 4.22, 24)
	for i in 7:
		_house(-9.9 + i * 2.27, .63, 4.05, 2.18, _rng.randf_range(1.28, 1.94))
	# The bell tower above the terraces.
	var b := Vector3(-3.0, 4, -1)
	_box(b, 2.23, 5.12, 2.03, CREAM)
	_box(b + Vector3.UP * 4.98, 2.56, .24, 2.37, WOOD)
	_box(b + Vector3.UP * 4.56, 2.39, .16, 2.27, CREAM)
	for floor_index in 2:
		_box(b + Vector3(0, 1.85 + 1.52 * floor_index, 1.03), .4, .96, .06, INK)
	_box(b + Vector3.UP * 5.22, 2.34, 1.79, 2.1, LIME)
	for side in [-1, 1]:
		_box(b + Vector3(.49 * side, 5.5, 1.08), .58, 1.16, .08, INK)
	_box(b + Vector3.UP * 6.99, 2.72, .21, 2.45, CREAM)
	_lathe(b + Vector3.UP * 7.2, 2.21, 1.86, .04, Color("#368887"), 4)
	_lathe(b + Vector3.UP * 9.35, .69, .08, .08, LIGHT, 5)
	# A four-sail windmill over the eastern terraces.
	var w := Vector3(8.38, 3.15, -.71)
	_lathe(w, 4.84, 1.58, 1.06, LIME)
	_lathe(w + Vector3.UP * 4.81, 1.62, 1.38, .02, TILE)
	var hub := w + Vector3(0, 4.4, 1.6)
	for i in 4:
		var ray := Vector3.RIGHT.rotated(Vector3.BACK, .64 + i * PI * .5)
		var cross := Vector3(-ray.y, ray.x, 0)
		_quad(hub, hub + ray * 3.95, hub + ray * 3.95 + cross * .17, hub + cross * .17, WOOD)
		_quad(
			hub + ray * .86,
			hub + ray * 3.82,
			hub + ray * 3.82 - cross * .74,
			hub + ray * .86 - cross * .38,
			LIME
		)
	_box(hub + Vector3(0, -.22, .11), .44, .44, .22, WOOD)
	_boat(Vector3(-8, 0, 6.34), 1.1)
	_boat(Vector3(-3.3, 0, 6.4), .73)
	_boat(Vector3(8.8, 0, 6.06), 1.36)


func _lighthouse() -> void:
	_rock(3, -1, 5.66, 7, .83)
	_rock(-6, -1, 2.25, 6, .74)
	for i in 21:
		var x := i * 1.37 - 13.7
		var h := .36 + exp(-pow((x - 3) * .17, 2)) * 4.47 + _rng.randf() * .8
		_rock(x, _rng.randf_range(1.75, 3.65), h, 1.85, 1.17)
		if i % 3 == 0:
			_tree(Vector3(x, h, 2.78), _rng.randf_range(1.35, 2.5))
	for i in 9:
		_rock(_rng.randf_range(-14, 14), _rng.randf_range(4.6, 6), _rng.randf_range(.31, 1.06), 1.19, .8)
	_quay(-8.1, 5.16, 9)
	_house(-10.3, 1.11, 3.72, 2.45, 1.76)
	_house(-7.9, 1.5, 2.55, 2.53, 2.31)
	_house(-5.31, 1.43, 2.85, 2.01, 1.82)
	_boat(Vector3(-7.14, 0, 6.82), .86)
	_house(-.9, 5.34, .25, 2.89, 2.09)
	_house(6.18, 5.2, -.2, 2.38, 1.93)
	for i in 15:
		_box(Vector3(-4.69 + i * .35, 1.3, 4.36), .4, .35 + i * .245, .62, Color("#b3926d"))
	var b := Vector3(2.8, 5.18, -.53)
	_lathe(b, .61, 2.0, 1.92, ROCK)
	for i in 4:
		var y := .58 + 1.61 * i
		var width := 1.68 - i * .15
		_lathe(b + Vector3.UP * y, 1.61, width, width - .15, LIME if i % 2 == 0 else RED, 20)
		_box(
			b + Vector3(0, y + .25, width - .06),
			.58 if i == 0 else .36,
			1.35 if i == 0 else .7,
			.15,
			INK
		)
	_lathe(b + Vector3.UP * 7, .39, 1.07, 1.76, RED)
	_lathe(b + Vector3.UP * 7.39, .22, 1.77, 1.77, INK)
	_lathe(b + Vector3.UP * 7.61, 1.47, 1.06, 1.06, LIGHT)
	_lathe(b + Vector3.UP * 7.94, .80, 1.08, 1.08, Color("#fffac1"))
	_box(b + Vector3(0, 8.02, 1.08), .72, .67, .06, Color.WHITE)
	for i in 10:
		var axis := Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10))
		_lathe(b + Vector3.UP * 7.61 + axis * 1.07, 1.48, .065, .065, INK, 4)
		_lathe(b + Vector3.UP * 7.61 + axis * 1.69, .58, .058, .058, INK, 4)
	# Circular guard rail on the keeper's gallery.
	for i in 20:
		var a := Vector3(cos(i * TAU / 20), 0, sin(i * TAU / 20)) * 1.69
		var c := Vector3(cos((i + 1) * TAU / 20), 0, sin((i + 1) * TAU / 20)) * 1.69
		var p := b + Vector3.UP * 8.14
		_quad(p + a, p + c, p + c + Vector3.UP * .08, p + a + Vector3.UP * .08, INK)
	_lathe(b + Vector3.UP * 9.05, .17, 1.39, 1.39, INK)
	_lathe(b + Vector3.UP * 9.22, .86, 1.35, .18, RED)
	_lathe(b + Vector3.UP * 10, .59, .11, .10, INK, 5)
