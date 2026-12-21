extends SubViewport
## Orthographic portrait of the rolled manuscript. All copies use one mesh.
## Only the manuscript in motion needs to be rendered again.
const Stock = preload("res://ui/chart_rack.gdshader")
const Face = preload("res://art/type/NotoSerifCJK-Bold.otf")
const ROLL := Vector2(248, 128)
const DYES := [
	"425566", "215871", "456977", "9b4824", "174f52", "325c3a", "9c3730", "26715d", "842621"
]
const GOLD := Color("edaf57")
const ANTIQUE := Color("946037")
const EDGE := Color("ffeeac")
const RED := Color("ae2119")
const RUBY := Color("771712")
const PAPER := Color("f3d397")
const CORD := Color("e4a54c")
const SECTIONS := 48
var _model := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _press := SubViewport.new()
var _art := Node2D.new()
var _title := ""
var _vertical := false
var _last := Vector4.INF


class Turning:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var parts := PackedVector2Array()
	var indices := PackedInt32Array()

	func _point(p: Vector3, n: Vector3, ink: Color, kind: int, at := Vector2.ZERO) -> void:
		vertices.append(p)
		normals.append(n)
		colors.append(ink)
		parts.append(Vector2(kind, 0.))
		uv.append(at)

	func _join(start: int, columns: int) -> void:
		for i in range(start + columns, vertices.size(), columns):
			for j in columns - 1:
				var a := i + j - columns
				var b := i + j
				indices.append(a)
				indices.append(b)
				indices.append(a + 1)
				indices.append(a + 1)
				indices.append(b)
				indices.append(b + 1)

	func _radial(a: float) -> Vector3:
		return Vector3(0., sin(a), cos(a))

	func _paper() -> void:
		# One continuous spiral. The deckled edge shows each turn and its shadow.
		var edge := PackedVector3Array()
		var total := SECTIONS * 6
		var start := vertices.size()
		for i in total + 1:
			var t := float(i) / total
			var a := (1. - t) * TAU * 6. - 1.13
			var n := _radial(a)
			var radius := 11. + 20. * t
			var seam := 1. - smoothstep(0., 7., float(total - i))
			for j in 9:
				var x := (j - 4) * 22.
				var edge_lift := pow(absf(x / 88.), 6.)
				var d := .3 * sin(3. * a + x) + .25 * cos(5. * a - x)
				x += edge_lift * (d + .34 * sin(.7 * a))
				var r := radius + d * .32 + seam * (.5 + edge_lift * 2.5)
				var p := Vector3.RIGHT * x + n * r
				_point(p, n, PAPER, 0, Vector2(x, a * 30.))
				if j == 0 or j == 8:
					edge.append(p)
		_join(start, 9)
		for side in 2:
			start = vertices.size()
			for i in total + 1:
				var p := edge[2 * i + side]
				var n := Vector3.RIGHT * (side * 2. - 1.)
				var step := Vector3(0., p.y, p.z).normalized()
				_point(p - step * 3.36, n, Color("693516"), 1)
				_point(p - step * 2.26, n, Color("d3a368"), 1)
				_point(p, n, Color("ffe6a8"), 1)
			_join(start, 3)
		start = vertices.size()
		for j in 9:
			var p := vertices[9 * total + j]
			var normal := _radial(-1.13 - PI * .5)
			_point(p, normal, Color("fbe1ac"), 1)
			_point(p - _radial(-1.13) * 2.85, normal, Color("683517"), 1)
		_join(start, 2)

	func _finial(side: float) -> void:
		# Shoulder, flange, bronze bead, neck and polished terminal button.
		var profile := [
			[80., 10., ANTIQUE],
			[89., 10., ANTIQUE],
			[89., 14., GOLD],
			[90., 16., EDGE],
			[92., 16., GOLD],
			[93., 14., ANTIQUE],
			[94., 13., ANTIQUE],
			[95., 13., EDGE],
			[96., 15., GOLD],
			[97., 16., GOLD],
			[99., 16., GOLD],
			[101., 13., GOLD],
			[102., 10., ANTIQUE],
			[104., 9., ANTIQUE],
			[105., 10., GOLD],
			[106., 10., EDGE],
			[107., 8., ANTIQUE],
			[108., 8., GOLD],
			[110., 9., GOLD],
			[112., 8., GOLD],
			[114., 5.5, EDGE],
			[115., 2., GOLD],
			[115., 0., ANTIQUE]
		]
		var start := vertices.size()
		for i in profile.size():
			var lower: Array = profile[maxi(0, i - 1)]
			var upper: Array = profile[mini(profile.size() - 1, i + 1)]
			var tangent := Vector2(upper[0] - lower[0], upper[1] - lower[1]).normalized()
			var row: Array = profile[i]
			for j in SECTIONS + 1:
				var n := _radial(TAU * j / SECTIONS)
				var axis := Vector3.RIGHT * side
				_point(axis * row[0] + n * row[1], n * tangent.x - axis * tangent.y, row[2], 2)
		_join(start, SECTIONS + 1)

	func _binding() -> void:
		var start := vertices.size()
		for i in SECTIONS + 1:
			var a := TAU * i / SECTIONS
			var n := _radial(a)
			for row in [
				[-13., RUBY],
				[-11., RED],
				[-9., CORD],
				[-8., RED],
				[8., RED],
				[9., CORD],
				[11., RED],
				[13., RUBY]
			]:
				var x: float = 37. + row[0] + .92 * sin(2. * a)
				_point(Vector3.RIGHT * x + n * 31.6, n, row[1], 3, Vector2(x, a * 31.6))
		_join(start, 8)
		for s in [-1., 1.]:
			var line := PackedVector3Array()
			for i in SECTIONS + 1:
				var a := TAU * i / SECTIONS
				line.append(Vector3.RIGHT * (37. + s * (4. + 2.6 * sin(a))) + _radial(a) * 33.3)
			_twine(line, 2.1, CORD)
			# Loose ends leave the knot beneath the stamped wax.
			line.clear()
			for i in 21:
				var t := i * .05
				line.append(
					Vector3(
						37. + s * (30. * t - 8. * sin(TAU * t)),
						-8. - t * (47. - 4. * s),
						31. - t * t * 16.
					)
				)
			_twine(line, 2.25, CORD)
			var end := line[-1]
			var axis := (end - line[-2]).normalized()
			_twine(PackedVector3Array([end - axis * 4., end]), 2.72, RED)

	func _twine(line: PackedVector3Array, radius: float, tint: Color) -> void:
		var start := vertices.size()
		var length := 0.
		for i in line.size():
			var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var u := along.cross(Vector3.RIGHT).normalized()
			var v := u.cross(along)
			if i > 0:
				length += line[i].distance_to(line[i - 1])
			for j in 11:
				var a := TAU * j / 10.
				var n := u * cos(a) + v * sin(a)
				_point(line[i] + radius * n, n, tint, 4, Vector2(a, length))
		_join(start, 11)

	func _stamp() -> void:
		var hub := Vector3(37., -1., 35.)
		var start := vertices.size()
		# Uneven pool of wax, rounded lip, incuse ring and an eight-point wind rose.
		for row in [
			[0., -5., -1., RUBY],
			[18., -4., -.5, RUBY],
			[22., -.8, .1, RUBY],
			[21., 1.5, .42, RED],
			[19., 3.4, .96, Color("d63219")],
			[17., 3.6, 1., RED],
			[15., 1.6, .62, RUBY],
			[14., 3., 1., RED],
			[12.7, 2., .8, RUBY],
			[0., 2., 1., RED]
		]:
			for i in SECTIONS + 1:
				var a := TAU * i / SECTIONS
				var u := Vector3(cos(a), sin(a), 0.)
				var lump := (
					(.81 * sin(a * 5.) + .42 * cos(a * 8.) + .56 * sin(a * 3.))
					if row[0] > 16
					else 0.
				)
				var n: Vector3 = (u * (1. - absf(row[2])) + Vector3.BACK * row[2]).normalized()
				_point(hub + u * (row[0] + lump) + Vector3.BACK * row[1], n, row[3], 5)
		_join(start, SECTIONS + 1)
		start = vertices.size()
		for i in 17:
			var a := TAU * i / 16.
			var u := Vector3(cos(a), sin(a), 0.)
			var r := 12.4 if i % 4 == 0 else (8.7 if i % 2 == 0 else 4.1)
			_point(
				hub + u * r + Vector3.BACK * 2.6, Vector3.BACK, GOLD if i % 2 == 0 else ANTIQUE, 2
			)
			_point(hub + Vector3.BACK * 5.4, (Vector3.BACK + u * .37).normalized(), EDGE, 2)
		_join(start, 2)

	func make() -> ArrayMesh:
		_paper()
		_finial(-1.)
		_finial(1.)
		_binding()
		_stamp()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = parts
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var shape := ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return shape


