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
varying vec3 point;
void vertex() {
	point = VERTEX;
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
	ALBEDO = c;
}
"""
var _camera: Camera3D
var _batch := SurfaceTool.new()
var _finish := ShaderMaterial.new()
var _lit: ShaderMaterial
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
	_lit = _finish.duplicate() as ShaderMaterial
	_lit.set_shader_parameter("highlight", .18)
	_anchor()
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


func _anchor() -> void:
	var d := 85.
	var u := d * tan(deg_to_rad(_camera.fov) * .5) / 500.
	position = Vector3(0, 0, -d)
	scale = Vector3(u, u, u * SCALE_DEPTH)


func _process(_dt: float) -> void:
	if visible and _camera:
		_anchor()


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
			_slots[i].material_override = _lit if i == idx else _finish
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
		if i == 2:
			_reserved = reserved
			_in_port = in_port
		_values[i] = counts[i]
		_rebuild(i, counts[i].x, counts[i].y)


func _rebuild(i: int, num: int, maximum: int) -> void:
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
			_coins(center, num)
		4:
			for j in 2:
				_gem(center + Vector2((j - .5) * 52., 0), j < num)
		_:
			var total := clampi(maximum, 1, 72)
			var rows := maxi(2, ceili(total / (12. if i == 2 else 7.)))
			var cols := ceili(float(total) / rows)
			var pitch := minf((r.size.x - 15) / cols, 61. / rows * 1.46)
			var spacing := 64. / rows
			var radius := minf(pitch * .45, spacing * .465)
			for j in total:
				var dx: float = (j % cols - (cols - 1) * .5) * pitch
				var dy: float = (floori(float(j) / cols) - (rows - 1) * .5) * spacing
				var p := center + Vector2(dx, dy)
				if i == 2:
					_crate(p, radius, j < num, j >= num and j < num + _reserved)
				else:
					_chip(p, radius, i, j < num)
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


func _crate(p: Vector2, r: float, loaded: bool, reserved: bool) -> void:
	var bounds := Rect2(p - Vector2.ONE * r, Vector2.ONE * 2. * r)
	if loaded or reserved:
		_board(
			Rect2(bounds.position + Vector2(1.55, 2.65), bounds.size),
			3.26,
			3.31,
			Color("061a1e"),
			r * .18
		)
	_board(bounds, 3.35, 3.86, Color("62817a"), r * .19)
	_board(bounds.grow(-1.4), 3.9, 4.12, DARK, r * .15)
	if reserved:
		_board(bounds, 4.2, 7.9, Color("176587"), r * .18)
		_board(bounds.grow(-1.4), 8., 8.36, Color("37afc7"), r * .12)
		_line(p - Vector2.RIGHT * r * .55, p + Vector2.RIGHT * r * .55, r * .19, 8.6, Color.WHITE)
		_line(p - Vector2.UP * r * .55, p + Vector2.UP * r * .55, r * .19, 8.6, Color.WHITE)
		return
	if not loaded:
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
	_board(bounds, 4.2, 7.9, Color("925324"), r * .18)
	_board(bounds.grow(-1.3), 8., 8.32, Color("f5b44d"), r * .12)
	_board(bounds.grow(-r * .31), 8.4, 8.7, Color("ac5624"), r * .09)
	for side: float in [-1., 1.]:
		var v := Vector2(side, 1) * r * .71
		_line(p - v, p + v, r * .19, 8.88, GOLD)
	for side: float in [-1., 1.]:
		var v := Vector2(side * .72, .73) * r
		_line(p - v, p - v * .89, 1.85, 9.1, SHINE)


func _chip(p: Vector2, r: float, i: int, full: bool) -> void:
	if full:
		_turn(p + Vector2(1.5, 2.7), 3.26, 3.3, r, r, Color("071a21"), Color("071a21"))
	_turn(p, 3.32, 3.8, r, r * .9, Color("58756f"), DARK)
	if not full:
		return
	var body := Color("ad2820") if i == 0 else Color("456c2c")
	var top := Color("c83222") if i == 0 else Color("608232")
	_turn(p + Vector2(1, 2), 3.86, 4., r, r, body.darkened(.53), body.darkened(.53))
	_turn(p + Vector2(.5, .8), 4.1, 5.2, r, r, body, body)
	_turn(p, 5.3, 7., r, r * .98, body, body)
	_turn(p, 7., 8.2, r * .97, r * .84, GOLD, top)
	for k in 6:
		var d := Vector2.from_angle((k + .5) * PI / 3.) * r
		_line(p + d * .74, p + d * .96, r * .24, 8.42, SHINE)
	if i == 0:
		# Enamel shield with a painted keel.
		var a := p + Vector2(-.42, -.43) * r
		var b := p + Vector2(.42, -.43) * r
		var bow := p + Vector2.DOWN * r * .55
		_quad(
			_v(a, 8.6),
			_v(b, 8.6),
			_v(b + Vector2.DOWN * r * .61, 8.6),
			_v(a + Vector2.DOWN * r * .61, 8.6),
			SHINE
		)
		_tri(
			_v(bow, 8.6),
			_v(b + Vector2.DOWN * r * .61, 8.6),
			_v(a + Vector2.DOWN * r * .61, 8.6),
			SHINE
		)
		_line(p - Vector2.DOWN * r * .34, bow - Vector2.DOWN * r * .09, r * .16, 8.89, body)
	else:
		_line(p + Vector2.DOWN * r * .57, p - Vector2.DOWN * r * .56, r * .13, 8.5, SHINE)
		for row in 3:
			var stem := p + Vector2.DOWN * r * (row * .24 - .23)
			for side: float in [-1., 1.]:
				_line(stem, stem + Vector2(.33 * side, -.25) * r, r * .15, 8.72, SHINE)


func _gem(p: Vector2, full: bool) -> void:
	_turn(p + Vector2(1.7, 4.2), 3.26, 3.3, 23., 23., DARK, DARK, 8, 1.14)
	_turn(p, 3.32, 4.5, 23., 21., BRASS, DARK, 8, 1.14)
	if not full:
		return
	var peak := _v(p - Vector2(3, 4), 17.)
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
		_quad(_v(p + a, 5.), _v(p + b, 5.), _v(p + b * .58, 13.), _v(p + a * .58, 13.), color)
		_tri(_v(p + a * .58, 13.), _v(p + b * .58, 13.), peak, color.lerp(Color("3be1b3"), .58))


func _coins(p: Vector2, num: int) -> void:
	var piles := mini(3, maxi(1, num))
	for j in piles:
		var offset := 0. if piles == 1 else (8. if j != 1 else -4.)
		var at := p + Vector2((j - (piles - 1) * .5) * 42., offset)
		var silver := Color("e9f0e4")
		var steel := Color("768792")
		_turn(at + Vector2(2., 3.), 3.26, 3.31, 21., 21., DARK, DARK, 24, .82)
		_turn(at, 3.4, 3.87, 21., 20., Color("486459"), DARK, 24, .82)
		if num <= 0:
			# The empty recess has the same compass die as a minted coin.
			_turn(at, 3.9, 4.1, 17., 16., Color("446662"), Color("0a292b"), 24, .81)
			for k in 4:
				var ray := Vector2.from_angle(k * PI / 2.) * Vector2(1., .81)
				var tip := _v(at + ray * 12., 4.4)
				var wing := ray.orthogonal() * 4.
				_tri(tip, _v(at + wing, 4.4), _v(at, 4.8), Color("577472"))
				_tri(tip, _v(at - wing, 4.4), _v(at, 4.8), Color("234443"))
			return
		var layers := clampi(ceili(float(num - j) / 3), 1, 6)
		for k in layers:
			var pos := at - Vector2.DOWN * k * 2.7
			var z := 4. + k * 2.
			_turn(pos, z, z + .9, 19., 19., steel, Color("52626d"), 24, .81)
			_turn(pos, z + .92, z + 1.5, 19., 18., silver, silver, 24, .81)
		var upper := at - Vector2.DOWN * (layers - 1) * 2.7
		var level := 4. + layers * 2.
		_turn(upper, level, level + .48, 15.8, 15., steel, Color("9caeb7"), 24, .81)
		for k in 12:
			var ray := Vector2.from_angle(k * PI / 6.) * Vector2(1., .81)
			_line(upper + ray * 12., upper + ray * 14., 1.34, level + .7, silver)
		for k in 4:
			var ray := Vector2.from_angle(k * PI / 2.) * Vector2(1., .81)
			var tip := _v(upper + ray * 11., level + 1.4)
			var wing := ray.orthogonal() * 3.7
			_tri(tip, _v(upper + wing, level + 1.4), _v(upper, level + 2.), Color.WHITE)
			_tri(tip, _v(upper - wing, level + 1.4), _v(upper, level + 2.), Color("d2eee8"))
