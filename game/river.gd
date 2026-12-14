extends "res://game/shores.gd"
## A single continuous estuary, laid out in metres. The traveller passes the
## actual bridge and raised sluice instead of crossfading between two views.
const STATIONS := ["芦灯渔村", "柳堤", "旧水闸", "白帆港"]
const MUD := Color("75604a")
const GRASS := Color("8e9e4f")
const LEAF := Color("5b8a42")
const TRUNK := Color("613828")
const TILE := Color("b54329")
const TEAL_CLOTH := Color("208279")
const EAVE := Color("283a45")
const WALL := Color("ffdea5")
const LIGHT := Color("ffb53a")
const STONE := Color("ab9377")
const SHADE := Color("533c35")
const BOARD := Color("b76b36")

var _boats: Array[Node3D] = []
var _waterwheel: Node3D
var _clock := 0.0
var _material := ShaderMaterial.new()


func assemble() -> void:
	_material.shader = preload("res://game/estuary.gdshader")
	_rng.seed = 66282
	_mesh = SurfaceTool.new()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_banks()
	_landing()
	_bridge()
	_lock()
	_finish("Estuary")
	_waterwheel = _wheel()
	for at: Vector3 in [Vector3(-6, 0, -14.8), Vector3(5.4, 0, -17), Vector3(-4, 0, -32)]:
		_boats.append(_sampan(at))
	_mesh = null
	visible = false


func _finish(label: String) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.name = label
	_mesh.index()
	obj.mesh = _mesh.commit()
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.material_override = _material
	add_child(obj)
	return obj


func move_to(progress: float, daylight: float) -> void:
	visible = progress >= 0 and progress < 3.
	if progress < 0.:
		return
	var runup := smoothstep(1., 2., progress) - smoothstep(2., 3., progress)
	position = Vector3(0, -2850., progress * 50000. - runup * 14000.)
	_material.set_shader_parameter("clear_sky", daylight)


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	_waterwheel.rotation.z = _clock * .38
	for i in _boats.size():
		var t := _clock + 1.67 * i
		_boats[i].position.y = 95. * sin(t * 1.67)
		_boats[i].rotation.x = .04 * sin(t * 1.4)
		_boats[i].rotation.z = .027 * cos(t * 1.77)


func _bank_edge(d: float, side: float) -> Vector3:
	var width := 10. + 1.5 * sin(d * .09) + 1.6 * cos(d * .18 + side)
	width += 3.2 * (1. - smoothstep(22., 41., d))
	width += 8. * smoothstep(123., 145., d)
	return Vector3(side * width, 0, -d)


func _banks() -> void:
	for side: float in [-1., 1.]:
		var prev := PackedVector3Array()
		for i in 51:
			var d := (i - 2.) * 3.
			var edge := _bank_edge(d, side)
			var ridge := 2. + sin(d * .17 + side)
			var points := PackedVector3Array(
				[
					edge + Vector3(-side, -1., 0),
					edge + Vector3(.6 * side, 1., 0),
					edge + Vector3(3. * side, 1.45, 0),
					edge + Vector3(12. * side, ridge * 1.75, 0),
					edge + Vector3(24. * side, ridge * 2. + 1.8, 0),
					edge + Vector3(28. * side, -1., 0)
				]
			)
			if not prev.is_empty():
				for j in 5:
					var color: Color = [MUD, GRASS, LEAF, JADE, MUD][j]
					_quad(
						prev[j],
						prev[j + 1],
						points[j + 1],
						points[j],
						color.darkened(.05 * (i % 3))
					)
			else:
				prev = points
				continue
			prev = points
			if d > 0. and d < 143.:
				if i % 2 == 0:
					_reeds(edge - Vector3(side, 0, 0))
				_mound(edge + Vector3(-.26 * side, .2, 0), Vector3(.94, .71, 1.4), MUD, false, 5)
				var tree := edge + Vector3(7. * side, 1.9, 0)
				_mound(
					tree + UP,
					Vector3(3.4, _rng.randf_range(2., 5.), 3.6),
					JADE.lerp(LEAF, _rng.randf()),
					false,
					6
				)
				if i % 5 == 0 and d < 130.:
					_willow(edge + Vector3(2.25 * side, 1., 0), side, _rng.randf_range(5., 7.8))
				if 36. < d and d < 105. and i % 4 == 1:
					_willow(edge + Vector3(1.4 * side, 1., 0), side, _rng.randf_range(4., 6.))
		# Low stone breakwaters open out into the harbour.
		for i in 7:
			var at := Vector3(side * (9.8 + 1.4 * i), 0, -133. - i * 1.5)
			_mound(at, Vector3(2.1, 1.65, 2.2), SLATE, true, 7)
		var light := Vector3(10. * side, 1.3, -133.)
		_rod(light, light + UP * 3.35, .36, .25, RED if side > 0 else JADE)
		_lantern(light + UP * 3.7, .39)


