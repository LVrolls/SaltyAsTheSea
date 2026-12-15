extends Node3D
## Stack attached to the captain's camera. Model units are logical pixels at the
## bottom chip's centre. All three tokens share the same indexed relief mesh.

const VIEW := Vector2(1600, 1000)
const DEPTH := 280.0
const THICKNESS := 19.8
const GILT := Color("#ffcd65")
const PALE := Color("#ffe9a4")
const BRASS := Color("#d38a30")
const BRONZE := Color("#854410")
const RED := Color("#cd2519")
const DARK := Color("#661c16")
const IVORY := Color("#fff5d5")
const INK := Color("#29170e")
const BLUE := Color("#10383c")
const SIDES := 96

var _camera: Camera3D
var _coins: Array[MeshInstance3D] = []
var _shadow: MeshInstance3D
var _die := SurfaceTool.new()


func setup(camera: Camera3D) -> void:
	_camera = camera
	if not _coins.is_empty():
		return
	_die.begin(Mesh.PRIMITIVE_TRIANGLES)
	_mint()
	_chest()
	_die.index()
	var coin := _die.commit()
	_die = null
	var polish := _finish()
	for i in 3:
		var part := MeshInstance3D.new()
		part.name = "Cargo%d" % (i + 1)
		part.mesh = coin
		part.material_override = polish
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		_coins.append(part)
	_make_shadow()


func show_stack(at: Vector2, count: int, lift: float, size := 1.) -> void:
	if _coins.is_empty():
		setup(get_parent() as Camera3D)
	var t := clampf(lift, 0., 1.)
	var pixels := VIEW.y * .5 / tan(deg_to_rad(_camera.fov) * .5)
	var ray := Vector3(at.x - VIEW.x * .5, VIEW.y * .5 - at.y, -pixels) / pixels
	# Centre the local perspective on the chip. Without this small shear its
	# circular rim changes shape when dragged towards the edges of the table.
	var projection := Basis(Vector3.RIGHT, Vector3.UP, -ray)
	var angle := Basis(Vector3.RIGHT, asin(.67) + .091 * t)
	var tumble := Basis(Vector3.BACK, -.09 * t)
	var unit := (DEPTH / pixels) * (1. + .11 * t) * size
	var basis_at_coin := projection * tumble * angle * unit
	for i in _coins.size():
		var coin := _coins[i]
		coin.visible = i < count
		if coin.visible:
			var spin := Basis(Vector3.UP, (i - count + 1) * .216 + t * (.16 + i * .04))
			var offset := Vector3([0., -2.1, 1.2][i], i * THICKNESS, 0.)
			coin.transform = Transform3D(basis_at_coin * spin, ray * DEPTH + basis_at_coin * offset)
	_shadow.visible = count > 0
	var distance := DEPTH + 36.
	var shadow_size := distance / pixels * (1. + t * .23) * size
	_shadow.transform = Transform3D(
		Basis.IDENTITY * shadow_size,
		ray * distance + Vector3(5. + t * 12., -11. - t * 23., 0) * size * distance / pixels
	)
	_shadow.transparency = t * .38


func _finish() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	# Fixed studio highlights keep the engraved details legible at night.
	shader.code = """
shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec3 local_point;
varying vec3 n;
void vertex(){
	local_point = VERTEX;
	n = NORMAL;
}
void fragment(){
	float metal = 1.-COLOR.a;
	vec3 norm = normalize(n);
	float angle = atan(local_point.z,local_point.x);
	float key = dot(norm, normalize(vec3(-.59,.88,.12)));
	float edge = clamp(.64 + .34*key + .13*norm.z, .32, 1.);
	float light = smoothstep(-.96,.93,norm.y);
	float flash = pow(abs(cos(angle+.52)),18.) + .58*pow(abs(cos(angle-1.27)),30.);
	float sheen = pow(max(dot(norm, normalize(vec3(-.58,.73,.55))),0.),20.);
	float grain = fract(sin(dot(floor(local_point*1.25),vec3(12.991,41.11,78.23)))*4486.71)-.5;
	vec3 c = COLOR.rgb * (edge + .067*light + .094*grain);
	c += COLOR.rgb * metal * (.038 + .12 * flash + .16 * sheen);
	c += metal * vec3(.97,.91,.67) * (flash*.16 + .2*sheen);
	c += .085*sheen + .022*flash;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
}
"""
	material.shader = shader
	return material


