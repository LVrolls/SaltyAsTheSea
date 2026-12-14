extends Node3D
## A two-masted merchant brig seen across the water at dusk.
## Local drafting units are decimetres. Convert to the ship's millimetres on bake.

const WOOD := Color("#452626")
const TAR := Color("#261c22")
const OAK := Color("#673526")
const RAIL := Color("#d9a454")
const GOLD := Color("#ffe7a2")
const PORT := Color("#ffb145")
const ROPE := Color("#492923")
const BRIGHT := Color("#fff1be")
const CANVAS := Color("#e0b880")
const SHADE := Color("#94513a")
const FLAG := Color("#e83214")
const BOWSPRIT := Vector3(-75, 31, 0)
const FORE := Vector3(-24, 110, 0)
const MAIN := Vector3(17, 125, 0)

var pirate := false
var _surface := SurfaceTool.new()


func _ready() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hull()
	_mast(FORE, 64)
	_mast(MAIN, 70)
	_stays()
	_sail_plan()
	var mat := StandardMaterial3D.new()
	# Hand-coloured folds simulate canvas lit from behind, out of shadow-map range.
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var model := MeshInstance3D.new()
	model.name = "Merchant brig"
	model.mesh = _surface.commit()
	model.material_override = mat
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.scale = Vector3.ONE * 100.0
	add_child(model)
	_surface = null


func _tri(a: Vector3, b: Vector3, c: Vector3, shade: Color) -> void:
	_surface.set_color(shade)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: Color) -> void:
	_tri(a, b, c, shade)
	_tri(c, d, a, shade)


# Even the lines are solid, so the silhouette holds as the ship turns.
func _line(a: Vector3, b: Vector3, radius := 0.24, color := ROPE) -> void:
	var axis := (b - a).normalized()
	var edge := axis.cross(Vector3.BACK)
	if edge.length_squared() < .05:
		edge = axis.cross(Vector3.RIGHT)
	edge = edge.normalized() * radius
	var other := axis.cross(edge)
	_panel(a + edge, b + edge, b + other, a + other, color)
	_panel(a + other, b + other, b - edge, a - edge, color)
	_panel(a - edge, b - edge, b - other, a - other, color)
	_panel(a - other, b - other, b + edge, a + edge, color)


func _hull() -> void:
	# Sheer, beam and taper of each station. The stepped stern has a raised gallery.
	var stations := [
		Vector3(-60, 18, 0),
		Vector3(-54, 16, 7),
		Vector3(-45, 14, 12),
		Vector3(-32, 12, 15),
		Vector3(-10, 11, 16),
		Vector3(13, 12, 16),
		Vector3(32, 14, 15),
		Vector3(40, 18, 14),
		Vector3(55, 20, 12),
		Vector3(60, 21, 11)
	]
	for i in range(1, stations.size()):
		var a: Vector3 = stations[i - 1]
		var b: Vector3 = stations[i]
		var reflect_z := Vector3(1, 1, -1)
		_panel(a, b, b * reflect_z, a * reflect_z, OAK)
		for side in [1, -1]:
			var p := a * Vector3(1, 1, side)
			var q := b * Vector3(1, 1, side)
			var keel_a := Vector3(p.x * .79, -6, p.z * .66)
			var keel_b := Vector3(q.x * .79, -6, q.z * .66)
			var bilge_a := Vector3(p.x * .92, p.y * .29, p.z * 1.04)
			var bilge_b := Vector3(q.x * .92, q.y * .29, q.z * 1.04)
			_panel(keel_a, keel_b, bilge_b, bilge_a, TAR)
			_panel(bilge_a, bilge_b, q, p, Color("#211b2a") if pirate else WOOD)
			_line(bilge_a, bilge_b, .66, RAIL)
			_line(p.lerp(bilge_a, .35), q.lerp(bilge_b, .35), .74, OAK)
			_line(p, q, .72, Color("#e94426") if pirate else RAIL)
			_line(p + Vector3.UP * 2, q + Vector3.UP * 2, .44, TAR)
			for j in 3:
				var stanchion := p.lerp(q, j / 3.0)
				_line(stanchion, stanchion + Vector3.UP * 2, .34, WOOD)
			if p.x >= 40:
				for j in 3:
					var light := p.lerp(q, (j + .5) / 3.0) + Vector3(-1.2, -4.2, side * 0.75)
					_line(light, light + Vector3.UP * 2.6, .86, PORT)
	_panel(
		Vector3(60, 21, -11), Vector3(60, 21, 11), Vector3(47.4, -6, 7.26), Vector3(47.4, -6, -7.26), OAK
	)
	for i in 9:
		var x := -30.0 + 7.0 * i
		var z := 16.5 - maxf(absf(x + 4.0) - 16.0, 0.0) * .074
		_line(Vector3(x, 7, z), Vector3(x, 8.8, z), .95, TAR)
	_line(Vector3(-43, 14, 0), BOWSPRIT, 1.04, WOOD)
	_line(Vector3(-55, 9, 0), BOWSPRIT, .38)
	_line(Vector3(53, 19, 0), Vector3(56, 35, 0), .58)
	_pennant(Vector3(56, 35, 0), 10, 6)