func _willow(at: Vector3, side: float, h: float) -> void:
	var arm := at + Vector3(-1.3 * side, h * .62, .25)
	_rod(at - UP, arm, .39, .23, TRUNK, 6)
	for k in 4:
		var b := arm + _dir(k * 2.4) * 1.42 + UP * h * (.17 + .12 * (k % 2))
		_rod(arm, b, .19, .11, TRUNK, 5)
		var col := LEAF.lerp(Color("a2b34a"), _rng.randf_range(0., .66))
		_mound(b, Vector3(2.05, 1.52, 1.8), col, false, 6)
		# Long draping fronds break up the silhouettes along the waterline.
		for i in 7:
			var edge := b + _dir(i * .9) * 1.46
			var tip := edge + Vector3(-.31 * side, -_rng.randf_range(1.1, 3.8), .1)
			var span := Vector3(.35, 0, .19 * cos(i))
			_tri(edge - span, edge + span, tip, col.darkened(.13 * (i % 3)))


func _reeds(at: Vector3) -> void:
	for n in 16:
		var base := at + Vector3(_rng.randf_range(-.67, .67), -.43, _rng.randf_range(-1.7, 1.7))
		var tip := base + Vector3(_rng.randf_range(-.32, .14), _rng.randf_range(1., 2.), .13)
		var leaf := LEAF.lerp(Color("d2be5b"), _rng.randf())
		_tri(base - Vector3.RIGHT * .12, base + Vector3.RIGHT * .12, tip, leaf)
		if n % 5 == 0:
			_rod(tip - UP * .28, tip, .049, .05, Color("c78138"), 4)


func _landing() -> void:
	# The wharves face inward. Each landing has its own pilings and tie rails.
	for side: float in [-1., 1.]:
		for i in 4:
			var at := Vector3((8.65 + i * 1.46) * side, 1.29, -21. - i * 6.35 + side * 1.44)
			_pier(at - Vector3.BACK * 1.2, 7.8, 6.5)
			_house(
				at - Vector3.BACK * 1.59,
				5.12,
				2.74 + (i % 2) * 1.54,
				TILE if (i % 2 == 0) == (side > 0) else EAVE
			)
		var at := Vector3(7.28 * side, 1.26, -14.3 + side * 1.44)
		_pier(at, 2.64, 9.51)
		for j in 4:
			var pole := at + Vector3(side * 1., 0, -3.75 + j * 2.5)
			_rod(pole, pole + UP * 1., .07, .07, TRUNK, 5)
			if j > 0:
				_rod(pole + UP * .94, pole + UP * .94 - Vector3.BACK * 2.5, .05, .05, BOARD, 4)
		var pole := at + Vector3(-side * .95, 0, 4.1)
		_rod(pole, pole + UP * 3.3, .12, .074, TRUNK)
		_rod(pole + UP * 3., pole + Vector3(-side, 3., 0), .06, .06, BOARD)
		_lantern(pole + Vector3(-side * .78, 2.6, 0), .28)
		for j in 3:
			_block(
				at + Vector3(.12, 0., -.8 - j * .94),
				Vector3(.81, .51, .83),
				BOARD.darkened(j * .08)
			)
	_bunting(Vector3(-5.58, 5.34, -20.16), Vector3(5.58, 5.36, -17.38), 16)
	_bunting(Vector3(-7.08, 6.72, -27.7), Vector3(7.08, 6.72, -25.26), 19)
	_pier(Vector3(8.35, 1., -64.), 6.8, 5.)
	_house(Vector3(8.35, 1., -64.42), 4.7, 2.6, EAVE)


