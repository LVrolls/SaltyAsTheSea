extends Node3D
## Distant coastal landmarks. The authoring coordinates are metres from the waterline.
## Bake to millimetres and a single mesh per island to keep the cabin view inexpensive.

const WOOD := Color("864327")
const DARK := Color("422727")
const IVORY := Color("fff3c7")
const RED := Color("ec4531")
const GREEN := Color("4c803f")
const JADE := Color("176248")
const SLATE := Color("47576b")
const BONE := Color("f2e2c0")
const RUST := Color("b85e32")
const GOLD := Color("ffbd3d")
const DOWN := Vector3.DOWN
const UP := Vector3.UP

var _mesh: SurfaceTool
var _rng := RandomNumberGenerator.new()


func build(kind: String) -> void:
	_rng.seed = kind.hash()
	_mesh = SurfaceTool.new()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"shell":
			_shell()
		"bell":
			_bell()
		"amber":
			_amber()
		"cape":
			_cape()
		"mangrove":
			_mangrove()
		_:
			return
	var mat := StandardMaterial3D.new()
	mat.vertex_color_is_srgb = true
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .93
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.index()
	var obj := MeshInstance3D.new()
	obj.mesh = _mesh.commit()
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	_mesh = null


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_mesh.set_color(color)
	_mesh.set_normal((c - a).cross(b - a).normalized())
	_mesh.add_vertex(a * 1000)
	_mesh.add_vertex(b * 1000)
	_mesh.add_vertex(c * 1000)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(a, c, d, color)


func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _rod(a: Vector3, b: Vector3, r: float, s: float, color: Color, sides := 7) -> void:
	var axis := (b - a).normalized()
	var seed_dir := UP if absf(axis.y) < .95 else Vector3.RIGHT
	var u := axis.cross(seed_dir).normalized()
	var v := u.cross(axis)
	for i in sides:
		var p := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		var q := u * cos(TAU * (i + 1) / sides) + v * sin(TAU * (i + 1) / sides)
		_quad(a + p * r, a + q * r, b + q * s, b + p * s, color)
		_tri(b, b + p * s, b + q * s, color)


# Distorted radial contours for boulders, foliage and eroded strata.
func _mound(p: Vector3, r: Vector3, color: Color, steep := false, n := 9) -> void:
	var previous := PackedVector3Array()
	var contours := [[-.96, .32], [-.28, 1.0], [.47, .86], [.9, .43]]
	if steep:
		contours = [[-1.0, 1.03], [.62, .96], [.95, .83]]
	var phase := _rng.randf()
	for row: Array in contours:
		var ring := PackedVector3Array()
		for i in n:
			var edge: Vector3 = _dir(TAU * i / n + phase) * row[1] * _rng.randf_range(.86, 1.13)
			edge.y = row[0] + _rng.randf_range(-.06, .06)
			ring.append(p + edge * r)
		for i in n:
			var j := (i + 1) % n
			var tint := color.darkened(_rng.randf_range(0, .14))
			if previous.is_empty():
				_tri(p - r.y * UP, ring[j], ring[i], color.darkened(.2))
			else:
				_tri(previous[i], previous[j], ring[j], tint)
				_tri(previous[i], ring[j], ring[i], tint.lightened(.035))
		previous = ring
	for i in n:
		_tri(p + UP * r.y, previous[i], previous[(i + 1) % n], color.lightened(.07))


func _block(p: Vector3, size: Vector3, color: Color) -> void:
	var h := UP * size.y
	var a := p - Vector3(size.x * .5, 0, size.z * .5)
	var b := a + Vector3.RIGHT * size.x
	var c := b + Vector3.BACK * size.z
	var d := a + Vector3.BACK * size.z
	_quad(a, b, b + h, a + h, color)
	_quad(b, c, c + h, b + h, color)
	_quad(c, d, d + h, c + h, color)
	_quad(d, a, a + h, d + h, color)
	_quad(a + h, b + h, c + h, d + h, color)
	_quad(a, d, c, b, color.darkened(.2))


