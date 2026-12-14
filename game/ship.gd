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
	for side in [-1., 1.]:
		_spar(Vector3(10, 5, side * 9), Vector3(20, 8, side * 6), 2.25, SEA)
		_spar(Vector3(11, 6, side * 9), Vector3(20, 9, side * 6), .73, FOAM)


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
	# Half-beams and sheer at each station, stern to stem.
	var stations := [
		Vector3(-25, 17, 6.6),
		Vector3(-17, 16, 9.3),
		Vector3(-14, 13.5, 9.8),
		Vector3(1, 13, 10.4),
		Vector3(13, 13.4, 8.8),
		Vector3(21, 15, 5.5),
		Vector3(27, 17.6, 0)
	]
	var colors := [INK, TEAK, BRASS, INK, GOLD]
	var previous: Array[Vector3] = []
	for station in stations:
		var x: float = station.x
		var y: float = station.y
		var w: float = station.z
		var ribs: Array[Vector3] = []
		for side in [1, -1]:
			ribs.append_array(
				[
					Vector3(x * 0.64, 3.6, w * side * 0.27),
					Vector3(x * 0.9, y - 7, w * side * 0.74),
					Vector3(x * 0.98, y - 4, w * side),
					Vector3(x, y - 3, w * side * 1.02),
					Vector3(x, y - 0.9, w * side),
					Vector3(x, y, w * side)
				]
			)
		if previous.is_empty():
			_quad(ribs[1], ribs[5], ribs[11], ribs[7], TEAK)
		else:
			for j in 5:
				_quad(previous[j], previous[j + 1], ribs[j + 1], ribs[j], colors[j])
				_quad(previous[j + 6], ribs[j + 6], ribs[j + 7], previous[j + 7], colors[j])
			_quad(previous[11], ribs[11], ribs[5], previous[5], Color("#914e2a"))
			for side in [-1, 1]:
				var i := 5 if side == 1 else 11
				_spar(previous[i], ribs[i], 0.72, BRASS)
			for fraction in [0.18, 0.33, 0.5, 0.67, 0.82]:
				_spar(
					previous[5].lerp(previous[11], fraction),
					ribs[5].lerp(ribs[11], fraction),
					0.16,
					TEAK,
					4
				)
		previous = ribs
	# Hatch and stern transom.
	_quad(Vector3(-9, 14, -4), Vector3(-2, 14, -4), Vector3(-2, 14, 4), Vector3(-9, 14, 4), INK)
	for x in [-9, -7, -5, -3]:
		_spar(Vector3(x, 14.2, -4), Vector3(x, 14.2, 4), 0.43, TEAK)
	_spar(Vector3(-22, 17, -7), Vector3(-22, 17, 7), 1.6, TEAK)
	for side in [-1, 1]:
		for offset in [-10, -3, 4, 11]:
			_spar(Vector3(offset, 11.1, 8 * side), Vector3(offset, 11.1, 10.3 * side), 1.05, BRASS)
		_spar(Vector3(-25, 17, 6 * side), Vector3(-17, 16, 8.7 * side), 0.8, GOLD)
	_spar(Vector3(-25, 17, -6), Vector3(-25, 17, 6), 0.8, GOLD)


