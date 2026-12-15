extends Node3D
## Four small map markers, cast once and instanced in millimetres on the chart.

const GILT := Color("#ffe68b")
const BRASS := Color("#d18a32")
const BRONZE := Color("#733519")
const CORAL := Color("#f4241b")
const JADE := Color("#00bda6")
const HONEY := Color("#ff8a18")
const PLUM := Color("#b11c68")
const ROSE := Color("#f14b8c")
const BLUSH := Color("#ffc2b0")
const VIOLET := Color("#401136")
const COLORS := [CORAL, JADE, HONEY, PLUM]
const SHADOW := 4
const KRAKEN := 3

var _batches: Array[MultiMesh] = []
var _last: Array = []
var _surface := SurfaceTool.new()
var _held_kind := -1
var _held_instance := 0
var _held_shadow := 0
var _foot := Vector3.ZERO


func sync(items: Array) -> void:
	if items == _last:
		return
	if _batches.is_empty():
		_cast_pieces()
	# A dragged marker may be edited in-place by the chart.
	_last = items.duplicate(true)
	_held_kind = -1
	var groups := [[], [], [], [], []]
	for marker: Dictionary in items:
		var kind: int = marker.kind
		if kind >= 0 and kind < COLORS.size():
			if marker.get("held", false):
				_held_kind = kind
				_held_instance = groups[kind].size()
				_held_shadow = groups[SHADOW].size()
				_foot = marker.at
			groups[kind].append(marker.at)
			var scale_xz := 1.25 if kind == KRAKEN else 1.0
			groups[SHADOW].append(
				Transform3D(
					Basis.IDENTITY.scaled(Vector3(scale_xz, 1, scale_xz)),
					marker.at + Vector3.UP * .24
				)
			)
	for k in groups.size():
		var batch := _batches[k]
		var count: int = groups[k].size()
		if count > batch.instance_count:
			batch.instance_count = nearest_po2(count)
		batch.visible_instance_count = count
		for j in count:
			if k == SHADOW:
				batch.set_instance_transform(j, groups[k][j])
			else:
				batch.set_instance_transform(j, Transform3D(Basis.IDENTITY, groups[k][j]))


# Only the miniature leaves the paper. Its contact disc stays at the drop point.
func lift(height: float, contact: float) -> void:
	if _held_kind >= 0:
		_batches[_held_kind].set_instance_transform(
			_held_instance, Transform3D(Basis.IDENTITY, _foot + Vector3.UP * height)
		)
		var size := contact * (1.25 if _held_kind == KRAKEN else 1.)
		_batches[SHADOW].set_instance_transform(
			_held_shadow,
			Transform3D(Basis.IDENTITY.scaled(Vector3(size, 1., size)), _foot + Vector3.UP * .24)
		)


func _cast_pieces() -> void:
	var polish := preload("res://game/ship.gd").finish()
	for kind in COLORS.size():
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_base(COLORS[kind], 1.25 if kind == KRAKEN else 1.0)
		match kind:
			0:
				_pennant()
			1:
				_anchor()
			2:
				_reef()
			KRAKEN:
				_kraken()
		_surface.set_material(polish)
		_surface.index()
		_batch(_surface.commit(), ["Pennants", "Anchors", "Reefs", "Krakens"][kind])
	_surface = null
	var shadow := PlaneMesh.new()
	shadow.size = Vector2(46, 41)
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://game/contact.gdshader")
	shadow.material = contact
	_batch(shadow, "Contact")


func _batch(mesh: Mesh, label: String) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	_batches.append(batch)
	var model := MultiMeshInstance3D.new()
	model.name = label
	model.multimesh = batch
	if label == "Contact":
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_surface.set_normal((c - a).cross(b - a).normalized())
	if tint in [GILT, BRASS, BRONZE]:
		tint.a = 0.0
	_surface.set_color(tint)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(a, b, c, tint)
	_tri(c, d, a, tint)


func _rod(a: Vector3, b: Vector3, r: float, tint: Color, sides := 8) -> void:
	var axis := (b - a).normalized()
	var other := Vector3.UP if absf(axis.z) > .94 else Vector3.BACK
	var radial := axis.cross(other).normalized() * r
	for i in sides:
		var u := radial.rotated(axis, i * TAU / sides)
		var v := radial.rotated(axis, (i + 1) * TAU / sides)
		_quad(a + u, b + u, b + v, a + v, tint)
		_tri(a, a + u, a + v, tint)
		_tri(b, b + v, b + u, tint)


