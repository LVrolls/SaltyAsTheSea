extends Node3D
## Three small map markers, cast once and instanced in millimetres on the chart.

const GILT := Color("#ffe68b")
const BRASS := Color("#d18a32")
const BRONZE := Color("#733519")
const CORAL := Color("#ff543d")
const JADE := Color("#24d3b5")
const HONEY := Color("#ffb625")
const COLORS := [CORAL, JADE, HONEY]
const SHADOW := 3

var _batches: Array[MultiMesh] = []
var _last: Array = []
var _surface := SurfaceTool.new()


func sync(items: Array) -> void:
	if items == _last:
		return
	if _batches.is_empty():
		_cast_pieces()
	# A dragged marker may be edited in-place by the chart.
	_last = items.duplicate(true)
	var groups := [[], [], [], []]
	for marker: Dictionary in items:
		var kind: int = marker.kind
		if kind >= 0 and kind < COLORS.size():
			groups[kind].append(marker.at)
			groups[SHADOW].append(marker.at + Vector3.UP * .24)
	for k in groups.size():
		var batch := _batches[k]
		var count: int = groups[k].size()
		if count > batch.instance_count:
			batch.instance_count = nearest_po2(count)
		batch.visible_instance_count = count
		for j in count:
			batch.set_instance_transform(j, Transform3D(Basis.IDENTITY, groups[k][j]))


func _cast_pieces() -> void:
	var polish := ShaderMaterial.new()
	polish.shader = preload("res://art/instruments/aged_metal.gdshader")
	for kind in COLORS.size():
		_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_base(COLORS[kind])
		match kind:
			0: _pennant()
			1: _anchor()
			2: _reef()
		_surface.set_material(polish)
		_surface.index()
		_batch(_surface.commit(), ["Pennants", "Anchors", "Reefs"][kind])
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
	_surface.set_color(tint)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(a, b, c, tint)
	_tri(c, d, a, tint)


func _rod(a: Vector3, b: Vector3, r: float, tint: Color, sides := 8) -> void:
	var axis := (b - a).normalized()
	var radial := axis.cross(Vector3.BACK).normalized() * r
	for i in sides:
		var u := radial.rotated(axis, i * TAU / sides)
		var v := radial.rotated(axis, (i + 1) * TAU / sides)
		_quad(a + u, b + u, b + v, a + v, tint)
		_tri(a, a + u, a + v, tint)
		_tri(b, b + v, b + u, tint)


func _base(enamel: Color) -> void:
	# Knurled edge and a bright rim around the recessed coloured face.
	var radii := [13.5, 15., 15., 13.6, 12., 11., 9., 8.]
	var heights := [0., 1., 3.4, 4.7, 4.7, 4.1, 4.1, 4.3]
	var finish := [BRONZE, BRASS, GILT, BRASS, BRONZE, enamel, GILT]
	for i in 40:
		var a := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * i / 40)
		var b := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (i + 1) / 40)
		for j in finish.size():
			var low: Vector3 = Vector3.UP * heights[j]
			var high: Vector3 = Vector3.UP * heights[j + 1]
			_quad(a * radii[j] + low, b * radii[j] + low,
				b * radii[j + 1] + high, a * radii[j + 1] + high,
				BRONZE if j == 1 and i % 2 else finish[j])
		var top := Vector3.UP * 4.3
		_tri(top, top + a * 8, top + b * 8, enamel.darkened(.28))


# Tilt towards the observer for readability both seated and leaning over the map.
func _face(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, y, z - (y - 8.) * .32)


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
			_quad(outer_a, outer_b, inner_b, inner_a, CORAL)
			_rod(outer_a, outer_b, .6, GILT, 5)
	var star := _face(3, 36, 3.55)
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, i * PI / 4.)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, (i + 1) * PI / 4.)
		_tri(star + Vector3.BACK, star + a * (2 if i % 2 else 5),
			star + b * (5 if i % 2 else 2), GILT)


func _banner(u: float, side: float, inner: bool) -> Vector3:
	var h := 11.0 - 3.0 * u
	if inner:
		h = maxf(0., (u - .5625) / .4375) * 7.7
	var curve := sin(TAU * u)
	return _face(-5. + 31. * u, 35. + 1.7 * curve + side * h, 3. * curve)


func _anchor() -> void:
	_rod(_face(0, 4), _face(0, 11), 4., BRASS)
	_rod(_face(0, 8), _face(0, 34), 2.55, JADE)
	_rod(_face(-11, 28), _face(11, 28), 1.82, JADE)
	for i in 18:
		var a := TAU * i / 18.
		var b := TAU * (i + 1) / 18.
		_rod(_face(5 * cos(a), 38 + 5 * sin(a)), _face(5 * cos(b), 38 + 5 * sin(b)), 1.63, BRASS, 6)
	for s in [-1., 1.]:
		_rod(_face(9*s, 28), _face(11.5*s, 28), 2.3, GILT)
		var p := _face(0, 10)
		for i in range(1, 9):
			var angle := i * 1.28 / 8.
			var q := _face(s * 14.6 * sin(angle), 10 + 11 * (1 - cos(angle)))
			_rod(p, q, 2.05, JADE)
			p = q
		var tip := _face(15.5*s, 23.3)
		var outer := _face(18.4*s, 14.5)
		var inner := _face(9*s, 17)
		var ridge := _face(14*s, 17.5, 2.7)
		_tri(tip, outer, ridge, GILT)
		_tri(tip, ridge, inner, JADE)
		_tri(outer, inner, ridge, BRASS)
		_tri(tip, inner, outer, BRASS)


func _peak(foot: Vector3, tip: Vector3, radius: float, color: Color) -> void:
	# A six-sided amber crystal with a broken ridge and sunlit crown.
	var ridge := foot.lerp(tip, .49)
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.DOWN, i * TAU / 6.) * radius
		var b := Vector3.RIGHT.rotated(Vector3.DOWN, (i + 1) * TAU / 6.) * radius
		var p := ridge + a * .73 + Vector3.UP * (2.4 if i % 2 else -1.8)
		var q := ridge + b * .73 + Vector3.UP * (-1.8 if i % 2 else 2.4)
		_tri(foot + a, foot + b, p, color.darkened(.21))
		_tri(foot + b, q, p, color.lightened(.12))
		_tri(p, q, tip, GILT if i % 3 == 1 else color)


func _reef() -> void:
	_peak(Vector3(-1, 4, -3), Vector3(-4, 38, -9), 9., HONEY)
	_peak(Vector3(6, 4, 3), Vector3(12, 26, -1), 6.5, Color("#e96915"))
	_peak(Vector3(-6, 4, 4), Vector3(-11, 19, 3), 5.5, Color("#ffc342"))