func _rig() -> void:
	var stem := Vector3(31, 21, 0)
	_spar(Vector3(16, 13, 0), stem, 1.2, TEAK)
	_spar(stem, stem + Vector3(2, 1, 0), 1.45, GILT)
	for side in [-1., 1.]:
		_spar(Vector3(18, 14, side * 7), stem, .54, GOLD)
	match _stage:
		0:
			# Fishing lugger with oars, a single swept sail and a sunburst.
			_mast(3, 54)
			_sail(
				Vector3(-20, 42, -14),
				Vector3(5, 47, -14),
				Vector3(17, 21, 13),
				Vector3(-15, 19, 14),
				VERMILION,
				true
			)
			_spar(Vector3(3, 49, 0), stem, .45, INK)
			for side in [-1., 1.]:
				var blade := Vector3(-18, 8, side * 16)
				_spar(Vector3(5, 14, side * 4), blade, .76, TEAK)
				_spar(blade, blade + Vector3(-6, -1, side * 2), 1.47, BRASS)
		1:
			_mast(2, 68)
			_sail(
				Vector3(-23, 50, -15),
				Vector3(3, 57, -15),
				Vector3(6, 19, 15),
				Vector3(-21, 20, 15),
				CLOTH,
				true
			)
			_sail(Vector3(4, 53, -11), Vector3(5, 53, -11), stem, Vector3(9, 20, 14), CREAM, false)
			_spar(Vector3(2, 60, 0), stem, .46, INK)
		2:
			_mast(-12, 73)
			_mast(12, 59)
			for x in [-12., 12.]:
				var h := 64. if x < 0 else 50.
				var tint := VERMILION if x < 0 else CREAM
				_square(x, h - 20., 21., 13., tint, true)
				_square(x, h, h - 17., 10., CREAM if x < 0 else VERMILION, false)
			_spar(Vector3(12, 51, 0), stem, .56, INK)
			_spar(Vector3(-12, 65, 0), Vector3(12, 51, 0), .55, BRASS)
			for side in [-1., 1.]:
				_spar(Vector3(-24, 17, side * 6), Vector3(-24, 24, side * 6), 1.18, GOLD)
				_spar(Vector3(-24, 22, side * 6), Vector3(-24, 25, side * 6), 1.7, GILT)


func _mast(x: float, h: float) -> void:
	var head := Vector3(x, h, 0)
	_spar(Vector3(x, 13, 0), head, 1.2, INK)
	_spar(head - Vector3.UP * 2, head + Vector3.UP, 1.81, GILT)
	for side in [-1., 1.]:
		_spar(Vector3(x - 9, 15, side * 8), head - Vector3.UP * 10, .41, INK)
	var a := head - Vector3.UP
	var b := a + Vector3(-8, 1, -3)
	var c := b + Vector3(-9, -2, 4)
	_quad(a, b, b + Vector3(0, -6, 3), a + Vector3(0, -6, 3), VERMILION)
	_triangle(b, c, b + Vector3(0, -6, 3), RED)
	_spar(a, b, .5, GILT)


func _square(x: float, top: float, bottom: float, width: float, tint: Color, emblem: bool) -> void:
	_sail(
		Vector3(x - 7, top, -width * .85),
		Vector3(x - 10, top, width * .85),
		Vector3(x + 6, bottom, width),
		Vector3(x + 10, bottom, -width),
		tint,
		emblem
	)


func _sail(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, emblem: bool) -> void:
	var corners: Array[Vector3] = [a, b, c, d]
	_spar(a, b, .84, INK)
	if _stage < 2:
		_spar(b, Vector3(3, b.y, 0), .73, TEAK)
	_spar(d, c, .82, BRASS)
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
			if j == 0:
				_spar(p, q, .51, BRASS)
			if j == 7:
				_spar(p, q, .68, GILT)
			if i == 9:
				_spar(q, r, .44, BRASS)
	if emblem:
		var center := _cloth(corners, .5, .46)
		var normal := (b - a).cross(d - a).normalized()
		var paint := RED if tint == CREAM else CREAM
		for side in [-1., 1.]:
			for i in 16:
				var p := _star(corners, i)
				var q := _star(corners, i + 1)
				var lift: Vector3 = normal * side
				_triangle(center + lift * 1.75, p + lift * .82, q + lift * .82, paint)


func _star(corners: Array[Vector3], i: int) -> Vector3:
	var r := .099 if i % 2 else (.22 if i % 4 else .366)
	return _cloth(corners, .5 + r * cos(i * PI / 8), .46 + r * sin(i * PI / 8))


func _cloth(corners: Array[Vector3], u: float, v: float) -> Vector3:
	var p := corners[0].lerp(corners[1], u).lerp(corners[3].lerp(corners[2], u), v)
	p += Vector3(1, .55, .29) * sin(v * PI) * (2.1 + sin(u * PI) * 2.8)
	return p
