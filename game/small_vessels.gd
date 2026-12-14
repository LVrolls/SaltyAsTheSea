extends Node3D
## The fishing skiff and the coastal sloop share a chart fixture, but each has
## its own deck, structure and fittings. Bake the static parts by material.

const GRAIN = preload("res://art/walnut.png")
const DARK := Color("332926")
const WOOD := Color("f3c496")
const OAK := Color("d59262")
const PINE := Color("fff0cc")
const SEA := Color("166568")
const BLUE := Color("163b4a")
const TWINE := Color("bc8244")
const HEMP := Color("ebbf7d")
const BRASS := Color("e3ab47")
const RED := Color("c93b1d")
const IVORY := Color("ffe9bc")
const CORD := Color("704127")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var _grain := SurfaceTool.new()
var _paint := SurfaceTool.new()


func build(stage: int) -> void:
	name = "River netter" if stage == 0 else "Coast runner"
	_grain.begin(Mesh.PRIMITIVE_TRIANGLES)
	_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	_desktop(stage)
	if stage == 0:
		_skiff()
	else:
		_sloop()
	for brush in [_grain, _paint]:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .78
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if brush == _grain:
			mat.albedo_texture = GRAIN
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var geometry := MeshInstance3D.new()
		brush.generate_normals()
		brush.index()
		geometry.mesh = brush.commit()
		geometry.material_override = mat
		geometry.name = "Planking" if brush == _grain else "Rig and fittings"
		add_child(geometry)
	_grain.clear()
	_paint.clear()
	var lamp := OmniLight3D.new()
	lamp.name = "Skylight"
	lamp.position = Vector3(0, 530, -590)
	lamp.light_color = Color("ffc684")
	lamp.light_energy = 1.45 if stage == 0 else 2.45
	lamp.omni_range = 2010.
	lamp.omni_attenuation = .70
	add_child(lamp)


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, grain := false) -> void:
	var brush := _grain if grain else _paint
	var u := Vector2(a.distance_to(b) / 800., 0)
	var v := Vector2(0, a.distance_to(d) / 410.)
	brush.set_color(color)
	brush.set_uv(Vector2.ZERO)
	brush.add_vertex(a)
	brush.set_uv(u)
	brush.add_vertex(b)
	brush.set_uv(u + v)
	brush.add_vertex(c)
	brush.add_vertex(c)
	brush.set_uv(v)
	brush.add_vertex(d)
	brush.set_uv(Vector2.ZERO)
	brush.add_vertex(a)


func _beam(
	a: Vector3, b: Vector3, height: float, depth: float, color: Color, grain := true
) -> void:
	var axis := (b - a).normalized()
	var u := (Y.cross(axis) if absf(axis.z) > .9 else Z.cross(axis)).normalized()
	var v := axis.cross(u) * (depth * .5)
	u *= height * .5
	for side: float in [-1., 1.]:
		var start := a if side < 0 else b
		_face(a + u * side + v, b + u * side + v, b + u * side - v, a + u * side - v, color, grain)
		_face(a + v * side + u, b + v * side + u, b + v * side - u, a + v * side - u, color, grain)
		_face(start - u - v, start + u - v, start + u + v, start - u + v, color, grain)


func _tube(a: Vector3, b: Vector3, radius: float, color: Color, sides := 8, end := -1.) -> void:
	var axis := (b - a).normalized()
	var u := (Y.cross(axis) if absf(axis.z) > .9 else Z.cross(axis)).normalized()
	var v := axis.cross(u)
	var r := radius if end < 0. else end
	var p := u
	for i in sides:
		var angle := (i + 1) * TAU / sides
		var q := u * cos(angle) + v * sin(angle)
		_face(a + p * radius, b + p * r, b + q * r, a + q * radius, color)
		p = q


func _stud(p: Vector3, axis := Z, radius := 10.) -> void:
	_tube(p, p + axis * 4., radius, DARK, 10)
	_tube(p + axis * 4., p + axis * 9., radius * .85, BRASS, 10, 0.)


