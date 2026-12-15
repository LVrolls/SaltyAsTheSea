extends Node3D
## Ship's desk fittings, in millimetres. Each pickable prop is baked into one mesh.
## The quill's local origin is the point of the nib. The glass turns about its centre.

const PATINA := preload("res://art/stationery/patina.gdshader")
const BRASS := Color("dfa151")
const GOLD := Color("face77")
const BRONZE := Color("885122")
const LIGHT := Color("fff2b9")
const IVORY := Color("ffeed3")
const INK := Color("100e1b")
const TEAL := Color("155960")

var reading_glass: MeshInstance3D
var coin_rest: Array[Transform3D] = []
var _tool: SurfaceTool
var _frame := Transform3D.IDENTITY
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1497
	_start()
	_book(119, 139, 52, Color("853c24"), false)
	_frame = Transform3D(Basis(Vector3.UP, -0.23), Vector3(7, 52, -8))
	_book(112, 136, 33, Color("442320"), false)
	_frame = Transform3D(Basis(Vector3.UP, -0.07), Vector3(-3, 85, 9))
	_book(106, 130, 43, Color("174560"), true)
	_finish("Books", Vector3(744, 0, -390), Vector3(0, 9, 0), 0.7)
	_start()
	_spyglass()
	_finish("Spyglass", Vector3(746, 153, -410), Vector3(0, -49, 3.75), 0.34)
	_start()
	_bottle()
	_finish("Inkwell", Vector3(706, 0, -72), Vector3(0, 13, 0), 0.21)
	_start()
	_feather()
	_finish("Quill", Vector3(706, 66, -72), Vector3(0, -30, 0), 0.68)
	_start()
	for at in [Vector3(-19, 0, -14), Vector3(14, 0, -15), Vector3(0, 3.2, -14), Vector3(-7, 0, 17)]:
		_frame = Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, 2.0)), at)
		coin_rest.append(_frame)
		_coin()
	_finish("Coins", Vector3(683, 0, 53), Vector3.ZERO, 0.35)
	_reading_glass()
	_tool = null


# Keep the combined object for picking at rest. During a passage the same
# four coins can slide and spin independently in one instanced draw.
func loose_change() -> MultiMeshInstance3D:
	_start()
	_coin()
	_tool.index()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _tool.commit()
	_tool = null
	batch.instance_count = coin_rest.size()
	var coins := MultiMeshInstance3D.new()
	coins.multimesh = batch
	coins.material_override = $Coins.material_override
	coins.transform = transform * $Coins.transform
	return coins


## Turned brass frame and a lacquered handle on the same spindle.
func _reading_glass() -> void:
	_start()
	_turn(
		[
			[-11, 51, BRONZE],
			[-11, 57, BRASS],
			[-9, 60, GOLD],
			[-6, 60, BRONZE],
			[-4, 59, TEAL],
			[4, 59, BRONZE],
			[6, 60, BRASS],
			[9, 60, LIGHT],
			[11, 58, GOLD],
			[11, 55, BRONZE],
			[10, 54, LIGHT],
			[10, 52, BRASS],
			[7, 50, BRONZE],
			[-11, 51, BRONZE]
		],
		64
	)
	var rose := Color("853619")
	_frame = Transform3D(Basis(Vector3.BACK, -PI * .5), Vector3.ZERO)
	_turn(
		[
			[56, 10, BRONZE],
			[66, 11, GOLD],
			[69, 11, BRASS],
			[71, 7, BRONZE],
			[79, 7, GOLD],
			[80, 12, BRASS],
			[86, 12, BRONZE],
			[87, 13, GOLD],
			[91, 13, BRONZE],
			[94, 10, rose],
			[114, 9, rose],
			[159, 13, rose],
			[179, 12, BRONZE],
			[180, 13, GOLD],
			[184, 13, TEAL],
			[194, 12, GOLD],
			[197, 12, BRASS],
			[200, 8, BRONZE],
			[202, 0, BRASS]
		],
		24
	)
	for y in [99., 103., 162., 166.]:
		_band(y, 10.5 if y < 110 else 13.2, 1.6, GOLD, 24)
	_finish("Loupe", Vector3(-354, 13.5, -527), Vector3(0, -10, 0), .28)
	reading_glass = get_node("Loupe")
	var lens := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(102, 102)
	lens.position.y = 5.
	lens.mesh = disc
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://game/crystal.gdshader")
	lens.material_override = glass
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reading_glass.add_child(lens)


