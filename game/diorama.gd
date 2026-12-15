extends Node3D
## Hand-painted landmarks for the river pilot's teaching chart, in millimetres.
## A single casting and one moving part per piece. No chart or navigation state.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const INK := Color("172834")
const CREAM := Color("fff5cd")
const CORAL := Color("ff4022")
const TILE := Color("bf2715")
const SHADOW := Color("673225")
const BRASS := Color("b3742b")
const GOLD := Color("ffd47a")
const SEA := Color("116373")
const FOAM := Color("93e0c5")
const PINE := Color("095742")
const LEAF := Color("2f9762")
const TURF := Color("849b44")
const STONE := Color("9a7262")
const TIMBER := Color("532d25")
const PALE := Color("ffdfa4")
const OXIDE := Color("247d79")
const GLASS := Color("efa55c", .55)
const BEACON := Color("fff2b2", .03)

var _harbor := false
var _s := SurfaceTool.new()
var _paint := ShaderMaterial.new()
var _wheel: MeshInstance3D
var _angle := 0.
var _placement := Transform3D.IDENTITY


func set_harbor() -> void:
	_harbor = true


func _ready() -> void:
	# Vertex alpha stores the depth of painted glaze over each lamp.
	_paint.shader = Shader.new()
	_paint.shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform float dusk;
