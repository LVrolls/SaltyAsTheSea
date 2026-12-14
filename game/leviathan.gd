extends SubViewport
## An isolated orthographic shadow pass. The three arms live in light space
## outside the window. Only their penumbra is projected onto the paper.
const CURVES := [
	[
		Vector2(1140, -220),
		Vector2(985, 20),
		Vector2(940, 191),
		Vector2(890, 332),
		Vector2(770, 388),
		Vector2(648, 318),
		Vector2(649, 201),
		Vector2(721, 165),
		Vector2(793, 218),
		Vector2(772, 278),
		Vector2(717, 262),
		Vector2(740, 226)
	],
	[
		Vector2(-90, 697),
		Vector2(94, 548),
		Vector2(125, 370),
		Vector2(217, 227),
		Vector2(298, 158),
		Vector2(379, 189),
		Vector2(381, 271),
		Vector2(329, 310),
		Vector2(274, 261),
		Vector2(314, 222),
		Vector2(333, 251)
	],
	[
		Vector2(1099, 781),
		Vector2(965, 625),
		Vector2(735, 560),
		Vector2(602, 473),
		Vector2(491, 439),
		Vector2(415, 473),
		Vector2(403, 531),
		Vector2(446, 571),
		Vector2(467, 541),
		Vector2(448, 527)
	]
]
const THICKNESS := [108., 80., 68.]
const RINGS := 110
var arms := ImmediateMesh.new()
var cups := MultiMesh.new()
var _count := 0


func _ready() -> void:
	size = Vector2i(1096, 605)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 605
	eye.far = 2500.
	eye.position = Vector3(548., -302.5, 1200)
	add_child(eye)
	var silhouette := StandardMaterial3D.new()
	silhouette.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	silhouette.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := MeshInstance3D.new()
	body.mesh = arms
	body.material_override = silhouette
	add_child(body)
	var bead := SphereMesh.new()
	bead.radius = 1.
	bead.height = 2.
	bead.radial_segments = 12
	bead.rings = 5
	bead.material = silhouette
	cups.transform_format = MultiMesh.TRANSFORM_3D
	cups.mesh = bead
	cups.instance_count = 256
	var rims := MultiMeshInstance3D.new()
	rims.multimesh = cups
	add_child(rims)


func _sucker(p: Vector3, along: Vector3, normal: Vector3, depth: Vector3, r: float) -> void:
	var base := Basis(along, normal, depth)
	# Throat and flared lip, on the concave side of the arm.
	for part: Vector3 in [Vector3(.174, .25, .18), Vector3(.29, .109, .29)]:
		var center := p + normal * r * (1.05 if part.x < .2 else 1.22)
		cups.set_instance_transform(_count, Transform3D(base * Basis.from_scale(part * r), center))
		_count += 1


func project(phase: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_count = 0
	arms.clear_surfaces()
	for index in CURVES.size():
		_arm(index, phase)
	cups.visible_instance_count = _count
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _arm(index: int, phase: float) -> void:
	var curve: Array = CURVES[index]
	var spine := PackedVector3Array()
	var time := 5.4 * phase + index * 1.78
	var sweep := (phase - .5) * 325.
	for j in RINGS + 1:
		var u := float(j) / RINGS
		var f := u * (curve.size() - 1)
		var k := mini(floori(f), curve.size() - 2)
		var pt: Vector2 = curve[k].cubic_interpolate(
			curve[k + 1], curve[maxi(0, k - 1)], curve[mini(k + 2, curve.size() - 1)], f - k
		)
		var lag := time - 3.8 * smoothstep(-.14, .83, u)
		var wave := sin(lag)
		var x: float = pt.x + wave * 39. + sweep * [-1., .65, -.5][index]
		var y: float = pt.y + cos(lag * 1.5) * 24. + sweep * [.60, -.5, -.9][index]
		spine.append(Vector3(x, -y, 132. * sin(lag + .52)))
	arms.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var prev := PackedVector3Array()
	var spacing := 0.
	for j in spine.size():
		var u := float(j) / RINGS
		var r: float = THICKNESS[index] * pow(1. - u, 1.87) + (2.5 if j < RINGS else .15)
		var along := (spine[mini(RINGS, j + 1)] - spine[maxi(0, j - 1)]).normalized()
		var normal := Vector3.BACK.cross(along).normalized()
		if index == 1:
			normal = -normal
		var depth := along.cross(normal).normalized()
		var ring := PackedVector3Array()
		for k in 12:
			var theta := TAU * k / 12.
			ring.append(spine[j] + (cos(theta) * normal + sin(theta) * depth) * r)
		if j > 0:
			for k in 13:
				arms.surface_add_vertex(prev[k % 12])
				arms.surface_add_vertex(ring[k % 12])
			spacing += spine[j].distance_to(spine[j - 1])
		if spacing > r * .84 and r > 5. and _count < 255:
			var cup_axis := normal.rotated(along, .54 * sin(9. * u + time))
			_sucker(spine[j], along, cup_axis, along.cross(cup_axis), r)
			spacing = 0.
		prev = ring
	arms.surface_end()