func _pier(at: Vector3, w: float, d: float) -> void:
	_block(at - UP * .25, Vector3(w, .25, d), WOOD)
	var count := ceili(d / .35)
	for i in count:
		var p := at + Vector3(0, -.05, d * ((i + .5) / count - .5))
		_block(p, Vector3(w, .07, d / count * .976), BOARD.darkened(_rng.randf() * .18))
	for s: float in [-1., 1.]:
		for t: float in [-1., 1.]:
			var p := at + Vector3((w * .5 - .2) * s, 0, (d * .5 - .2) * t)
			_rod(p - UP * 2., p + UP * .28, .15, .13, TRUNK)
			_rod(p + UP * .13, p + UP * .24, .14, .14, WALL)


func _house(at: Vector3, width: float, h: float, roof: Color) -> void:
	var r := width * .5
	_block(at, Vector3(width, h, r * 1.5), WALL)
	var front := at + Vector3.BACK * (r * .75 + .03)
	_block(front, Vector3(1.07, 2.04, .12), TRUNK)
	for col in 4:
		_block(front + Vector3(-.42 + .28 * col, .08, .08), Vector3(.22, 1.81, .035), WOOD)
	_block(front + UP * (h - .18), Vector3(width, .19, .16), TRUNK)
	for side: float in [-1., 1.]:
		_block(front + Vector3(side * (r - .13), 0, 0), Vector3(.2, h, .19), TRUNK)
		var pane := front + Vector3(side * r * .61, .8, 0)
		_block(pane, Vector3(1.12, 1.14, .14), TRUNK)
		_block(pane + Vector3(0, .11, .1), Vector3(.9, .9, .08), LIGHT)
		_block(pane + Vector3(0, .1, .16), Vector3(.089, .92, .06), SHADE)
		_block(pane + Vector3(0, .56, .16), Vector3(.92, .08, .067), SHADE)
		_block(at + Vector3(side * (r + .06), .62, 0), Vector3(.22, 1.65, 1.47), TRUNK)
		_block(at + Vector3(side * (r + .12), .74, 0), Vector3(.19, 1.28, 1.18), LIGHT)
		if h > 3.4:
			_block(front + Vector3(r * .38 * side, 2.7, 0), Vector3(.95, .87, .16), TRUNK)
			_block(front + Vector3(r * .38 * side, 2.8, .09), Vector3(.77, .67, .07), LIGHT)
			_block(front + UP * 2.34, Vector3(width, .16, .15), TRUNK)
	# Pitched roof, timber rafters and lanterns hanging under the eaves.
	var ridge := at + UP * (h + 1.35)
	for side: float in [-1., 1.]:
		var a := ridge + Vector3.BACK * (r + .28) * side
		var b := a + Vector3(r + .54, -1.62, 0)
		var c := a + Vector3(-r - .54, -1.62, 0)
		var offset := Vector3.FORWARD * (r + .28) * side
		_quad(a, a + offset, b + offset, b, roof.darkened(.13))
		_quad(a, a + offset, c + offset, c, roof)
		_rod(c, a, .12, .12, TRUNK, 5)
		_rod(b, a, .12, .12, TRUNK, 5)
		var gable := at + Vector3(0, h, r * .75 * side)
		_tri(gable - Vector3.RIGHT * r, gable + Vector3.RIGHT * r, gable + UP * 1.35, BOARD)
		_block(gable + UP * .2, Vector3(.55, .5, .16), TRUNK)
		var eave := at + Vector3((r + .54) * side, h - .27, 0)
		_rod(
			eave + Vector3.BACK * (r + .4),
			eave - Vector3.BACK * (r + .4),
			.12,
			.12,
			roof.lightened(.12)
		)
		_lantern(front + Vector3((r + .15) * side, h - .72, .56), .24)
	_rod(
		ridge - Vector3.BACK * (r + .52),
		ridge + Vector3.BACK * (r + .52),
		.14,
		.14,
		roof.lightened(.24)
	)


func _lantern(p: Vector3, r: float) -> void:
	_rod(p + UP * r * .86, p + UP * r * 2.16, r * .088, r * .088, TRUNK, 4)
	_rod(p - UP * r, p + UP * r, r, r, RED, 8)
	_rod(p - UP * r * .79, p + UP * r * .79, r * 1.05, r * 1.05, LIGHT, 8)
	_rod(p - UP * r * 1.48, p - UP * r, r * .21, r * .17, RED, 4)