func on_glass(eye: Vector3, dir: Vector3) -> bool:
	var at = Plane(Vector3.UP, reading_glass.position.y).intersects_ray(eye, dir)
	if at == null:
		return false
	var p := reading_glass.to_local(at)
	return p.length() < 63. or (p.x > 52. and p.x < 205. and absf(p.z) < 18.)


func _start() -> void:
	_frame = Transform3D.IDENTITY
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(label: String, pos: Vector3, angles: Vector3, roughness: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = PATINA
	material.set_shader_parameter("finish", roughness)
	material.set_shader_parameter("translucent", label == "Quill")
	_tool.index()
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = _tool.commit()
	obj.material_override = material
	obj.position = pos
	obj.rotation_degrees = angles
	add_child(obj)


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_tool.set_normal(_frame.basis * normal)
	_tool.set_color(color)
	_tool.set_uv(Vector2.RIGHT if color in [BRONZE, BRASS, GOLD, LIGHT] else Vector2.ZERO)
	_tool.add_vertex(_frame * a)
	_tool.add_vertex(_frame * b)
	_tool.add_vertex(_frame * c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(a, c, d, color)


func _radial(radius: float, angle: float, y: float) -> Vector3:
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)


# Each entry is a turning station: axial distance, radius, finish to the next station.
func _turn(profile: Array, sides := 40) -> void:
	for n in sides:
		var a := TAU * float(n) / sides
		var b := TAU * float(n + 1) / sides
		for i in range(profile.size() - 1):
			var p: Array = profile[i]
			var q: Array = profile[i + 1]
			var v := _radial(p[1], a, p[0])
			var w := _radial(q[1], b, q[0])
			if p[1] > 0:
				_tri(v, _radial(p[1], b, p[0]), w, p[2])
			if q[1] > 0:
				_tri(v, w, _radial(q[1], a, q[0]), p[2])


func _band(y: float, radius: float, width: float, color: Color, sides := 40) -> void:
	var start := y - width * 0.5
	var end := y + width * 0.5
	_turn(
		[
			[start, radius - 1.8, color],
			[start, radius, color],
			[end, radius, color],
			[end, radius - 1.8, color]
		],
		sides
	)


# Bevelled cover, with the edges rolled over onto the side of each board.
func _cover(x: float, z: float, y: float, color: Color) -> void:
	var ring := [
		Vector3(-x + 4, y, -z),
		Vector3(x - 4, y, -z),
		Vector3(x, y, -z + 4),
		Vector3(x, y, z - 4),
		Vector3(x - 4, y, z),
		Vector3(-x + 4, y, z),
		Vector3(-x, y, z - 4),
		Vector3(-x, y, -z + 4)
	]
	for i in 8:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 8]
		var u := a * Vector3(.989, 1, .991) + Vector3.UP * 4.6
		var v := b * Vector3(.989, 1, .991) + Vector3.UP * 4.6
		_quad(a, b, b + Vector3.UP * 3.4, a + Vector3.UP * 3.4, color.darkened(.17))
		_quad(a + Vector3.UP * 3.4, b + Vector3.UP * 3.4, v, u, color.lightened(.13))
		_tri(Vector3(0, u.y, 0), u, v, color)
		_tri(Vector3(0, y, 0), b, a, color.darkened(.43))


