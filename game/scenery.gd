extends Node3D
## The gallery receives lookout observations only. It has no access to hex coordinates.
const Harbors = preload("res://game/harbors.gd")
const Shores = preload("res://game/shores.gd")
const FarShore = preload("res://game/far_shores.gd")
const River = preload("res://game/river.gd")
const Events = preload("res://game/sea_events.gd")
const MODEL_IDS := ["whiteport", "lighthouse", "shell", "bell", "amber", "cape", "mangrove"]
const CONFIG := "res://art/seascapes.json"
const OVERRIDE := "窗景.json"
var catalog: Dictionary
var events := Events.new()
var river := River.new()
var islands: Dictionary = {}
var rain := MeshInstance3D.new()
var storm := 0.
var sea
var cabin
var sun: DirectionalLight3D
var ambient: Environment
var _effect := ""
var _amount := 0.
var _elapsed := 0.


func setup(ocean, ship, light: DirectionalLight3D, environment: Environment) -> void:
	sea = ocean
	cabin = ship
	sun = light
	ambient = environment
	catalog = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	# Outer islands are cached on first sight. Their silhouettes come only
	# from the lookout, never from the chart currently open on the table.
	for kind in FarShore.install(catalog["海域"]):
		var island := FarShore.new()
		island.name = kind
		island.visible = false
		add_child(island)
		islands[kind] = island
	var path := OS.get_executable_path().get_base_dir().path_join(OVERRIDE)
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f and f.get_length() < 256 * 1024:
			var changes = JSON.parse_string(f.get_as_text())
			if changes is Dictionary:
				_overrides(changes)
	for kind in MODEL_IDS:
		var model: Node3D = Harbors.new() if kind in ["whiteport", "lighthouse"] else Shores.new()
		model.name = kind
		model.visible = false
		add_child(model)
		model.build(kind)
		islands[kind] = model
	add_child(river)
	river.assemble()
	add_child(events)
	var plane := QuadMesh.new()
	plane.size = Vector2(5800, 2630)
	rain.mesh = plane
	rain.position = Vector3(0, 500, -2180)
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rain_mat := ShaderMaterial.new()
	rain_mat.shader = preload("res://game/rain.gdshader")
	rain.material_override = rain_mat
	add_child(rain)


func _overrides(changes: Dictionary) -> void:
	# Only named scenery presets can be overridden. No code or file paths are read from JSON.
	for section in ["海域", "情景", "特例"]:
		if not changes.get(section) is Dictionary:
			continue
		for key in changes[section]:
			var row = changes[section][key]
			if not row is Dictionary:
				continue
			if section != "特例":
				if not catalog[section].has(key):
					catalog[section][key] = {}
				catalog[section][key].merge(row, true)
			else:
				if not catalog[section].has(key):
					catalog[section][key] = {}
				for event in row:
					if row[event] is Dictionary:
						catalog[section][key][event] = row[event]


static func _unit(row: Dictionary, key: String, fallback: float) -> float:
	var number = row.get(key, fallback)
	return clampf(number, 0., 1.) if number is float or number is int else fallback


func profile(view: Dictionary, area: String, event: String) -> Dictionary:
	var name_key: String = area if view.site == "" else view.site
	var stage: int = River.STATIONS.find(view.site) if area == "内河" else -1
	var row: Dictionary = catalog["海域"]["远海"].duplicate()
	if stage in [0, 1, 2]:
		row = {"海水": ["235e54", "226849", "245e61"][stage], "晴空": [.22, .74, .5][stage], "日照": 1.}
	row.merge(catalog["海域"].get(name_key, {}), true)
	row.merge(catalog["情景"].get(event, {}), true)
	row.merge(catalog["特例"].get(name_key, {}).get(event, {}), true)
	if view.site == "白帆港" and event != "storm":
		row["晴空"] = lerpf(.52, _unit(row, "晴空", 0.), view.proximity)
		row["商船"] = _unit(row, "商船", 1.) * smoothstep(.34, 1., view.proximity)
	var kind := str(row.get("地貌", ""))
	return {
		"kind": kind if islands.has(kind) else "",
		"river": stage,
		"bearing": view.bearing,
		"near": view.proximity,
		"water": Color.from_string(str(row.get("海水", "")), Color("114759")),
		"sun": _unit(row, "日照", 1.),
		"day": _unit(row, "晴空", 0.),
		"merchant": _unit(row, "商船", 0.),
		"storm": _unit(row, "风雨", 0.),
		"effect": str(row.get("点景", ""))
	}


