extends Node3D
## Hand-painted landmarks for the river pilot's teaching chart, in millimetres.
## The only difference between the two instances is the model baked on entry.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const INK := Color("172834")
const CREAM := Color("fff5cd")
const CORAL := Color("ff4022")
const TILE := Color("bf2715")
const SHADOW := Color("673225")
const BRASS := Color("b3742b")
const GOLD := Color("ffd47a")
const SEA := Color("116373")
const FOAM := Color("93e0c5")
const PINE := Color("095742")
const LEAF := Color("2f9762")
const TURF := Color("849b44")
const STONE := Color("9a7262")
const LIGHT := Color("ffb324")

var _harbor := false
var _s := SurfaceTool.new()


func set_harbor() -> void:
	_harbor = true


func _ready() -> void:
	_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _harbor:
		_harbor_model()
	else:
		_village()
	_s.generate_normals()
	_s.index()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_is_srgb = true
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = .51
	var m := MeshInstance3D.new()
	m.name = "Harbor beacon" if _harbor else "Village houses"
	m.mesh = _s.commit()
	m.material_override = paint
	add_child(m)
	_s = null


func _tri(a: Vector3, b: Vector3, c: Vector3, paint: Color) -> void:
	_s.set_color(paint)
	_s.add_vertex(a)
	_s.add_vertex(b)
	_s.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	_tri(a, b, c, paint)
	_tri(a, c, d, paint)


func _box(p: Vector3, w: float, h: float, d: float, tint: Color) -> void:
	var a := p - X * (w * .5) - Z * (d * .5)
	var b := a + X * w
	var c := b + Z * d
	var e := a + Z * d
	var top := Y * h
	_quad(a, b, b + top, a + top, tint)
	_quad(b, c, c + top, b + top, tint.darkened(.14))
	_quad(c, e, e + top, c + top, tint)
	_quad(e, a, a + top, e + top, tint)
	_quad(a + top, b + top, c + top, e + top, tint)


func _turn(
	p: Vector3,
	r: float,
	rr: float,
	h: float,
	tint: Color,
	n := 12,
	depth := 1.,
	cap := Color.TRANSPARENT
) -> void:
	var crown := p + Y * h
	for i in n:
		var t: float = (i + .5) * TAU / n
		var k := t + TAU / n
		var u := Vector3(cos(t), 0, sin(t) * depth)
		var v := Vector3(cos(k), 0, sin(k) * depth)
		var shade := tint.darkened(.08 + .07 * cos(t))
		if rr <= .001:
			_tri(p + u * r, p + v * r, crown, shade)
		else:
			_quad(p + u * r, p + v * r, crown + v * rr, crown + u * rr, shade)
			_tri(crown, crown + u * rr, crown + v * rr, tint if cap.a == 0. else cap)


func _shore(points: PackedVector2Array) -> void:
	# Thin stepped brass bezel. The sculpted rock rises out of blue enamel.
	var profile := [
		Vector2(.96, .12),
		Vector2(1., .8),
		Vector2(1., 2.2),
		Vector2(.98, 2.8),
		Vector2(.93, 2.8),
		Vector2(.917, 2.5)
	]
	for i in points.size():
		var u := Vector3(points[i - 1].x, 0, points[i - 1].y)
		var v := Vector3(points[i].x, 0, points[i].y)
		for j in 5:
			var a: Vector2 = profile[j]
			var b: Vector2 = profile[j + 1]
			var col: Color = [SHADOW, BRASS, GOLD, BRASS if i % 3 == 0 else GOLD, SHADOW][j]
			_quad(u * a.x + Y * a.y, v * a.x + Y * a.y, v * b.x + Y * b.y, u * b.x + Y * b.y, col)
		_tri(Y * 2.5, u * .917 + Y * 2.5, v * .917 + Y * 2.5, SEA)