func _base(enamel: Color, size: float) -> void:
	# Knurled edge and a bright rim around the recessed coloured face.
	var radii := [13.5, 15., 15., 13.6, 12., 11., 9., 8.]
	var heights := [0., 1., 3.4, 4.7, 4.7, 4.1, 4.1, 4.3]
	var finish := [BRONZE, BRASS, GILT, BRASS, BRONZE, enamel, GILT]
	for i in 40:
		var a := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * i / 40) * size
		var b := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (i + 1) / 40) * size
		for j in finish.size():
			var low: Vector3 = Vector3.UP * heights[j]
			var high: Vector3 = Vector3.UP * heights[j + 1]
			_quad(
				a * radii[j] + low,
				b * radii[j] + low,
				b * radii[j + 1] + high,
				a * radii[j + 1] + high,
				BRONZE if j == 1 and i % 2 else finish[j]
			)
		var top := Vector3.UP * 4.3
		_tri(top, top + a * 8, top + b * 8, enamel.darkened(.44))
		if i % 5 == 0:
			var tip := top + a * 14. + Vector3.UP * 1.1
			var inner := top + a * 9.
			_tri(inner, tip, top + b * 12., GILT)
			_tri(inner, top + a * 12. - b.cross(Vector3.UP) * 2., tip, BRASS)


# Tilt towards the observer for readability both seated and leaning over the map.
func _face(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, y, z - (y - 8.) * .68)


func _pennant() -> void:
	_rod(_face(-5, 4), _face(-5, 10), 3.7, BRASS)
	_rod(_face(-5, 9), _face(-5, 49), 1.56, BRONZE)
	_rod(_face(-5, 11), _face(-5, 46), 1.62, BRASS)
	_rod(_face(-5, 47), _face(-5, 50), 2.76, GILT)
	_rod(_face(-5, 50), _face(-5, 52), 1.72, CORAL)
	# Two rippling swallowtails with a rolled gold hem.
	for i in 16:
		var a := i / 16.0
		var b := (i + 1) / 16.0
		for side in [-1., 1.]:
			var outer_a := _banner(a, side, false)
			var outer_b := _banner(b, side, false)
			var inner_a := _banner(a, side, true)
			var inner_b := _banner(b, side, true)
			_quad(outer_a, outer_b, inner_b, inner_a, CORAL.darkened(.25 * sin(PI * a)))
			_rod(outer_a, outer_b, .77, GILT, 5)
	var star := _face(3.4, 35.7, 3.9)
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, i * PI / 4.)
		a.z = -.68 * a.y
		var b := Vector3.RIGHT.rotated(Vector3.BACK, (i + 1) * PI / 4.)
		b.z = -.68 * b.y
		_tri(
			star + Vector3.BACK,
			star + a * (2 if i % 2 else 5),
			star + b * (5 if i % 2 else 2),
			GILT
		)


func _banner(u: float, side: float, inner: bool) -> Vector3:
	var h := 12.0 - 3.0 * u
	if inner:
		h = maxf(0., (u - .5625) / .4375) * 7.7
	var curve := sin(TAU * u)
	return _face(-5. + 31. * u, 35. + 1.7 * curve + side * h, 3. * curve)