func _desktop(stage: int) -> void:
	_beam(Vector3(-955, -35, -142), Vector3(955, -35, -142), 50, 1000, DARK, false)
	for i in 8:
		var a := Vector3(-959, -15, -579 + 125 * i)
		var tone: Color = [PINE, WOOD, WOOD, PINE, WOOD, PINE, WOOD, PINE][i]
		_beam(a, a + X * 1918, 30, 122, tone if stage == 0 else OAK)
		for side: float in [-1., 1.]:
			for dz: float in [-29., 29.]:
				_stud(Vector3(side * 882., .1, a.z + dz), Y, 6.)
	for side: float in [-1., 1.]:
		var base := Vector3(side * 929., 0, -642)
		_beam(base, base + Z * 1000, 30, 27, WOOD)
		for z: float in [-563., 254.]:
			var p := Vector3(side * 875., -60, z)
			_beam(p, p - Y * 692, 85, 104, OAK)
		if stage == 1:
			_beam(base, base + Z * 1000, 13, 32, BRASS, false)
			for dx: float in [22., 29.]:
				var start := base - X * dx * side
				_beam(start, start + Z * 1000, 3, 1, HEMP, false)
	var rail := Vector3(-960, 5, -638)
	_beam(rail, rail + X * 1920, 41, 34, WOOD)
	_beam(rail - Y * 21, rail - Y * 21 + X * 1920, 8, 39, SEA if stage == 0 else BRASS, false)


func _skiff() -> void:
	# A low, narrowing stern, two raised rowing benches and a canvas sunshade.
	_beam(Vector3(-1290, -767, 0), Vector3(1290, -767, 0), 60, 3480, OAK)
	for j in 7:
		var p := Vector3(-1040, 51 - 120 * j, -1690)
		_beam(p, p + X * 2080, 116, 46, WOOD if j % 2 else PINE)
	_beam(Vector3(-1070, 112, -1690), Vector3(1070, 112, -1690), 55, 116, WOOD)
	_beam(Vector3(-1050, 68, -1667), Vector3(1050, 68, -1667), 24, 6, SEA, false)
	for side: float in [-1., 1.]:
		var p := Vector3(1010 * side, 102, -1690)
		var q := Vector3(1250 * side, 189, -180)
		for j in 7:
			var d := Y * (112 * j + 55)
			_beam(p - d, q - d, 49, 108, WOOD if j % 2 else PINE)
			_beam(q - d, q - d + Z * 1800, 49, 108, WOOD)
		_beam(p, q, 130, 78, WOOD)
		_beam(q, q + Z * 1800, 130, 78, WOOD)
		_beam(p + Y * 47, q + Y * 47, 130, 16, SEA, false)
		_beam(q + Y * 47, q + Y * 47 + Z * 1800, 130, 16, SEA, false)
		for t: float in [0., .4, .92]:
			var rib := p.lerp(q, t) - X * side * 53.
			_beam(rib - Y * 885, rib + Y * 85, 82, 82, OAK)
			_stud(rib + Z * 41)
		for z: float in [-955., 630.]:
			var post := Vector3(1114 * side, 0, z)
			_beam(post - Y * 743, post + Y * 1018, 72, 72, WOOD)
			for y: float in [250., 848., 951.]:
				_lashing(post + Y * y, 53.)
			_beam(post + Y * 995, Vector3(0, 1315, z), 62, 51, PINE)
		var pin := p - X * side * 120
		_beam(pin - Y * 654, pin + Y * 137, 83, 85, OAK)
		_lashing(pin + Y * 65, 59)
		_stud(pin - Y * 59 + Z * 44)
		_awning(side)
	# Rigged on opposite sides to leave a broad uninterrupted lookout.
	_net()
	_paddle()
	_festival_line()
	_stow_catch()


func _lashing(p: Vector3, radius: float) -> void:
	for j in 5:
		var a := p + Y * (9 * j)
		_tube(a, a + Y * 9., radius - 3., CORD, 16, radius)
		_tube(a + Y * 1., a + Y * 7., radius, HEMP if j % 2 else TWINE, 16, radius + 2.)
	_tube(p - Y * 8 + Z * radius - X * 21, p + Y * 51 + Z * radius + X * 23, 6., TWINE)


func _awning(side: float) -> void:
	# Two curved halves of a stitched canvas canopy with a scalloped edge.
	var last := Vector3(0, 1360, -996)
	for j in 36:
		var t := float(j + 1) / 36.
		var a := Vector3(side * t * 1240., 1360. - 401. * t - sin(t * PI) * 52., -996.)
		var color := Color("298684") if j % 6 < 3 else Color("156164")
		_face(last, a, a + Z * 2400., last + Z * 2400., color)
		var drop := Y * (142. + 14. * sin(t * TAU * 6.))
		var prior := Y * (142. + 14. * sin((t - 1. / 36.) * TAU * 6.))
		_face(last, a, a - drop, last - prior, color)
		for off: float in [6., 22.]:
			var p := last - prior + Y * off + Z
			var q := a - drop + Y * off + Z
			_face(p, q, q + Y * 6., p + Y * 6., HEMP)
		last = a