func _palm(p: Vector3, height: float, lean: float) -> void:
	var crown := p
	for i in 8:
		var t := (i + 1) / 8.0
		var next := p + Vector3(lean * (2 * t - t * t), t * height, .5 * t)
		_rod(crown, next, .28 - .11 * t, .255 - .12 * t, WOOD.lightened(.08 * (i % 3)))
		crown = next
	for k in 12:
		var side := _dir(k * 2.4)
		var across := side.cross(UP)
		var rise := 1.55 if k % 2 else .85
		var span := height * _rng.randf_range(.38, .61)
		var leaf := GREEN.lerp(Color("a3ca3e"), _rng.randf_range(0, .7)) if k % 2 else JADE
		var prev := crown
		var width := 0.05
		for i in 6:
			var t := (i + 1) / 6.0
			var next := crown + side * span * t + UP * (rise * 4 * t * (1 - t) - 1.65 * t * t)
			var w := .04 + .64 * sin(t * PI)
			for sign_side: float in [-1., 1.]:
				var a := prev + (across * sign_side - UP * .5) * width
				var b := next + (across * sign_side - UP * .5) * w
				_quad(prev, a, b, next, leaf)
				_tri(a, b, b + side * .44 + DOWN * .26, leaf)
			prev = next
			width = w
	for i in 4:
		_mound(crown + _dir(i * 1.6) * .28 - UP * .24, Vector3(.24, .31, .24), Color("996228"), false, 5)


func _skiff(p: Vector3) -> void:
	_mound(p, Vector3(3.05, .87, 1.02), Color("642a1c"), false, 14)
	_rod(p + Vector3(-2.65, .55, 0), p + Vector3(2.58, .55, 0), .16, .16, RED)
	_rod(p, p + UP * 5.8, .12, .065, WOOD)
	_tri(p + UP * 5.4, p + Vector3(2.74, 1.42, 0), p + UP * 1.08, IVORY)
	_tri(p + UP * 4.7, p + Vector3(-2.25, 1.28, 0), p + UP * 1.12, Color("ff8d36"))
	_tri(p + UP * 5.8, p + Vector3(-1.35, 5.55, 0), p + UP * 5.12, RED)


func _shell() -> void:
	_mound(Vector3(-3, .08, 0), Vector3(12.9, 2.04, 6.1), Color("ffdb88"), false, 18)
	_mound(Vector3(-5, 1, -2), Vector3(9.7, 2.23, 4.4), GREEN)
	for i in 23:
		var x := _rng.randf_range(-12, 3)
		var p := Vector3(x, 1.52, _rng.randf_range(-3, 2))
		_mound(p, Vector3(1.8, _rng.randf_range(.7, 2.1), 1.5), GREEN.lerp(JADE, _rng.randf()))
	_palm(Vector3(-5, 2.3, -1), 7.9, -2.4)
	_palm(Vector3(-4, 2, -2), 6.8, 2.4)
	_palm(Vector3(-10, 1.56, 1.2), 5.1, -2.25)
	_palm(Vector3(.8, 1.76, 1.6), 5.2, 2.48)
	for i in 6:
		_mound(
			Vector3(-12 + i * 2.3, 1.2 + sin(i * 2.6) * .4, 3.1), Vector3(.95, .8, .84), Color("b3aa90")
		)
	for i in 10:
		_mound(Vector3(-10 + i * .93, 1.98, 1.61), Vector3(.84, .92, 1.14), Color("7da53a"), false, 6)
	_skiff(Vector3(11.56, 0, 3.6))


func _bell() -> void:
	# A broken belfry on the surviving pier of a tidal arch.
	var stone := Color("8a8282")
	for side: float in [-1., 1.]:
		var r := 4.95 if side < 0 else 3.5
		_mound(Vector3(side * 7 - 1, 1, 0), Vector3(r, 3.7, 4.65), SLATE, true)
		_mound(Vector3(side * 7 - 1, 3.7, 0), Vector3(r * .84, 2.04, 3.95), stone, true)
		for i in 9:
			var pos := Vector3(side * (7 + _rng.randf_range(.3, 5.6)), .35, _rng.randf_range(-2, 3))
			_mound(pos, Vector3(2.1, _rng.randf_range(1.3, 3.5), 2.2), SLATE)
	for i in 10:
		var a := .21 + 2.72 * i / 9.0
		var center := Vector3(-.37 + 6.14 * cos(a), 2.2 + 4.15 * sin(a), .1)
		_mound(center, Vector3(2.4, 1.6, 2.55), SLATE.lerp(stone, .41))
		_mound(center + UP * 1.12, Vector3(1.75, .58, 2.1), Color("718245"))
	var base := Vector3(-8, 5.53, 0)
	var limestone := Color("d7bb91")
	_block(base, Vector3(4.66, 2.11, 4.45), limestone)
	_block(base + UP * 2, Vector3(5, .45, 4.85), WOOD)
	for i: float in [-1., 1.]:
		for j: float in [-1., 1.]:
			var pillar := base + Vector3(i * 1.84, 2.4, j * 1.6)
			_block(pillar, Vector3(.71, 3.38, .74), limestone)
	_block(base + UP * 5.63, Vector3(5, .58, 4.65), limestone)
	for i in 3:
		_block(base + Vector3(-1.75 + 1.55 * i, 6.21, -1), Vector3(1.1, .48 + i * .25, 2.4), stone)
	_rod(base + UP * 3.46, base + UP * 5.66, 1.07, .46, Color("ce8940"), 12)
	_rod(base + UP * 3.28, base + UP * 3.56, 1.31, 1.12, GOLD, 12)
	_mound(base + UP * 3, Vector3.ONE * .34, DARK)
	for i in 7:
		var stone_pos := base + Vector3(-1.88 + (i % 4) * .86, .2 + floor(i / 4.0) * .92, 2.224)
		_block(stone_pos, Vector3(.78, .48, .09), Color("b89572"))
	for i in 5:
		var start := base + Vector3(-2 + i * .17, 5.91, 2.5)
		_rod(start, start + DOWN * _rng.randf_range(.5, 3), .14, .05, JADE, 4)