func _make_shadow() -> void:
	_shadow = MeshInstance3D.new()
	_shadow.name = "Felt shadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(182., 133.)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment(){
	float r=length(UV*2.-1.);
	ALBEDO=vec3(.04,.009,.004);
	ALPHA=.60*(1.-smoothstep(.59,.97,r));
}
"""
	_shadow.mesh = quad
	_shadow.material_override = mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


func _tri(a: Vector3, b: Vector3, c: Vector3, paint: Color) -> void:
	if paint in [GILT, PALE, BRASS, BRONZE]:
		paint.a = 0.
	_die.set_color(paint)
	_die.set_normal((c - a).cross(b - a).normalized())
	_die.add_vertex(a)
	_die.add_vertex(b)
	_die.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	_tri(a, b, c, paint)
	_tri(c, d, a, paint)


func _at(radius: float, y: float, azimuth: float) -> Vector3:
	return Vector3(cos(azimuth) * radius, y, sin(azimuth) * radius)


func _mint() -> void:
	# Ivory edge spots wrap continuously from the clay face over the bevel.
	var profile := [
		[60, -9.9, INK],
		[63, -9.1, BRONZE],
		[65, -7.8, GILT],
		[65, -6.1, DARK],
		[64.5, -5.4, RED],
		[64.5, 4.95, BRASS],
		[65, 5.8, BRASS],
		[65, 7.45, GILT],
		[63.4, 9., PALE],
		[61.5, 9.7, DARK],
		[60., 9.1, RED],
		[48., 9.1, BRONZE],
		[46.5, 9.55, PALE],
		[44., 9.55, BRASS],
		[43., 8.95, BLUE],
		[40.5, 8.95, GILT],
		[39.6, 8.95, BLUE]
	]
	for i in SIDES:
		var a := i * TAU / SIDES
		var b := (i + 1) * TAU / SIDES
		for j in range(profile.size() - 1):
			var p: Array = profile[j]
			var q: Array = profile[j + 1]
			var color: Color = p[2]
			if j >= 2 and j <= 10:
				if i % 12 < 4:
					color = IVORY
				elif i % 12 in [4, 11]:
					color = RED.darkened(.25)
				else:
					color = RED
				if j in [2, 3]:
					color = color.darkened(.38)
				if j in [6, 7, 8]:
					color = color.lightened(.18)
			_quad(
				_at(p[0], p[1], a),
				_at(p[0], p[1], b),
				_at(q[0], q[1], b),
				_at(q[0], q[1], a),
				color
			)
		_tri(Vector3.UP * 8.95, _at(39.6, 8.95, a), _at(39.6, 8.95, b), BLUE)
		_tri(Vector3.DOWN * 9.9, _at(60, -9.9, b), _at(60, -9.9, a), INK)
		if i % 12 == 7:
			var axis := b
			var tip := _at(54., 10.7, axis)
			var l := _at(54., 9.2, axis - .085)
			var r := _at(54., 9.2, axis + .085)
			var outer := _at(59., 9.2, axis)
			var inner := _at(49., 9.2, axis)
			_tri(l, outer, tip, PALE)
			_tri(outer, r, tip, GILT)
			_tri(r, inner, tip, BRASS)
			_tri(inner, l, tip, GILT)


func _bar(x: float, z: float, w: float, d: float, h: float, paint: Color, angle := 0.) -> void:
	# Chamfered strips for the timber planks, brass straps and escutcheon.
	var corners := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	var bottom := Vector3(x, h - 1.25, z)
	var top := Vector3(x, h, z)
	var high := PackedVector3Array()
	var low := PackedVector3Array()
	for c: Vector3 in corners:
		low.append(bottom + (c * Vector3(w * .5, 0, d * .5)).rotated(Vector3.UP, angle))
		high.append(top + (c * Vector3(w * .5 - .7, 0, d * .5 - .7)).rotated(Vector3.UP, angle))
	for i in 4:
		var prev := (i + 3) % 4
		_quad(low[prev], low[i], high[i], high[prev], paint)
	_quad(high[0], high[1], high[2], high[3], paint)


func _chest() -> void:
	_bar(0, 0, 59, 50, 10., INK)
	for j in 4:
		_bar(0, -17 + j * 11.3, 54, 10.7, 10.9, Color("#df8934") if j % 2 else Color("#b75921"))
	# Banded coffer with a dark break below the lid.
	_bar(0, -4, 55, 3., 11.4, INK)
	for s in [-1., 1.]:
		_bar(s * 20, 0, 7, 47, 11.7, BRASS)
		_bar(s * 20, 0, 3.1, 45, 12.1, PALE)
		_bar(0, s * 21.8, 56, 4.6, 12., GILT)
		for t in [-1., 1.]:
			_bar(s * 20, t * 16, 3.9, 4.2, 12.8, BRONZE)
	_bar(0, -1.8, 18, 19, 12, INK)
	_bar(0, -2.2, 15, 16, 13.1, GILT)
	var lock := Vector3(0, 14, -4)
	for i in 12:
		_tri(lock, lock + _at(3.6, 0, TAU * i / 12.), lock + _at(3.6, 0, TAU * (i + 1) / 12.), INK)
	_bar(0, .75, 4.6, 7., 14.12, INK)