func _cliff(x: float, z: float, r: float, h: float, depth: float) -> void:
	var p := Vector3(x, 2.45, z)
	_turn(p, r, r * .92, h * .43, Color("715244"), 9, depth)
	_turn(p + Y * h * .43, r * .92, r * .81, h * .57, STONE, 9, depth)
	_turn(p + Y * h, r * .83, r * .8, .9, TURF, 9, depth)
	for i in 5:
		var t := .29 + i * .62
		var foot := p + Vector3(cos(t), 0, sin(t) * depth) * r * .87
		_turn(foot, r * .17, r * .1, h * (.37 + .23 * (i % 3)), STONE, 5, .82, Color("d39b6b"))


func _tree(p: Vector3, h: float) -> void:
	_turn(p, h * .049, h * .04, h * .38, SHADOW, 6)
	for i in 3:
		_turn(
			p + Y * h * (.17 + i * .207),
			h * (.214 - .035 * i),
			0,
			h * .427,
			LEAF if i == 2 else PINE,
			8
		)


func _cottage(p: Vector3, w: float, d: float, h: float, roof: Color) -> void:
	_box(p, w, h, d, CREAM)
	_box(p, w + .4, 1.25, d + .4, SHADOW)
	var front := p + Z * (d * .5 + .12)
	_box(front - X * w * .21, w * .215, h * .68, .48, SEA)
	_box(front + X * w * .175 + Y * h * .35, w * .195, h * .28, .48, INK)
	_box(front + X * w * .175 + Y * h * .375, w * .115, h * .19, .52, LIGHT)
	var eave := p + Y * h
	var peak := eave + Y * w * .407
	for k: float in [-1., 1.]:
		var edge := Z * d * .5 * k
		_tri(eave + edge - X * w * .5, eave + edge + X * w * .5, peak + edge, CREAM)
		var end := eave + X * (w * .57 * k) - Y * .44
		var v := Z * (d * .5 + .9)
		_quad(peak + v, peak - v, end - v, end + v, roof if k < 0. else roof.darkened(.2))
		_quad(end - v, end + v, end + v - Y * 1., end - v - Y * 1., TILE)
		_quad(peak + v, end + v, end + v - Y * 1., peak + v - Y * 1., TILE)
		_box(p + X * (k * w * .5) + Y * (h * .35), .38, h * .31, w * .15, INK)
	_box(peak - Y * .27, .97, .66, d + 2.1, Color("ff9b4f"))
	_box(eave + X * w * .27 - Z * d * .19, w * .141, w * .43, 1.65, CREAM)
	_box(eave + X * w * .27 - Z * d * .19 + Y * w * .423, w * .168, .75, 2., SHADOW)


func _tower(p: Vector3, tall: bool) -> void:
	var h := 34. if tall else 25.
	_turn(p, 8.1, 7.9, 2., INK)
	_turn(p + Y * 2., 7.9, 7.6, 1., GOLD)
	_turn(p + Y * 3., 7.35, 5., h - 3., CREAM)
	if tall:
		for i in 2:
			var level := 9. + i * 13.
			var r := 7.52 - 2.35 * (level - 3.) / (h - 3.)
			_turn(p + Y * level, r, r - .42, 5.4, CORAL)
	for j in 3:
		var at := p + Y * (3. + j * (9. if tall else 7.))
		var radius := 7. - j * .64
		_box(at + Z * radius, 2.35, 5. if j == 0 else 3.4, 1., INK)
		_box(at - X * radius, 1., 3.4, 2.35, SEA)
	var top := p + Y * h
	_turn(top, 5.34, 8., 2., INK)
	_turn(top + Y * 2., 8.26, 8.26, 1.36, GOLD)
	_turn(top + Y * 3.36, 7.4, 7.4, 1., INK)
	_turn(top + Y * 4.36, 4.72, 4.72, 6., LIGHT)
	for i in 8:
		var foot := top + Y * 4. + X.rotated(Y, i * PI / 4.) * 4.79
		_turn(foot, .65, .65, 6.39, INK, 6)
	_turn(top + Y * 10.3, 6.6, 6.6, .9, SHADOW)
	_turn(top + Y * 11.2, 7.3, .48, 7.4, CORAL if tall else SEA)
	_turn(top + Y * 18., .59, .47, 4.68, BRASS, 6)
	var flag := top + Y * 22.
	_tri(flag, flag + X * 7. - Y, flag - Y * 3.2, CORAL)


