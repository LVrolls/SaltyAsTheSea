extends Node3D
## Cabin instruments. Units are millimetres. Keep the left margin clear of the chart.

const LAMP := Vector3(-720, 0, -430)
const COMPASS := Vector3(-700, 0, -25)
const DIVIDERS := Vector3(-707, 0, 119)
const METAL := preload("res://art/instruments/aged_metal.gdshader")
const GLASS := preload("res://art/instruments/glass.gdshader")
const FLAME := preload("res://art/instruments/flame.gdshader")
const HALO := preload("res://art/instruments/halo.gdshader")
const DARK := Color("#442518")
const BRONZE := Color("#915023")
const BRASS := Color("#d68b33")
const POLISHED := Color("#ffc66b")
const GOLD := Color("#ffe19a")
const STEEL := Color("#c8c7bc")
const BLACK := Color("#211a17")
const INK := Color("#172936")
const VELLUM := Color("#ccb27e")
const RED := Color("#c42d14")
const ROTATION_STEPS := 72

var lit := true
var lamp: Node3D
var compass: Node3D
var dividers: Node3D
var _wick: OmniLight3D
var _halo: MeshInstance3D
var _needle: Node3D
var _time := 0.0
var _swing := 0.0
var _draught := 0.0
var _brass := ShaderMaterial.new()
var _paint := StandardMaterial3D.new()
var _surface := SurfaceTool.new()


func _ready() -> void:
	_brass.shader = METAL
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.78
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	lamp = _stand("Lamp", LAMP)
	lamp.rotation.y = deg_to_rad(28)
	compass = _stand("Compass", COMPASS)
	compass.rotation.y = deg_to_rad(13)
	dividers = _stand("Dividers", DIVIDERS)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_make_lamp()
	_make_compass()
	_make_dividers()
	_surface = null
	_flicker()


func toggle_lamp() -> bool:
	lit = not lit
	_wick.visible = lit
	_halo.visible = lit
	lamp.get_node("Flame").visible = lit
	return lit


func _process(delta: float) -> void:
	_time += delta
	_flicker()


func _flicker() -> void:
	_wick.light_energy = (13.0 + 0.6 * sin(5.7 * _time) + 0.4 * sin(9.8 * _time)) * (1. - _draught)
	_needle.rotation.y = (
		deg_to_rad(-13.0 + sin(_time * 1.9) * 0.8 + sin(_time * 0.72) * 0.45) + _swing
	)


# The flame leans away from the low gunwale. Keep its foot on the wick.
func set_swell(swing: float, lean: float, draught: float) -> void:
	_swing = swing
	_draught = draught
	var foot := Vector3.UP * 107.
	var tilt := Basis(lamp.basis.inverse() * Vector3.BACK, lean)
	var shape := tilt.scaled_local(Vector3(1., 1. - draught * .6, 1.))
	$Lamp/Flame.transform = Transform3D(shape, foot - shape * foot)
	_wick.position = foot + shape * (Vector3.UP * 39.)
	_halo.position = _wick.position + Vector3(0, -1, 27)
	_halo.scale = Vector3.ONE * (1. - draught)
	_flicker()