func _process(delta: float) -> void:
	_elapsed += delta
	events.show_event(_effect, _amount, _elapsed)


func blend(
	a: Dictionary, b: Dictionary, t: float, travel: float, heading: float, speed: float
) -> void:
	var f := smoothstep(0., 1., t)
	var inland: bool = a.river >= 0 and b.river >= 0
	var mile := lerpf(a.river, b.river, t) if inland else -1.
	var river_weight := 1. - smoothstep(2.55, 3., mile) if inland else 0.
	# Calmer swells on the river. Scale about the actual waterline.
	sea.scale.y = 1. - river_weight * .67
	sea.position.y = -2850. * (1. - sea.scale.y)
	storm = lerpf(a.storm, b.storm, f)
	var day := lerpf(a.day, b.day, f)
	river.move_to(mile, day)
	var light := lerpf(a.sun, b.sun, f)
	var water: Color = a.water.lerp(b.water, f)
	var merchant := lerpf(a.merchant, b.merchant, f)
	# Pan the curved sky and its reflection together as the vessel changes tack.
	var yaw := .104 * sin(heading) + .055 * (1. - cos(heading)) + .036 * sin(travel * .72)
	cabin.set_horizon(travel, yaw, day, storm, merchant)
	sea.mat.set_shader_parameter("sun_direction", Vector3(tan(-.328 - yaw * 2.28), .08, -1))
	sea.set_view(travel, speed, heading, storm, water, light * (1. - day * .84))
	if inland:
		# Looking out over the bow. End flush with the first coastal frame.
		sea.mat.set_shader_parameter("course", Vector4(0., 150. - river.position.z * .001, 1., 0.))
		sea.mat.set_shader_parameter("wake", Vector3.ZERO)
	sun.light_energy = lerpf(.18, .48, light)
	sun.light_color = Color("ffeed7").lerp(Color("d3edff"), maxf(day, storm))
	ambient.ambient_light_color = Color("f9e9d9").lerp(
		Color("99b6ce"), storm * .85 + day * (1. - storm) * .21
	)
	rain.visible = storm > .04
	rain.material_override.set_shader_parameter("storm", storm)
	_effect = a.effect if t < .5 else b.effect
	_amount = 1. if a.effect == b.effect else absf(1. - 2. * f)
	for kind in islands:
		islands[kind].visible = false
	if a.kind == b.kind:
		_land(a.kind, lerpf(a.near, b.near, f), lerpf(a.bearing, b.bearing, f), 0.)
	else:
		_land(a.kind, a.near, a.bearing, -smoothstep(.0, .73, t))
		_land(b.kind, b.near, b.bearing, 1. - smoothstep(.24, 1., t))


func _land(kind: String, nearness: float, bearing: float, passage: float) -> void:
	if kind.is_empty() or absf(passage) > .99:
		return
	var model: Node3D = islands[kind]
	if model.get_child_count() == 0 and model is FarShore:
		model.build(kind)
	model.visible = true
	var depth := lerpf(94500., 65900., nearness)
	var side := 1. if bearing < 0. else -1.
	var lateral := side * lerpf(.12, .32, absf(bearing))
	if kind == "whiteport":
		lateral = .098 + .24 * (1. - nearness) + absf(bearing) * .06
	if kind == "lighthouse":
		lateral = -.088 + .055 * (1. - nearness)
	if kind == "shell":
		lateral = -.06 - .1 * bearing
	# Follow the receding shore across the window. Never scale a 2D picture.
	lateral += passage * .92
	model.position = Vector3(lateral * depth, -2850., -depth)
	model.rotation.y = -.19 * lateral
	var shade := Color.WHITE.lerp(Color("677d96"), storm * .82)
	for child in model.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D:
			child.material_override.albedo_color = shade