func _float(p: Vector3, radius: float, color: Color) -> void:
	var top := p + Y * radius * .65
	var base := p - Y * radius * .65
	_tube(base - Y * radius * .66, base, radius * .34, color, 14, radius)
	_tube(base, top, radius, color, 14)
	_tube(top, top + Y * radius * .66, radius, color, 14, radius * .34)
	_tube(p - Y * 6, p + Y * 6, radius + 1, IVORY, 14)


func _knot(u: float, v: float) -> Vector3:
	var x := lerpf(881., 1114., u) - 65. * sin(PI * u)
	var y := lerpf(830., 900., u) - 121. * sin(PI * u)
	var z := lerpf(-1690., -955., u)
	return Vector3(x - 12 * v, lerpf(y, 188. + u * 61., v), z + 74. * sin(v * PI))


func _net() -> void:
	# A slack diamond mesh between the stern pole and the starboard hoop.
	var foot := Vector3(881, 154, -1690)
	_beam(foot, foot + Y * 739, 43, 43, PINE)
	_lashing(foot + Y * 647, 31.)
	for j in 12:
		var u := j / 12.
		var v := (j + 1) / 12.
		for i in 7:
			var h := i / 7.
			var l := (i + 1) / 7.
			var mid := _knot((u + v) * .5, (h + l) * .5)
			for point in [_knot(u, h), _knot(u, l), _knot(v, h), _knot(v, l)]:
				_tube(mid, point, 2.8, CORD, 4)
		for edge: float in [0., 1.]:
			_tube(_knot(u, edge), _knot(v, edge), 6., HEMP)
		if j % 2 == 1:
			_float(_knot(u, 0.), 34., RED if j % 4 == 1 else TWINE)


func _paddle() -> void:
	var a := Vector3(-948, 127, -1610)
	var b := Vector3(-1265, 688, -445)
	var axis := (b - a).normalized()
	_beam(a, b, 38, 37, PINE)
	_beam(a + axis * 456, b, 156, 27, WOOD)
	for d: float in [15., 52., 138.]:
		var point := b - axis * d
		_beam(point - axis * 12, point, 158, 30, SEA if d != 52 else RED, false)
	for n in 9:
		var point := a + axis * (135 + n * 11)
		_tube(point, point + axis * 10., 29., HEMP)
	_tube(Vector3(-1114, 963, -955), a + axis * 171, 8, TWINE)


func _festival_line() -> void:
	var a := Vector3(-1114, 917, -955)
	var b := Vector3(-359, 1114, -996)
	_tube(b, Vector3(-359, 1207, -996), 7., TWINE)
	_tube(b, Vector3(882, 845, -1690), 5., CORD)
	var last := a
	for i in 28:
		var t := (i + 1) / 28.
		var p := a.lerp(b, t) - Y * 159. * sin(t * PI)
		_tube(last, p, 6., TWINE)
		if i % 5 == 4 and i < 24:
			var q := a.lerp(b, t - .135) - Y * 159. * sin((t - .135) * PI)
			var tip := (q + p) * .5 - Y * 163 + X * 72 - Z * 43
			var cloth: Color = [RED, BRASS, SEA, RED][i / 5]
			var crease := (q + p) * .5 - Z * 6
			_face(q, crease, tip, tip - X * 2, cloth)
			_face(crease, p, tip + X * 2, tip, cloth.darkened(.23))
		last = p