func _stand(label: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = label
	add_child(node)
	node.position = at
	return node


func _finish(root: Node3D, material: Material, label: String, casts := true) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _surface.commit()
	part.material_override = material
	if not casts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	_surface.clear()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	_surface.set_color(color)
	_surface.set_normal(normal)
	_surface.add_vertex(a)
	_surface.add_vertex(b)
	_surface.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(a, c, d, color)


func _polar(radius: float, angle: float, y: float) -> Vector3:
	return Vector3(radius * cos(angle), y, radius * sin(angle))


# A lathe profile is a list of [radius, height, finish for the strip above this point].
func _turn(profile: Array, offset := Vector3.ZERO, steps := ROTATION_STEPS) -> void:
	var strip_color := Color.WHITE
	var ring := PackedVector3Array()
	for station in profile:
		var previous := ring
		ring = PackedVector3Array()
		for i in steps:
			ring.append(_polar(station[0], TAU * i / steps, station[1]) + offset)
		if not previous.is_empty():
			for i in steps:
				var j := (i + 1) % steps
				if previous[i] != previous[j]:
					_tri(previous[i], previous[j], ring[j], strip_color)
				if ring[i] != ring[j]:
					_tri(previous[i], ring[j], ring[i], strip_color)
		if station.size() == 3:
			strip_color = station[2]


func _bar(a: Vector3, b: Vector3, radius: float, color: Color, sides := 10) -> void:
	var axis := (b - a).normalized()
	var cross := Vector3.UP if absf(axis.y) < 0.93 else Vector3.RIGHT
	var wedge := axis.cross(cross).normalized() * radius
	for i in sides:
		var p := wedge.rotated(axis, TAU * i / sides)
		var q := wedge.rotated(axis, TAU * (i + 1) / sides)
		_quad(a + p, b + p, b + q, a + q, color)
		_tri(a, a + p, a + q, color)
		_tri(b, b + q, b + p, color)


func _make_lamp() -> void:
	# A spun reservoir with a rolled foot, two narrow darkened grooves and a raised lip.
	_turn(
		[
			[91, 0, DARK],
			[94, 3, BRASS],
			[94, 7, POLISHED],
			[91, 10, DARK],
			[86, 11, BRONZE],
			[86, 14, BRASS],
			[89, 16, POLISHED],
			[89, 19, BRASS],
			[83, 23, BRONZE],
			[74, 24, DARK],
			[74, 27, BRASS],
			[78, 31, BRONZE],
			[78, 34, BRASS],
			[76, 42, BRASS],
			[69, 52, POLISHED],
			[56, 58, BRONZE],
			[53, 60, DARK],
			[53, 64, BRASS],
			[75, 67, BRASS],
			[81, 71, DARK],
			[81, 73, POLISHED],
			[84, 75, BRASS],
			[84, 81, POLISHED],
			[81, 84, BRONZE],
			[57, 84, DARK],
			[54, 80, BRONZE],
			[0, 80]
		]
	)
	# Wick holder, with a rotating feed wheel and knurled reservoir cap.
	_turn(
		[
			[32, 80, BRONZE],
			[33, 84, GOLD],
			[29, 87, BRASS],
			[28, 95, POLISHED],
			[32, 97, BRASS],
			[32, 100, POLISHED],
			[22, 104, BRONZE],
			[12, 105, BLACK],
			[10, 109, BLACK],
			[0, 109]
		]
	)
	_turn(
		[
			[13, 41, DARK],
			[12, 55, BRONZE],
			[15, 56, BRASS],
			[15, 62, POLISHED],
			[13, 64, BRASS],
			[0, 64]
		],
		Vector3(36, 0, 55),
		24
	)
	for i in 20:
		var axis := _polar(14.5, TAU * i / 20.0, 0) + Vector3(36, 0, 55)
		_bar(axis + Vector3.UP * 56, axis + Vector3.UP * 62, 1.1, BRONZE, 5)
	_bar(Vector3(-46, 48, 39), Vector3(-68, 48, 64), 3, BRONZE)
	_bar(Vector3(-64, 48, 60), Vector3(-70, 48, 66), 11, BRASS, 20)
	_bar(Vector3(-70, 48, 66), Vector3(-72, 48, 68), 7.5, POLISHED, 20)
	_bar(Vector3(-72, 48, 68), Vector3(-74, 48, 70), 4.5, BRONZE, 12)
	_bar(Vector3(-74, 45, 70), Vector3(-74, 51, 70), 0.74, DARK, 4)
	# Stanchions stand outside the glass. The front two leave the flame unobstructed.
	for i in 4:
		var base := _polar(71, PI * 0.25 + i * PI * 0.5, 0)
		_turn(
			[
				[11, 82, BRONZE],
				[10, 87, POLISHED],
				[8, 91, DARK],
				[9, 95, BRASS],
				[8, 98, POLISHED],
				[6, 101, BRASS],
				[5.2, 218, BRONZE],
				[8, 221, POLISHED],
				[9, 224, BRASS],
				[8, 229, DARK],
				[11, 231, BRASS],
				[11, 235]
			],
			base,
			16
		)
	# Hood, vented chimney, rain cap and bail.
	_turn(
		[
			[0, 234, DARK],
			[82, 234, BRONZE],
			[86, 238, POLISHED],
			[86, 242, BRASS],
			[80, 245, DARK],
			[79, 247, BRONZE],
			[81, 251, POLISHED],
			[78, 254, BRASS],
			[51, 268, BRONZE],
			[46, 269, DARK],
			[46, 272, POLISHED],
			[49, 274, BRASS],
			[49, 277, DARK],
			[44, 278, BLACK],
			[44, 292, BRASS],
			[53, 292, POLISHED],
			[53, 296, BRASS],
			[43, 300, BRONZE],
			[24, 303, POLISHED],
			[20, 306, BRASS],
			[13, 307, BRONZE],
			[0, 309]
		]
	)
	for i in 22:
		var angle := i * TAU / 22.0
		_bar(_polar(45, angle, 277), _polar(45, angle, 292), 3.1, BRONZE, 6)
	for i in 20:
		var axis := _polar(1, i * TAU / 20.0, 0)
		_bar(83 * axis + Vector3.UP * 78, 85 * axis + Vector3.UP * 78, 1.8, GOLD, 6)
		_bar(75 * axis + Vector3.UP * 255, 51 * axis + Vector3.UP * 268, 1.3, BRASS, 6)
	for side in [-1, 1]:
		_bar(Vector3(side * 79, 244, 0), Vector3(side * 94, 244, 0), 10, BRONZE, 18)
		_bar(Vector3(side * 94, 244, 0), Vector3(side * 97, 244, 0), 6, GOLD, 16)
		_bar(Vector3(side * 89, 244, 0), Vector3(side * 85, 307, -14), 4, BRASS)
	for i in 36:
		_bar(_handle(i), _handle(i + 1), 4, BRASS)
	_finish(lamp, _brass, "Lantern")
	_turn(
		[
			[41, 80, Color.WHITE],
			[51, 84],
			[59, 98],
			[62, 119],
			[61, 135],
			[55, 148],
			[46, 162],
			[42, 182],
			[43, 210],
			[53, 235]
		]
	)
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	_finish(lamp, glass, "Chimney", false)
	_turn(
		[[8, 107, Color.WHITE], [16, 113], [21, 127], [20, 138], [14, 152], [7, 167], [0, 191]],
		Vector3.ZERO,
		24
	)
	var flame := ShaderMaterial.new()
	flame.shader = FLAME
	_finish(lamp, flame, "Flame", false)
	_light()


func _handle(i: int) -> Vector3:
	var a := i * PI / 36.0
	return Vector3(85 * cos(a), 307 + 84 * sin(a), -14 - 18 * sin(a))


func _light() -> void:
	_halo = MeshInstance3D.new()
	_halo.name = "Glow"
	var billboard := QuadMesh.new()
	billboard.size = Vector2(375, 375)
	var halo := ShaderMaterial.new()
	halo.shader = HALO
	halo.render_priority = 2
	_halo.mesh = billboard
	_halo.material_override = halo
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.position = Vector3(0, 145, 27)
	lamp.add_child(_halo)
	_wick = OmniLight3D.new()
	_wick.position = Vector3(0, 146, 0)
	_wick.light_color = Color("#ffae58")
	_wick.light_energy = 13
	_wick.omni_range = 795
	_wick.omni_attenuation = 0.64
	lamp.add_child(_wick)


func _make_compass() -> void:
	_turn(
		[
			[90, 0, DARK],
			[99, 3, BRONZE],
			[104, 7, POLISHED],
			[107, 11, BRASS],
			[107, 15, DARK],
			[103, 17, BRONZE],
			[103, 24, DARK],
			[104, 26, POLISHED],
			[106, 28, BRASS],
			[107, 34, POLISHED],
			[104, 38, BRONZE],
			[103, 42, POLISHED],
			[105, 44, BRASS],
			[105, 46, POLISHED],
			[101, 49, BRASS],
			[97, 49, DARK],
			[96, 48, GOLD],
			[94, 48, POLISHED],
			[92, 45, BRONZE],
			[90, 35, DARK],
			[88, 34, BRASS],
			[88, 32, DARK],
			[84, 31, POLISHED],
			[83, 30, DARK],
			[0, 30]
		]
	)
	# Reeded edge, retaining screws and the bow for a cord.
	for i in 84:
		var a := TAU * i / 84.0
		_bar(_polar(103, a, 16), _polar(103, a, 25), 1.25, BRASS, 4)
	for i in 8:
		var center := _polar(99, TAU * (i + 0.5) / 8.0, 49)
		_turn([[2.6, 0, BRONZE], [2.1, 1, POLISHED], [0, 1]], center, 10)
		_bar(center + Vector3(-1.7, 1, 0), center + Vector3(1.7, 1, 0), .45, DARK, 4)
	_bar(Vector3(0, 22, -102), Vector3(0, 22, -122), 9, BRASS, 18)
	_bar(Vector3(-17, 22, -117), Vector3(17, 22, -117), 8.5, POLISHED, 18)
	for i in 40:
		var center := Vector3(0, 22, -145)
		_bar(
			center + _polar(28, TAU * i / 40.0, 0),
			center + _polar(28, TAU * (i + 1) / 40.0, 0),
			4,
			BRASS,
			8
		)
	_finish(compass, _brass, "Bezel")
	_dial()
	_needle = Node3D.new()
	_needle.name = "Needle"
	compass.add_child(_needle)
	for side in [1, -1]:
		var tip := Vector3(0, 37, side * 79)
		var ridge := Vector3(0, 42, 0)
		var bright := RED if side == -1 else Color("#45667a")
		var shade := Color("#74151a") if side == -1 else INK
		_tri(tip, ridge, Vector3(9, 36, 0), bright)
		_tri(tip, Vector3(-9, 36, 0), ridge, shade)
	_finish(_needle, _paint, "Hand")
	_turn(
		[[10, 32, DARK], [10, 41, BRASS], [9, 44, POLISHED], [6, 45, BRONZE], [4, 45, GOLD], [0, 46]],
		Vector3.ZERO,
		24
	)
	_finish(compass, _brass, "Pivot")
	_turn([[92, 45, Color.WHITE], [65, 47.5], [33, 49], [0, 49.3]])
	var cover := ShaderMaterial.new()
	cover.shader = GLASS
	cover.set_shader_parameter("dome", true)
	_finish(compass, cover, "Crystal", false)


func _dial() -> void:
	_turn(
		[
			[88, 30.2, INK],
			[86, 30.2, VELLUM],
			[74, 30.2, INK],
			[73, 30.2, VELLUM],
			[59, 30.2, BRONZE],
			[58, 30.2, VELLUM],
			[54, 30.2, BRONZE],
			[53, 30.2, VELLUM],
			[38, 30.2, BRONZE],
			[37, 30.2, VELLUM],
			[0, 30.2]
		]
	)
	for i in 120:
		var a := i * TAU / 120.0
		var radius := 75 if i % 5 == 0 else 80
		var half := 0.014 if i % 5 == 0 else 0.007
		_quad(
			_polar(85, a - half, 30.6),
			_polar(85, a + half, 30.6),
			_polar(radius, a + half, 30.6),
			_polar(radius, a - half, 30.6),
			INK
		)
	for i in 16:
		var a := i * TAU / 16.0
		var radius := 30 if i % 2 else (51 if i % 4 == 0 else 41)
		var tip := _polar(radius, a, 31.1)
		var center := Vector3(0, 31.1, 0)
		_tri(center, _polar(14, a - PI / 16, 31.1), tip, INK)
		_tri(center, tip, _polar(14, a + PI / 16, 31.1), BRASS)
	# Engraved cardinal letters in chart coordinates; no font dependency.
	_letters(Vector2(0, -65), [-4, 5, -4, -5, 4, 5, 4, -5], RED)
	_letters(Vector2(65, 0), [4, -5, -4, -5, -4, 5, 4, 5])
	_letters(Vector2(65, 0), [-4, 0, 3, 0])
	_letters(Vector2(0, 65), [4, -5, -3, -5, -4, -1, 4, 1, 3, 5, -4, 5])
	_letters(Vector2(-65, 0), [-5, -5, -3, 5, 0, 0, 3, 5, 5, -5])
	_finish(compass, _paint, "WindRose", false)


func _letters(at: Vector2, points: Array, ink := INK) -> void:
	for i in range(2, points.size(), 2):
		var a := Vector3(at.x + points[i - 2], 31, at.y + points[i - 1])
		var b := Vector3(at.x + points[i], 31, at.y + points[i + 1])
		var edge := (b - a).cross(Vector3.UP).normalized() * 1.1
		_quad(a + edge, b + edge, b - edge, a - edge, ink)


func _make_dividers() -> void:
	var hinge := Vector3(0, 8, 0)
	for side in [-1, 1]:
		var tip := Vector3(side * 80, 1, 192)
		var shaft := (tip - hinge).normalized()
		var edge := shaft.cross(Vector3.UP).normalized()
		var foot := hinge.lerp(tip, 0.76) + Vector3.UP * 2
		# Raised centre ridge and bevels along both arms.
		for face in [-1, 1]:
			var v: Vector3 = edge * face
			_quad(
				hinge + v * 9,
				foot + v * 4,
				foot + Vector3.UP * 5,
				hinge + Vector3.UP * 8,
				BRASS if face == 1 else POLISHED
			)
			_quad(
				hinge + v * 9,
				foot + v * 4,
				foot + v * 4 - Vector3.UP * 4,
				hinge + v * 9 - Vector3.UP * 6,
				BRONZE
			)
			_tri(foot + v * 3, foot + Vector3.UP * 3, tip, STEEL)
		_bar(hinge + shaft * 22 + Vector3.UP * 7, foot + Vector3.UP * 4.5, 0.96, BRONZE)
		_bar(foot - shaft * 8, foot + shaft * 4, 5.7, BRASS)
		_bar(foot - shaft * 5, foot - shaft * 2, 6, DARK)
		_bar(foot, tip, 1, STEEL, 6)
	_turn(
		[
			[13, 0, BRONZE],
			[16, 4, BRASS],
			[16, 16, POLISHED],
			[14, 18, DARK],
			[12, 18, BRASS],
			[7, 19, POLISHED],
			[6, 22, STEEL],
			[0, 22]
		],
		Vector3.ZERO,
		32
	)
	_bar(Vector3(-4, 22, -2), Vector3(4, 22, 2), 1, DARK)
	_finish(dividers, _brass, "Dividers")