func _anchor() -> void:
	_rod(_face(0, 4), _face(0, 11), 4., BRASS)
	_rod(_face(0, 8), _face(0, 34), 3.25, JADE)
	# A gold cable spirals around the green anchor shank.
	for i in 28:
		var angle := i * TAU / 14.
		var next := (i + 1) * TAU / 14.
		var p := _face(3.55 * cos(angle), 12 + i * .51, 3.55 * sin(angle))
		var q := _face(3.55 * cos(next), 12 + (i + 1) * .51, 3.55 * sin(next))
		_rod(p, q, .76, GILT, 5)
	_rod(_face(-11, 28), _face(11, 28), 2.24, JADE)
	for i in 18:
		var a := TAU * i / 18.
		var b := TAU * (i + 1) / 18.
		_rod(_face(5 * cos(a), 38 + 5 * sin(a)), _face(5 * cos(b), 38 + 5 * sin(b)), 1.63, BRASS, 6)
	for s in [-1., 1.]:
		_rod(_face(9 * s, 28), _face(11.5 * s, 28), 2.3, GILT)
		var p := _face(0, 10)
		for i in range(1, 9):
			var angle := i * 1.28 / 8.
			var q := _face(s * 14.6 * sin(angle), 10 + 11 * (1 - cos(angle)))
			_rod(p, q, 2.35, JADE)
			p = q
		var tip := _face(15.5 * s, 23.3)
		var outer := _face(18.4 * s, 14.5)
		var inner := _face(9 * s, 17)
		var ridge := _face(14 * s, 17.5, 2.7)
		_tri(tip, outer, ridge, GILT)
		_tri(tip, ridge, inner, JADE)
		_tri(outer, inner, ridge, BRASS)
		_tri(tip, inner, outer, BRASS)


func _peak(foot: Vector3, tip: Vector3, radius: float, color: Color) -> void:
	# A six-sided amber crystal with a broken ridge and sunlit crown.
	var ridge := foot.lerp(tip, .64)
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.DOWN, i * TAU / 6.) * radius
		var b := Vector3.RIGHT.rotated(Vector3.DOWN, (i + 1) * TAU / 6.) * radius
		var p := ridge + a * .73 + Vector3.UP * (2.4 if i % 2 else -1.8)
		var q := ridge + b * .73 + Vector3.UP * (-1.8 if i % 2 else 2.4)
		_tri(foot + a, foot + b, p, color.darkened(.34))
		_tri(foot + b, q, p, color.lightened(.15))
		_tri(p, q, tip, GILT if i % 3 == 1 else color)


func _reef() -> void:
	_peak(Vector3(-1, 4, -3), Vector3(-5, 36, -17), 9., HONEY)
	_peak(Vector3(6, 4, 3), Vector3(13, 28, -5), 6.5, Color("#e94d12"))
	_peak(Vector3(-6, 4, 4), Vector3(-13, 18, 2), 5.5, Color("#ffc342"))
	# The shoal breaches a rim of glazed turquoise water.
	for i in 16:
		var a := PI * i / 16.
		var b := PI * (i + 1) / 16.
		var p := Vector3(10 * cos(a), 5.6 + sin(5 * a), 10 * sin(a))
		var q := Vector3(10 * cos(b), 5.6 + sin(5 * b), 10 * sin(b))
		_rod(p, q, 1.47, JADE, 5)
		if i % 6 < 3:
			_rod(p + Vector3.UP, q + Vector3.UP, .76, Color("#e2feff"), 4)


