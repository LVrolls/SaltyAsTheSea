extends Node3D
## Rain belongs to the desk. A streak, the bead it leaves and the secondary
## droplets kicked up on contact share the same anchor and clock in millimetres.
const SprayShader = preload("res://game/spray.gdshader")
const DROPS := 1220
const RAIN_QUADS := DROPS * 5
const JETS := 59
const FOAM := 212
const PLUMES := [Vector3(395, 6.5, 167), Vector3(-434, 6.5, -307)]
var _paper: ShaderMaterial
var _water := ShaderMaterial.new()
var _beads := MultiMesh.new()
var _sheets := MultiMesh.new()
var _start := -INF


func setup(desk) -> void:
	name = "Sea spray"
	hide()
	_paper = desk.paper_material
	_paper.set_shader_parameter("wet", 0.)
	_water.shader = SprayShader
	_water.render_priority = 2
	_water.set_shader_parameter("chart", desk.viewport.get_texture())
	_water.set_shader_parameter("froth", _paper.get_shader_parameter("fiber"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 49037
	# INSTANCE_CUSTOM.a selects a shape. Each five-quad set is one bead,
	# one streak and three smaller droplets. Slots 5 to 12 form a jet. The two
	# moving surfaces, wet footprints, foam and runoff use 13 to 17.
	var batch := _beads
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = RAIN_QUADS + PLUMES.size() * (JETS * 8 + 1) + FOAM + 2
	batch.custom_aabb = AABB(Vector3(-1200, 0, -950), Vector3(2400, 900, 1620))
	var index := 0
	for i in DROPS:
		var x := rng.randf_range(-901, 901)
		var z := rng.randf_range(-597, 326)
		var height := .76
		if absf(x) < 595 and absf(z + 85) < 380:
			height = 4.4
		if absf(x) < 524 and absf(z + 85) < 331:
			height = 6.4
		var at := Transform3D(Basis.IDENTITY, Vector3(x, height, z))
		var radius := 1.35 + 5.3 * pow(rng.randf(), 2.5)
		var data := Color(rng.randf(), radius, rng.randf(), 0.)
		for k in 5:
			data.a = float(k)
			batch.set_instance_transform(index, at)
			batch.set_instance_custom_data(index, data)
			index += 1
	for i in PLUMES.size():
		batch.set_instance_transform(index, Transform3D(Basis.IDENTITY, PLUMES[i]))
		batch.set_instance_custom_data(index, Color(0., 0., i, 14.))
		index += 1
		for j in JETS:
			var at := Transform3D(Basis.IDENTITY, PLUMES[i])
			at.origin += Vector3(rng.randfn(0, 13), 0, rng.randfn(0, 11))
			var data := Color(rng.randf(), rng.randf(), rng.randf(), 0.)
			for k in 8:
				data.a = 5. + float(k)
				batch.set_instance_transform(index, at)
				batch.set_instance_custom_data(index, data)
				index += 1
	# The pad and plank are at different heights along the near edge.
	for i in 2:
		batch.set_instance_transform(index, Transform3D(Basis.IDENTITY, PLUMES[0]))
		batch.set_instance_custom_data(index, Color(i, 0., 0., 17.))
		index += 1
	for i in FOAM:
		batch.set_instance_transform(index, Transform3D(Basis.IDENTITY, PLUMES[0]))
		batch.set_instance_custom_data(index, Color(rng.randf(), rng.randf(), rng.randf(), 16.))
		index += 1
	_display(batch)
	# The water sheet connects the emerging jets for the first instant.
	var crown := PlaneMesh.new()
	crown.subdivide_width = 224
	crown.subdivide_depth = 17
	var rims := _sheets
	rims.transform_format = MultiMesh.TRANSFORM_3D
	rims.use_custom_data = true
	rims.mesh = crown
	rims.instance_count = PLUMES.size() + 1
	rims.custom_aabb = batch.custom_aabb
	for i in PLUMES.size():
		rims.set_instance_transform(i, Transform3D(Basis.IDENTITY, PLUMES[i]))
		rims.set_instance_custom_data(i, Color(0., 0., i, 13.))
	# Starboard is closer to the captain. A secondary breaker clears the near rail.
	rims.set_instance_transform(PLUMES.size(), Transform3D(Basis.IDENTITY, PLUMES[0]))
	rims.set_instance_custom_data(PLUMES.size(), Color(0., 0., 0., 15.))
	_display(rims)


func _display(batch: MultiMesh) -> void:
	var splashes := MultiMeshInstance3D.new()
	splashes.multimesh = batch
	splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splashes.material_override = _water
	add_child(splashes)


func apply_weather(rain: float, impact: float, elapsed: float, soft: bool) -> void:
	# The crest bursts once, even if the peak is held for several frames.
	if impact <= 0. or elapsed < _start:
		_start = -INF
	if impact >= .83 and is_inf(_start):
		_start = elapsed - .105 * smoothstep(.83, 1., impact)
	var wet := maxf(rain, impact * .86)
	if wet <= 0. and not visible:
		return
	visible = wet > 0.
	_paper.set_shader_parameter("wet", wet)
	if visible:
		var strike := elapsed - _start if is_finite(_start) else -1.
		# Ordinary rain submits just the first part of the quad batch.
		_beads.visible_instance_count = RAIN_QUADS if strike < 0. else -1
		_sheets.visible_instance_count = -1 if strike >= 0. and strike < .43 else 0
		_water.set_shader_parameter("weather", Vector4(rain, impact, elapsed, strike))
		_water.set_shader_parameter("soft", soft)
