extends "res://game/shores.gd"
## Open water takes its palette from the local conditions. Only a sighting
## can introduce a landmark. All presets are overridable in 窗景.json.
const WATERS := ["霜鸦海", "北星海", "镜雾海", "落日海", "朝风海", "珊瑚海", "暖潮海", "烬火海"]
# Coast, harbour, landmark, hidden landmark, hidden model, water, daylight, rain.
const REGIONS := [
	["floe", "灰鸦港", "浮冰岬", "铁钟岛", "bell", "396b88", .91, .24],
	["pine", "北星港", "雪鲸湾", "极夜礁", "cape", "276485", .83, .04],
	["mist", "镜灯港", "雾墙岛", "银鳐湾", "shell", "376e74", .82, .39],
	["bluff", "赤帆港", "斜阳湾", "锈锚礁", "bell", "753438", .01, 0.],
	["organ", "晨潮港", "风琴礁", "蓝鳍岛", "shell", "19689d", .62, .09],
	["coral", "珊瑚港", "赤砂滩", "泪珠礁", "cape", "22a3a8", .66, 0.],
	["lagoon", "椰林港", "金叶岛", "龟背礁", "mangrove", "139a81", 1., 0.],
	["ember", "黑石港", "烟脊岬", "熔金岛", "amber", "44354e", .0, .21],
]
const ASH := Color("332838")
const ICE := Color("75cde1")
const CHALK := Color("a89a79")
const SNOW := Color("f1ffff")


static func install(catalog: Dictionary) -> Array[String]:
	var models: Array[String] = []
	for index in REGIONS.size():
		var r: Array = REGIONS[index]
		var kind: String = r[0]
		models.append_array([kind, kind + "_quay"])
		var water := {
			"海水": r[5],
			"晴空": r[6],
			"风雨": r[7],
			"日照": 1. - .45 * r[6] - .55 * r[7],
			"商船": .35 if kind in ["organ", "lagoon", "bluff"] else 0.
		}
		catalog[WATERS[index]] = water
		for i in 3:
			var scene := water.duplicate()
			scene["地貌"] = [kind + "_quay", kind, r[4]][i]
			scene["商船"] = .77 if i == 0 else 0.
			catalog[r[i + 1]] = scene
	catalog["青螺洲"] = {"地貌": "lagoon", "海水": "158f96", "晴空": .88, "商船": 0.}
	catalog["漏沙礁"] = {"地貌": "bluff", "海水": "925a48", "晴空": .24, "商船": 0.}
	return models


func build(kind: String) -> void:
	_rng.seed = kind.hash()
	_mesh = SurfaceTool.new()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var land := kind.trim_suffix("_quay")
	match land:
		"floe":
			_pack_ice()
		"pine":
			_fjord()
		"mist":
			_karst()
		"organ":
			_organ()
		"bluff", "coral", "lagoon":
			_shoal(land)
		"ember":
			_caldera()
	if kind.ends_with("_quay"):
		_jetty(land)
	var obj := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_is_srgb = true
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .89
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh.index()
	obj.mesh = _mesh.commit()
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	_mesh = null


func _pack_ice() -> void:
	for n in 17:
		var x := -13. + 1.64 * n
		var at := Vector3(x, -.7, _rng.randf_range(-2.4, 2.4))
		var h := _rng.randf_range(3., 11.) * (.98 - absf(x) * .046)
		var tint := Color("447bad").lerp(ICE, _rng.randf())
		var crown := at + Vector3(1.2, h, -.38)
		_rod(at, crown, 2.9, 1.23, tint, 5)
		_rod(crown - UP * .07, crown + UP * .48, 1.42, 1.14, SNOW, 6)
	for i in 16:
		var floe := Vector3(_rng.randf_range(-17., 18.), .18, _rng.randf_range(3., 9.))
		_mound(floe, Vector3(_rng.randf_range(.8, 2.4), .57, 1.31), ICE.lerp(SNOW, .56), true, 6)


func _fjord() -> void:
	for i in 7:
		var p := Vector3(-11.7 + i * 3.8, -.76, -3.)
		var h := _rng.randf_range(6.5, 14.)
		_rod(p, p + UP * h, 4.4, .11, SLATE, 7)
		_rod(p + UP * h * .54, p + UP * h, 2.21, .14, SNOW, 7)
	_mound(Vector3.ZERO, Vector3(14.5, 2.17, 4.37), SLATE, false, 17)
	for i in 28:
		var p := Vector3(_rng.randf_range(-12., 12.), 1.5, _rng.randf_range(-1., 2.6))
		var h := _rng.randf_range(2.45, 5.7)
		_rod(p, p + UP, .16, .14, WOOD, 5)
		for k in 3:
			var b := p + UP * (.88 + h * k * .22)
			_rod(b, b + UP * h * .56, 1.18 - .22 * k, .04, JADE.darkened(k * .08), 6)
			_rod(b + UP * h * .21, b + UP * h * .56, .82 - .14 * k, .07, SNOW, 6)