# Tilt the face up towards the player so that the eyes are visible in both views.
func _kraken() -> void:
	var head := Vector3(0, 29, -7)
	var gaze := Vector3(0, .74, .67).normalized()
	var crown := Vector3(0, gaze.z, -gaze.y)
	_oval(Vector3(0, 16, -1), Vector3(10, 11, 9), PLUM.darkened(.18))
	_oval(head, Vector3(12.9, 14.2, 13.4), PLUM, 16, 10)
	for s in [-1., 1.]:
		# Gold irises in dark sockets, with a horizontal pupil and a bright catchlight.
		var eye: Vector3 = head + Vector3.RIGHT * (5.75 * s) + gaze * 11.7 - crown * 1.1
		_oval(eye, Vector3(5, 4.8, 4.8), VIOLET)
		_oval(eye + gaze * 1.39, Vector3(4.2, 4, 4), GILT)
		_oval(eye + gaze * 4.83, Vector3(3.35, 1.53, 1.65), Color("#230c2b"))
		_oval(eye + gaze * 6.07 + Vector3(-.93, .48, 0), Vector3.ONE * .88, Color.WHITE, 6, 4)
		for i in 3:
			var dot_dir: Vector3 = (
				(gaze * .65 + crown * (.48 + .23 * i) + Vector3.RIGHT * s * (.71 - .17 * i))
				. normalized()
			)
			_oval(head + dot_dir * 13.4, Vector3.ONE * (1.47 - .2 * i), BLUSH, 7, 4)
		# Two raised spirals, two arms spread to either side, and four flowing
		# ends over the front rim. The odd lengths give each side its own curl.
		_arm(
			[
				Vector3(6, 19, -3),
				Vector3(14, 19, -2),
				Vector3(19, 26, -7),
				Vector3(20, 36 + s * 2, -13 - s * 1.5),
				Vector3(15, 38 + s * 2, -17 - s * 1.5),
				Vector3(12, 35 + s * 2, -17 - s * 1.5),
				Vector3(15, 32 + s * 2, -15 - s * 1.5)
			],
			s
		)
		_arm(
			[
				Vector3(6, 14, 0),
				Vector3(14, 11, 2),
				Vector3(21, 14, 2),
				Vector3(23, 20 - s, 1 + s * 1.2),
				Vector3(20, 22 - s, -1 + s * 1.2),
				Vector3(18, 20 - s, s * 1.2)
			],
			s
		)
		_arm(
			[
				Vector3(5, 16, 3),
				Vector3(12, 15, 8),
				Vector3(12, 9, 14),
				Vector3(16, 6, 15),
				Vector3(19, 9, 12)
			],
			s
		)
		_arm(
			[
				Vector3(2, 20, 4),
				Vector3(5, 15, 9),
				Vector3(4, 9, 14),
				Vector3(7, 5, 17),
				Vector3(9, 6, 15)
			],
			s
		)
	for i in 32:
		var a := i * TAU / 32.
		var b := (i + 1) * TAU / 32.
		var p := Vector3(cos(a) * 14, 7.3 + 1.6 * sin(a * 5), sin(a) * 14)
		var q := Vector3(cos(b) * 14, 7.3 + 1.6 * sin(b * 5), sin(b) * 14)
		_quad(p - Vector3.UP * 4, q - Vector3.UP * 4, q, p, Color("#017d96"))
		_rod(p, q, 1.59, JADE, 5)
		if i % 6 < 3:
			_rod(p + Vector3.UP, q + Vector3.UP, 1, Color("#cdfff1"), 5)


func _oval(center: Vector3, size: Vector3, paint: Color, segments := 10, rings := 6) -> void:
	var previous := PackedVector3Array()
	for j in rings + 1:
		var row := PackedVector3Array()
		var lat := PI * j / rings - PI * .5
		for i in segments:
			var a := TAU * i / segments
			row.append(center + Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat)) * size)
		if j > 0:
			var color := paint.darkened(.26 * (1. - float(j) / rings))
			for i in segments:
				var k := (i + 1) % segments
				if j > 1:
					_tri(previous[i], previous[k], row[k], color)
				if j < rings:
					_tri(previous[i], row[k], row[i], color)
		previous = row


func _arm(knots: Array[Vector3], side: float) -> void:
	var points := PackedVector3Array()
	var last := knots.size() - 1
	for i in last:
		for t in [0., .5]:
			var pos := knots[i].cubic_interpolate(
				knots[i + 1], knots[maxi(0, i - 1)], knots[mini(last, i + 2)], t
			)
			points.append(pos * Vector3(side, 1, 1))
	points.append(knots[last] * Vector3(side, 1, 1))
	var previous := PackedVector3Array()
	var up := Vector3(0, .81, .586)
	for i in points.size():
		var tangent := (
			(points[mini(points.size() - 1, i + 1)] - points[maxi(0, i - 1)]).normalized()
		)
		var lateral := up.cross(tangent).normalized()
		up = tangent.cross(lateral).normalized()
		var radius := 4.15 - 3.67 * float(i) / (points.size() - 1)
		var row := PackedVector3Array()
		for j in 8:
			row.append(points[i] + up.rotated(tangent, TAU * j / 8.) * radius)
		if i > 0:
			for j in 8:
				var next := (j + 1) % 8
				var paint := ROSE if j == 7 or j == 0 else PLUM
				if j == 2:
					paint = BLUSH
				_quad(previous[j], row[j], row[next], previous[next], paint)
			if i % 2 == 0 and i < points.size() - 2:
				_oval(points[i] + up * radius, Vector3.ONE * radius * .33, BLUSH, 5, 3)
		previous = row
