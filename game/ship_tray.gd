extends Node3D
## Five carved wells, viewed from the captain's camera like the cards.
## Each well is one mesh. Only rebuild a well when its contents change.
const FACE = preload("res://art/type/NotoSerifCJK-Bold.otf")
const IDS := ["tray_hull", "tray_food", "tray_cargo", "tray_coins", "tray_ap"]
const NAMES := ["船体", "补给", "空舱", "银币", "行动"]
const EDGES := [264, 458, 660, 960, 1134, 1284]
const GOLD := Color("edc578")
const SHADE := Color("6e4526")
const SHINE := Color("ffe9aa")
const VELVET := Color("133b3d")
const DARK := Color("081d20")
const WALNUT := Color("503127")
const BRASS := Color("aa773e")
const SCALE_DEPTH := .43
# Local coordinates keep the lamp reflection fixed to the tray when the camera
# moves. The brass plates, velvet inserts and enamel tokens share one batch.
const TRAY_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float highlight = 0.;
uniform float elapsed = .5;
varying float flash;
varying vec3 point;
void vertex() {
	point = VERTEX;
	flash = 0.;
	// UV stores the piece's hinge in tray space. UV2.x selects lift or drop.
	if (abs(UV2.x) > .5) {
		float t = max(0., elapsed - UV2.y);
		bool drop = UV2.x > 0.;
		float lift_end = UV2.x < -1.5 ? .16 : .297;
		float flight = drop ? 1. - smoothstep(.035,.255,t) : smoothstep(.025,lift_end,t);
		float bounce = drop ? .19 * sin(3.14159 * smoothstep(.255,.37,t)) : 0.;
		float lift = flight + bounce;
		float angle = lift * (drop ? .34 : -.40);
		float size = 1. - smoothstep(.36,1.,flight) + .11 * sin(3.14159 * flight);
		vec2 d = VERTEX.xy - UV;
		VERTEX.xy = UV + size * mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) * d;
		VERTEX.xy += vec2(drop ? 7. : -7., 14.) * lift;
		VERTEX.z += lift * 8.;
		flash = .26 * (drop ? (1. - smoothstep(.25,.42,t)) : smoothstep(0.,.08,t));
	}
}
void fragment() {
	vec2 p = vec2(800. + point.x, 500. - point.y);
	float fleck = fract(dot(fract(vec2(0.06711,0.00583) * floor(p)),vec2(52.98,52.98))) - .5;
	vec3 c = COLOR.rgb;
	float lamp = 1. - smoothstep(245., 1190., p.x);
	float glint = pow(.5 + .5*cos(.0315*p.x + .04*p.y),9.);
	float z = point.z;
	if (z < 2.) {
		float grain = sin(p.y*2. + .8 * sin(p.x*.071));
		c *= 1. + .15*grain + .15*fleck;
	} else if (z > 3.2 && z < 3.26) {
		float bed = smoothstep(55., 72., p.y) * (1. - .52*smoothstep(107., 132., p.y));
		c *= .49 + .63*bed + .24*fleck;
	} else if (p.y < 56. && z > 3.7) {
		float gloss = .21*glint + .15*(1. - smoothstep(23., 36., p.y));
		c *= vec3(.91,.85,.74) + gloss + .056*fleck;
	} else {
		c *= .98 + .115*glint + .06*fleck;
	}
	c *= vec3(.99,.98,.95) + lamp * vec3(.09,.06,.03) + highlight;
	ALBEDO = c + flash * (c + vec3(.12,.07,.025));
}
"""
var _camera: Camera3D
var _batch := SurfaceTool.new()
var _finish := ShaderMaterial.new()
var _age: Array[float] = []
var _pivot := Vector2.ZERO
var _motion := Vector2.ZERO
var _slots: Array[MeshInstance3D] = []
var _texts: Array[Label3D] = []
var _values: Array = []
var _over := -1
var _reserved := -1
var _in_port := false


func setup(camera: Camera3D) -> void:
	_camera = camera
	var shader := Shader.new()
	shader.code = TRAY_SHADER
	_finish.shader = shader
	set_process(false)
	anchor_to_lens()
	_start()
	var bounds := Rect2(264, 9, 1020, 136)
	_board(Rect2(bounds.position + Vector2(3, 8), bounds.size), -.8, -.65, Color("241411"), 15.)
	_board(Rect2(bounds.position + Vector2(1, 5), bounds.size), -.6, -.45, WALNUT, 14.)
	_board(Rect2(bounds.position + Vector2(1, 3), bounds.size), -.4, -.25, BRASS, 14.)
	_board(bounds, 0., .27, Color("251614"), 14.)
	_board(bounds.grow(-2), .3, .8, WALNUT, 12.)
	_board(bounds.grow(-4), .85, 1.35, BRASS, 10.)
	_board(bounds.grow(-6), 1.4, 1.82, Color("432820"), 8.)
	# Rounded brass pins between the drawers and short, irregular growth rings.
	for i in range(1, 5):
		for y: float in [27., 125.]:
			_turn(Vector2(EDGES[i], y), 1.86, 2.1, 2.3, 1.6, BRASS, SHINE, 8)
	for i in 28:
		var left := 287. + i * 34.9
		var y := 138. if i % 2 == 0 else 16.
		_line(Vector2(left, y), Vector2(left + 16 + (i * 13) % 27, y), .8, 1.9, SHADE)
	_end(_part("Walnut"))
	for i in IDS.size():
		_slots.append(_part(IDS[i]))
		_slots[i].material_override = _finish.duplicate()
		_age.append(.5)
		_values.append(Vector2i(-1, -1))
		var text := Label3D.new()
		text.font = FACE
		text.font_size = 46
		text.pixel_size = .5
		text.outline_size = 0
		text.modulate = Color("301e17")
		text.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		text.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		text.position = _v(Vector2(slot_rect(IDS[i]).get_center().x, 39.5), 6.)
		_slots[i].add_child(text)
		_texts.append(text)


func _part(title: String) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.name = title
	model.material_override = _finish
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	return model


func anchor_to_lens() -> void:
	var d := 85.
	var u := d * tan(deg_to_rad(_camera.fov) * .5) / 500.
	position = Vector3(0, 0, -d)
	scale = Vector3(u, u, u * SCALE_DEPTH)


func slot_rect(id: String) -> Rect2:
	var i := IDS.find(id)
	if i < 0:
		return Rect2()
	return Rect2(EDGES[i], 9, EDGES[i + 1] - EDGES[i], 136)


func point(id: String) -> void:
	var idx := IDS.find(id)
	if idx == _over:
		return
	var old := _over
	_over = idx
	for i: int in [old, idx]:
		if i >= 0 and i < _slots.size():
			_slots[i].position.y = 1.5 if i == idx else 0.
			var material := _slots[i].material_override as ShaderMaterial
			material.set_shader_parameter("highlight", .18 if i == idx else 0.)
			_texts[i].modulate = Color("861f0c") if i == idx else Color("301e17")


func sync(
	hull: int,
	max_hull: int,
	food: int,
	max_food: int,
	loot: int,
	capacity: int,
	coins: int,
	ap: int,
	reserved: int = 0,
	in_port := false
) -> void:
	var counts := [
		Vector2i(hull, max_hull),
		Vector2i(food, max_food),
		Vector2i(loot, capacity),
		Vector2i(coins, 0),
		Vector2i(ap, 2)
	]
	for i in _slots.size():
		if counts[i] == _values[i] and (i != 2 or (reserved == _reserved and in_port == _in_port)):
			continue
		var previous: Vector2i = _values[i]
		var held := _reserved
		if i == 2:
			_reserved = reserved
			_in_port = in_port
		_values[i] = counts[i]
		var animate: bool = (
			previous.x >= 0 and (previous != counts[i] or (i == 2 and held != reserved))
		)
		_rebuild(
			i,
			counts[i].x,
			counts[i].y,
			previous.x if animate else counts[i].x,
			held if animate else reserved
		)
		_age[i] = 0. if animate else .5
		var material := _slots[i].material_override as ShaderMaterial
		material.set_shader_parameter("elapsed", _age[i])
		if animate:
			set_process(true)


func _process(delta: float) -> void:
	var active := false
	for i in _age.size():
		if _age[i] >= .5:
			continue
		_age[i] = minf(.5, _age[i] + delta)
		var material := _slots[i].material_override as ShaderMaterial
		material.set_shader_parameter("elapsed", _age[i])
		active = active or _age[i] < .5
	set_process(active)


func _move_piece(p: Vector2, direction: int = 0, index: int = 0) -> void:
	_pivot = Vector2(p.x - 800., 500. - p.y)
	_motion = Vector2(direction, .021 * (index % 4))


func _rebuild(i: int, num: int, maximum: int, before: int, held: int) -> void:
	_start()
	var r := slot_rect(IDS[i])
	var x := r.get_center().x + (3.5 if i == 0 else -3.5 if i == 4 else 0.)
	r = r.grow_individual(-10 if i == 0 else -3, -10, -10 if i == 4 else -3, -11)
	_board(r, 2., 2.5, BRASS, 6)
	_board(r.grow(-1.5), 2.55, 2.9, DARK, 5)
	_board(r.grow(-4.), 3., 3.25, VELVET, 4)
	var label := Rect2(r.position + Vector2(6, 3), Vector2(r.size.x - 12, 34))
	_board(Rect2(label.position + Vector2(1, 3), label.size), 3.26, 3.28, DARK, 6)
	_board(label, 3.3, 3.72, SHADE, 6)
	_board(label.grow(-1.3), 3.8, 4.1, Color("ecc895"), 5)
	for side: float in [-1., 1.]:
		var screw := Vector2(x + side * (label.size.x * .5 - 7), 39.)
		_turn(screw, 4.25, 4.68, 3.1, 2.7, SHADE, BRASS, 10)
		_line(screw - Vector2(1.2, 1.2), screw + Vector2(1.2, 1.2), 1., 4.82, GOLD)
	# A red-white chip is one free space, including at the shipyard.
	var count := maximum - num - _reserved if i == 2 else num
	var caption: String = NAMES[i] + "  " + str(count)
	if i != 3:
		caption += " / " + str(maximum)
	if i == 2:
		caption += "   ·   船坞" if _in_port else "   ·   交易"
	_texts[i].text = caption
	_texts[i].font_size = mini(
		46,
		floori(
			(
				46.
				* (label.size.x - 23.)
				/ maxf(1., FACE.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x)
			)
		)
	)
	_texts[i].position.x = label.get_center().x - 800
	var center := Vector2(r.get_center().x, 95.)
	match i:
		3:
			_coins(center, num, before)
		4:
			for j in 2:
				var p := center + Vector2((j - .5) * 53., 0)
				_gem(p, j < num, j < before, j)
		_:
			var total := clampi(maximum, 1, 72)
			var rows := maxi(2, ceili(total / (12. if i == 2 else 7.)))
			var cols := ceili(float(total) / rows)
			var pitch := minf((r.size.x - 15) / cols, 61. / rows * 1.46)
			var spacing := 64. / rows
			var radius := minf(pitch * .45, spacing * .465)
			if i == 0:
				radius = minf(spacing * .49, pitch * .365)
			for j in total:
				var dx: float = (j % cols - (cols - 1) * .5) * pitch
				var dy: float = (floori(float(j) / cols) - (rows - 1) * .5) * spacing
				var p := center + Vector2(dx, dy)
				if i == 2:
					var now := 2 if j < num else 1 if j < num + _reserved else 0
					var old := 2 if j < before else 1 if j < before + held else 0
					if old != now:
						# Lift the old piece clear before its replacement lands.
						_move_piece(p, -2, j)
						_crate(p, radius, old)
					_move_piece(p, 1 if now != old else 0, j)
					_crate(p, radius, now)
				else:
					_socket(p, radius, i)
					var change := int(j < num) - int(j < before)
					_move_piece(p, change, j)
					if j < maxi(num, before):
						if i == 0:
							_planks(p, radius, j)
						else:
							_sack(p, radius, j)
				_move_piece(Vector2.ZERO)
	_end(_slots[i])


func _start() -> void:
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)


func _end(model: MeshInstance3D) -> void:
	_batch.index()
	model.mesh = _batch.commit()
	_batch.clear()


func _v(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x - 800., 500. - p.y, z)


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	_batch.set_uv(_pivot)
	_batch.set_uv2(_motion)
	_batch.set_color(tint)
	_batch.add_vertex(a)
	_batch.add_vertex(b)
	_batch.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(a, b, c, tint)
	_tri(c, d, a, tint)


func _line(a: Vector2, b: Vector2, width: float, z: float, tint: Color) -> void:
	var perp := (b - a).normalized().orthogonal() * width * .5
	_quad(_v(a - perp, z), _v(a + perp, z), _v(b + perp, z), _v(b - perp, z), tint)


func _board(r: Rect2, low: float, high: float, tint: Color, cut: float) -> void:
	var a := r.position
	var b := r.end
	var c := Vector2(b.x, a.y)
	var d := Vector2(a.x, b.y)
	var u := Vector2.RIGHT * cut
	var v := Vector2.DOWN * cut
	var pts := [a + u, c - u, c + v, b - v, b - u, d + u, d - v, a + v]
	var center := r.get_center()
	var ratio := Vector2.ONE - Vector2.ONE * minf(cut * .73, 2.8) / r.size
	for i in 8:
		var p: Vector2 = pts[i - 1]
		var q: Vector2 = pts[i]
		var s := center + (p - center) * ratio
		var t := center + (q - center) * ratio
		var col := tint.lightened(.21) if i < 3 else tint.darkened(.36)
		_quad(_v(p, low), _v(q, low), _v(t, high), _v(s, high), col)
		_tri(_v(s, high), _v(t, high), _v(center, high), tint)


func _turn(
	p: Vector2,
	lo: float,
	hi: float,
	r1: float,
	r2: float,
	edge: Color,
	cap: Color,
	n := 20,
	squash := 1.
) -> void:
	for i in n:
		var a := Vector2.from_angle(i * TAU / n) * Vector2(1., squash)
		var b := Vector2.from_angle((i + 1) * TAU / n) * Vector2(1., squash)
		var t := _v(p + a * r2, hi)
		var u := _v(p + b * r2, hi)
		var light := a.dot(Vector2(-.56, -.83))
		var ink := edge.darkened(.38).lerp(edge.lightened(.46), light * .5 + .5)
		_quad(_v(p + a * r1, lo), _v(p + b * r1, lo), u, t, ink)
		_tri(_v(p, hi), t, u, cap)


func _crate(p: Vector2, r: float, kind: int) -> void:
	var bounds := Rect2(p - Vector2.ONE * r, Vector2.ONE * 2. * r)
	if kind != 0:
		_board(
			Rect2(bounds.position + Vector2(1.55, 2.65), bounds.size),
			3.26,
			3.31,
			Color("061a1e"),
			r * .18
		)
	_board(bounds, 3.35, 3.86, Color("62817a"), r * .19)
	_board(bounds.grow(-1.4), 3.9, 4.12, DARK, r * .15)
	if kind == 1:
		_board(bounds, 4.2, 7.9, Color("176587"), r * .18)
		_board(bounds.grow(-1.4), 8., 8.36, Color("37afc7"), r * .12)
		_line(p - Vector2.RIGHT * r * .55, p + Vector2.RIGHT * r * .55, r * .19, 8.6, Color.WHITE)
		_line(p - Vector2.UP * r * .55, p + Vector2.UP * r * .55, r * .19, 8.6, Color.WHITE)
		return
	if kind == 0:
		# Free spaces carry the same red, ivory and brass chip as the exchange.
		_turn(p + Vector2(1, 2), 4.13, 4.22, r, r, Color("521510"), Color("62150d"), 20)
		_turn(p, 4.23, 6., r, r, Color("641b10"), SHINE, 24)
		_turn(p, 6., 6.4, r * .93, r * .92, Color("af2519"), Color("b3271a"), 24)
		for k in 6:
			var ray := Vector2.from_angle((k + .5) * PI / 3.0) * r
			_line(p + ray * .66, p + ray * .96, .37 * r, 6.65, Color("ffffeb"))
		_turn(p, 6.7, 7.1, .63 * r, .59 * r, GOLD, Color("0c3538"), 16)
		_line(p - Vector2.RIGHT * .34 * r, p + Vector2.RIGHT * .34 * r, .44 * r, 7.2, GOLD)
		_line(p - Vector2.UP * .18 * r, p + Vector2.UP * .18 * r, .11 * r, 7.4, SHADE)
		return
	var x := Vector2.RIGHT * r
	var y := Vector2.DOWN * r
	var lid := p - y * .17 - x * .045
	_timber(lid, x * .91, y * .76, 6., r * .4, Color("d48239"))
	_timber(lid, x * .73, y * .59, 7.1, r * .08, Color("934222"))
	for side in [-1., 1.]:
		var beam: Vector2 = x * side * .73 + y * .61
		_line(lid - beam, lid + beam, r * .205, 7.45, Color("ffc269"))
		for dx in [-1., 1.]:
			var cap: Vector2 = lid + x * .73 * dx + y * .59 * side
			_timber(cap, x * .165, y * .166, 8.6, r * .08, Color("f3b257"))
			_turn(cap, 8.7, 9., r * .085, r * .071, SHADE, Color("67371a"), 6)


func _socket(p: Vector2, r: float, i: int) -> void:
	if i == 0:
		var rect := Rect2(p - Vector2(1.23, .77) * r, Vector2(2.46, 1.54) * r)
		_board(rect, 3.3, 3.6, Color("3a5b54"), 2.)
		_board(rect.grow(-1.2), 3.65, 3.8, DARK, 1.5)
	else:
		_turn(
			p + Vector2.DOWN * r * .16, 3.3, 3.8, r * .82, r * .73, Color("35524b"), DARK, 12, 1.06
		)


# A square-cut timber with a shaded end, front face and a thin planed bevel.
func _timber(p: Vector2, x: Vector2, y: Vector2, z: float, depth: float, wood: Color) -> void:
	var a := p - x - y
	var b := p + x - y
	var c := p + x + y
	var d := p - x + y
	var drop := Vector2(.38, 1.) * depth
	_quad(_v(a, z), _v(b, z), _v(c, z), _v(d, z), wood)
	_quad(_v(c, z), _v(d, z), _v(d + drop, z - 1.), _v(c + drop, z - 1.), wood.darkened(.52))
	_quad(_v(b, z), _v(c, z), _v(c + drop, z - 1.), _v(b + drop, z - 1.), wood.darkened(.33))
	_line(a, b, 1., z + .05, wood.lightened(.5))
	_line(d, c, .8, z + .05, wood.darkened(.18))


func _planks(p: Vector2, r: float, j: int) -> void:
	# Two cut planks, cinched with iron straps and pinned in brass.
	var x := Vector2.from_angle(-.15 + .047 * (j % 3)) * r
	var y := -x.orthogonal()
	var mid := p - y * .14
	for k in 2:
		var at := mid + y * (.61 * k - .30) + x * (.08 if k == 1 else -.08)
		var wood := Color("df702e") if k == 0 else Color("b7481d")
		var z := 5.2 + k * 1.4
		_timber(at, x * 1.10, y * .27, z, r * .27, wood)
		_line(at - x * .55, at + x * .36 - y * .04, .95, z + .16, wood.darkened(.3))
		_line(at - x * .23 + y * .14, at + x * .56 + y * .10, .85, z + .17, wood.lightened(.38))
	for side in [-1., 1.]:
		var at: Vector2 = mid + x * side * .73
		_timber(at, x * .155, y * .60, 7.75, r * .27, Color("4a3530"))
		_line(at - y * .58, at + y * .56, r * .19, 7.92, Color("957352"))
		for k in [-.31, .31]:
			_turn(at + y * k, 8., 8.5, r * .108, r * .087, SHADE, SHINE, 6)


func _sack(p: Vector2, r: float, j: int) -> void:
	var x := Vector2.from_angle(.095 * ((j % 3) - 1)) * r
	var y := -x.orthogonal()
	# Loft the canvas from a flat base through the belly to the gathered neck.
	var profile := [
		Vector2(.44, .97),
		Vector2(.75, .78),
		Vector2(.81, .37),
		Vector2(.68, -.07),
		Vector2(.28, -.52),
		Vector2(.46, -.96)
	]
	var canvas := Color("f4d583") if j % 2 == 0 else Color("f1c979")
	for k in profile.size() - 1:
		var low: Vector2 = profile[k]
		var high: Vector2 = profile[k + 1]
		for i in 8:
			var a := Vector2.from_angle(PI * i / 8.)
			var b := Vector2.from_angle(PI * (i + 1) / 8.)
			var light := clampf((a.y + b.y) * .48 + a.x * -.42 - (.35 if k == 0 else 0.), 0., 1.)
			var tint := Color("764022").lerp(canvas, light)
			_quad(
				_v(p + x * a.x * low.x + y * low.y, 4. + a.y * low.x * 5.),
				_v(p + x * b.x * low.x + y * low.y, 4. + b.y * low.x * 5.),
				_v(p + x * b.x * high.x + y * high.y, 4. + b.y * high.x * 5.),
				_v(p + x * a.x * high.x + y * high.y, 4. + a.y * high.x * 5.),
				tint
			)
	var neck := p - y * .51
	_line(neck - x * .38, neck + x * .38, .24 * r, 7., Color("802513"))
	_line(neck - x * .32 - y * .06, neck + x * .27 - y * .06, .087 * r, 7.3, Color("ff7042"))
	_line(neck + x * .21, neck + x * .61 + y * .28, .13 * r, 7.4, Color("b13b21"))
	var stem := p + y * .28
	var ink := Color("485121")
	_line(stem - y * .49, stem + y * .45, .105 * r, 8.8, ink)
	for side in [-1., 1.]:
		for k in 2:
			var base := stem + y * (.29 * k - .04)
			_line(base, base + x * side * .31 - y * .24, r * .147, 8.92, ink)


func _gem(p: Vector2, full: bool, had: bool, index: int) -> void:
	_turn(p + Vector2(1.7, 4.2), 3.26, 3.3, 23., 23., DARK, DARK, 8, 1.14)
	_turn(p, 3.32, 4.5, 23., 21., BRASS, DARK, 8, 1.14)
	_turn(p, 4.51, 4.65, 19., 18., Color("153839"), Color("0b292c"), 8, 1.14)
	if not full and not had:
		return
	_move_piece(p, int(full) - int(had), index)
	_turn(p + Vector2(.7, 2.), 4.7, 4.96, 19.5, 19., Color("066346"), Color("053429"), 8, 1.13)
	var table := p - Vector2(1., 2.)
	var peak := _v(table - Vector2(1, 1), 15.)
	for i in 8:
		var a := Vector2.from_angle(i * PI / 4.) * Vector2(19., 22.)
		var b := Vector2.from_angle((i + 1) * PI / 4.) * Vector2(19., 22.)
		var color: Color = [
			Color("0c725c"),
			Color("11945e"),
			Color("04634f"),
			Color("12a67f"),
			Color("63e7ac"),
			Color("bcffea"),
			Color("22c495"),
			Color("129383")
		][i]
		var outer_a := _v(p + a, 5.)
		var outer_b := _v(p + b, 5.)
		var inner_b := _v(table + b * .49, 12.)
		var inner_a := _v(table + a * .49, 12.)
		var ridge := _v(p + (a + b) * .395, 10.)
		_tri(outer_a, outer_b, ridge, color.darkened(.28))
		_tri(outer_b, inner_b, ridge, color.lerp(Color("a3ffe1"), .25))
		_tri(inner_b, inner_a, ridge, color)
		_tri(inner_a, outer_a, ridge, color.darkened(.08))
		_tri(inner_b, inner_a, peak, color.lerp(Color("3be1b3"), .67))
	_line(table - Vector2(9, 6), table - Vector2(4, 11), 1.7, 15.3, Color("f7ffea"))
	_turn(table - Vector2(9, 6), 15.4, 15.5, 1.6, 1.4, Color("d8ffe4"), Color.WHITE, 6)

	_move_piece(Vector2.ZERO)


# Three fixed recesses. Only the changed layers lift from or drop onto a pile.
# The engraved number remains authoritative when a stack reaches its visual cap.
func _coins(p: Vector2, num: int, before: int) -> void:
	for j in 3:
		var at: Vector2 = p + [Vector2(0., -1.), Vector2(-45., 8.), Vector2(45., 8.)][j]
		_turn(at + Vector2(2., 3.), 3.26, 3.31, 21., 21., DARK, DARK, 24, .82)
		_turn(at, 3.4, 3.87, 21., 20., Color("486459"), DARK, 24, .82)
		var count := maxi(0, ceili((num - j) / 3.))
		var old := maxi(0, ceili((before - j) / 3.))
		if count == 0:
			_turn(at, 3.9, 4.1, 17., 16., Color("446662"), Color("0a292b"), 24, .81)
			_die(at, 4.2, Color("577472"), Color("234443"))
		var layers := mini(count, 6)
		var previous := mini(old, 6)
		for k in maxi(layers, previous):
			var pos := at - Vector2.DOWN * k * 2.8
			var z := 5. + k * 2.2
			var change := int(k < layers) - int(k < previous)
			if k == 5 and count > old:
				change = 1
			_move_piece(pos, change, k + j)
			_mint(pos, z, k == layers - 1 or k == previous - 1)
		if layers == 6 and old > count:
			_move_piece(at, -1, j)
			_mint(at - Vector2.DOWN * 16.8, 18.2, true)
		_move_piece(Vector2.ZERO)


func _mint(p: Vector2, z: float, top: bool) -> void:
	var silver := Color("ebf6f0")
	var steel := Color("697785")
	_turn(p + Vector2.DOWN * 2.2, z - .65, z, 19.5, 19., steel, Color("536978"), 24, .81)
	_turn(p, z + .05, z + .48, 19., 18., silver, silver, 24, .81)
	if not top:
		return
	_turn(p, z + .49, z + .75, 16.3, 15., steel, Color("90a1ae"), 24, .81)
	for k in 12:
		var ray := Vector2.from_angle(k * PI / 6.) * Vector2(1., .81)
		_line(p + ray * 12., p + ray * 14., 1.34, z + .85, silver)
	_die(p, z + .93, Color.WHITE, Color("465964"))


func _die(p: Vector2, z: float, lit: Color, shade: Color) -> void:
	for k in 4:
		var ray := Vector2.from_angle(k * PI / 2.) * Vector2(1., .81)
		var tip := _v(p + ray * 11., z)
		var wing := ray.orthogonal() * 3.7
		_tri(tip, _v(p + wing, z), _v(p, z + .45), lit)
		_tri(tip, _v(p - wing, z), _v(p, z + .45), shade)