func _karst() -> void:
	for i in 8:
		var pos := Vector3(-12. + i * 3.76, .12, _rng.randf_range(-2., 2.))
		var h := _rng.randf_range(4., 14.)
		var w := _rng.randf_range(1.97, 3.81)
		var shade := Color("4f6773").lerp(Color("98a4a3"), _rng.randf())
		_mound(pos + UP * h * .31, Vector3(w, h * .65, w), shade, true)
		_mound(pos + UP * h * .85, Vector3(w * .74, h * .27, w * .77), shade.lightened(.11))
		_mound(pos + UP * h * 1.08, Vector3(w * .71, .94, w * .69), JADE)
		for j in 4:
			var vine := pos + _dir(.73 * j) * w * .66 + UP * h * 1.07
			_rod(vine, vine + DOWN * h * .31, .34, .03, GREEN, 4)


func _organ() -> void:
	for j in 3:
		for i in 16:
			var x := i * 1.72 - 12.9 + (j % 2) * .86
			var pos := Vector3(x, -.52, -2.5 + j * 1.63)
			var h := (7.7 + 5.9 * sin(i * .69) + _rng.randf_range(-.32, .32)) * (1. - j * .24)
			var crown := pos + UP * h
			_rod(pos, crown, 1.1, 1.1, SLATE.lerp(Color("7899aa"), _rng.randf()), 6)
			_rod(crown, crown + UP * .24, 1.11, 1.11, Color("a5b2b4"), 6)


func _shoal(kind: String) -> void:
	var coast := RUST if kind == "bluff" else Color("fed082")
	_mound(Vector3.ZERO, Vector3(14.1, 2.37, 5.2), coast, false, 16)
	if kind == "lagoon":
		for i in 6:
			var p := Vector3(i * 3.67 - 9., 1.72, sin(i) * 1.45)
			_mound(p, Vector3(4., 1.71, 3.41), JADE)
			_palm(p, _rng.randf_range(5.7, 8.12), 2.34 * cos(i * 2.33))
	elif kind == "bluff":
		for i in 9:
			var p := Vector3(i * 2.62 - 10.6, .78, -1.76)
			var h := _rng.randf_range(3., 9.72)
			for j in 5:
				var b := p + UP * h * j * .2
				var shade: Color = [RUST, CHALK, Color("ba4623"), RUST, Color("ffae53")][j]
				_rod(b, b + UP * h * .21, 2.61 - j * .15, 2.53 - j * .14, shade, 7)
	else:
		# Branching sea fans in the tidal pools.
		for i in 13:
			var p := Vector3(i * 1.9 - 11.4, 1.21, sin(2.37 * i) * 2.56)
			var h := _rng.randf_range(1.63, 5.21)
			var coral := RED.lerp(Color("f1907a"), _rng.randf())
			_rod(p, p + UP * h, .42, .2, coral, 6)
			for s: float in [-1., 1.]:
				var t := p + UP * h * .46
				var arm := t + Vector3(1.4 * s, .16 * h, .32)
				_rod(t, arm, .27, .22, coral, 6)
				_rod(arm, arm + UP * .37 * h, .22, .1, coral.lightened(.17), 6)


func _caldera() -> void:
	var crater := Vector3(-2.9, 10., -.56)
	_rod(Vector3(-2., -.87, -1.), crater, 12.3, 3.12, ASH, 13)
	_rod(crater, crater + UP * .46, 3.2, 2.81, Color("ff6627"), 13)
	for i in 7:
		var radial := _dir(.51 * i)
		var last := crater + radial * 3.
		for k in 6:
			var p := (
				crater
				+ radial * (3.41 + 1.42 * k)
				- UP * (k * 1.72)
				+ Vector3.RIGHT * (.49 * sin(k * 2.6))
			)
			_rod(last, p, .21, .14, RED if k % 2 else GOLD, 5)
			last = p
	for i in 15:
		var p := Vector3(-13.1 + 1.95 * i, .13, _rng.randf_range(1.6, 3.86))
		_mound(p, Vector3(2.7, _rng.randf_range(1.5, 4.4), 2.7), ASH.lerp(SLATE, .34), true, 7)


func _jetty(kind: String) -> void:
	var root := Vector3(2., .93, 6.11)
	_block(root - UP * 1.43, Vector3(20., 1.51, 3.43), WOOD)
	for i in 7:
		var p := root + Vector3(-8.4 + i * 2.74, 0, .18)
		var h := _rng.randf_range(1.81, 3.21)
		var paint := (
			[RED, Color("f0bc76"), IVORY] if kind in ["pine", "floe"] else [BONE, IVORY, CHALK]
		)
		_block(p, Vector3(2.43, h, 1.92), paint[i % 3])
		var top := p + UP * h
		var tile: Color = JADE if kind in ["organ", "mist"] else RED
		_rod(top, top + UP * 1.72, 1.86, .03, tile, 4)
		_block(p + Vector3(0., 0., 1.), Vector3(.66, 1.24, .14), DARK)
		_block(p + Vector3(.68, 1., 1.), Vector3(.55, .62, .16), GOLD)
	for x in [-9., -4.3, .62, 5.3, 9.]:
		var p := root + Vector3(x, -1.34, 1.7)
		_rod(p, p + UP * 1.86, .19, .19, WOOD, 5)
	_skiff(root + Vector3(-4.11, -.94, 3.43))
	var flag := root + Vector3(8., 0., 1.64)
	_rod(flag, flag + UP * 8., .15, .13, WOOD)
	_tri(flag + UP * 7.96, flag + Vector3(3.81, 7.21, 0), flag + UP * 6.33, RED)