func _amber() -> void:
	_mound(Vector3(0, 0, -.5), Vector3(15.6, 2.1, 5.5), RUST, false, 16)
	for row: Array in [
		[0, -1.5, 5.6, 5.2],
		[6, -1, 8.3, 4.92],
		[-7, 0, 3.79, 4.4],
		[11, 1.6, 3.45, 3.08],
		[-11, 1.4, 1.98, 3.6]
	]:
		var p := Vector3(row[0], 0, row[1])
		var h: float = row[2]
		var radius: float = row[3]
		var size := Vector3(radius, .44 * h, radius * .75)
		_mound(p + UP * (.31 * h), size, Color("a94628"), true)
		_mound(p + UP * (.65 * h), size * Vector3(.98, .29, 1), Color("ffac51"), true)
		_mound(p + UP * (.8 * h), size * Vector3(.93, .44, .94), RUST, true)
		_mound(p + UP * (.97 * h), size * Vector3(.81, .09, .87), Color("df8f3d"), true)
		for i in 8:
			var foot := p + _dir(i * 2.41) * (radius * .56) + UP * (.91 * h)
			var height := _rng.randf_range(1.95, 4.3)
			_rod(foot, foot + UP * height, .14, .08, DARK, 5)
			var leaf := GOLD.lerp(Color("e87520"), _rng.randf_range(0, .87))
			_mound(foot + UP * (height * .79), Vector3(1.04, height * .41, 1), leaf, false, 7)
	for i in 9:
		_mound(Vector3(-8 + i * 2, .1, 4), Vector3(1.7, _rng.randf_range(1, 2.6), 1.85), RUST, true)


func _cape() -> void:
	# A cetacean skeleton emerging from blue shale. The ribs are tapered arcs.
	var shale := Color("2d4259")
	_mound(Vector3(0, 0, 0), Vector3(15.6, 2.1, 6), SLATE)
	for i in 11:
		var height := 1.2 + 3.8 * sin(i * .32)
		var base := Vector3(-11 + i * 2.16, 0, -1.4)
		_mound(base + UP * (height * .28), Vector3(3.16, height * .76, 3.9), shale, true)
		_mound(base + UP * height, Vector3(2.39, .58, 3.2), SLATE)
		_mound(base + Vector3(-.26, .56, 2.81), Vector3(1.82, height * .53, 2.8), SLATE, true)
	for i in 8:
		var t := i / 7.0
		var foot := Vector3(-7.2 + t * 14.3, 3.2 + sin(t * PI) * 2.34, 0)
		var len_rib := 3.6 + 3.5 * sin(t * PI)
		_mound(foot, Vector3(1.32, .91, 1.1), BONE, false, 6)
		for side: float in [-1., 1.]:
			var prev := foot
			for j in 9:
				var u := (j + 1) / 9.0
				var end := (
					foot
					+ Vector3(
						1.48 * u + 1.3 * side * sin(u * PI),
						u * len_rib,
						side * (.38 + 3.21 * sin(u * 2.95))
					)
				)
				var radius := .45 - .33 * u
				_rod(prev, end, radius + .047, radius, BONE if side > 0 else Color("bb9c76"))
				prev = end
	var skull := Vector3(-8.76, 3.91, .43)
	_mound(skull, Vector3(2.31, 2.14, 2.6), BONE)
	_rod(skull, Vector3(-14.24, 1.9, .62), 1.71, .4, IVORY)
	_rod(skull, Vector3(-13.93, .73, .62), .91, .22, BONE)
	_mound(skull + Vector3(-.52, .28, 2.19), Vector3(.77, .66, .45), DARK)
	for i in 5:
		var p := Vector3(-10.6 - .69 * i, 2.82 - .26 * i, .98)
		_rod(p, p + DOWN * 1.16, .17, .02, IVORY, 5)