func build(shape: ArrayMesh, title: String, id: int) -> void:
	_title = title
	transparent_bg = true
	own_world_3d = true
	gui_disable_input = true
	size = Vector2i(ROLL * 2.)
	msaa_3d = Viewport.MSAA_2X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ROLL.y
	camera.position.z = 460.
	add_child(camera)
	_press.size = Vector2i(340, 160)
	_press.disable_3d = true
	_press.gui_disable_input = true
	_press.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_press)
	_press.add_child(_art)
	_art.draw.connect(_letter)
	_mat.shader = Stock
	_mat.set_shader_parameter("dye", Color(DYES[id]))
	_mat.set_shader_parameter("band", _press.get_texture())
	_model.mesh = shape
	_model.material_override = _mat
	_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_model)
	pose(false, 0., 0., 0.)


func _letter() -> void:
	var ink := Color("193b40")
	var copper := Color("a5481f")
	_art.draw_rect(Rect2(0, 0, 340, 160), Color("ffedbb"))
	_art.draw_rect(Rect2(6, 7, 328, 146), ink, false, 4.)
	_art.draw_rect(Rect2(13, 14, 314, 132), copper, false, 2.)
	for x in [13, 327]:
		for y in [14, 146]:
			_art.draw_circle(Vector2(x, y), 7., copper)
	for i in 3:
		var pos := Vector2(76. + 94. * i, 80. + [2., -1., 1.][i])
		var angle: float = [.019, -.034, -.014][i]
		if _vertical:
			angle -= PI * .5
		_art.draw_set_transform(pos, angle, Vector2(1., 1.08))
		_art.draw_string(
			Face, Vector2(-43., 30.), _title[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 86, ink
		)
	_art.draw_set_transform(Vector2.ZERO)


func pose(vertical: bool, tilt: float, raise: float, spin: float) -> void:
	var target := Vector4(float(vertical), tilt, raise, spin)
	if target == _last:
		return
	_last = target
	if vertical != _vertical:
		_vertical = vertical
		_mat.set_shader_parameter("stowed", vertical)
		_art.queue_redraw()
		_press.render_target_update_mode = SubViewport.UPDATE_ONCE
	_model.rotation = Vector3(.035 + raise * .077 + spin, .42 - .21 * raise, 0.)
	_mat.set_shader_parameter("raised", raise)
	_mat.set_shader_parameter("tilt", tilt)
	render_target_update_mode = SubViewport.UPDATE_ONCE