func _stow_catch() -> void:
	# The wicker creel, cork line and bundled spare cord sit on a thwart.
	_beam(Vector3(-1075, -229, -1354), Vector3(1075, -229, -1354), 42, 427, WOOD)
	_beam(Vector3(-1075, -232, -1142), Vector3(1075, -232, -1142), 55, 21, SEA, false)
	var p := Vector3(-521, 62, -1354)
	_tube(p - Y * 270, p, 153., CORD, 24, 199.)
	for i in 18:
		var y := i * 15.
		var at := p - Y * y
		var r := 205. - y * .17
		_tube(at - Y * 11., at, r, HEMP if i % 2 == 0 else TWINE, 24, r + 1.)
		_tube(at + Y, at - Y * 22, r, CORD, 24, r - 3.)
	for i in 24:
		var d := X.rotated(Y, i * TAU / 24.)
		_tube(p + d * 203., p - Y * 269. + d * 159., 7., TWINE, 5)
		for h: float in [0., 19.]:
			var a := p + d * 204. - Y * h
			var b := p + d.rotated(Y, TAU / 24.) * 204. - Y * h
			_tube(a, b, 11., HEMP)
	var last := p + X * 192.
	for j in 18:
		var turn := (j + 1) * PI / 18.
		var q := p + X * 192. * cos(turn) + Vector3(31, 126, 53) * sin(turn)
		_tube(last, q, 10., TWINE)
		last = q
	_tube(p - Y * 31., p - Y * 28., 196., DARK, 24, 0.)
	_float(p - X * 84., 46., RED)
	_float(p + X * 31., 48., SEA)
	_float(p + X * 117. - Z * 32., 39., TWINE)
	var spool := Vector3(546, -189, -1341)
	for j in 8:
		var rad := 155. + j * 3.
		var at := spool + Y * (20 * j)
		var start := at + X * rad
		for i in 24:
			var t := (i + 1.) * TAU / 24.
			var end := at + X.rotated(Y, t) * rad + Y * sin(t * 3.) * 12.
			_tube(start, end, 12., HEMP if j % 2 else TWINE, 6)
			start = end
		if j % 2 == 0:
			var d := X.rotated(Y, j * TAU / 8)
			var a := spool + d * 156. - Y * 10.
			var b := spool + d * 187. + Y * 156.
			_tube(a, b, 16., CORD)
			_tube(b, b - d * 50., 16., CORD)
	_float(spool + Y * 128. + X * 42., 78., RED)
	_float(spool + Y * 147. - X * 88., 60., HEMP)


func _sloop() -> void:
	# Compact wheelhouse with a large centre light flanked by bronze portholes.
	var sill := Vector3(-1580, 38, -1320)
	_beam(Vector3(-1670, -768, 0), Vector3(1670, -768, 0), 80, 3350, OAK)
	for j in 6:
		var a := sill - Y * (107 + 128 * j)
		_beam(a, a + X * 3160, 125, 94, PINE if j % 2 else WOOD)
	_beam(sill, sill + X * 3160, 140, 102, SEA, false)
	_beam(sill + Y * 56, sill + Y * 56 + X * 3160, 55, 177, WOOD)
	_beam(sill + Y * 26, sill + Y * 26 + X * 3160, 8, 173, BRASS, false)
	_beam(sill - Y * 22, sill - Y * 22 + X * 3160, 33, 121, BLUE, false)
	_beam(Vector3(-1550, 1090, -1310), Vector3(1550, 1090, -1310), 356, 167, OAK)
	_beam(Vector3(-1550, 945, -1218), Vector3(1550, 945, -1218), 27, 54, BLUE, false)
	_beam(Vector3(-1550, 961, -1196), Vector3(1550, 961, -1196), 8, 22, BRASS, false)
	_beam(Vector3(-1600, 1310, 0), Vector3(1600, 1310, 0), 145, 3300, WOOD)
	for side: float in [-1., 1.]:
		_porthole(Vector3(side * 1110, 516, -1320))
		var frame := Vector3(side * 712, 0, -1290)
		_beam(frame - Y * 725, frame + Y * 1057, 93, 156, PINE)
		_beam(frame - Y * 725 + Z * 83, frame + Y * 1057 + Z * 83, 48, 17, WOOD)
		for y: float in [125., 840.]:
			var base := frame + Y * y
			_beam(base - Y * 36, base + Y * 36, 127, 195, BLUE, false)
			_stud(base + Z * 98, Z, 15)
			for j: float in [-1., 1.]:
				_beam(base + Y * j * 37, base + Y * j * 46, 135, 198, BRASS, false)
		var edge := frame + Y * 120
		_beam(edge - X * 134 * side, edge + Y * 134, 48, 91, WOOD)
		_beam(frame + Y * 720, frame + Y * 927 - X * 208 * side, 47, 91, WOOD)
		_beam(frame + Y * 761, frame + Y * 939 - X * 179 * side, 28, 48, BLUE, false)
		for j in 16:
			var start := Vector3(1570 * side, -684 + j * 126, -1430)
			_beam(start, start + Z * 3030, 102, 123, OAK if j % 2 else WOOD)
		for depth: float in [-1310., -531., 336., 1110.]:
			var start := Vector3(1505 * side, -769, depth)
			var top := start + Y * 1960
			_beam(start, top, 169, 136, WOOD)
			_beam(top - Y * 320, top - X * side * 316, 90, 106, PINE)
			_beam(top, top - X * side * 1505, 137, 148, PINE)
		_locker(side)
	# Reefed canvas with two leather loops over the centre window.
	var roll := Vector3(-632, 923, -1193)
	_tube(roll, roll + X * 1264, 54, IVORY, 24)
	for x: float in [118., 146., 1120., 1148.]:
		_tube(roll + X * x, roll + X * (x + 23), 59., CORD, 20)
		_stud(roll + X * (x + 11) + Z * 58, Z, 8.)
	for j in 4:
		var pt := roll - Y * (j * 9) + Z * (54. - j * j * .72)
		_tube(pt, pt + X * 1264, 1.6, TWINE)
	_rope_coil(Vector3(718, 510, -1124))


