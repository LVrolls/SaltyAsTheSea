extends Node3D
## The ship's stern cabin. The mouldings, rails, table, books and mullions
## are geometry. Only the sky beyond the water uses a backdrop.
enum Stock { PAPER, BRASS, BRONZE, EBONY, ENAMEL, TAPE, LEAVES }
const SIDES := 32
const WOOD = preload("res://art/walnut.png")
const SKY = preload("res://art/sunset.png")
const SmallVessels = preload("res://game/small_vessels.gd")
var _stage := 2
var _base_energy := 0.
var _fill: OmniLight3D
var _vessel: Node3D
var _finishes: Dictionary = {}
var _seeded := RandomNumberGenerator.new()

var _horizon: MeshInstance3D
var _brig := preload("res://game/brig.gd").new()
var _time := 0.0
var _travel := 0.0


func _ready() -> void:
	_seeded.seed = 149
	_exterior()
	_refit()
	_shade(Vector3(-720, 0.9, -430), Vector2(238, 214))
	_shade(Vector3(-700, .9, -25), Vector2(273, 267))
	_shade(Vector3(744, .9, -390), Vector2(370, 375))
	_shade(Vector3(706, .9, -72), Vector2(146, 136))


## Keep the ocean, camera, chart, desk props and lights alive during a refit.
func set_stage(i: int) -> void:
	var next := clampi(i, 0, 2)
	if next == _stage:
		return
	_stage = next
	if is_node_ready():
		_refit()


func _refit() -> void:
	if is_instance_valid(_vessel):
		_vessel.free()
	_vessel = Node3D.new()
	_vessel.name = ["Fishing skiff", "Coastal sloop", "Quarter gallery"][_stage]
	add_child(_vessel)
	if _stage < 2:
		var small := SmallVessels.new()
		_vessel.add_child(small)
		small.build(_stage)
	else:
		_seeded.seed = 149
		_shell()
		_curtains()
	_table()
	_accessories()
	_fill = _vessel.find_child("Skylight", true, false) as OmniLight3D
	_base_energy = _fill.light_energy if _fill else 0.


func _shade(at: Vector3, extent: Vector2) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = extent
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/contact.gdshader")
	mesh.material = mat
	var patch := MeshInstance3D.new()
	patch.mesh = mesh
	patch.position = at
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)


func _finish(code: String) -> StandardMaterial3D:
	if _finishes.has(code):
		return _finishes[code]
	var mat := StandardMaterial3D.new()
	var tint := code.trim_prefix("oak")
	mat.albedo_color = Color(tint)
	if code.begins_with("oak"):
		mat.albedo_texture = WOOD
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.roughness = .67
	elif code in ["bb8240", "edb964", "79451f", "f5d383"]:
		mat.metallic = .37
		mat.roughness = .27
	else:
		mat.roughness = .82
	_finishes[code] = mat
	return mat


func _add(mesh: Mesh, at: Vector3, code: String, angles := Vector3.ZERO) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.rotation_degrees = angles
	item.material_override = _finish(code)
	_vessel.add_child(item)
	return item


