extends Node3D
## Two arms in the cabin. The larger silhouettes on the paper are cast by
## the rest of the animal outside. All dimensions are in desk millimetres.
const MANTLE := preload("res://game/kraken.gdshader")
const SIDES := 32
const STEPS := 8
const ARMS := [
	[
		Vector3(-910, 275, 665),
		Vector3(-760, 223, 435),
		Vector3(-559, 138, 313),
		Vector3(-528, 120, 169),
		Vector3(-584, 147, 26),
		Vector3(-589, 155, -94),
		Vector3(-523, 120, -217),
		Vector3(-427, 44, -280),
		Vector3(-368, 34, -244),
		Vector3(-377, 49, -183),
		Vector3(-425, 59, -172),
		Vector3(-447, 62, -205),
		Vector3(-430, 66, -226),
		Vector3(-412, 68, -214)
	],
	[
		Vector3(434, 453, -1190),
		Vector3(378, 334, -792),
		Vector3(426, 203, -470),
		Vector3(534, 123, -297),
		Vector3(604, 124, -146),
		Vector3(580, 131, 49),
		Vector3(507, 88, 165),
		Vector3(411, 45, 190),
		Vector3(357, 36, 142),
		Vector3(375, 61, 82),
		Vector3(425, 74, 78),
		Vector3(447, 65, 109),
		Vector3(428, 59, 130),
		Vector3(404, 57, 117)
	]
]
const RINGS := 13 * STEPS
const PROFILE := [
	# radius, height, radial and axial components of the surface normal
	Vector4(.87, -.71, .99, .12),
	Vector4(1.27, -.11, .56, .83),
	Vector4(1.14, .104, .59, .81),
	Vector4(1.021, .23, .72, .69),
	Vector4(.961, .345, .76, .65),
	Vector4(.87, .419, .13, .99),
	Vector4(.756, .362, -.51, .86),
	Vector4(.55, .246, -.52, .85),
	Vector4(.24, .183, -.19, .98),
	Vector4(.12, .159, -.61, .79),
	Vector4(.0, .135, .0, 1.)
]
var _paths: Array[PackedVector3Array] = []
var _skins: Array[ShaderMaterial] = []
var _contacts: Array[MeshInstance3D] = []


func setup(desk) -> void:
	visible = false
	var contact := PlaneMesh.new()
	contact.size = Vector2(2., 2.)
	contact.material = ShaderMaterial.new()
	contact.material.shader = preload("res://game/contact.gdshader")
	for id in ARMS.size():
		var rest := PackedVector3Array()
		for j in RINGS + 1:
			rest.append(_point(id, j))
		_paths.append(rest)
		var skin := ShaderMaterial.new()
		skin.shader = MANTLE
		skin.set_shader_parameter("pores", desk.paper_material.get_shader_parameter("fiber"))
		_skins.append(skin)
		var arm := MeshInstance3D.new()
		arm.name = "Port arm" if id == 0 else "Starboard arm"
		arm.mesh = _model(id)
		arm.material_override = skin
		arm.custom_aabb = AABB(Vector3(-1500, -50, -1900), Vector3(3000, 1000, 3200))
		add_child(arm)
		# Ambient contact directly beneath the two places where the arm presses
		# into the chart. The sun casts the longer shadows from the actual mesh.
		for j in 2:
			var pad := MeshInstance3D.new()
			pad.mesh = contact
			pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(pad)
			_contacts.append(pad)


func _point(id: int, ring: int) -> Vector3:
	var path: Array = ARMS[id]
	var u := float(ring) / STEPS
	var i := mini(int(u), path.size() - 2)
	return path[i].cubic_interpolate(
		path[i + 1], path[maxi(0, i - 1)], path[mini(path.size() - 1, i + 2)], u - i
	)


func _radius(id: int, u: float) -> float:
	return (128. + id * 13.) * pow(1. - u, 1.8) + 4.5 * (1. - smoothstep(.96, 1., u))


func _stitch(faces: PackedInt32Array, start: int, sides: int, seam := false) -> void:
	for i in sides - 1 if seam else sides:
		var a := start + i
		var b := start + (i + 1) % sides
		faces.append_array(PackedInt32Array([a, a + sides, b, b, a + sides, b + sides]))