func _mast(peak: Vector3, top: float) -> void:
	var deck := Vector3(peak.x, 11, 0)
	var crosstrees := Vector3(peak.x, top, 0)
	_line(deck, crosstrees, 1.22, TAR)
	_line(crosstrees, peak, .75, WOOD)
	_line(peak - Vector3.UP * 1.5, peak + Vector3.UP * .6, 1.16, RAIL)
	_line(crosstrees - Vector3.RIGHT * 4, crosstrees + Vector3.RIGHT * 4, 1.6, TAR)
	_pennant(peak, 18, 5.7)
	# Shrouds and ratlines in front of the lower courses.
	for side in [-1, 1]:
		var rail := Vector3(peak.x + 5, 13.5, side * 15)
		for offset in [-4, 0, 4]:
			_line(rail + Vector3.RIGHT * offset, crosstrees, .29)
		for i in range(1, 10):
			var center := rail.lerp(crosstrees, i / 15.0)
			var width := Vector3.RIGHT * (4.5 - i * .3)
			_line(center - width, center + width, .19)


func _pennant(peak: Vector3, width: float, height: float) -> void:
	for i in 6:
		var t := i / 6.0
		var u := (i + 1) / 6.0
		var a := peak + Vector3(width * t, -1 + sin(t * 5.0), sin(t * 8.0) * 2)
		var b := peak + Vector3(width * u, -1 + sin(u * 5.0), sin(u * 8.0) * 2)
		_panel(
			a,
			b,
			b - Vector3.UP * height * (1.0 - u * .64),
			a - Vector3.UP * height * (1.0 - t * .64),
			(Color("#ff3522") if pirate else FLAG).darkened(.23 * sin(t * PI))
		)


func _stays() -> void:
	_line(FORE - Vector3.UP * 9, BOWSPRIT, .32)
	_line(FORE - Vector3.UP * 26, Vector3(-59, 25, 0), .31)
	_line(FORE - Vector3.UP * 6, MAIN - Vector3.UP * 9, .28)
	_line(FORE - Vector3.UP * 5, Vector3(17, 68, 0), .27)
	_line(MAIN - Vector3.UP * 5, Vector3(-24, 65, 0), .31)
	_line(MAIN - Vector3.UP * 10, Vector3(56, 22, 0), .3)
	for side in [-1, 1]:
		_line(FORE - Vector3.UP * 16, Vector3(-5, 12, side * 13), .29)
		_line(MAIN - Vector3.UP * 16, Vector3(39, 17, side * 12), .29)


