extends Node3D
## A painted tabletop sloop. +X is the bow. The local origin is the foot of the coin.

const BRASS := Color("#cb8e37")
const GOLD := Color("#ffdb81")
const BRONZE := Color("#80441f")
const INK := Color("#281a17")
const TEAK := Color("#844024")
const ENAMEL := Color("#16454c")
const RED := Color("#d92b1b")
const CREAM := Color("#ffefc5")
const TIP := Vector3(4, 67, 0)
const STEM := Vector3(32, 21, 0)

var _surface := SurfaceTool.new()


func _ready() -> void:
	# Bake all the little brass and wood details into a single draw call.
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_coin()
	_hull()
	_rig()
	_sails()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.62
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var model := MeshInstance3D.new()
	model.mesh = _surface.commit()
	model.material_override = finish
	add_child(model)
	_surface = null


# Godot uses clockwise faces. Keep normal direction consistent across the curved strips.
func _triangle(a: Vector3, b: Vector3, c: Vector3, paint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_surface.set_normal(normal)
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
	for i in 8:
		var a := TAU * i / 8.0
		var apex := _radial(a, 19.2 if i % 2 == 0 else 15.4, 3.48)
		var center := Vector3(0, 3.5, 0)
		_triangle(center, _radial(a - 0.3, 8, 3.5), apex, BRASS)
		_triangle(center, apex, _radial(a + 0.3, 8, 3.5), GOLD)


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
	_spar(Vector3(16, 13.5, 0), STEM, 1, TEAK)
	_spar(Vector3(4, 13, 0), TIP, 1, INK)
	_spar(Vector3(4, 66, -4), TIP + Vector3.UP, 1.5, GOLD)
	_spar(Vector3(4, 59, 0), STEM, 0.46, INK)
	for side in [-1, 1]:
		_spar(Vector3(4, 52, 0), Vector3(-13, 14, side * 9), 0.29, INK)
	_spar(Vector3(-23, 17, -5), Vector3(4, 59, 0), 0.37, INK)
	_spar(Vector3(-22, 16.8, 9), Vector3(5, 16.8, 0), 0.85, TEAK)
	_spar(Vector3(-22, 53, 3.5), Vector3(5, 58, 0), 0.85, INK)
	_quad(TIP, TIP + Vector3(-7, 0.5, -1), TIP + Vector3(-7, -5, -1), TIP + Vector3(0, -5, 0), RED)
	_triangle(TIP + Vector3(-7, -5, -1), TIP + Vector3(-7, 0.5, -1), TIP + Vector3(-18, -2, 1), RED)


# u goes from mast to outer corner, v from foot to head.
func _cloth(u: float, v: float, jib: bool) -> Vector3:
	var foot: Vector3
	var head: Vector3
	if jib:
		foot = Vector3(6, 17.5, 1.8).lerp(Vector3(29, 21, 0), u)
		head = Vector3(6, 53, 0).lerp(Vector3(7, 53, 0), u)
	else:
		foot = Vector3(3, 17.5, 0).lerp(Vector3(-21, 17.5, 9), u)
		head = Vector3(3, 57.8, 0).lerp(Vector3(-21, 52.5, 3.5), u)
	var curve := sin(PI * u) * (1.0 - v * 0.85)
	var p := foot.lerp(head, v)
	p.z += sin(PI * u) * 1.85 * (1.0 - v) if jib else curve * 7.0
	p.y += sin(PI * u) * 1.4
	p.x += sin(PI * v) * (1.8 if jib else 2.8)
	return p


func _sails() -> void:
	for jib in [false, true]:
		for i in 12:
			var u := i / 12.0
			var end := (i + 1) / 12.0
			var cloth: Color = CREAM if jib else RED
			cloth = cloth.darkened(pow(u, 3.0) * 0.29)
			for j in 9:
				var t := j / 9.0
				var top := (j + 1) / 9.0
				var a := _cloth(u, t, jib)
				var b := _cloth(end, t, jib)
				var c := _cloth(end, top, jib)
				var d := _cloth(u, top, jib)
				if jib:
					_quad(a, d, c, b, cloth)
				else:
					_quad(a, b, c, d, cloth)
			_spar(_cloth(u, 0.055, jib), _cloth(end, 0.055, jib), 0.62, BRASS if jib else GOLD)
	# Four-point compass motif painted on the red mainsail.
	for side in [-1, 1]:
		var lift := Vector3(0, 0, 0.68 * side)
		var center := _cloth(0.52, 0.49, false) + lift
		for i in 8:
			var a := i * TAU / 8.0
			var b := (i + 1) * TAU / 8.0
			var radius_a := 0.079 if i % 2 else 0.295
			var radius_b := 0.295 if i % 2 else 0.079
			var left := _cloth(0.52 + cos(a) * radius_a, 0.49 + sin(a) * radius_a, false)
			var right := _cloth(0.52 + cos(b) * radius_b, 0.49 + sin(b) * radius_b, false)
			_triangle(center, left + lift, right + lift, CREAM)