func _bunting(a: Vector3, b: Vector3, n: int) -> void:
	for end: Vector3 in [a, b]:
		_rod(end, Vector3(end.x, 1.1, end.z), .067, .084, TRUNK, 5)
	var prev := a
	for i in n:
		var t := (i + 1.) / n
		var next := a.lerp(b, t) - UP * sin(t * PI) * .95
		_rod(prev, next, .021, .021, TRUNK, 3)
		var col: Color = [RED, GOLD, TEAL_CLOTH, IVORY][i % 4]
		_tri(
			prev.lerp(next, .09),
			prev.lerp(next, .86),
			prev.lerp(next, .61) + Vector3(.09, -.59, .08),
			col
		)
		prev = next


func _sampan(at: Vector3) -> MeshInstance3D:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1., 1.]:
		var upper := Vector3(-2.38, .85, 0)
		var lower := Vector3(-2.38, .21, 0)
		for j in range(1, 9):
			var f := j / 8.
			var w := sin(f * PI)
			var rim := Vector3(4.76 * f - 2.38, .85 - .32 * w, side * .79 * w)
			var bottom := Vector3(rim.x, .21 - .59 * w, side * .56 * w)
			_quad(upper, lower, bottom, rim, TRUNK)
			_quad(upper, rim, Vector3(rim.x, rim.y, 0), Vector3(upper.x, upper.y, 0), WOOD)
			_rod(upper, rim, .056, .056, BOARD)
			upper = rim
			lower = bottom
	for i in 8:
		var a := i * PI / 8.
		var b := (i + 1) * PI / 8.
		var p := Vector3(.22, .55 + .91 * sin(a), .7 * cos(a))
		var q := Vector3(.22, .55 + .91 * sin(b), .7 * cos(b))
		_quad(
			p, q, q + Vector3.RIGHT * 1.36, p + Vector3.RIGHT * 1.36, IVORY.darkened(.12 * (i % 2))
		)
	_rod(Vector3(-.55, .55, 0), Vector3(-.62, 2.16, 0), .04, .045, TRUNK, 5)
	_tri(Vector3(-.62, 2.14, 0), Vector3(-.08, 1.96, 0), Vector3(-.6, 1.77, 0), RED)
	var obj := _finish("Sampan")
	obj.position = at * 1000
	obj.rotation.y = -.41 * signf(at.x)
	return obj


func _bridge() -> void:
	# Stone voussoirs follow a full elliptical arch. The overhead roadway
	# and the lock gate both clear the boat and the moving camera.
	for i in 23:
		var a := PI * i / 23.
		var b := PI * (i + 1) / 23.
		var foot_a := Vector3(8.3 * cos(a), 6.14 * sin(a) - .38, -78.)
		var foot_b := Vector3(8.3 * cos(b), 6.14 * sin(b) - .38, -78.)
		var rim_a := Vector3(11.3 * cos(a), 2.36 + 4.67 * sin(a), -78.)
		var rim_b := Vector3(11.3 * cos(b), 2.36 + 4.67 * sin(b), -78.)
		var dz := Vector3.FORWARD * 2.5
		var tint := STONE.darkened(_rng.randf_range(.04, .21))
		_quad(foot_a, foot_b, rim_b, rim_a, tint)
		_quad(foot_a, foot_a + dz, foot_b + dz, foot_b, SHADE)
		_quad(rim_a, rim_b, rim_b + dz, rim_a + dz, STONE)
		_quad(foot_a + dz, foot_b + dz, rim_b + dz, rim_a + dz, tint)
		var side := (rim_a - foot_a).normalized()
		_quad(
			foot_a,
			foot_b,
			foot_b + side * .46 + Vector3.BACK * .05,
			foot_a + side * .46 + Vector3.BACK * .05,
			STONE
		)
		_rod(rim_a + UP * .76, rim_b + UP * .76, .097, .097, TRUNK, 5)
		if i % 2 == 0:
			_rod(rim_a, rim_a + UP * .91, .12, .12, WOOD, 5)
	for side: float in [-1., 1.]:
		_block(Vector3(side * 9.8, -.7, -79.25), Vector3(3.05, 3.33, 2.64), STONE.darkened(.14))
		_lantern(Vector3(5.12 * side, 5., -77.86), .31)