func _fillet(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var edge := Vector3.UP.cross(b - a).normalized() * width * .5
	_quad(a - edge, b - edge, b + edge, a + edge, color)


func _rose(center: Vector3, radius: float) -> void:
	for i in 16:
		var a := i * PI / 8
		var arm := radius if i % 4 == 0 else (radius * .7 if i % 2 == 0 else radius * .43)
		var point := center + _radial(arm, a, 0)
		_tri(center, point, center + _radial(radius * .2, a + PI / 16, 0), GOLD)
		_tri(center, center + _radial(radius * .2, a - PI / 16, 0), point, BRONZE)
	for i in 40:
		_fillet(
			center + _radial(radius * .76, i * TAU / 40, -.1),
			center + _radial(radius * .76, (i + 1) * TAU / 40, -.1),
			radius * .044,
			BRASS
		)


func _book(x: float, z: float, height: float, color: Color, gilded: bool) -> void:
	_cover(x, z, 0, color)
	_cover(x, z, height - 4.6, color)
	# Uneven, foxed signatures between the boards.
	for i in range(4, int(height) - 4):
		var edge := Color("e7c38a").darkened(_rng.randf_range(0, .17))
		if i % 6 == 0 or i == 5 or i == height - 6:
			edge = Color("b08554")
		var rx := x - 4
		var rz := z - 4
		var a := Vector3(rx, i, rz)
		var b := Vector3(-rx, i, rz)
		_quad(a, b, b + Vector3.UP, a + Vector3.UP, edge)
		_quad(
			b * Vector3(1, 1, -1),
			a * Vector3(1, 1, -1),
			a * Vector3(1, 1, -1) + Vector3.UP,
			b * Vector3(1, 1, -1) + Vector3.UP,
			edge
		)
		var c := Vector3(rx, i, -rz)
		_quad(c, a, a + Vector3.UP, c + Vector3.UP, edge)
	# Rounded spine and raised binding cords.
	for j in 12:
		var p := Vector3(-x - 10 * sin(j * PI / 12), height * (.5 - .5 * cos(j * PI / 12)), z)
		var q := Vector3(
			-x - 10 * sin((j + 1) * PI / 12), height * (.5 - .5 * cos((j + 1) * PI / 12)), z
		)
		var back := Vector3.FORWARD * z * 2
		_quad(p, p + back, q + back, q, color)
		_tri(Vector3(-x + 5, height / 2, z), p, q, color.darkened(.26))
		for k in [-.83, -.55, .54, .82]:
			var delta := Vector3(-1.7, 0, z * (k - 1))
			var rib := Vector3.FORWARD * 5
			_quad(p + delta, p + delta + rib, q + delta + rib, q + delta, BRASS)
	for sign_x in [-1.0, 1.0]:
		for sign_z in [-1.0, 1.0]:
			var corner := Vector3(sign_x * (x - 1), height + .1, sign_z * (z - 1))
			var across: Vector3 = Vector3.RIGHT * -sign_x
			var depth: Vector3 = Vector3.BACK * -sign_z
			var a := corner + across * 26
			var b := corner + depth * 26
			var c := corner + depth * 4
			var d := corner + across * 4
			_quad(a, b, c, d, GOLD if sign_x * sign_z > 0 else BRASS)
			for pair in [[a, d], [b, c], [c, d]]:
				_quad(
					pair[0], pair[1], pair[1] + Vector3.DOWN * 5, pair[0] + Vector3.DOWN * 5, BRASS
				)
			if gilded:
				var mark := corner + (across + depth) * 21
				_rose(mark + Vector3.UP * .25, 10)
				for inset in [11, 15]:
					var start: Vector3 = corner + (across + depth) * inset
					_fillet(start, start + across * (x - inset), 1.35, BRASS)
					_fillet(start, start + depth * (z - inset), 1.35, BRASS)
	if gilded:
		_rose(Vector3(-22, height + .35, 68), 36)
		var tip := Vector3(25, 20, z + 17)
		_quad(
			Vector3(18, 24, z - 4),
			Vector3(36, 24, z - 4),
			tip + Vector3.RIGHT * 18,
			tip,
			Color("bb321e")
		)
		_tri(tip, tip + Vector3.RIGHT * 18, tip + Vector3(8, -18, 14), Color("972719"))


func _spyglass() -> void:
	_frame.basis = Basis(Vector3.BACK, -PI / 2)
	_turn(
		[
			[-132, 0, TEAL],
			[-132, 10, BRONZE],
			[-135, 11, GOLD],
			[-135, 16, BRASS],
			[-132, 17, BRONZE],
			[-126, 17, BRASS],
			[-124, 13, GOLD],
			[-72, 13, BRONZE],
			[-72, 17, BRASS],
			[-68, 17, GOLD],
			[-67, 16, BRASS],
			[-25, 16, BRONZE],
			[-25, 21, BRASS],
			[-22, 24, GOLD],
			[-18, 24, BRONZE],
			[-17, 23, Color("712d19")],
			[95, 23, BRONZE],
			[97, 25, GOLD],
			[100, 25, BRASS],
			[109, 25, BRONZE],
			[110, 28, BRASS],
			[118, 31, GOLD],
			[121, 31, BRASS],
			[130, 31, LIGHT],
			[132, 29, BRONZE],
			[132, 25, INK],
			[125, 25, TEAL],
			[129, 15, Color("213547")],
			[130, 0, INK]
		]
	)
	for h in [-118, -114, -79, -76]:
		_band(h, 13.6, 1.5, BRONZE)
	for h in [-62, -57, -33]:
		_band(h, 16.6, 2, BRONZE)
	for h in [-13, -8, 87, 92]:
		_band(h, 23.3, 2, GOLD)
	_band(123, 31.3, 2, BRONZE)
	_band(105, 25.5, 2, BRONZE)
	# Inlaid diagonal stitches down the barrel.
	for row in 18:
		for j in 8:
			var a := row * TAU / 18.0
			var b := (row + 1) * TAU / 18.0
			var h := -5 + 11 * j
			var p := _radial(23.35, a, h)
			var q := _radial(23.35, b, h + 6)
			_quad(p, q, q + Vector3.UP * 1.2, p + Vector3.UP * 1.2, Color("9f5b35"))
	for i in 6:
		var a := 2.4 + i * .18
		var b := a + .185
		_quad(
			_radial(21, a, 127.7),
			_radial(21, b, 127.7),
			_radial(18, b, 128.8),
			_radial(18, a, 128.8),
			Color("8fc5bd")
		)


func _bottle() -> void:
	# A stepped brass plinth, deep-cut glass body and open ink reservoir.
	var glass := Color("123741")
	var edge := Color("518680")
	_turn(
		[
			[0, 45, BRASS],
			[3, 48, BRONZE],
			[6, 48, GOLD],
			[8, 44, BRONZE],
			[11, 42, edge],
			[18, 47, glass],
			[48, 47, TEAL],
			[56, 44, edge],
			[63, 33, glass],
			[65, 24, BRONZE],
			[68, 25, BRASS],
			[70, 22, GOLD],
			[70, 0, BRASS]
		],
		10
	)
	_turn(
		[
			[66, 22, BRASS],
			[75, 21, GOLD],
			[78, 24, BRONZE],
			[82, 24, GOLD],
			[84, 22, LIGHT],
			[84, 17, BRONZE],
			[81, 15, INK],
			[73, 15, INK],
			[73, 0, INK]
		],
		24
	)
	_band(17, 47.7, 2.8, BRASS, 10)
	_band(47, 47.7, 1.6, BRASS, 10)
	for i in 10:
		var a := i * TAU / 10
		var b := (i + 1) * TAU / 10
		var low := _radial(47.35, a, 21)
		var high := _radial(47.35, a, 44)
		var mid := _radial(46.5, (a + b) / 2.0, 32.5)
		_tri(low, _radial(47.35, b, 21), mid, Color("0c212f"))
		_tri(high, low, mid, TEAL)
		_tri(mid, _radial(47.35, b, 44), high, glass)
		_tri(mid, _radial(47.35, b, 21), _radial(47.35, b, 44), edge.darkened(.17))


func _coin() -> void:
	_turn(
		[
			[0, 0, BRONZE],
			[0, 15, BRONZE],
			[.6, 16, BRASS],
			[2.5, 16, LIGHT],
			[3.2, 15, GOLD],
			[3.2, 13, BRONZE],
			[2.7, 12, BRASS],
			[2.7, 0, GOLD]
		],
		24
	)
	_rose(Vector3(0, 3.2, 0), 11)


func _feather() -> void:
	# The spine and the vanes share an arc. Shorter adjacent barbs form splits.
	var previous := Vector3.ZERO
	var tip := Color("c4ac8e")
	for i in 96:
		var t := (i + 1) / 96.0
		var spine := Vector3(40 * t + 42 * t * t, 288 * t, -36 * sin(PI * t))
		var radius := 3.2 - 2.95 * t
		var prior_radius := radius + .031
		var color := BRASS if i < 11 else IVORY
		for j in 6:
			var a := j * TAU / 6
			var b := (j + 1) * TAU / 6
			_quad(
				previous + _radial(prior_radius, a, 0),
				previous + _radial(prior_radius, b, 0),
				spine + _radial(radius, b, 0),
				spine + _radial(radius, a, 0),
				color
			)
		previous = spine
		if i < 15:
			continue
		for side in [-1.0, 1.0]:
			var u := (i - 15) / 81.0
			var width := pow(sin(PI * pow(u, .73)), .76) * (33 if side > 0 else 27)
			if (side > 0 and i in [20, 31, 53, 75]) or (side < 0 and i in [22, 42, 58, 61, 80]):
				width *= .44
			width *= _rng.randf_range(.95, 1.05)
			var outward := Vector3(side * width + 9 * (1.0 - u), 33 * (1.0 - u), -width * .07)
			var root := spine - Vector3(0, .4, .6)
			var mid := root + outward * .53 + Vector3(0, -2, 1.8)
			var edge := root + outward
			var tint := IVORY.lerp(tip, _rng.randf_range(.0, .47) + (.2 if side < 0 else 0.0))
			var step := Vector3(.2, 4.3, 0)
			_quad(root, mid, mid + step, root + step, tint)
			_quad(mid, edge, edge + Vector3.UP * 4.1, mid + step, tint.lightened(.39))