func _box(at: Vector3, extent: Vector3, code: String, angles := Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = extent
	return _add(box, at, code, angles)


func _lathe(
	at: Vector3, radius: float, height: float, code: String, angles := Vector3.ZERO, ratio := 1.
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 1
	mesh.bottom_radius = radius
	mesh.top_radius = radius * ratio
	mesh.height = height
	return _add(mesh, at, code, angles)


func _exterior() -> void:
	# A curved panorama prevents a visible edge when the captain looks sideways.
	var background := SurfaceTool.new()
	background.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in 100:
		for vert: Vector2 in [
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)
		]:
			var t: float = (x + vert.x) / 100.
			var theta: float = (t - .5) * 3.22
			# Sun in the window left of centre. Original horizon is at 83.8% height.
			# Compress the outer quarters of the painting where a skiff has no walls.
			var edge := maxf(absf(theta) - .60, 0.)
			var u := .5 + signf(theta) * (minf(absf(theta), .60) / 2.28 + edge * .229)
			var y: float = (.838 - vert.y) * 1.57 - .032
			background.set_uv(Vector2(u, vert.y))
			background.add_vertex(Vector3(sin(theta), y, -cos(theta)) * 134000.)
	_horizon = MeshInstance3D.new()
	_horizon.mesh = background.commit()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://game/horizon.gdshader")
	sky.set_shader_parameter("painted_sky", SKY)
	var noise := FastNoiseLite.new()
	noise.seed = 971
	noise.frequency = .018
	noise.fractal_octaves = 6
	var wisps := noise.get_seamless_image(512, 512)
	wisps.generate_mipmaps()
	sky.set_shader_parameter("clouds", ImageTexture.create_from_image(wisps))
	_horizon.material_override = sky
	_horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_horizon.position = Vector3(0, 590, 820)
	add_child(_horizon)
	_brig.position = Vector3(45000, -2850, -97000)
	add_child(_brig)


func _process(delta: float) -> void:
	_time += delta
	# Slow passage across the stern, with heave and roll on the swell.
	_brig.position.x = 96000.0 - fposmod(51000.0 + _time * 482. + _travel * 11950., 192000.0)
	_brig.position.y = -2850. + sin(_time * 1.3) * 125.
	_brig.rotation.z = sin(_time * .97) * .023
	_brig.rotation.x = sin(_time * .7) * .062


func _shell() -> void:
	# Quarter gallery, windows and wainscoting.
	_box(Vector3(0, -765, 0), Vector3(4600, 65, 5000), "oak9e8071")
	_box(Vector3(0, 1550, 0), Vector3(4600, 84, 5000), "oak85645b")
	for z in [-1280, -520, 235, 990]:
		_box(Vector3(0, 1440, z), Vector3(4350, 174, 185), "oakc39e84")
		_box(Vector3(0, 1355, z), Vector3(4350, 15, 197), "79451f")
	_box(Vector3(0, -423, -1370), Vector3(4210, 683, 88), "oak856153")
	_box(Vector3(0, 1315, -1370), Vector3(4210, 456, 112), "oak906851")
	_box(Vector3(0, -69, -1313), Vector3(4190, 89, 208), "oakf6d999")
	_box(Vector3(0, -118, -1250), Vector3(4210, 22, 120), "bb8240")
	_box(Vector3(0, -147, -1305), Vector3(4210, 38, 154), "oakbb865f")
	_box(Vector3(0, 1081, -1354), Vector3(4180, 92, 190), "oakceae91")
	for side in [-1, 1]:
		_box(Vector3(1690 * side, 498, -1365), Vector3(870, 1180, 96), "oak967560")
		_box(Vector3(2040 * side, 430, 220), Vector3(135, 2220, 3230), "oak94725d")
		for z in [-1320, -545, 240, 1060]:
			_box(Vector3(1900 * side, 390, z), Vector3(215, 2220, 156), "oakca9c71")
		_bookcase(side)
	for n in range(-4, 5):
		_box(Vector3(n * 435, -348, -1313), Vector3(412, 302, 50), "oakc7a078")
		_box(Vector3(n * 435, -348, -1285), Vector3(378, 257, 12), "143337")
		_box(Vector3(n * 435, -348, -1278), Vector3(360, 239, 7), "79451f")
		_box(Vector3(n * 435, -348, -1272), Vector3(352, 231, 8), "163233")
	for x in [-1320, -440, 440, 1320]:
		_box(Vector3(x, 504, -1352), Vector3(78, 1162, 125), "oakc09166")
		_box(Vector3(x, 504, -1286), Vector3(47, 1162, 28), "oakdec09a")
		for d in [-1, 1]:
			_box(Vector3(x + d * 31, 504, -1280), Vector3(6, 1106, 6), "bb8240")
		for y in [10, 1022]:
			_box(Vector3(x, y, -1310), Vector3(122, 92, 160), "oakd7b68f")
			for t in [-45, 42]:
				_box(Vector3(x, y + t, -1309), Vector3(143, 12, 184), "bb8240")
			_lathe(Vector3(x, y, -1228), 16, 6, "edb964", Vector3(90, 0, 0))
	for x in [-880, 0, 880]:
		for dx in [0]:
			_box(Vector3(x + dx, 508, -1372), Vector3(15, 1090, 30), "oakaa8b71")
		for y in [300, 816]:
			_box(Vector3(x, y, -1374), Vector3(810, 15, 34), "oakce986e")
		for side in [-1, 1]:
			_box(
				Vector3(x + side * 360, 933, -1359),
				Vector3(19, 244, 38),
				"oakd1a383",
				Vector3(0, 0, side * 25)
			)
	# Window frames should remain warm in the backlight.
	var fill := OmniLight3D.new()
	fill.name = "Skylight"
	fill.position = Vector3(0, 460, -800)
	fill.light_color = Color("ffb46f")
	fill.light_energy = 2.3
	fill.omni_range = 1730
	fill.omni_attenuation = .66
	_vessel.add_child(fill)


func _bookcase(side: int) -> void:
	var root := Node3D.new()
	root.position = Vector3(1700 * side, 0, -943)
	root.rotation.y = -side * .5
	_vessel.add_child(root)
	for i in 5:
		var h: float = -260 + 245 * i
		var shelf := _box(Vector3(0, h, 38), Vector3(600, 33, 302), "oake4bda2")
		shelf.reparent(root, false)
		var rail := _box(Vector3(0, h + 47, 175), Vector3(593, 10, 14), "bb8240")
		rail.reparent(root, false)
		if i == 4:
			continue
		var left: float = -267
		while left < 224:
			var thick := _seeded.randf_range(27, 65)
			var tall := _seeded.randf_range(125, 208)
			var base := Vector3(left + thick * .5, h + 19 + tall * .5, 34)
			var book := _box(
				base,
				Vector3(thick - 2, tall, 185),
				["6b291d", "24373a", "563120", "874d26", "283633"][_seeded.randi_range(0, 4)]
			)
			book.reparent(root, false)
			for off in [-1, 1]:
				var band := _box(
					base + Vector3(0, off * tall * .33, 94), Vector3(thick - 2, 5, 4), "bb8240"
				)
				band.reparent(root, false)
			left += thick
	for x in [-288, 288]:
		var post := _box(Vector3(x, 227, 53), Vector3(52, 1040, 345), "oakb18f6e")
		post.reparent(root, false)
	_batch_stock(root)


func _curtains() -> void:
	# Each cloth is gathered into an actual pleated surface at its brass tie.
	for side in [-1, 1]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 54:
			for j in 32:
				for corner: Vector2 in [
					Vector2(0, 0),
					Vector2(0, 1),
					Vector2(1, 1),
					Vector2(1, 1),
					Vector2(1, 0),
					Vector2(0, 0)
				]:
					var u: float = (i + corner.x) / 54.
					var v: float = (j + corner.y) / 32.
					var top := maxf(0, v - .31) / .69
					var drape := pow(top, 2.4)
					var wave := cos(u * 30 + top * .6)
					var width := 138 + 800 * drape + 258 * maxf(.0, .31 - v) * 3.2
					var fold := .76 + .24 * wave
					var color := (
						Color("842f25")
						if u < .943
						else (Color("d69b48") if u < .985 else Color("441919"))
					)
					st.set_color(color.darkened(1. - fold))
					st.add_vertex(
						Vector3(
							side * (1395 - width * (u - .23)),
							-134 + v * 1280 + 20 * wave,
							-1120 + wave * (28 + 26 * drape) + 44 * sin(v * 6)
						)
					)
		st.generate_normals()
		var fabric := MeshInstance3D.new()
		fabric.mesh = st.commit()
		var cloth := StandardMaterial3D.new()
		cloth.vertex_color_is_srgb = true
		cloth.vertex_color_use_as_albedo = true
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.roughness = .95
		fabric.material_override = cloth
		_vessel.add_child(fabric)
		for y in [241, 251, 265]:
			_lathe(Vector3(side * 1350, y, -1075), 107, 10, "edb964")
		_lathe(Vector3(side * 1280, 164, -998), 5, 145, "edb964")
		_lathe(Vector3(side * 1280, 72, -998), 22, 57, "bb8240", Vector3.ZERO, .4)


func _gallery_table() -> void:
	_box(Vector3(0, -56, -142.5), Vector3(1940, 106, 1015), "oakba8460")
	_box(Vector3(0, -20, -142.5), Vector3(1960, 15, 1035), "oakfdc38e")
	_box(Vector3(0, -90, -142.5), Vector3(1954, 20, 1028), "oakceaf83")
	_box(Vector3(0, -142, -142), Vector3(1840, 147, 925), "oak917264")
	for x in [-839, 839]:
		for z in [-541, 268]:
			_lathe(Vector3(x, -440, z), 72, 610, "oakb78963", Vector3.ZERO, 1.2)
			for h in [-204, -226, -643, -665]:
				_lathe(Vector3(x, h, z), 94, 13, "bb8240")
	# Thick solid walnut top with a brass lip, handrest and secured corners.
	_box(Vector3(0, -3.5, -142.5), Vector3(1930, 7, 1005), "oakf4ddc1")
	for x in [-942, 942]:
		_box(Vector3(x, 2, -142), Vector3(5, 5, 978), "bb8240")
		_box(Vector3(x, 4, -142), Vector3(15, 10, 983), "oakb58868")
		for z in [-613, 323]:
			# Stepped brass corner shoe with a slotted fixing and washer.
			_box(Vector3(x, 8, z), Vector3(52, 8, 61), "79451f")
			_box(Vector3(x, 12, z), Vector3(48, 3, 57), "edb964")
			_box(Vector3(x, 14, z), Vector3(42, 2, 51), "bb8240")
			_lathe(Vector3(x, 15, z), 15, 2, "79451f")
			_lathe(Vector3(x, 16, z), 12, 2, "edb964")
			_lathe(Vector3(x, 17, z), 10, 2, "79451f")
			_lathe(Vector3(x, 19, z), 9, 3, "f5d383", Vector3.ZERO, .79)
			_box(Vector3(x, 20.7, z), Vector3(14, .6, 1.9), "79451f", Vector3(0, x * .04, 0))
	for z in [-621, 335]:
		_box(Vector3(0, 1, z), Vector3(1877, 2, 5), "bb8240")
		_box(Vector3(0, 1, z + 7), Vector3(1877, 2, 2), "edb964")
	_box(Vector3(0, 15, -632), Vector3(1930, 35, 34), "oakd69f76")
	_box(Vector3(0, -51, 369), Vector3(1932, 6, 6), "bb8240")


# A stock BoxMesh maps the entire board to each face, stretching long rails
# into horizontal streaks. Cut a section of walnut at the scale of the timber.
func _timber(box: BoxMesh, at: Vector3) -> ArrayMesh:
	var data := box.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var cut := Vector2(sin(at.x + at.y), cos(at.y + at.z)) * .055
	for i in points.size():
		var face := normals[i].abs().max_axis_index()
		var along := (face + 1) % 3
		var across := (face + 2) % 3
		if box.size[across] > box.size[along]:
			along = across
			across = (face + 1) % 3
		var scale := Vector2(maxf(1170., box.size[along]), maxf(530., box.size[across]))
		uv[i] = Vector2(.5, .5) + cut + .875 * Vector2(points[i][along], points[i][across]) / scale
	data[Mesh.ARRAY_TEX_UV] = uv
	var timber := ArrayMesh.new()
	timber.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return timber


# Batch the static fittings by material. Keep each bookcase separate for
# culling at the seated and close-up cameras. Curtains and lights stay live.
func _batch_stock(root: Node3D) -> void:
	var brushes: Dictionary[Material, SurfaceTool] = {}
	for piece in root.get_children():
		if not piece is MeshInstance3D or not piece.mesh is PrimitiveMesh:
			continue
		var finish: Material = piece.material_override
		if not brushes.has(finish):
			brushes[finish] = SurfaceTool.new()
			brushes[finish].begin(Mesh.PRIMITIVE_TRIANGLES)
		var mesh: Mesh = piece.mesh
		if mesh is BoxMesh and finish is StandardMaterial3D and finish.albedo_texture:
			mesh = _timber(mesh, piece.position)
		brushes[finish].append_from(mesh, 0, piece.transform)
		piece.free()
	for finish in brushes:
		var stock := MeshInstance3D.new()
		stock.mesh = brushes[finish].commit()
		stock.material_override = finish
		root.add_child(stock)


func _joinery(mesh: Mesh, at: Vector3, shader: Shader, title: String) -> void:
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	item.position = at
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("stage", _stage)
	mat.set_shader_parameter("walnut", WOOD)
	item.material_override = mat
	_vessel.add_child(item)


func _table() -> void:
	if _stage == 2:
		_gallery_table()
		_batch_stock(_vessel)
	# Thin dressed face above the planks and below the desk-prop contact patches.
	var face := PlaneMesh.new()
	face.size = Vector2(1930, 1005) if _stage == 2 else Vector2(1918, 997)
	_joinery(
		face, Vector3(0, .4, -142.5), preload("res://game/tabletop.gdshader"), "Dressed planks"
	)
	var pad := BoxMesh.new()
	pad.size = Vector3(1190, 4, 760)
	_joinery(pad, Vector3(0, 2, -85), preload("res://game/desk_pad.gdshader"), "Chart pad")


# All turned stock, including the tied spare charts, in a single indexed surface.
# Axial distance, radius, and finish for the cut leading to that point.
func _turn(
	brush: SurfaceTool, offset: int, at: Vector3, axis: Basis, profile: Array, extent: float
) -> int:
	var start := Vector2(profile[0][0], profile[0][1])
	for i in range(1, profile.size()):
		var row: Array = profile[i]
		var stop := Vector2(row[0], row[1])
		var tangent := (stop - start).normalized()
		brush.set_uv2(Vector2(row[2], extent))
		for j in SIDES + 1:
			var ang := TAU * j / SIDES
			var radius := axis.x * cos(ang) + axis.y * sin(ang)
			brush.set_normal(radius * tangent.x - axis.z * tangent.y)
			for p: Vector2 in [start, stop]:
				brush.set_uv(Vector2(ang, p.x))
				brush.add_vertex(at + axis.z * p.x + radius * p.y)
			if j > 0:
				for index in [0, 1, 3, 3, 2, 0]:
					brush.add_index(offset + index)
				offset += 2
		offset += 2
		start = stop
	return offset


func _accessories() -> void:
	var brush := SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset := 0
	var collar := Stock.EBONY if _stage == 0 else Stock.ENAMEL
	for x in [-551, 551]:
		var hub := Vector3(x, 22, -85)
		offset = _turn(
			brush, offset, hub, Basis.IDENTITY, [[-331, 20], [331, 20, Stock.PAPER]], 331
		)
		for side in [1, -1]:
			var axis := Basis(Vector3.UP, PI) if side < 0 else Basis.IDENTITY
			offset = _turn(
				brush,
				offset,
				hub + axis.z * 331,
				axis,
				[
					[0, 20],
					[0, 21, Stock.BRONZE],
					[1, 22, Stock.BRASS],
					[3, 22, Stock.BRASS],
					[4, 20, Stock.BRONZE],
					[10, 20, collar],
					[11, 22, Stock.BRASS],
					[13, 22, Stock.BRASS],
					[14, 21, Stock.BRONZE],
					[14, 17, Stock.BRONZE],
					[16, 17, Stock.BRASS],
					[18, 14, Stock.BRASS],
					[19, 11, Stock.BRONZE],
					[21, 11, Stock.EBONY],
					[23, 14, Stock.EBONY],
					[26, 15, Stock.EBONY],
					[29, 14, Stock.EBONY],
					[30, 13, Stock.BRASS],
					[31, 13, Stock.BRASS],
					[32, 11, Stock.BRONZE],
					[32, 8, Stock.BRONZE],
					[34, 7, Stock.BRASS],
					[35, 0, Stock.BRASS]
				],
				35
			)
	for i in _stage + 1:
		var at := Vector3(230 + i * 5, 55 if i == 2 else 21, -537 if i == 2 else -559 + i * 43)
		var half := 195.5 - i * 4.
		offset = _turn(
			brush,
			offset,
			at,
			Basis(Vector3.UP, PI * .5),
			[
				[-half + 5, 0],
				[-half, 20, Stock.LEAVES],
				[-half + 1, 21, Stock.PAPER],
				[-131, 21, Stock.PAPER],
				[-130, 22, Stock.BRONZE],
				[-118, 22, Stock.TAPE],
				[-117, 21, Stock.BRONZE],
				[117, 21, Stock.PAPER],
				[118, 22, Stock.BRONZE],
				[130, 22, Stock.TAPE],
				[131, 21, Stock.BRONZE],
				[half - 1, 21, Stock.PAPER],
				[half, 20, Stock.PAPER],
				[half - 5, 0, Stock.LEAVES]
			],
			half
		)
	_joinery(brush.commit(), Vector3.ZERO, preload("res://game/spindles.gdshader"), "Chart rollers")


func set_horizon(
	travel: float, azimuth: float, daylight: float, storm: float, merchant: float
) -> void:
	_travel = travel
	var sky: ShaderMaterial = _horizon.material_override
	sky.set_shader_parameter("drift", travel * .136)
	sky.set_shader_parameter("azimuth", azimuth)
	sky.set_shader_parameter("daylight", daylight)
	sky.set_shader_parameter("storm", storm)
	_brig.visible = merchant > .005
	_brig.scale = Vector3.ONE * maxf(.005, merchant)


func watch_light(night: float, bolt: float) -> void:
	_horizon.material_override.set_shader_parameter("night", night)
	_horizon.material_override.set_shader_parameter("flash", bolt)
	if is_instance_valid(_fill):
		_fill.light_energy = _base_energy * (1. - .84 * night)
		_fill.light_color = Color("ffc684").lerp(Color("ff9e4e"), night)