func _sail_plan() -> void:
	# Courses, topsails and topgallants, braced on a broad reach.
	_square(FORE.x, 25, 60, 39, 33)
	_square(FORE.x, 65, 85, 32, 24)
	_square(FORE.x, 88, 101, 23, 17)
	_square(MAIN.x, 26, 65, 43, 37)
	_square(MAIN.x, 70, 95, 36, 30)
	_square(MAIN.x, 99, 115, 27, 21)
	# Two triangular headsails on separate stays.
	_cloth(Vector3(-72, 32, 0), Vector3(-51, 38, 5), Vector3(-31, 89, 0), Vector3(-30, 89, 0), 4.5)
	_cloth(Vector3(-58, 26, 0), Vector3(-32, 28, 6), Vector3(-26, 79, 1), Vector3(-25, 79, 1), 5.0)
	# Gaff-rigged spanker over the quarterdeck.
	var boom := Vector3(56, 29, 1)
	var gaff := Vector3(42, 68, 3)
	_line(Vector3(17, 24, 0), boom, .84, WOOD)
	_line(Vector3(17, 52, 0), gaff, .76, WOOD)
	_line(gaff, MAIN - Vector3.UP * 29)
	_cloth(Vector3(19, 25, -1), boom, Vector3(18, 52, 0), gaff, 6)


func _square(x: float, bottom: float, top: float, foot: float, head: float) -> void:
	var center := Vector3(x, top, 0)
	var boom := Vector3(x - 3, bottom, 0)
	var axis := Vector3(.70, .035, .71)
	var yard := axis * (head / 2.0 + 2.5)
	_line(center - yard, center + yard, .77, TAR)
	for end in [center - yard, center + yard]:
		_line(end, center + Vector3.UP * 7, .25)
	_cloth(
		boom - axis * foot * .5,
		boom + axis * foot * .5,
		center - axis * head * .5,
		center + axis * head * .5,
		head * .25
	)


func _canvas(p: Vector2, corners: Array[Vector3], fullness: float) -> Vector3:
	var bottom := corners[0].lerp(corners[1], p.x)
	var top := corners[2].lerp(corners[3], p.x)
	var depth := sin(p.y * PI) * (.65 + sin(p.x * PI) * .35)
	var wind := Vector3(-.86, 0, .52) * fullness * depth
	var scallop := sin(p.x * PI) * (1.0 - p.y) * fullness * .42
	return bottom.lerp(top, p.y) + wind + Vector3.UP * scallop


func _cloth_color(y: float, strip: int) -> Color:
	var backlight := sin(PI * pow(y, .84))
	if pirate:
		var black := Color("#100f1c").lerp(Color("#3d3a4b"), backlight)
		return black.darkened(.12 * (strip % 2))
	var tint := CANVAS.lerp(BRIGHT, backlight)
	tint = tint.lerp(SHADE, .70 * pow(1.0 - y, 5.0))
	return tint.darkened(.022 * strip + .044 * (strip % 2))


func _cloth(a: Vector3, b: Vector3, c: Vector3, d: Vector3, fullness: float) -> void:
	var corners: Array[Vector3] = [a, b, c, d]
	for j in 9:
		var y := j / 9.0
		for i in 8:
			var x := i / 8.0
			var p := Vector2(x, y)
			var u := Vector2(1 / 8.0, 0)
			var v := Vector2(0, 1 / 9.0)
			var first := _canvas(p, corners, fullness)
			var next := _canvas(p + u, corners, fullness)
			var high := _canvas(p + u + v, corners, fullness)
			var above := _canvas(p + v, corners, fullness)
			# Interpolate from foot to head, retaining the seams between cloth strips.
			_surface.set_color(_cloth_color(y, i))
			_surface.add_vertex(first)
			_surface.add_vertex(next)
			_surface.set_color(_cloth_color(y + v.y, i))
			_surface.add_vertex(high)
			_surface.add_vertex(high)
			_surface.add_vertex(above)
			_surface.set_color(_cloth_color(y, i))
			_surface.add_vertex(first)
			if i == 7:
				_line(next, high, .18, SHADE)
			if j == 0:
				_line(first, next, .24, WOOD)
