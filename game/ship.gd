extends Node3D
## Hand-painted fleet. +X is the bow. The local origin is the foot of the coin.

const BRASS := Color("#cb8e37")
const GOLD := Color("#ffdb81")
const BRONZE := Color("#80441f")
const INK := Color("#281a17")
const TEAK := Color("#844024")
const ENAMEL := Color("#16454c")
const RED := Color("#d92b1b")
const CREAM := Color("#ffefc5")
const SEA := Color("#087993")
const FOAM := Color("#c9fff1")
const LAGOON := Color("#15bba9")
const GILT := Color("#ffefac")
const VERMILION := Color("#ef3019")
const CLOTH := Color("#007095")

var _stage := -1
var _moulds: Array[ArrayMesh] = [null, null, null]
var _model := MeshInstance3D.new()
var _surface: SurfaceTool


# Vertex alpha marks the selectively gilded trim. The paint and the
# burnished metal share one surface, even on the instanced map markers.
static func finish() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
void fragment() {
	float metal = 1.0 - COLOR.a;
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float glint = pow(max(dot(r, normalize(vec3(-.5, .81, -.33))), 0.), 6.);
	float band = smoothstep(.69, .96, cos(r.x * 7. + r.z * 4.));
	float edge = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
	ALBEDO = base * .91;
	METALLIC = metal * .55;
	ROUGHNESS = mix(.64, .24, metal);
	EMISSION = base * (.16 + .11 * edge + metal * (.26 + .43 * band + .57 * glint));
}
"""
	material.shader = shader
	return material


func _ready() -> void:
	_model.name = "Vessel"
	_model.material_override = finish()
	add_child(_model)
	var shadow := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(65, 63)
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://game/contact.gdshader")
	disc.material = contact
	shadow.mesh = disc
	shadow.position.y = .26
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	if _stage < 0:
		set_stage(0)


func set_stage(stage: int) -> void:
	var index := clampi(stage, 0, 2)
	if _stage == index:
		return
	_stage = index
	if not _moulds[index]:
		_surface = SurfaceTool.new()
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_coin()
		_breakers()
		_hull()
		_rig()
		_surface.index()
		_moulds[index] = _surface.commit()
		_surface = null
	_model.mesh = _moulds[index]


# Godot uses clockwise faces. Keep normal direction consistent across the curved strips.
func _triangle(a: Vector3, b: Vector3, c: Vector3, paint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_surface.set_normal(normal)
	if paint in [BRASS, GOLD, GILT, BRONZE]:
		paint.a = 0.0
	_surface.set_color(paint)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	_triangle(a, b, c, paint)
	_triangle(a, c, d, paint)


func _spar(a: Vector3, b: Vector3, radius: float, paint: Color, sides := 6) -> void:
	var forward := (b - a).normalized()
	var other := Vector3.UP if absf(forward.y) < 0.95 else Vector3.RIGHT
	var edge := forward.cross(other).normalized() * radius
	for i in sides:
		var p := edge.rotated(forward, TAU * i / sides)
		var q := edge.rotated(forward, TAU * (i + 1) / sides)
		_quad(a + p, b + p, b + q, a + q, paint)
		_triangle(b, b + q, b + p, paint)
		_triangle(a, a + p, a + q, paint)


func _radial(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


func _coin() -> void:
	# Turning profile, from the outside lip to an inset enamel face.
	var profile := [
		[23, 0, BRONZE],
		[24, 1, BRASS],
		[24, 2.8, GOLD],
		[22.5, 4, BRASS],
		[20.5, 4, BRONZE],
		[20, 3.4, ENAMEL],
		[18, 3.4, BRASS],
		[17.4, 3.4, ENAMEL]
	]
	for i in 64:
		var a := TAU * i / 64.0
		var b := TAU * (i + 1) / 64.0
		for j in range(1, profile.size()):
			var outer: Array = profile[j - 1]
			var inner: Array = profile[j]
			var color: Color = outer[2]
			if j == 2 and i % 2 == 0:
				color = BRONZE
			_quad(
				_radial(a, outer[0], outer[1]),
				_radial(b, outer[0], outer[1]),
				_radial(b, inner[0], inner[1]),
				_radial(a, inner[0], inner[1]),
				color
			)
		_triangle(Vector3(0, 3.4, 0), _radial(a, 17.4, 3.4), _radial(b, 17.4, 3.4), ENAMEL)


func _breakers() -> void:
	# Two sculpted curls and a bow wave over translucent blue enamel.
	for side in [-1., 1.]:
		for i in 22:
			var p := _crest(i / 22.0, side)
			var q := _crest((i + 1) / 22.0, side)
			_quad(p[0], q[0], q[1], p[1], SEA)
			_quad(p[1], q[1], q[2], p[2], LAGOON)
			_quad(p[2], q[2], q[3], p[3], FOAM)
			_quad(p[3], q[3], q[4], p[4], SEA)
			if i % 4 < 2:
				_spar(p[1], q[1], .46, FOAM, 4)
		# Taper the bow wave along the waterline.
		var previous: Array[Vector3] = []
		for i in 10:
			var u := i / 9.
			var crest := Vector3(
				7 + 14 * u, 4.1 + 4.35 * sin(PI * u * .86), side * (11.7 - 8. * u * u)
			)
			var spray: Array[Vector3] = [
				Vector3(6 + 13 * u, 3.45, side * (13. - 8.1 * u * u)),
				crest + Vector3(-1, -1.5, side * 1.4),
				crest,
				crest + Vector3(.32, .17, -side * .9),
				Vector3(7 + 11 * u, 3.4, side * (6. - 5. * u * u))
			]
			if i:
				var tints := [SEA, LAGOON, FOAM, SEA]
				for j in 4:
					_quad(previous[j], spray[j], spray[j + 1], previous[j + 1], tints[j])
			previous = spray


func _crest(u: float, side: float) -> Array[Vector3]:
	var a := (.15 + .72 * u) * PI * side
	var h := (3.9 + 1.9 * sin(u * TAU * 2.65)) * sin(PI * u)
	return [
		_radial(a, 20, 3.4),
		_radial(a, 17.6, 3.8 + h * .68),
		_radial(a, 15., 4.1 + h),
		_radial(a + .04 * side, 13.2, 3.5 + h),
		_radial(a, 9.2, 3.2)
	]


func _hull() -> void:
	# A rising sheer and progressively fuller stern, from skiff to merchantman.
	var stern: float = [5.6, 7.4, 8.2][_stage]
	var beam := 8.7 + _stage * 1.1
	var lift := 11.7 + _stage * 1.3
	var stations: Array[Vector3] = [
		Vector3(-25, lift + 2.4 + _stage, stern),
		Vector3(-20, lift + 1.6 + _stage, stern + 1.4),
		Vector3(-14, lift + .9, beam - .45),
		Vector3(-6, lift + .2, beam),
		Vector3(3, lift, beam),
		Vector3(10, lift + .3, beam - .6),
		Vector3(16, lift + 1., beam - 2.),
		Vector3(22, lift + 2.4, beam * .43),
		Vector3(27, lift + 4.7, 0)
	]
	var stripe: Color = [VERMILION, CLOTH, ENAMEL][_stage]
	var colors := [INK, TEAK, CREAM if _stage == 0 else TEAK, BRASS, stripe, GOLD, BRASS, TEAK]
	var previous: Array[Vector3] = []
	for station in stations:
		var x := station.x
		var y := station.y
		var w := station.z
		var floor_y := y - (4.3 if _stage == 0 else .9)
		var ribs: Array[Vector3] = []
		for side in [1., -1.]:
			var z: float = w * side
			ribs.append_array(
				[
					Vector3(x * .62, 3.3, z * .32),
					Vector3(x * .83, y - 7.6, z * .63),
					Vector3(x * .91, y - 5.2, z * .87),
					Vector3(x * .975, y - 3.6, z),
					Vector3(x * .985, y - 3., z * 1.02),
					Vector3(x, y - .7, z * 1.01),
					Vector3(x, y, z * 1.04),
					Vector3(x, y, z * .9),
					Vector3(x * .98, floor_y, z * .86)
				]
			)
		if previous.is_empty():
			for j in 8:
				_quad(ribs[j], ribs[j + 9], ribs[j + 10], ribs[j + 1], colors[j])
		else:
			for j in 8:
				_quad(previous[j], previous[j + 1], ribs[j + 1], ribs[j], colors[j])
				_quad(previous[j + 9], ribs[j + 9], ribs[j + 10], previous[j + 10], colors[j])
			# Plank edges follow the curvature of the hull.
			for plank in 7:
				var p := plank / 7.
				var q := (plank + 1) / 7.
				var wood := Color("b76a37") if plank % 2 else Color("9e5128")
				_quad(
					previous[17].lerp(previous[8], p),
					ribs[17].lerp(ribs[8], p),
					ribs[17].lerp(ribs[8], q),
					previous[17].lerp(previous[8], q),
					wood
				)
			for i in [6, 15]:
				_spar(previous[i], ribs[i], .51, GOLD)
		previous = ribs
	# Stem band.
	for j in range(1, 6):
		_spar(previous[j], previous[j + 1], .71, BRASS)
	if _stage == 0:
		for x in [-18., -9., 0., 12.]:
			var width := 6.8 if x == -18. else 7.7
			_block(Vector3(x, 10.9 + x * x * .005, 0), Vector3(3., 1., width * 2), Color("d88742"))
	else:
		_deckhouse()
		var hatch := Vector3(-4 if _stage == 1 else 0, lift - .6, 0)
		_block(hatch, Vector3(7, 1, 7), INK)
		for x in [-2.4, -.8, .8, 2.4]:
			_block(hatch + Vector3(x, .56, 0), Vector3(1.1, .48, 6.5), TEAK)
		for z in [-3., 3.]:
			_block(hatch + Vector3(0, .6, z), Vector3(7.3, .56, .51), BRASS)
		for side in [-1., 1.]:
			for x in [-6., 1., 8.]:
				var hole := Vector3(x, lift - 1.8, (beam + (.21 if x < 8 else -.25)) * side)
				var out := Vector3(0, 0, side)
				_spar(hole - out, hole + out * .35, .94, GOLD, 8)
				_spar(hole, hole + out * .42, .57, INK, 8)


func _block(center: Vector3, size: Vector3, paint: Color) -> void:
	var x := Vector3.RIGHT * size.x * .5
	var y := Vector3.UP * size.y * .5
	var z := Vector3.BACK * size.z * .5
	for side in [-1., 1.]:
		var a: Vector3 = center + x * side
		var b: Vector3 = center + y * side
		var c: Vector3 = center + z * side
		_quad(a - y - z * side, a - y + z * side, a + y + z * side, a + y - z * side, paint)
		_quad(b - z - x * side, b - z + x * side, b + z + x * side, b + z - x * side, paint)
		_quad(c - x - y * side, c - x + y * side, c + x + y * side, c + x - y * side, paint)


func _deckhouse() -> void:
	var h := 21.1 if _stage == 1 else 25.4
	var w := 6.4 if _stage == 1 else 7.3
	var center := Vector3(-18, h - 5., 0)
	_block(center, Vector3(11, 10, w * 2), Color("6d311e"))
	var glass := Color("ffbc50")
	for side in [-1., 1.]:
		var z: float = w * side
		_block(Vector3(-18, h - 3, z), Vector3(9.5, 4.1, .5), INK)
		for x in [-21., -18., -15.]:
			_block(Vector3(x, h - 3, z), Vector3(2.1, 2.75, .72), glass)
		_block(Vector3(-18, h - 5.2, z), Vector3(11.5, .65, .89), GOLD)
		if _stage == 2:
			var foot := Vector3(-23, h, z)
			_spar(foot, foot + Vector3.UP * 5, .72, BRASS)
			_spar(foot + Vector3.UP * 3, foot + Vector3.UP * 5, 1.33, glass)
			_spar(foot + Vector3.UP * 5, foot + Vector3.UP * 5.8, 1.52, BRASS)
	for i in 5:
		_block(Vector3(-23.5, h - 3, (i - 2) * 2.45), Vector3(.65, 2.85, 1.77), glass)
	_block(Vector3(-23.5, h - 5.2, 0), Vector3(.92, .65, w * 2), GOLD)
	_block(Vector3(-18, h, 0), Vector3(13, 1.1, w * 2 + 2), BRASS)
	# The blue cabin roof has a shallow camber, capped in brass.
	for i in 8:
		var a := (i - 4.) / 4.
		var b := (i - 3.) / 4.
		var p := Vector3(-24.3, h + 1.95 - a * a * 1.48, (w + .74) * a)
		var q := Vector3(-24.3, h + 1.95 - b * b * 1.48, (w + .74) * b)
		var length := Vector3.RIGHT * 12.6
		_quad(p, p + length, q + length, q, ENAMEL if i % 2 else Color("155260"))
		for edge in [Vector3.ZERO, length]:
			var cap: Vector3 = Vector3(-24.3, h + .43, 0) + edge
			_triangle(cap, p + edge, q + edge, TEAK)
			_spar(p + edge, q + edge, .24, BRASS, 4)


func _rig() -> void:
	var stem := Vector3(31, 21 + _stage, 0)
	_spar(Vector3(15, 10 + _stage * 1.8, 0), stem, .92, TEAK)
	_spar(stem, stem + Vector3(2, 1, 0), 1.15, GILT)
	for side in [-1., 1.]:
		_spar(Vector3(16, 12.3 + _stage * 1.3, side * (6.7 + _stage)), stem, .33, BRASS)
	match _stage:
		0:
			_mast(4, 54)
			_sail(
				Vector3(-16, 39, -4),
				Vector3(6, 47, 1),
				Vector3(16, 19, 13),
				Vector3(-10, 18, 13),
				VERMILION,
				true
			)
			_spar(Vector3(4, 48, 0), stem, .37, INK)
			for side in [-1., 1.]:
				var blade := Vector3(-17, 8.4, side * 16)
				_spar(Vector3(3, 14.7, side * 4), blade, .67, TEAK)
				_spar(blade, blade + Vector3(-6, -1, side * 2), 1.35, BRASS)
		1:
			_mast(2, 68)
			_sail(
				Vector3(-22, 53, -5),
				Vector3(3, 60, 1),
				Vector3(6, 21, 15),
				Vector3(-15, 24, 15),
				CLOTH,
				true
			)
			_sail(Vector3(4, 56, .4), Vector3(5, 56, .4), stem, Vector3(9, 22, 13), CREAM, false)
			_spar(Vector3(2, 60, 0), stem, .39, INK)
		2:
			_mast(-11, 73)
			_mast(11, 62)
			for x in [-11., 11.]:
				var h := 64. if x < 0 else 53.
				var tint := VERMILION if x < 0 else CREAM
				_square(x, h - 20., 21., 14., tint, true)
				_square(x, h, h - 16., 10., CREAM if x < 0 else VERMILION, false)
			_spar(Vector3(-11, 65, 0), Vector3(11, 51, 0), .4, BRASS)


func _mast(x: float, h: float) -> void:
	var head := Vector3(x, h, 0)
	_spar(Vector3(x, 8, 0), head, 1., INK)
	_spar(head - Vector3.UP * 2, head + Vector3.UP, 1.55, GILT)
	for side in [-1., 1.]:
		var foot := Vector3(x - 8, 11.3 + _stage * 1.3, side * (8.3 + _stage))
		var stay := head - Vector3.UP * 10
		if _stage == 2 and x < 0.:
			foot = Vector3(-21, 26, side * 7)
		_spar(foot, stay, .31, INK)
		_spar(foot, foot.lerp(stay, .065), .65, BRASS)
		if _stage == 2 and x > 0.:
			var shroud := foot + Vector3.RIGHT * 5.
			_spar(shroud, stay, .29, INK)
			for i in range(1, 8):
				var t := .074 * i
				_spar(foot.lerp(stay, t), shroud.lerp(stay, t), .16, TEAK, 4)
	var a := head - Vector3.UP
	var b := a + Vector3(-7, 1, -2)
	var c := b + Vector3(-7, -.65, 3)
	var hem := Vector3(0, -6, .6)
	_quad(a, b, b + hem, a + hem, VERMILION)
	var notch := b.lerp(c, .48) + hem * .5
	_triangle(b, c, notch, RED)
	_triangle(b, notch, b + hem, RED)
	_triangle(b + hem, notch, c + hem, RED)
	_spar(a, b, .41, GILT)


func _square(x: float, top: float, bottom: float, width: float, tint: Color, emblem: bool) -> void:
	var reach := 14. if emblem else 10.
	_sail(
		Vector3(x + 5, top, -width * .85),
		Vector3(x - 3, top, width * .85),
		Vector3(x + reach - 4, bottom, width),
		Vector3(x + reach + 4, bottom, -width),
		tint,
		emblem
	)


func _sail(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, emblem: bool) -> void:
	var corners: Array[Vector3] = [a, b, c, d]
	_spar(a, b, .75, INK)
	_spar(d, c, .55, BRASS)
	var end := (b - a).normalized() * 1.2
	_spar(a, a - end, .84, GOLD)
	_spar(b, b + end, .84, GOLD)
	for i in 10:
		var u := i * .1
		for j in 8:
			var v := j * .125
			var p := _cloth(corners, u, v)
			var q := _cloth(corners, u + .1, v)
			var r := _cloth(corners, u + .1, v + .125)
			var s := _cloth(corners, u, v + .125)
			var paint := tint.darkened(.22 * v + .05 * (i % 2))
			if i == 0 or i == 9:
				paint = paint.darkened(.23)
			_quad(p, q, r, s, paint)
			if j == 7:
				_spar(p, q, .68, GILT)
			if i == 0:
				_spar(p, s, .32, BRASS, 4)
			if i == 9:
				_spar(q, r, .36, BRASS, 4)
	if emblem:
		var center := _cloth(corners, .5, .46)
		var normal := (b - a).cross(d - a).normalized()
		var paint := RED if tint == CREAM else GILT
		for side in [-1., 1.]:
			for i in 16:
				var p := _star(corners, i)
				var q := _star(corners, i + 1)
				var lift: Vector3 = normal * side
				_triangle(center + lift * 1.55, p + lift * .7, q + lift * .7, paint)


func _star(corners: Array[Vector3], i: int) -> Vector3:
	var r := .131 if i % 2 else (.265 if i % 4 else .376)
	return _cloth(corners, .5 + r * cos(i * PI / 8), .46 + r * sin(i * PI / 8))


func _cloth(corners: Array[Vector3], u: float, v: float) -> Vector3:
	var p := corners[0].lerp(corners[1], u).lerp(corners[3].lerp(corners[2], u), v)
	var wind := Vector3(1, .45, .29) if _stage == 2 else Vector3(.23, .35, 1.)
	p += wind * sin(v * PI) * (2.1 + sin(u * PI) * 2.8)
	return p