func _pier(x: float, z: float) -> void:
	var foot := Vector3(x, 3.1, z)
	for i in 6:
		_box(foot + Z * 1.4 * i, 7., 1.24, 1.28, BRASS if i % 2 == 0 else Color("de9850"))
	for side: float in [-3., 3.]:
		for dz: float in [0., 6.5]:
			_turn(foot + X * side + Z * dz - Y * .6, .83, .83, 3.1, SHADOW, 7, 1., GOLD)
		_box(foot + X * side * 2.3 + Z * 4. - Y * .58, 3.7, .15, .64, FOAM)


func _village() -> void:
	_shore(
		[
			Vector2(-54, -4),
			Vector2(-44, -11),
			Vector2(-33, -10),
			Vector2(-25, -15),
			Vector2(-11, -14),
			Vector2(0, -15.8),
			Vector2(11, -11),
			Vector2(21, -14),
			Vector2(34, -14),
			Vector2(44, -10),
			Vector2(54, -3),
			Vector2(53, 6),
			Vector2(42, 12),
			Vector2(28, 11),
			Vector2(14, 15),
			Vector2(7, 16.7),
			Vector2(-4, 14),
			Vector2(-21, 15.2),
			Vector2(-35, 12),
			Vector2(-44, 11),
			Vector2(-53, 5)
		]
	)
	_cliff(-35., 0., 15., 4., .64)
	_cliff(-16., 0., 18., 7., .69)
	_cliff(0., -3., 12., 9., .85)
	_cliff(23., -1., 18., 5.2, .62)
	_cliff(41., 0., 10., 3., .68)
	_tower(Vector3(-4, 11, -4), false)
	_cottage(Vector3(-36, 6, 0), 10., 10., 8., CORAL)
	_cottage(Vector3(-20, 9, -3), 13., 12., 12., TILE)
	_cottage(Vector3(-12, 8, 6), 10., 8., 8., CORAL)
	_cottage(Vector3(15, 7, -2), 12., 11., 10., CORAL)
	_cottage(Vector3(29, 7, 2), 11., 10., 8., TILE)
	_tree(Vector3(-45, 4, 1), 19.)
	_tree(Vector3(-28, 7, -5), 24.)
	_tree(Vector3(6, 7, -6), 22.)
	_tree(Vector3(24, 8, -6), 18.)
	_tree(Vector3(39, 6, -1), 24.)
	_tree(Vector3(45, 5, 1), 15.)
	_pier(6., 6.)


func _harbor_model() -> void:
	_shore(
		[
			Vector2(-27, -4),
			Vector2(-21, -12),
			Vector2(-10, -18),
			Vector2(4, -17),
			Vector2(12, -13),
			Vector2(22, -11),
			Vector2(27, -4),
			Vector2(26, 8),
			Vector2(20, 14),
			Vector2(9, 18),
			Vector2(0, 17),
			Vector2(-8, 12),
			Vector2(-19, 12),
			Vector2(-26, 6)
		]
	)
	_cliff(-9., -3., 15., 8.5, .81)
	_cliff(9., -2., 14., 4.5, .79)
	_tower(Vector3(-8, 11, -4), true)
	_tree(Vector3(-20, 8, 1), 18.)
	_tree(Vector3(18, 7, -5), 20.)
	_cottage(Vector3(9, 7, -1), 13., 12., 10., CORAL)
	_pier(9., 7.)