func _wheel() -> MeshInstance3D:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 14:
		var a := TAU * k / 14.
		var b := TAU * (k + 1) / 14.
		var p := Vector3(cos(a), sin(a), 0)
		var q := Vector3(cos(b), sin(b), 0)
		_rod(Vector3.ZERO, p * 1.96, .083, .071, WOOD, 5)
		for sign_z: float in [-1., 1.]:
			var z := Vector3.BACK * sign_z * .42
			_rod(p * 1.82 + z, q * 1.82 + z, .086, .086, BOARD, 5)
		_quad(p * 1.7, p * 2.17, p * 2.17 + Vector3.BACK * .74, p * 1.7 + Vector3.BACK * .74, WOOD)
	_rod(Vector3.FORWARD * 1.6, Vector3.BACK * .56, .27, .27, TRUNK)
	var model := _finish("Mill wheel")
	model.position = Vector3(6410, 1750, -60950)
	return model


func _lock() -> void:
	# The red rag on the submerged piles is the fisherman's third lesson.
	var marker := Vector3(-5.6, -.53, -103.)
	_rod(marker, marker + Vector3(.25, 4.54, 0), .21, .14, TRUNK, 8)
	for i in 5:
		var snag := marker + Vector3(-.6 + .63 * i, 0., -.6 * i)
		_rod(snag, snag + Vector3(-.16, .96 + .41 * sin(i), 0), .18, .13, SHADE, 6)
	var knot := marker + Vector3(.18, 3.91, .08)
	for j in 6:
		var start := knot + Vector3(j * .33, .16 * sin(j * .85) - j * .06, .14 * sin(j))
		var end := (
			knot
			+ Vector3((j + 1) * .33, .16 * sin((j + 1) * .85) - (j + 1) * .06, .14 * sin(j + 1))
		)
		var edge := DOWN * (.91 - j * .032)
		_quad(start, end, end + edge, start + edge, RED.lightened(.11 * (j % 2)))
	_rod(knot - UP * .18, knot + UP * .17, .26, .25, RED)
	_tri(knot, knot + DOWN * 1.54, knot + Vector3(-.55, -1.32, .06), RED)
	for s: float in [-1., 1.]:
		var foot := Vector3(s * 7.37, 0, -123.)
		_block(foot - UP * .7, Vector3(5.2, 4.12, 6.9), SLATE)
		for i in 6:
			for j in 4:
				var x := (j - 1.5) * 1.29
				_block(
					foot + Vector3(x, .56 * i, 3.48),
					Vector3(1.21, .51, .22),
					STONE.darkened(_rng.randf_range(.0, .29))
				)
		_house(foot + UP * 3.42, 4.92, 3.86, TILE)
		var post := foot + Vector3(-s * 3.12, -.83, 2.52)
		_block(post, Vector3(1., 11., .93), TRUNK)
		for i in 8:
			_block(post + UP * (1.5 + i * 1.14), Vector3(1.09, .17, 1.), EAVE)
		_block(post + UP * 10.72, Vector3(1.38, .26, 1.41), WOOD)
		_rod(post + UP * 11., post + UP * 13.24, .083, .065, TRUNK)
		_tri(post + UP * 13.24, post + Vector3(s * 2., 12.65, .06), post + UP * 12.22, RED)
		var boom := post + Vector3(0, 10.13, .67)
		_rod(boom + UP * .63, boom - Vector3(s * 1., 2.02, 0), .083, .083, EAVE)
	_block(Vector3(0, 8.96, -120.42), Vector3(10., .6, 1.), WOOD)
	for k in 5:
		_block(
			Vector3(0, 6.55 + k * .45, -120.2), Vector3(8.05, .425, .4), BOARD.darkened(k * .079)
		)
	for x: float in [-3.7, -1.32, 1.32, 3.7]:
		_block(Vector3(x, 6.46, -119.95), Vector3(.31, 2.35, .21), EAVE)
		_lantern(Vector3(x, 5.92, -119.94), .29)