uniform vec3 lantern;
uniform vec2 sweep;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	vec2 p = local.xy + local.z * vec2(.74, -.54);
	p += .18*sin(p.yx*1.32 + p*.55);
	float grain = fract(52.982 * fract(dot(floor(p*8.2), vec2(.06311,.005837))));
	float ridges = sin(p.y*6.7 + sin(p.x*1.3 + p.y) + grain*.65);
	float strength = 1.0 - smoothstep(.35,1.15,length(fwidth(p)));
	float pigment = 1.0 + strength * (.083*(grain-.5) + .019*ridges);
	vec3 paint = COLOR.rgb * pigment;
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint, vec3(2.2));
	ROUGHNESS = .56 + .13 * (grain-.5) * strength;
	float lamp = 1.0 - smoothstep(.0,1.0,COLOR.a);
	float spill = 1.0-smoothstep(1.,13.,distance(lantern,local));
	EMISSION = vec3(1.,.65,.24) * lamp * (.12 + dusk*1.72);
	EMISSION += vec3(.52,.17,.04)*dusk*spill*ALBEDO;
	// Light from the two rotating windows grazes the gallery and its underside.
	vec3 delta = local - vec3(-8.,52.36,-4.);
	float lobe = abs(dot(delta.xz,sweep)) / max(length(delta.xz),1.);
	float glow = (1.0-smoothstep(4.,14.8,length(delta))) * lobe * lobe;
	EMISSION += vec3(.53,.25,.066) * dusk * glow * (.54+ALBEDO);
}
"""
	_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_s.set_smooth_group(-1)
	if _harbor:
		_harbor_model()
	else:
		_village()
	_cast("Harbor beacon" if _harbor else "Village houses")
	_s = SurfaceTool.new()
	_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	_s.set_smooth_group(-1)
	if _harbor:
		_lens()
		_wheel = _cast("Fresnel lens")
		_wheel.position = Vector3(-8., 49.36, -4.)
	else:
		_sweeps()
		_wheel = _cast("Mill sails")
		_wheel.position = Vector3(-4., 39.6, 5.1)
		_angle = .62
		_wheel.rotation.z = _angle
	_s = null


func set_light(night: float, flash: float = 0.) -> void:
	_paint.set_shader_parameter("dusk", clampf(night - flash * .52, 0., 1.))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_angle = wrapf(_angle + delta * (.66 if _harbor else -.32), -PI, PI)
	_wheel.rotation = (Y if _harbor else Z) * _angle
	if _harbor:
		_paint.set_shader_parameter("sweep", Vector2(sin(_angle), cos(_angle)))


func _cast(label: String) -> MeshInstance3D:
	_s.generate_normals()
	_s.index()
	var m := MeshInstance3D.new()
	m.name = label
	m.mesh = _s.commit()
	m.material_override = _paint
	add_child(m)
	return m


func _tri(a: Vector3, b: Vector3, c: Vector3, paint: Color) -> void:
	_s.set_color(paint)
	_s.add_vertex(_placement * a)
	_s.add_vertex(_placement * b)
	_s.add_vertex(_placement * c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	_tri(a, b, c, paint)
	_tri(a, c, d, paint)


func _box(p: Vector3, w: float, h: float, d: float, tint: Color) -> void:
	var a := p - X * (w * .5) - Z * (d * .5)
	var b := a + X * w
	var c := b + Z * d
	var e := a + Z * d
	var top := Y * h
	_quad(a, b, b + top, a + top, tint)
	_quad(b, c, c + top, b + top, tint.darkened(.14))
	_quad(c, e, e + top, c + top, tint)
	_quad(e, a, a + top, e + top, tint)
	_quad(a + top, b + top, c + top, e + top, tint)


func _turn(
	p: Vector3,
	r: float,
	rr: float,
	h: float,
	tint: Color,
	n := 12,
	depth := 1.,
	cap := Color.TRANSPARENT
) -> void:
	var crown := p + Y * h
	for i in n:
		var t: float = (i + .5) * TAU / n
		var k := t + TAU / n
		var u := Vector3(cos(t), 0, sin(t) * depth)
		var v := Vector3(cos(k), 0, sin(k) * depth)
		var shade := tint.darkened(.08 + .07 * cos(t))
		if rr <= .001:
			_tri(p + u * r, p + v * r, crown, shade)
		else:
			_quad(p + u * r, p + v * r, crown + v * rr, crown + u * rr, shade)
			_tri(crown, crown + u * rr, crown + v * rr, tint if cap.a == 0. else cap)


func _shore(points: PackedVector2Array) -> void:
	# Thin stepped brass bezel. The sculpted rock rises out of blue enamel.
	var profile := [
		Vector2(.96, .06),
		Vector2(1., .8),
		Vector2(1., 2.2),
		Vector2(.98, 2.8),
		Vector2(.93, 2.8),
		Vector2(.917, 2.5)
	]
	for i in points.size():
		var u := Vector3(points[i - 1].x, 0, points[i - 1].y)
		var v := Vector3(points[i].x, 0, points[i].y)
		for j in 5:
			var a: Vector2 = profile[j]
			var b: Vector2 = profile[j + 1]
			var col: Color = [SHADOW, BRASS, GOLD, BRASS if i % 3 == 0 else GOLD, SHADOW][j]
			_quad(u * a.x + Y * a.y, v * a.x + Y * a.y, v * b.x + Y * b.y, u * b.x + Y * b.y, col)
		_tri(Y * 2.5, u * .917 + Y * 2.5, v * .917 + Y * 2.5, SEA)


func _cliff(x: float, z: float, r: float, h: float, depth: float) -> void:
	var p := Vector3(x, 2.45, z)
	_turn(p, r, r * .92, h * .43, Color("715244"), 9, depth)
	_turn(p + Y * h * .43, r * .92, r * .81, h * .57, STONE, 9, depth)
	_turn(p + Y * h, r * .83, r * .8, .9, TURF, 9, depth)

	# Cluster split faces rather than ringing every headland with the same cliff.
	for i in 16:
		var t := .19 + i * .395 + sin(x + i * 5.) * .07
		var foot := p + Vector3(cos(t), 0, sin(t) * depth) * r * .88
		var size := r * (.126 + .054 * cos(i * 2. + x)) * (1. if i < 8 else .84)
		var top := h * (.45 + .25 * sin(x + i * 4.71))
		var tint := STONE.lerp(Color("d39b6b"), .21 + .2 * sin(x + i * 6.31))
		_turn(foot, size, size * .86, top, tint.darkened(.17), 6, .73)
		_turn(foot + Y * top, size * .86, size * .47, .56, tint, 6, .73, tint.lightened(.17))


func _tree(p: Vector3, h: float) -> void:
	_turn(p, h * .049, h * .04, h * .38, SHADOW, 6)
	for layer in 4:
		var root := p + Y * h * (.17 + layer * .158)
		var peak := root + Y * h * .37
		var r := h * (.216 - layer * .033)
		var tint := PINE.lerp(LEAF, .12 + layer * .21)
		for i in 7:
			var t := p.x + i * TAU / 7. + layer * .37
			var u := root + X.rotated(Y, t) * r * .7
			var v := root + X.rotated(Y, t + TAU / 7.) * r * .7
			var tip := root + X.rotated(Y, t + PI / 7.) * r - Y * r * (.14 + .08 * sin(t * 4.))
			_tri(u, tip, peak, tint.lightened(.09 + .06 * sin(t)))
			_tri(tip, v, peak, tint)
			_tri(u, v, tip, PINE)


func _reeds(x: float, z: float) -> void:
	var root := Vector3(x, 2.52, z)
	for i in 7:
		var a := root + X * (i - 3) * .59
		var b := a + Y * (2.94 + 1.52 * cos(x + i * 2.5)) + X * sin(i + x) * .79
		_tri(a - X * .32, a + X * .33, b, TURF if i % 2 == 0 else LEAF)
		if i % 3 == 0:
			_turn(b - Y * .38, .21, .19, .91, BRASS, 5)


# Square-section spars, railings and timber framing between two points.
func _bar(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Z if absf(axis.z) < .88 else Y).normalized() * width * .5
	var v := axis.cross(u)
	for i in 4:
		_quad(a - u - v, a + u - v, b + u - v, b - u - v, tint)
		var t := u
		u = v
		v = -t
	_quad(b - u - v, b + u - v, b + u + v, b - u + v, tint)


func _window(p: Vector3, w: float, h: float, face := 1.) -> void:
	_box(p, w, h, .32, TIMBER)
	var pane := GLASS.lerp(Color("d99252", .79), .37 + .37 * sin(p.x + p.y))
	_box(p + Z * (.17 * face) + Y * .21, w - .41, h - .42, .15, pane)
	_box(p + Z * (.28 * face), .17, h, .12, INK)
	_box(p + Z * (.28 * face) + Y * h * .54, w, .17, .12, INK)
	_box(p - Y * .16, w + .75, .28, .89, OXIDE)


func _cottage(p: Vector3, w: float, d: float, h: float, roof: Color, heading := 0.) -> void:
	_placement = Transform3D(Basis(Y, heading), p)
	p = Vector3.ZERO
	var half := X * w * .5
	var front := p + Z * (d * .5 + .07)
	var rear := p - Z * (d * .5 + .07)
	var eave := p + Y * h
	var peak := eave + Y * w * .49
	var beam := TIMBER if roof == TILE else Color("6b3a27")
	_box(p, w, h, d, CREAM)
	_box(p, w + .4, 1.15, d + .4, beam)
	_box(p + Y * 1.15, w + .5, .33, d + .5, PALE)
	_box(eave - Y * .58, w + .5, .58, d + .5, beam)
	var door := front - X * w * .21 + Y * .8
	_box(door, 3.4, 5.7, .52, beam)
	_box(door + Z * .13, 2.66, 5.28, .64, SEA)
	for i in 3:
		_box(door + Z * .48 + X * (i - 1) * .68, .51, 4.96, .08, OXIDE)
	_box(door + Z * .56 + Y * 2.12 + X * .76, .45, .45, .34, GOLD)
	_box(door + Z * .5 - Y * .31, 3.82, .57, 1.88, STONE)
	_window(front + X * w * .222 + Y * 2.72, w * .245, 2.91)
	_window(rear + Y * 2.76, 3.21, 3.22, -1.)
	if h > 9.:
		_box(rear + Y * 6.53, w, .47, .56, beam)
		_window(rear + Y * (h - 3.04), 2.84, 2.47, -1.)
	if not _harbor:
		var sill := front + X * w * .222 + Y * 2.04 + Z * .62
		_box(sill, w * .29, .69, .81, SHADOW)
		for i in 5:
			var sprig := sill + X * (i - 2) * .57 + Y * .66
			_turn(sprig, .36, .33, .44, LEAF, 5)
			if i % 2 == 0:
				_turn(sprig + Y * .41, .27, .19, .47, CORAL if roof == TILE else GOLD, 5)

	for k: float in [-1., 1.]:
		var edge := Z * d * .5 * k
		_tri(eave + edge - half, eave + edge + half, peak + edge, CREAM)
		_box(front + half * k, .53, h, .52, beam)
		_box(rear + half * k, .53, h, .52, beam)
		var shutter := rear + X * (k * 2.52) + Y * 2.73
		_box(shutter, 1.46, 3.24, .42, OXIDE)
		for dy: float in [.45, 2.51]:
			_box(shutter - Z * .16 + Y * dy, 1.5, .24, .22, SEA)
		_bar(eave + edge, peak + edge, .46, beam)
		_bar(eave + edge - half * .59, peak + edge - Y * 1.86, .35, beam)
		_bar(eave + edge + half * .59, peak + edge - Y * 1.86, .35, beam)
		for j in 2:
			var pane := p + half * k + Y * 3. + Z * d * (j - .5) * .46
			_box(pane, .41, 3.3, 2.51, INK)
			_box(pane + Y * .28, .46, 2.72, 1.88, GLASS)
			_box(pane + Y * 1.66, .53, .21, 2., INK)
			_box(pane, .53, 3., .18, INK)
		var end := eave + X * (w * .59 * k) - Y * .74
		var v := Z * (d * .5 + .88)
		_quad(peak + v, peak - v, end - v, end + v, beam)
		_quad(end - v, end + v, end + v - Y * .63, end - v - Y * .63, beam)
		_bar(peak + v, end + v, .93, beam)
		_bar(peak - v, end - v, .93, beam)
		_bar(peak - v - Z * .42, end - v - Z * .42, .26, PALE)
		_bar(peak + v + Z * .42, end + v + Z * .42, .26, PALE)
		var step := (end - peak) / 6.
		for j in 6:
			var a := peak + step * j + Y * .26
			var b := a + step + Y * .25
			for i in 6:
				var start := v * (float(i) / 3. - 1.)
				var stop := start + v * .333
				var highlight := Color("88ccb0") if roof.b > roof.r else Color("ffb065")
				var tint := roof.lerp(highlight, .09 * ((i * 11 + j * 7 + int(w)) % 5))
				_quad(a + start, a + stop, b + stop, b + start, tint)
				_quad(
					b + start, b + stop, b + stop - Y * .31, b + start - Y * .31, tint.darkened(.35)
				)
	_box(peak - Y * .21, 1.02, .94, d + 2.32, Color("f88b43"))
	var chimney := eave + X * w * .27 - Z * d * .19
	_box(chimney, 1.9, w * .58, 1.85, Color("ab5032"))
	_box(chimney + Y * w * .56, 2.47, .73, 2.38, PALE)
	_box(chimney + Y * w * .62, 1.66, .23, 1.65, INK)
	if h > 9.:
		_box(front + Y * 6.95, w, .42, .55, beam)
		for k: float in [-1., 1.]:
			_window(front + half * k * .43 + Y * 7.56, 2.45, h - 8.08)
	if h > 11.:
		_fish_sign(front - X * 5.81 + Y * 9.36 + Z * 2.54)
	_placement = Transform3D.IDENTITY


func _disc(p: Vector3, radius: float, tint: Color, rim: Color) -> void:
	for i in 16:
		var a := X.rotated(Z, i * PI / 8.) * radius
		var b := X.rotated(Z, (i + 1) * PI / 8.) * radius
		_tri(p, p + a, p + b, tint)
		_quad(p + a, p + b, p + b - Z * .59, p + a - Z * .59, rim)


func _badge(p: Vector3) -> void:
	# Brass anchor in a turned enamel medallion.
	_disc(p - Z * .24, 2.78, GOLD, BRASS)
	_disc(p, 2.43, SEA, INK)
	var stud := p + Z * .22
	_bar(stud - Y * 1.54, stud + Y * 1.57, .41, GOLD)
	_disc(stud + Y * 1.46 + Z * .16, .48, GOLD, BRASS)
	_disc(stud + Y * 1.46 + Z * .18, .21, INK, GOLD)
	_bar(stud - X * 1.09 + Y * .62, stud + X * 1.09 + Y * .62, .37, GOLD)
	for k: float in [-1., 1.]:
		var hook := stud + X * k * 1.47 - Y * .67
		_bar(stud - Y * 1.37, hook, .41, GOLD)
		_tri(
			hook + X * k * .21 + Y * .56,
			hook - X * k * .49 + Y * .19,
			hook + X * k * .16 - Y * .28,
			GOLD
		)


func _fish_sign(p: Vector3) -> void:
	_bar(p - Z * 2.61, p + Z * .37, .33, TIMBER)
	_bar(p - X * 1.91, p + X * 1.91, .31, TIMBER)
	for k: float in [-1., 1.]:
		_bar(p + X * k * 1.37, p + X * k * 1.37 - Y * 1.46, .16, BRASS)
	_box(p - Y * 3.75, 5., 2.55, .43, SEA)
	_box(p - Y * 3.78, 5.19, .22, .47, GOLD)
	_box(p - Y * 1.37, 5.19, .22, .47, GOLD)
	var a := p + Z * .24 - Y * 2.47
	_quad(a - X * 2., a - X * .29 + Y * .83, a + X * 1.04, a - X * .29 - Y * .83, PALE)
	_tri(a + X * .72, a + X * 1.94 + Y * .73, a + X * 1.94 - Y * .73, GOLD)
	_box(a - X * 1.01, .28, .26, .17, INK)


func _sweeps() -> void:
	for side in 4:
		var spoke := X.rotated(Z, side * PI * .5)
		var crossbar := Y.rotated(Z, side * PI * .5)
		var rim := spoke * 15.3
		_bar(Vector3.ZERO, rim, .77, TIMBER)
		var foot := spoke * 5.2
		var inner := foot + crossbar * 2.35
		var tip := rim + crossbar * 3.21
		_quad(foot, rim, tip, inner, CREAM)
		_bar(inner, tip, .42, TIMBER)
		for i in 6:
			_bar(foot.lerp(rim, i * .2), inner.lerp(tip, i * .2), .32, TIMBER)
		_bar(rim, tip, .61, CORAL)
		_bar(inner.lerp(foot, .49), tip.lerp(rim, .49), .22, BRASS)
	_disc(Z * .76, 1.62, OXIDE, SEA)
	_disc(Z * 1.29, 1.08, GOLD, BRASS)
	_disc(Z * 1.45, .46, BRASS, TIMBER)


func _lens() -> void:
	for i in 12:
		var face := Z.rotated(Y, i * PI / 6.)
		var a := face.rotated(Y, -PI / 12.) * 4.48
		var b := face.rotated(Y, PI / 12.) * 4.48
		var tint: Color = [BEACON, Color("ffcc60", .36), GLASS, Color("a65126")][mini(
			i % 6, 6 - i % 6
		)]
		_quad(a, b, b + Y * 6., a + Y * 6., tint)
	for i in 5:
		_turn(Y * (1. + i), 4.52, 4.52, .13, BRASS, 12)


func _tower(p: Vector3, tall: bool) -> void:
	var h := 34. if tall else 23.
	_turn(p, 8.1, 7.9, 2., INK)
	_turn(p + Y * 2., 7.9, 7.6, 1., GOLD)
	_turn(p + Y * 3., 7.35, 5., h - 3., CREAM, 18)
	if tall:
		for i in 2:
			var level := 10. + i * 13.
			var r := 7.49 - 2.35 * (level - 3.) / (h - 3.)
			_turn(p + Y * level, r, r - .42, 5.4, CORAL, 18)
	for j in 3:
		var at := p + Y * (3. + j * (9. if tall else 6.))
		var radius := 7.25 - j * .71
		if j == 0:
			_box(at + Z * radius, 3.41, 5.96, .92, TIMBER)
			_box(at + Z * (radius + .4), 2.59, 5.51, .85, SEA)
			for i in 3:
				_box(at + Z * (radius + .84) + X * (i - 1) * .66, .51, 5.22, .08, OXIDE)
			_box(at + Z * (radius + .9) + Y * 2.12 + X * .71, .38, .45, .35, GOLD)
			_box(at + Z * (radius + 1.) - Y * 1.01, 3.88, 1.06, 2., STONE)
			_box(at + Z * (radius + 1.8) - Y * 2., 4.17, .97, 1.98, STONE)
		else:
			_window(at + Z * radius, 2.37, 3.25)
		for k: float in [-1., 1.]:
			_box(at + X * radius * k, .78, 3.6, 2.29, INK)
			_box(at + X * radius * k + Y * .36, .84, 2.84, 1.52, GLASS)
			_box(at + X * radius * k + Y * 1.81, .94, .22, 1.71, INK)
			_box(at + X * radius * k + Y * .22, .94, 3.23, .21, INK)
	var top := p + Y * h
	# A tapering service ladder leads up the landward side.
	var bottom := p + Y * 2.5 - Z * 7.88
	var upper := top - Z * 5.82
	for k: float in [-1., 1.]:
		_bar(bottom + X * k * 1.27, upper + X * k * 1.27, .37, INK)
	var rungs := 17 if tall else 11
	for i in rungs:
		var rung := bottom.lerp(upper, (i + .5) / rungs)
		_bar(rung - X * 1.26, rung + X * 1.26, .26, BRASS)
	_turn(p + Y * (h - 1.3), 5.45, 5.47, .57, BRASS if tall else TIMBER, 16)
	_turn(top, 5.34, 8., 2., INK, 16)
	_turn(top + Y * 2., 8.26, 8.26, 1.09, GOLD, 16)
	_turn(top + Y * 3.09, 7.85, 7.85, 1.27, INK, 16)
	if tall:
		for i in 16:
			var a := top + Y * 4.35 + Z.rotated(Y, i * PI / 8.) * 7.44
			var b := top + Y * 4.35 + Z.rotated(Y, (i + 1) * PI / 8.) * 7.44
			_bar(a, a + Y * 2.83, .32, INK)
			_bar(a + Y * 2.83, b + Y * 2.83, .4, GOLD)
			_bar(a + Y * 1.24, b + Y * 1.24, .28, INK)
			if i % 2 == 0:
				var foot := top + Y * 4. + Z.rotated(Y, i * PI / 8.) * 4.76
				_turn(foot, .4, .4, 6.39, INK, 6)
	else:
		_turn(top + Y * 4.36, 5.1, 5.1, 4.4, OXIDE)
		_bar(top + Y * 5.6, top + Y * 5.6 + Z * 9., 1.37, BRASS)
	var roof_y := 10.3 if tall else 8.62
	for i in 8:
		var rafter := Z.rotated(Y, PI * i * .25)
		_bar(
			top + Y * (roof_y + .95) + rafter * 7.23,
			top + Y * (roof_y + 8.3) + rafter * .41,
			.23,
			TILE if tall else OXIDE
		)
	_turn(top + Y * roof_y, 6.6, 6.6, .9, SHADOW, 16)
	_turn(top + Y * (roof_y + .9), 7.3, .48, 7.4, CORAL if tall else SEA, 16)
	var pin := top + Y * (roof_y + 8.)
	_turn(pin, .56, .31, 5.7, BRASS, 8)
	_turn(pin + Y * 5.59, .82, .54, .84, GOLD, 8)
	var flag := pin + Y * 5.25
	_quad(flag, flag + X * 4. + Z, flag + X * 4. + Z - Y * 3.34, flag - Y * 3.34, CORAL)
	_tri(flag + X * 4. + Z, flag + X * 9. - Y * 2., flag + X * 4. + Z - Y * 3.34, TILE)


func _lamp(p: Vector3) -> void:
	_turn(p, .45, .28, 4.85, INK, 8)
	_turn(p + Y * 4.8, .51, 1.02, .52, BRASS, 8)
	_turn(p + Y * 5.32, .82, .94, 1.82, BEACON, 8)
	_turn(p + Y * 7.14, 1.36, .27, 1.12, OXIDE, 8)
	_turn(p + Y * 8.23, .28, .19, .52, GOLD, 6)
	for j in 4:
		var rib := p + Y * 5.3 + X.rotated(Y, PI * .5 * j)
		_bar(rib, rib + Y * 1.86, .19, INK)


func _pier(x: float, z: float) -> void:
	var foot := Vector3(x, 4.06, z)
	_paint.set_shader_parameter("lantern", foot + X * 3. + Y * 8.34)
	_box(foot + Z * 3.42 - Y * .52, 6.47, .66, 7.93, TIMBER)
	for i in 7:
		_box(foot + Z * 1.14 * i, 7., .64, 1.08, Color("b87336") if i % 2 == 0 else Color("e49b51"))
	for side: float in [-3., 3.]:
		for dz: float in [0., 6.5]:
			var post := foot + X * side + Z * dz - Y * 1.57
			_turn(post, .73, .74, 3.8, SHADOW, 8, 1., GOLD)
			_turn(post + Y * 2.53, .83, .83, .38, PALE, 8)
		var ring := foot + Y * 2.11 + X * side
		_bar(ring, ring + Z * 3.25 - Y * .69, .21, PALE)
		_bar(ring + Z * 3.25 - Y * .69, ring + Z * 6.5, .21, PALE)

	# Cut the stair to the crown of each headland.
	var rise := 3.26 if _harbor else 7.66
	var count := 5 if _harbor else 9
	var start := foot + Z * 3.5 + Y * .64
	var flight := Y * rise - Z * (3.74 if _harbor else 5.63)
	for i in count:
		var step := start + flight * (float(i) / count)
		_box(step, 4.24, rise / count, .89, TIMBER)
		_box(step + Y * (rise / count - .15), 4.52, .18, 1., Color("d89652"))
	_box(start + flight - Y * .42 - Z * .36, 4.56, .51, 2.38, Color("ce8345"))
	for k: float in [-1., 1.]:
		var post := start + X * 2.12 * k
		_bar(post + Y * 2.61, post + Y * 2.61 + flight, .34, TIMBER)
		for i in 3:
			var pin := post + flight * (i * .5)
			_bar(pin, pin + Y * 2.73, .37, TIMBER)
	_lamp(foot + X * 3. + Y * 2.13)
	var keg := foot + Y * .64 + X * 1.56 + Z * 5.23
	_turn(keg, .92, 1.08, 1.37, BRASS, 9)
	_turn(keg + Y * 1.37, 1.08, .92, 1.34, BRASS, 9, 1., PALE)
	for dy: float in [.42, 2.02]:
		_turn(keg + Y * dy, 1.08, 1.08, .25, INK, 9)


func _skiff(p: Vector3, rigged: bool) -> void:
	# Curved sheer line, gunwales, thwarts and a painter to the nearest bollard.
	var w := 5.66 if rigged else 4.42
	var points := [
		Vector2(-1., .0),
		Vector2(-.51, 1.46),
		Vector2(.35, 1.53),
		Vector2(.77, 1.01),
		Vector2(1., 0.)
	]
	for k: float in [-1., 1.]:
		for i in 4:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			var u := X * a.x * w + Z * a.y * k
			var v := X * b.x * w + Z * b.y * k
			var c := p + u + Y * (1.55 + .75 * a.x * a.x)
			var d := p + v + Y * (1.55 + .75 * b.x * b.x)
			_quad(p + u * .72, p + v * .72, d, c, INK if rigged else TILE)
			_bar(c, d, .38, GOLD)
			_tri(c, d, p + Y * 1.24, SHADOW)
	for j in 3:
		_box(p + X * (j - 1) * w * .47 + Y * 1.52, .73, .25, 2.54, PALE)
	if rigged:
		var mast := p + Y * 1.47
		_bar(mast, mast + Y * 12.41, .44, TIMBER)
		_bar(mast - Y * .25 + X * 5.51, mast + Y * 10.92, .13, BRASS)
		_bar(mast + Y * 1.66, mast + Y * 1.81 - X * 5.13, .33, TIMBER)
		_tri(mast + X * .61 + Y * 2.04, mast + X * .61 + Y * 9.5, mast + X * 4.67 + Y * 2.38, PALE)
		for i in 4:
			var a := mast + Y * 1.98 - X * (.31 + i * 1.12) + Z * sin(i * PI * .25)
			var b := mast + Y * 1.98 - X * (.31 + (i + 1) * 1.12) + Z * sin((i + 1) * PI * .25)
			_quad(a, b, b + Y * (7.36 - i * 1.56), a + Y * (8.92 - i * 1.56), CREAM)
		_tri(mast + Y * 12.31, mast + Y * 10.97, mast + Y * 11.68 - X * 3.28, CORAL)
		_bar(p + X * w + Y * 2.3, Vector3(6, 5.3, 13.5), .18, PALE)
	else:
		_bar(p + Y * 2.15 - X * 2.28 + Z * .57, p + Y * 2.15 + X * 2.28 - Z * 1.57, .29, GOLD)
		_bar(p + X * w + Y * 2.3, Vector3(2, 5.4, 12.5), .18, PALE)
	for i in 3:
		var wake := p + Z * (2.19 + .26 * (i % 2)) + Y * .09 + X * (i - 1) * w * .62
		_quad(wake - X * 1.7, wake + Z * .19, wake + X * 1.7, wake - Z * .19, FOAM)


func _rack(p: Vector3) -> void:
	# Caught fish hung by the gills, each with a split tail.
	_box(p, 10.5, .71, 3.18, Color("af724c"))
	for k: float in [-1., 1.]:
		_box(p + X * 4.41 * k - Y * 4.4, .64, 10.66, .63, TIMBER)
	_box(p + Y * 5.88, 10.65, .56, .61, SHADOW)
	for i in 5:
		var a := p + Y * (5.84 - .15 * sin(i * 1.7)) + X * (i - 2) * 1.69
		_bar(a, a - Y, .15, PALE)
		_turn(a - Y * 2.3, .69, .21, 1.45, FOAM, 6, .56)
		_turn(a - Y * 3.58, .08, .69, 1.28, OXIDE, 6, .56)
		_tri(a - Y * 3.36, a - Y * 4.24 + X * .58, a - Y * 3.93 - X * .12, PALE)
		_tri(a - Y * 3.36, a - Y * 4.24 - X * .58, a - Y * 3.93 + X * .12, PALE)
		_box(a - Y * 1.66 + Z * .27, .23, .21, .14, INK)


func _awning(p: Vector3) -> void:
	for k: float in [-1., 1.]:
		var post := p + X * 4.67 * k + Z * 2.63
		_bar(post - Y * 6.5, post, .28, TIMBER)
	for i in 8:
		var a := p + Y * 1.32 + X * (i - 4) * 1.26
		var b := a + Z * 2.91 - Y * 1.32
		var c := b + X * 1.26
		var tint := SEA if i % 2 == 0 else CREAM
		_quad(a, a + X * 1.26, c, b, tint)
		_quad(b, c, c - Y * .68, b - Y * .68, tint)
		_tri(b - Y * .67, c - Y * .67, b - Y * 1.04 + X * .63, tint)


func _village() -> void:
	_shore(
		[
			Vector2(-54, -4),
			Vector2(-44, -11),
			Vector2(-33, -10),
			Vector2(-25, -15),
			Vector2(-11, -14),
			Vector2(0, -15.8),
			Vector2(11, -11),
			Vector2(21, -14),
			Vector2(34, -14),
			Vector2(43, -9),
			Vector2(54, -1),
			Vector2(53, 6),
			Vector2(42, 12),
			Vector2(28, 11),
			Vector2(14, 15),
			Vector2(7, 16.7),
			Vector2(-4, 15),
			Vector2(-21, 15.2),
			Vector2(-35, 12),
			Vector2(-44, 11),
			Vector2(-53, 5)
		]
	)
	_cliff(-35., 0., 15., 4., .64)
	_cliff(-16., 0., 18., 7., .69)
	_cliff(0., -3., 12., 9., .85)
	_cliff(23., -1., 18., 5.2, .62)
	_cliff(41., 0., 10., 3., .68)
	_tower(Vector3(-4, 11, -4), false)
	_cottage(Vector3(-36, 6, 0), 10., 10., 8., Color("ca5725"), .31)
	_cottage(Vector3(-20, 9, -3), 13., 12., 12., Color("235561"), -.10)
	_cottage(Vector3(-12, 8, 6), 10., 8., 8., CORAL)
	_cottage(Vector3(15, 7, -2), 12., 11., 10., Color("cf6122"), -.18)
	_cottage(Vector3(29, 7, 1), 11., 10., 8., TILE, .24)
	_tree(Vector3(-45, 4, 1), 19.)
	_tree(Vector3(-28, 7, -5), 24.)
	_tree(Vector3(6, 7, -6), 22.)
	_tree(Vector3(24, 8, -6), 18.)
	_tree(Vector3(39, 6, -1), 24.)
	_tree(Vector3(45, 5, 1), 15.)
	_reeds(-36., 9.18)
	_reeds(-17., 11.62)
	_reeds(14.5, 10.4)
	_reeds(37., 8.42)
	_box(Vector3(-12., 8.28, 10.), 10.82, .67, 2.86, Color("b97c44"))
	for dx: float in [-16.48, -7.52]:
		_turn(Vector3(dx, 2.4, 10.74), .5, .5, 7., TIMBER, 7, 1., GOLD)
	_pier(5., 6.)
	_skiff(Vector3(-2.55, 2.52, 10.8), false)
	_rack(Vector3(-25., 7.22, 8.94))
	_lamp(Vector3(22., 8.25, 6.84))


func _harbor_model() -> void:
	_shore(
		[
			Vector2(-27, -4),
			Vector2(-21, -12),
			Vector2(-10, -18),
			Vector2(4, -17),
			Vector2(12, -13),
			Vector2(22, -11),
			Vector2(27, -4),
			Vector2(26, 8),
			Vector2(20, 14),
			Vector2(9, 18),
			Vector2(0, 17),
			Vector2(-8, 13),
			Vector2(-19, 9),
			Vector2(-25, 3)
		]
	)
	_cliff(-9., -3., 15., 8.5, .81)
	_cliff(9., -2., 14., 4.5, .79)
	_tower(Vector3(-8, 11, -4), true)
	_badge(Vector3(-8., 39.83, 2.31))
	_tree(Vector3(-19, 7, 0), 18.)
	_tree(Vector3(18, 7, -5), 20.)
	_cottage(Vector3(9, 7, -1), 13., 12., 10., Color("1d6370"))
	_reeds(-12., 9.16)
	_reeds(17., 9.03)
	_pier(9., 7.)
	_skiff(Vector3(-.57, 2.52, 10.62), true)
	_awning(Vector3(9., 12.68, 5.3))