func _mangrove() -> void:
	for i in 9:
		var x := -11.7 + i * 3.0
		var p := Vector3(x, 0, -2.7 if i > 3 else .45)
		var h := 7.1 + _rng.randf_range(-1.4, 2.4)
		for j in 7:
			var direction := _dir(j * 2.42)
			var start := p + direction * _rng.randf_range(1.62, 2.93) - UP
			var knee := p + direction * 1.76 + UP * _rng.randf_range(1.3, 3.22)
			_rod(start, knee, .19, .31, RUST, 5)
			_rod(knee, p + UP * .52 * h, .3, .43, WOOD, 5)
		_rod(p + UP * 2, p + UP * h, .61, .26, WOOD)
		for k in 5:
			var canopy := p + _dir(k * 2.6) * 1.62 + UP * (h - _rng.randf_range(0, 2))
			_rod(p + UP * .57 * h, canopy, .31, .19, WOOD)
			var tint := JADE.lerp(Color("64ab54"), _rng.randf_range(.05, .94))
			_mound(canopy, Vector3(2.5, 1.69, 2.44), tint, false, 7)
			if k % 2 == 0:
				var vine := canopy + Vector3(0, 0, 1.41)
				_rod(vine, vine + DOWN * _rng.randf_range(1.2, 3.5), .12, .04, JADE)
	for x: float in [1.5, 8.8]:
		var deck := Vector3(x, 2.6 if x < 5 else 3.32, 3.4)
		for offset: float in [-2.47, 0., 2.47]:
			for z: float in [-1.65, 1.65]:
				var post := deck + Vector3(offset, 0, z)
				_rod(post + DOWN * 4, post + UP * .16, .18, .15, WOOD)
			var brace := deck + Vector3(offset, 0, 1.65)
			_rod(brace, brace + Vector3(-2.16, -3, 0), .1, .1, WOOD)
		_block(deck, Vector3(7.45, .39, 4.4), WOOD)
		_block(deck + UP * .38, Vector3(5.28, 2.68, 3.42), Color("cb8949"))
		for offset: float in [-1.57, 1.57]:
			_block(deck + Vector3(offset, 1.31, 1.75), Vector3(1.24, 1.18, .12), DARK)
			_block(deck + Vector3(offset, 1.46, 1.82), Vector3(.93, .89, .08), GOLD)
		_block(deck + Vector3(0, .38, 1.75), Vector3(1.15, 2.03, .2), DARK)
		for offset: float in [-2.5, 2.5]:
			_block(deck + Vector3(offset, .35, 1.77), Vector3(.24, 2.72, .19), WOOD)
		_block(deck + Vector3(0, 2.87, 1.79), Vector3(5.23, .24, .22), WOOD)
		_block(deck + Vector3(0, 3.44, 1.78), Vector3(.69, .56, .12), DARK)
		var ridge := deck + UP * 5.27
		for side: float in [-1., 1.]:
			var a := deck + Vector3(3.3 * side, 2.82, 2.3)
			var b := ridge + Vector3.BACK * 2.3
			_quad(a, b, b + Vector3.FORWARD * 4.6, a + Vector3.FORWARD * 4.6, Color("bf3120"))
			_rod(a, b, .16, .16, RED, 5)
		_tri(
			deck + Vector3(-2.64, 3.04, 1.74),
			deck + Vector3(2.64, 3.04, 1.74),
			ridge + Vector3.BACK * 1.74,
			Color("975128")
		)
	for x: float in [7.5, 8.46]:
		_rod(Vector3(x, 3.66, 5.67), Vector3(x, -.54, 6.75), .08, .08, WOOD)
	for i in 8:
		_block(Vector3(8, 3.52 - .44 * i, 5.72 + .126 * i), Vector3(1.16, .1, .16), WOOD)
