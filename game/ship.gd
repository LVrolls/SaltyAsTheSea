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
const OAK := Color("b76835")
const CORD := Color("cf9555")
const GLASS := Color("ffac35")
const METALS := [BRASS, GOLD, GILT, BRONZE]
const TIMBER := [TEAK, OAK, Color("b76a37"), Color("9e5128"), Color("d88742"), Color("6d311e")]
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

# The desk, shipyard and magnified view use the same immutable casting.
static var _moulds: Array[ArrayMesh] = [null, null, null]
var _stage := -1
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
varying vec3 location;
void vertex() { location = VERTEX; }
void fragment() {
	// Alpha is a material index. UV on the cloth runs along the two spars.
	float metal = 1. - step(.1, COLOR.a);
	vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float glow = 0.;
	float pixel = length(fwidth(location));
	vec2 uv = UV * vec2(6., 5.);
	vec2 delta = fwidth(uv);
	if (COLOR.a > .4 && COLOR.a < .6) {
		// Rolled seams and interrupted lines of lock stitching, on both faces.
		float shade = 1. - smoothstep(.05, .48, pixel);
		vec2 d = abs(fract(uv + .5) - .5);
		float seam = 1. - smoothstep(.01, .045 + delta.x, d.x);
		float thread = smoothstep(-.34, .34, sin(uv.y * 50.265));
		float hem = 1. - smoothstep(.003, .019 + .6 * delta.y, abs(d.y - .063));
		float edge = min(min(UV.x,1.-UV.x), min(UV.y,1.-UV.y));
		float fibre = sin(uv.y * 117.) * sin(uv.x * 90.);
		float weave = .036 * fibre * (1. - smoothstep(.045,.24,pixel));
		float fold = .04 * cos(uv.x * 6.283 + .2);
		base *= 1. - .27 * (1. - smoothstep(0., .075, edge)) + shade * (weave - .17 * seam - fold);
		base += vec3(.23,.18,.11) * (thread * seam + hem * (.41 + .29*sin(uv.x*44.))) * shade;
	} else if (COLOR.a > .7 && COLOR.a < .9) {
		float knot = .98 * sin(location.x * .46 + location.z * .4 + location.y * .63);
		float line = (location.z + location.y) * 10. + knot + sin(location.x * .92 + location.y) * .44;
		base *= 1. + (sin(line)*.065 + sin(line * 2.28)*.041) * (1. - smoothstep(.06,.55,pixel));
	} else if (COLOR.a > .15 && COLOR.a < .35) {
		glow = .57;
	}
	vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float glint = pow(max(dot(r, normalize(vec3(-.5, .81, -.33))), 0.), 6.);
	float band = smoothstep(.69, .96, cos(r.x * 7. + r.z * 4.));
	float edge = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
	ALBEDO = base * .91;
	METALLIC = metal * .55;
	ROUGHNESS = mix(.64, .24, metal);
	EMISSION = base * (.16 + glow + .11 * edge + metal * (.26 + .43 * band + .57 * glint));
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
		_surface.set_uv(Vector2.ZERO)
		_coin()
		_breakers()
		_hull()
		_rig()
		_surface.index()
		_moulds[index] = _surface.commit()
		_surface = null
	_model.mesh = _moulds[index]


# Godot uses clockwise faces. A common face normal lets the two triangles
# in each facet share their corner vertices once the mould is indexed.
func _paint(paint: Color, normal: Vector3) -> void:
	_surface.set_normal(normal)
	if paint in METALS:
		paint.a = 0.0
	elif paint == GLASS:
		paint.a = .25
	elif paint in TIMBER:
		paint.a = .8
	_surface.set_color(paint)


func _triangle(a: Vector3, b: Vector3, c: Vector3, paint: Color) -> void:
	_paint(paint, (c - a).cross(b - a).normalized())
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	_paint(paint, (d - b).cross(c - a).normalized())
	if a != b and b != c:
		_surface.add_vertex(a)
		_surface.add_vertex(b)
		_surface.add_vertex(c)
	if a != d and c != d:
		_surface.add_vertex(a)
		_surface.add_vertex(c)
		_surface.add_vertex(d)


func _spar(
	a: Vector3, b: Vector3, radius: float, paint: Color, sides := 6, tip := 1., caps := true
) -> void:
	var forward := (b - a).normalized()
	var other := Vector3.UP if absf(forward.y) < 0.95 else Vector3.RIGHT
	var edge := forward.cross(other).normalized() * radius
	var p := edge
	for i in sides:
		var q := edge.rotated(forward, TAU * (i + 1) / sides)
		_quad(a + p, b + p * tip, b + q * tip, a + q, paint)
		if caps:
			_triangle(b, b + q * tip, b + p * tip, paint)
			_triangle(a, a + p, a + q, paint)
		p = q


# Fine rigging has no end caps. Knots and sockets cover its ends.
func _line(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	_spar(a, b, width, tint, 4, 1., false)


func _bead(p: Vector3, axis: Vector3, r: float, tint: Color) -> void:
	var rim := p + axis * r * .25
	var offset := axis.cross(Y if absf(axis.y) < .95 else X).normalized() * r * .88
	var a := rim + offset
	for i in 8:
		var b := rim + offset.rotated(axis, (i + 1) * PI / 4.)
		_triangle(p - axis * r * .78, a, b, tint)
		_triangle(p + axis * r * .84, b, a, tint)
		a = b


func _hoop(p: Vector3, axis: Vector3, radius: float, tube: float, tint: Color, count := 12) -> void:
	var offset := axis.cross(Y if absf(axis.y) < .95 else X).normalized() * radius
	var last := p + offset
	for i in count:
		var next := p + offset.rotated(axis, TAU * (i + 1) / count)
		_line(last, next, tube, tint)
		last = next


func _radial(angle: float, radius: float, height: float) -> Vector3:
	return Vector3(cos(angle) * radius, height, sin(angle) * radius)


func _coin() -> void:
	# Turning profile, from the outside lip to an inset enamel face.
	var profile := [
		[23, 0, BRONZE],
		[24, 1, BRASS],
		[24, 2.8, GOLD],
		[23.4, 3.55, BRASS],
		[22.85, 4, GOLD],
		[22.55, 4.13, BRONZE],
		[20.95, 4.13, BRASS],
		[20.5, 4.33, GOLD],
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
		_triangle(Vector3.ZERO, _radial(b, 23, 0), _radial(a, 23, 0), BRONZE)
		if i % 2 == 0:
			var jewel := _radial(a, 21.75, 4.13)
			var tip := jewel + Y * .39
			var along := _radial(a + PI * .5, 1.4, 0)
			var across := _radial(a, .64, 0)
			for signum: float in [-1., 1.]:
				_triangle(jewel + along * signum, tip, jewel + across * signum, GOLD)
				_triangle(jewel - along * signum, tip, jewel + across * signum, BRASS)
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
				_line(p[1], q[1], .36, FOAM)
				if i % 4 == 1:
					_bead(q[1], Y, .41, FOAM)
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
			# A round cap closes the horizontal gunwale at the transom.
			for j in [0, 1, 2, 3, 4, 5, 7]:
				_quad(ribs[j], ribs[j + 9], ribs[j + 10], ribs[j + 1], colors[j])
			_spar(ribs[6], ribs[15], .51, GOLD)
		else:
			for j in 8:
				_quad(previous[j], previous[j + 1], ribs[j + 1], ribs[j], colors[j])
				_quad(previous[j + 9], ribs[j + 9], ribs[j + 10], previous[j + 10], colors[j])
			# Plank edges follow the curvature of the hull.
			_quad(
				previous[17] - Y * .13,
				ribs[17] - Y * .13,
				ribs[8] - Y * .13,
				previous[8] - Y * .13,
				INK
			)
			for plank in 7:
				var p := (plank + .029) / 7.
				var q := (plank + .971) / 7.
				var wood := Color("b76a37") if plank % 2 else Color("9e5128")
				_quad(
					previous[17].lerp(previous[8], p),
					ribs[17].lerp(ribs[8], p),
					ribs[17].lerp(ribs[8], q),
					previous[17].lerp(previous[8], q),
					wood
				)
			for k in [0, 9]:
				_line(previous[k + 2], ribs[k + 2], .16, INK)
				_line(previous[k + 3], ribs[k + 3], .19, BRASS)
				_line(previous[k + 7], ribs[k + 7], .18, INK)
				var out := Z if k == 0 else -Z
				var top := previous[k + 4].lerp(previous[k + 5], .5)
				if x < -6 or x >= 16 or _stage == 0:
					_spar(top - out * .23, top + out * .2, .31, BRASS, 6, .7)
				if _stage == 0:
					_spar(previous[k + 8], previous[k + 7], .33, OAK)
				elif x == -6. or x == -14.:
					_inlay(
						previous[k + 4], previous[k + 5], ribs[k + 4], ribs[k + 5], out, x == -6.
					)
			for i in [6, 15]:
				_spar(previous[i], ribs[i], .51, GOLD)
		previous = ribs
	# Stem band.
	for j in range(1, 6):
		_spar(previous[j], previous[j + 1], .71, BRASS)
	_rudder(lift)
	if _stage == 0:
		_skiff()
		for x in [-18., -9., 0., 12.]:
			var width := 6.28 if x == -18. else (6.98 if x > 0 else 7.7)
			_block(Vector3(x, 10.9 + x * x * .005, 0), Vector3(3., 1., width * 2), Color("d88742"))
	else:
		_deckhouse()
		_pulpit(stations)
		_foredeck(lift)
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
				_spar(hole, hole + out * .42, .66, INK, 10)
				_spar(hole + Y * .19 - X * .19, hole + out * .47 + Y * .19 - X * .19, .22, LAGOON)
				_hoop(hole + out * .37, out, .85, .12, BRASS)


# The coastal sloop carries a pair of swallows. The large ship has a
# brass wave scroll. Both follow the plank rising towards the stern.
func _inlay(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, forward: bool) -> void:
	var left := a.lerp(b, .5) + out * .18
	var right := c.lerp(d, .5) + out * .18
	var up := b - a
	if _stage == 1:
		var neck := left.lerp(right, .63)
		var breast := left.lerp(right, .48) - up * .17
		var tail := left.lerp(right, .05) + up * .07
		var tip := left.lerp(right, .84) + up * .04
		_triangle(neck, breast, tip, GILT)
		var wing := left.lerp(right, .21) + up * .4
		var fork := left.lerp(right, .21) - up * .38
		var joint := left.lerp(right, .4) - up * .045
		_triangle(neck, breast, joint, BRASS)
		_triangle(neck, joint, wing, GILT)
		_triangle(joint, breast, fork, GOLD)
		_triangle(joint, tail, wing, GOLD)
	else:
		var start := left.lerp(right, .08)
		var end := left.lerp(right, .92)
		var p := start
		for i in 10:
			var t := (i + 1) / 10.
			var q := start.lerp(end, t) + up * .28 * sin(TAU * t)
			_line(p, q, .13, GOLD)
			p = q
		_bead(start.lerp(end, .28) - up * .08, out, .42, GILT)
		_bead(start.lerp(end, .72) + up * .08, out, .42, GILT)
		if forward:
			_bead(left, out, .53, BRASS)


func _rudder(lift: float) -> void:
	var post := Vector3(-25.8, 5.8, 0)
	var top := Vector3(post.x, lift + 4.1 + _stage, 0)
	var outside := post - X * 3.65
	_spar(post, top, .67, TEAK, 8)
	_block(post + Vector3(-1.8, 2.3, 0), Vector3(3.7, 6.4, .87), OAK)
	_spar(outside - Y * .96, outside + Y * 5.5, .47, BRASS)
	_spar(top - X * .5, top + X * 6.2, .48, OAK, 7, .73)
	_bead(top + X * 6.2, X, .61, GOLD)
	for k in 2:
		var p := post + Y * (1.1 + k * 3.9)
		_block(p - X * 1.77, Vector3(3.45, .6, 1.19), BRONZE)
		_spar(p - Y * .45, p + Y * .45, .89, BRASS, 8)
		for signum: float in [-1., 1.]:
			_bead(p - X * 2.51 + Z * signum * .6, Z * signum, .22, GOLD)
	var swivel := top - Y * 3.49
	_spar(swivel, swivel + X * 3.3, .46, BRONZE)
	_spar(swivel - Y * .53, swivel + Y * .53, .82, BRASS, 8)
	_spar(post + Y * 4.82, Vector3(-16., lift - 6.35, 0), .41, BRONZE)


func _hoist_lamp(p: Vector3, tint: Color) -> void:
	# Six metal ribs around a coloured glass light and a tassel on the lower finial.
	_spar(p - Y * 1.9, p - Y * .72, 1., tint, 8, 1.69)
	_spar(p - Y * .72, p + Y * .72, 1.69, tint, 8)
	_spar(p + Y * .72, p + Y * 1.9, 1.69, tint, 8, .592)
	for i in 6:
		var a := TAU * i / 6.
		var q := p + _radial(a, 1.69, -.72)
		_line(p + _radial(a, 1., -1.9), q, .111, BRASS)
		_line(q, q + Y * 1.44, .111, BRASS)
		_line(q + Y * 1.44, p + _radial(a, 1., 1.9), .111, BRASS)
	for side: float in [-1., 1.]:
		_spar(p + Y * side * 1.76, p + Y * side * 2.18, 1.21, BRASS, 8, .8)
	_spar(p - Y * 2.12, p - Y * 3.46, .25, RED, 6, 1.85)


func _skiff() -> void:
	# The boatman's split cane hood is open at both ends, like a half barrel.
	for i in 12:
		var a := PI * i / 12.
		var b := PI * (i + 1) / 12.
		var p := Vector3(-24., 13.4 + sin(a) * 7., cos(a) * 6.76)
		var q := Vector3(-24., 13.4 + sin(b) * 7., cos(b) * 6.76)
		var length := X * 9.2
		_quad(p, q, q + length, p + length, Color("eabc7c") if i % 2 else Color("e3ad69"))
		for edge: float in [0., .49, 1.]:
			_line(p + length * edge, q + length * edge, .36, TEAK if edge == .49 else BRONZE)
		_line(p, p + length, .129, CORD)
	for side: float in [-1., 1.]:
		var beam := Vector3(-24.5, 13.4, 6.76 * side)
		_spar(beam, beam + X * 10.8, .42, TEAK)
		for x: float in [1., 9.]:
			var foot := beam + X * x
			_spar(foot - Y * 2.44, foot + Y * .93, .35, OAK)
			_spar(foot, foot + Y * .4, .51, CORD)
		# Painted fish eye on each bow cheek.
		var normal := Vector3(.456, 0, side * .89)
		var eye := Vector3(20.25, 11.72, side * 4.41)
		_spar(eye - normal, eye + normal * .52, 1.37, INK, 12)
		_spar(eye, eye + normal * .59, 1.1, CREAM, 12)
		_spar(eye, eye + normal * .66, .69, INK, 10)
		_spar(eye + Y * .24, eye + normal * .72 + Y * .24, .193, GOLD, 6)
	var pole := Vector3(-20.8, 20., 0)
	_spar(pole - Y, pole + Y * 6.55, .39, TEAK)
	_spar(pole + Y * 6.16 + X * 1.2, pole + Y * 6.16 - X * 5.77, .35, OAK)
	_line(pole + Y * 5.98 - X * 4.7, pole + Y * 4.49 - X * 4.7, .166, BRASS)
	_hoist_lamp(pole + Y * 2.58 - X * 4.7, VERMILION)
	for i in 3:
		_hoop(Vector3(-9., 11.99 + i * .42, 2.51), Y, 1.63, .27, CORD, 12)


func _oar(side: float) -> void:
	# A leather sleeve turns in a real oarlock. The flat blade flares out
	# below the loom and is bound in beaten brass along the wear edge.
	var grip := Vector3(3.1, 15.3, 3.58 * side)
	var blade := Vector3(-16.9, 8.72, side * 16.8)
	var along := (blade - grip).normalized()
	var across := along.cross(Y).normalized()
	var up := across.cross(along)
	var pivot := grip.lerp(blade, .414)
	_spar(grip, blade, .63, OAK, 8, 1.11)
	_spar(grip - along * 1.53, grip, .46, TEAK, 8)
	_spar(pivot - along * 1.33, pivot + along * 1.33, .79, INK, 8)
	_hoop(pivot, along, 1., .27, GOLD)
	_spar(pivot - Y * 2.62, pivot - Y * .86, .47, BRASS)
	for s: float in [-1., 1.]:
		var end := pivot + along * 1.33 * s
		_spar(end, end + along * .4 * s, .81, BRASS, 8)
	var offset := blade
	for i in 3:
		var next := blade + along * float([1.6, 6.64, 7.11][i])
		var u := across * float([.57, 1.47, 1.66][i])
		var v := across * float([1.47, 1.66, 1.59][i])
		var paint := BRASS if i == 2 else Color("d88742")
		for s: float in [-1., 1.]:
			var depth := up * .34 * s
			_quad(offset + u + depth, offset - u + depth, next - v + depth, next + v + depth, paint)
			_quad(
				offset + u * s + depth,
				offset + u * s - depth,
				next + v * s - depth,
				next + v * s + depth,
				TEAK
			)
		offset = next
	var edge := across * 1.59
	var thin := up * .34
	_quad(
		offset + edge + thin,
		offset + edge - thin,
		offset - edge - thin,
		offset - edge + thin,
		BRASS
	)
	_spar(blade, blade + along * 4.1, .54, TEAK, 6, .14)


func _foredeck(lift: float) -> void:
	# A little windlass with a transverse spindle, hemp and turned end dogs.
	var bar := Vector3(16.45, lift + 2.67, 0)
	for side: float in [-1., 1.]:
		var cheek := bar + Z * side * 2.49
		_block(cheek - Y * 1.14, Vector3(1.36, 3.44, .91), TEAK)
		_spar(cheek, cheek + Z * side * .75, .64, BRASS)
		_spar(cheek + Z * side * .75, cheek + Z * side * .93, .32, INK)
	_spar(bar - Z * 2.45, bar + Z * 2.45, .68, OAK, 8)
	for i in 7:
		var p := bar + Z * (-1.58 + i * .45)
		_spar(p, p + Z * .34, .92, CORD, 8)
	# Cut steps between the companionway and the quarterdeck.
	for i in range(1, 4 if _stage == 2 else 2):
		var rise := 4. - i if _stage == 2 else 1.
		var step := Vector3(-12.22 + i * 1.13, lift - .09 + rise * .94, 0)
		_block(step - Y * .47 * rise, Vector3(1.21, .94 * rise, 4.12), TEAK)
		_block(step, Vector3(1.33, .31, 4.34), OAK)


func _pulpit(stations: Array[Vector3]) -> void:
	# The rails and the upper bulwark follow the rising sheer of the bow.
	for side: float in [-1., 1.]:
		var rail := Vector3.ZERO
		for i in range(3, stations.size()):
			var p := stations[i]
			p.z *= side
			var q := p + Y * (2.16 if _stage == 1 else 2.63)
			if i > 3:
				_spar(rail, q, .31, BRASS)
				_line(rail - Y * 1.06, q - Y * 1.06, .16, CORD)
				_spar(rail.lerp(q, .5) - Y * 2.65, rail.lerp(q, .5), .22, TEAK)
			_spar(p, q, .35, TEAK)
			_bead(q, Y, .44, GOLD)
			rail = q
		var burton := Vector3(12., 13.53 + (_stage - 1) * 1.33, side * (9.56 + (_stage - 1) * 1.09))
		_spar(burton + Y - Z * side, burton + Y + Z * side * .33, .29, TEAK)
		_line(burton - Y * 1.52 - X * .79, burton - Y * 1.52 + X * .79, .2, BRONZE)
		_hoop(burton, Z * side, 1.02, .24, BRASS)
		_line(burton - Y, burton - Y * 3, .24, INK)
		for arm: float in [-1., 1.]:
			var fluke := burton - Y * 2.1 + X * 1.4 * arm
			_line(burton - Y * 3, fluke, .25, BRASS)
			_triangle(fluke + Y * .57, fluke - X * .51, fluke + X * .32, GOLD)
	if _stage == 2:
		# A raised stern walk behind the embossed transom.
		var aft := Vector3(-25.5, 19.3, 0)
		_block(aft, Vector3(4.3, .84, 17.), TEAK)
		_block(aft - X * 2.13, Vector3(.32, .58, 17.2), BRASS)
		for z: float in [-8., -6., -4., -2., 0., 2., 4., 6., 8.]:
			var foot := aft - X * 1.85 + Z * z
			_spar(foot, foot + Y * 2.9, .29, BRASS)
			_spar(foot + Y * .85, foot + Y * 1.64, .46, BRONZE, 6, .68)
		var bar := aft - X * 1.85 + Y * 2.94
		_spar(bar - Z * 8.5, bar + Z * 8.5, .42, GOLD)
		for side: float in [-1., 1.]:
			_spar(bar + Z * 8. * side, bar + Z * 8. * side + X * 4., .39, BRASS)
			_hoop(Vector3(-24., 23., 5.1 * side), X, 1.29, .19, GOLD)
			_spar(Vector3(-27., 19., 7. * side), Vector3(-24., 16., 5. * side), .22, BRASS)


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
	for side in [-1., 1.]:
		var z: float = w * side
		for x in [-23., -12.8]:
			var column := Vector3(x, h - 6., z)
			_spar(column, column + 6 * Y, .46, BRASS)
			_spar(column, column + 1.4 * Y, .57, GOLD)
		_block(Vector3(-18, h - 3, z), Vector3(9.5, 4.1, .5), INK)
		for x in [-21., -18., -15.]:
			_block(Vector3(x, h - 3, z), Vector3(2.1, 2.75, .72), GLASS)
			var pane := Vector3(x, h - 3, z + side * .38)
			_block(pane, Vector3(.17, 3, .16), TEAK)
			_block(pane + Y * .33, Vector3(2.28, .19, .16), TEAK)
		_block(Vector3(-18, h - 5.2, z), Vector3(11.5, .65, .89), GOLD)
		if _stage == 2:
			var foot := Vector3(-23, h, z)
			_spar(foot, foot + Y * 2.84, .61, BRASS, 8)
			_spar(foot + Y * 2.23, foot + Y * 2.91, .87, BRONZE, 8, 1.69)
			_spar(foot + Y * 2.86, foot + Y * 5.02, 1.21, GLASS, 8, 1.11)
			_spar(foot + Y * 5, foot + Y * 5.31, 1.56, GOLD, 8)
			_spar(foot + Y * 5.31, foot + Y * 6.38, 1.53, BRASS, 8, .18)
			_bead(foot + Y * 6.58, Y, .44, GILT)
			for j in 6:
				var phase := j * TAU / 6.
				_line(
					foot + _radial(phase, 1.24, 2.82),
					foot + _radial(phase, 1.37, 5.09),
					.135,
					BRONZE
				)
	for i in 5:
		_block(Vector3(-23.5, h - 3, (i - 2) * 2.45), Vector3(.65, 2.85, 1.77), GLASS)
	_block(Vector3(-23.87, h - 2.7, 0), Vector3(.18, .22, 12.3), TEAK)
	_block(Vector3(-12.35, h - 4, 0), Vector3(.53, 7, 5), INK)
	for z in [-1.55, 0., 1.55]:
		_block(Vector3(-12., h - 4, z), Vector3(.56, 6.69, 1.43), OAK)
	_bead(Vector3(-11.74, h - 4, 1.64), X, .43, GOLD)
	for side: float in [-1., 1.]:
		var hatch := Vector3(-12.4, h - 3.28, side * 4.49)
		_spar(hatch - X, hatch + X * .52, 1.31, BRASS, 10)
		_spar(hatch, hatch + X * .57, .9, GLASS, 10)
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
				_oar(side)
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
			_line(Vector3(-11, 69, 0), Vector3(11, 60, 0), .22, CORD)
			for side: float in [-1., 1.]:
				_line(Vector3(-10. - side * 4., 64., side * 8.5), Vector3(-11., 70., 0), .168, CORD)
				_line(Vector3(12. - side * 4., 53., side * 8.5), Vector3(11., 59., 0), .168, CORD)


func _mast(x: float, h: float) -> void:
	var head := Vector3(x, h, 0)
	_spar(Vector3(x, 8, 0), head, 1., INK)
	_spar(head - Y * 2., head, 1.29, BRASS, 10)
	_bead(head, Y, 1.18, GILT)
	var foot_y: float = [7.5, 12., 13.][_stage]
	for h0: float in [foot_y, h - 10., h - 3.]:
		var p := Vector3(x, h0, 0)
		_spar(p, p + Y * 1.75, 1.24, TEAK, 8)
		for k in 3:
			_spar(p + Y * k * .62, p + Y * (k * .62 + .44), 1.38, BRASS if k != 1 else CORD, 8)
	for side in [-1., 1.]:
		var foot := Vector3(x - 8, 11.3 + _stage * 1.3, side * (8.3 + _stage))
		var stay := head - Vector3.UP * 10
		if _stage == 2:
			foot = Vector3(-21, 25.87, side * 7) if x < 0. else Vector3(7.11, 14.37, side * 9.95)
		_line(foot, stay, .31, INK)
		_spar(foot, foot.lerp(stay, .065), .65, BRASS)
		if _stage > 0:
			var shroud := foot + Vector3.RIGHT * 5.
			if _stage == 2 and x > 0.:
				shroud.z = 9.64 * side
				shroud.y = 14.71
			_line(shroud, stay, .29, INK)
			for i in range(1, 10):
				var t := .074 * i
				_line(foot.lerp(stay, t), shroud.lerp(stay, t), .16, TEAK)
	var a := head - Vector3.UP
	var span := 3.17 if _stage == 2 and x > 0 else 7.
	var b := a + Vector3(-span, 1, -2)
	var c := b + Vector3(-span, -.65, 3)
	var hem := Vector3(0, -6, .6)
	_quad(a, b, b + hem, a + hem, VERMILION)
	var notch := b.lerp(c, .48) + hem * .5
	_triangle(b, c, notch, RED)
	_triangle(b, notch, b + hem, RED)
	_triangle(b + hem, notch, c + hem, RED)
	_spar(a, b, .3, GILT)
	_line(b, c, .14, GOLD)
	_line(a + hem, b + hem, .15, BRASS)
	_line(b + hem, c + hem, .15, BRASS)
	var middle := a.lerp(b, .55) + hem * .5
	var along := (b - a).normalized()
	var ax := along.cross(hem).normalized()
	for signum: float in [-1., 1.]:
		var lift := ax * signum * .18
		_triangle(
			middle + lift + along * 1.15,
			middle + lift - hem * .27,
			middle + lift - along * 1.15,
			GOLD
		)
		_triangle(
			middle + lift + along * 1.15,
			middle + lift + hem * .27,
			middle + lift - along * 1.15,
			GILT
		)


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
	for i in 12:
		var u := i / 12.
		for j in 10:
			var v := j / 10.
			var p := _cloth(corners, u, v)
			var q := _cloth(corners, u + 1. / 12., v)
			var r := _cloth(corners, u + 1. / 12., v + .1)
			var s := _cloth(corners, u, v + .1)
			var paint := tint.darkened(.145 * v + .035 * ((i >> 1) % 2))
			paint.a = .5
			_surface.set_color(paint)
			var normal := (s - p).cross(q - p).normalized()
			_surface.set_normal(normal)
			_surface.set_uv(Vector2(u, v))
			_surface.add_vertex(p)
			_surface.set_uv(Vector2(u + 1. / 12., v))
			_surface.add_vertex(q)
			_surface.set_uv(Vector2(u + 1. / 12., v + .1))
			_surface.add_vertex(r)
			_surface.add_vertex(r)
			_surface.set_uv(Vector2(u, v + .1))
			_surface.add_vertex(s)
			_surface.set_uv(Vector2(u, v))
			_surface.add_vertex(p)
			_surface.set_uv(Vector2.ZERO)
			if j == 9:
				_line(p, q, .37, GILT)
			if j % 2 == 0 and j > 0 and _stage == 0:
				_line(p, q, .23, CORD)
			if j == 0 and i % 2 == 0 and a.distance_to(b) >= 3.:
				_hoop(p, (b - a).normalized(), .84, .16, CORD, 7)
			if i == 0 or i == 11:
				_line(p if i == 0 else q, s if i == 0 else r, .30, BRASS)
				if j == 9:
					var clew := d if i == 0 else c
					_bead(clew, Y, .66, BRASS)
					var anchor := Vector3(
						clampf(clew.x, -21., 16.), 10.9 + _stage * 1.3, signf(clew.z) * 6.5
					)
					if _stage == 2 and not emblem:
						anchor = Vector3(clew.x - 9., d.y - 4., clew.z * 1.19)
					if not (_stage == 1 and not emblem and clew == c):
						_line(clew, anchor, .151, CORD)
	if emblem:
		var center := _cloth(corners, .5, .46)
		var normal := (b - a).cross(d - a).normalized()
		var paint := RED if tint == CREAM else GILT
		for side in [-1., 1.]:
			var front: Vector3 = normal * side
			_spar(center + front * 1.37, center + front * 1.57, 1.33, BRONZE, 12, .87)
			_bead(center + front * 1.61, front, 1.04, ENAMEL if tint != CREAM else GOLD)
			for i in 16:
				var p := _star(corners, i)
				var q := _star(corners, i + 1)
				_quad(p, q, q + front * .59, p + front * .59, BRASS if tint != CREAM else RED)
				_triangle(
					center + front * 1.55,
					p + front * .59,
					q + front * .59,
					paint if i % 2 else (GOLD if tint != CREAM else Color("a62110"))
				)


func _star(corners: Array[Vector3], i: int) -> Vector3:
	var r := .131 if i % 2 else (.265 if i % 4 else .376)
	return _cloth(corners, .5 + r * cos(i * PI / 8), .46 + r * sin(i * PI / 8))


func _cloth(corners: Array[Vector3], u: float, v: float) -> Vector3:
	var p := corners[0].lerp(corners[1], u).lerp(corners[3].lerp(corners[2], u), v)
	var wind := Vector3(1, .45, .29) if _stage == 2 else Vector3(.23, .35, 1.)
	p += wind * sin(v * PI) * (2.1 + sin(u * PI) * 2.8)
	return p