# Build in a straight rest pose. Each ring and the two rows of fluted cups
# follow the same moving frame, so a cup never slides along the skin.
func _model(id: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var marks := PackedVector2Array()
	var coordinates := PackedVector2Array()
	var faces := PackedInt32Array()
	var last := _paths[id][0]
	var distance := 0.
	var spacing := 0.
	var row := 0
	var suckers := PackedInt32Array()
	for j in RINGS + 1:
		var u := float(j) / RINGS
		var r := _radius(id, u)
		var p := _paths[id][j]
		var step := last.distance_to(p)
		distance += step
		spacing += step
		last = p
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var radial := Vector3(cos(a), sin(a), 0.)
			var muscle := 1. + .016 * cos(7. * a + u * 8.) + .018 * sin(distance * .051)
			points.append(radial * r * muscle)
			normals.append((radial + Vector3.BACK * .093).normalized())
			marks.append(Vector2(j, 0.))
			coordinates.append(Vector2(distance, float(i) / SIDES))
		if j:
			_stitch(faces, points.size() - 2 * (SIDES + 1), SIDES + 1, true)
		if spacing < r * .518 or r < 5.5 or j < 7 or j > RINGS - 2:
			continue
		spacing = minf(spacing - r * .518, .19 * r)
		suckers.append(j)
	for j in suckers:
		var u := float(j) / RINGS
		var r := _radius(id, u)
		var bearing := (.345 if row % 2 == 0 else -.345) + .069 * sin(j * .61)
		var outer := Vector3(cos(bearing), sin(bearing), 0.)
		var side := Vector3.BACK.cross(outer)
		var size := r * (.366 + .023 * cos(j * .8)) * (1. - .21 * smoothstep(.38, .76, u))
		# Leave room on the inside of tight bends for the neighbouring lips.
		var before := _paths[id][j] - _paths[id][j - 2]
		var after := _paths[id][j + 2] - _paths[id][j]
		var bend := before.angle_to(after) * 2. * r / (before + after).length()
		size *= 1. - .23 * smoothstep(.16, .42, bend)
		var sides := 24 if r > 55. else (16 if r > 21. else 10)
		for k in PROFILE.size():
			var v: Vector4 = PROFILE[k]
			for i in sides:
				var a := TAU * i / sides
				var radial := side * cos(a) + Vector3.BACK * sin(a)
				var edge := 1. + .037 * sin(3. * a + j) + .034 * cos(2. * a + j)
				# Turn the fleshy skirt in to follow the rounded arm.
				var width := size * v.x * edge
				var arc := sqrt(r * r - width * width * cos(a) * cos(a))
				var height := size * v.y * (1. + .13 * sin(a + j))
				points.append(outer * (arc + height) + radial * width)
				normals.append((outer * v.w + radial * v.z).normalized())
				marks.append(Vector2(j, 1. + k))
				coordinates.append(Vector2(cos(a), sin(a)) * v.x)
			if k:
				_stitch(faces, points.size() - 2 * sides, sides)
		row += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = marks
	arrays[Mesh.ARRAY_TEX_UV2] = coordinates
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func apply_surge(surge: float, soft: bool) -> void:
	visible = surge > .062 and surge < .98
	if not visible:
		return
	for id in ARMS.size():
		var side := -1. if id == 0 else 1.
		var bed := PackedVector4Array()
		var t := surge - .034 * (1 - id)
		var reach := smoothstep(.07, .458, t) * (1. - smoothstep(.666, .942, t))
		var coil := smoothstep(.305, .56, t) * (1. - smoothstep(.685, .94, t))
		# Open the hook by turning each segment, preserving its length.
		var spine := _paths[id][0]
		for j in RINGS + 1:
			var u := float(j) / RINGS
			var lag := 11. * t - 5. * u + id
			if j:
				var turn := (1. - coil) * 1.85 + .18 * sin(lag)
				var step := _paths[id][j] - _paths[id][j - 1]
				spine += step.rotated(Vector3.UP, turn * smoothstep(.48, .94, u))
			var p := spine
			var local_time := t - absf(u - .54) * .10
			var slam := smoothstep(.45, .534, local_time) * (1. - smoothstep(.58, .712, local_time))
			p.x += side * (31. * sin(lag) + (1. - reach) * 585. + (62. if soft else 0.))
			p.y += (1. - slam) * (77. + 22. * sin(lag)) * (1. - .65 * float(soft))
			p.z += cos(lag) * 28. - side * (1. - reach) * 355.
			var twist := 1.32 + .54 * sin(lag + .5) + .29 * sin(u * 15.)
			bed.append(Vector4(p.x, p.y, p.z, twist))
			if j == 7 * STEPS or j == 8 * STEPS:
				var pad := _contacts[id * 2 + int(j == 8 * STEPS)]
				var pressure := smoothstep(.78, 1., slam)
				pad.visible = pressure > .04
				if pad.visible:
					pad.position = Vector3(p.x, 6.6, p.z)
					var r := _radius(id, u) * pressure
					pad.scale = Vector3(r * 1.52, 1., r * 1.45)
		_skins[id].set_shader_parameter("spine", bed)
		_skins[id].set_shader_parameter(
			"flash",
			0. if soft else smoothstep(.32, .47, surge) * (1. - smoothstep(.49, .78, surge))
		)