func _porthole(p: Vector3) -> void:
	var last := X
	for i in 64:
		var angle := TAU * (i + 1.) / 64.
		var dir := X * cos(angle) + Y * sin(angle)
		var a := p + last * (402. / maxf(absf(last.x), absf(last.y)))
		var b := p + dir * (402. / maxf(absf(dir.x), absf(dir.y)))
		_face(a, b, p + dir * 294, p + last * 294, SEA)
		for j in 6:
			var rs := [257., 257., 268., 310., 321., 335., 338.]
			var zs := [-46., 55., 63., 63., 53., 41., 0.]
			var col: Color = [CORD, BRASS, BLUE, BRASS, TWINE, CORD][j]
			var near: Vector3 = p + Z * zs[j]
			var far: Vector3 = p + Z * zs[j + 1]
			_face(
				near + last * rs[j],
				near + dir * rs[j],
				far + dir * rs[j + 1],
				far + last * rs[j + 1],
				col
			)
		if i % 4 == 0:
			_stud(p + dir * 289. + Z * 63, Z, 13.)
		last = dir
	_beam(p - X * 265, p + X * 265, 18, 43, WOOD)
	_beam(p - Y * 265, p + Y * 265, 18, 43, WOOD)


func _locker(side: float) -> void:
	var base := Vector3(1460. * side, -206., -1193.)
	var span := Z * 638.
	_beam(base, base + span, 376, 597, OAK)
	for j in 3:
		var ledge := base - X * side * 196. + Y * (192 * j - 190)
		_beam(ledge, ledge + span, 24, 175, WOOD)
		_stud(ledge + span, Z, 18.)
	_beam(base + Y * 319, base + Y * 319 + span, 378, 51, PINE)
	_beam(
		base + Y * 357 - X * side * 182, base + Y * 357 - X * side * 182 + span, 33, 53, SEA, false
	)
	for t: float in [0., 1.]:
		var upright := base + t * span - X * side * 164.
		_beam(upright + Y * 294, upright + Y * 736, 50, 52, PINE)
		for y: float in [449., 694.]:
			_stud(upright + Y * y - X * side * 25, -X * side)
	for y: float in [449., 694.]:
		var brace := base + Y * y - X * side * 164
		_beam(brace, brace + span, 27, 28, CORD, false)
		_beam(brace + Y * 13., brace + span + Y * 13., 30, 4, BRASS, false)
	for j in 5:
		var a := base + Y * 347. + Z * (64 + 123 * j)
		var b := (
			a + Y * (452 + (131 * j + (85 if side < 0. else 0)) % 219) - X * side * (73 + j * 10)
		)
		var direction := (b - a).normalized()
		_tube(a, b, 49., IVORY if j % 2 else HEMP, 14)
		for dx: float in [18., 145.]:
			_tube(b - direction * dx, b - direction * (dx + 19), 51., BLUE, 14)
		_tube(b - direction * 4, b, 49., TWINE, 14, 39.)
		_tube(b, b - direction * 79, 39., CORD, 14)


func _rope_coil(p: Vector3) -> void:
	var hook := p + Y * 156
	_tube(hook - Z * 105, hook + Z * 103, 15., BRASS)
	_tube(hook + Z * 97, hook + Z * 97 + Y * 52, 15., BRASS)
	for j in 5:
		var last := p + X * (57 + 5 * j) + Z * j * 9
		for n in 30:
			var t := TAU * (n + 1) / 30.
			var width := (57 + 5 * j) * (1 - .25 * sin(t))
			var q := p + Vector3(cos(t) * width, 171. * sin(t), j * 9 - sin(2 * t) * 13)
			_tube(last, q, 8.5, TWINE if j % 2 else HEMP)
			last = q
	for k in 3:
		var edge := p + Y * (92 + 11 * k) + Z * 62
		_tube(edge - X * 70, edge + X * 70, 6., HEMP)
