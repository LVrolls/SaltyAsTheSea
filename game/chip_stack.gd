extends Node3D
## Stack attached to the captain's camera. Model units are logical pixels at the
## bottom chip's centre. All trays use the same dies and finish.

const VIEW := Vector2(1600, 1000)
const DEPTH := 280.0
const THICKNESS := 19.8
const GILT := Color("#ffcd65")
const PALE := Color("#ffe9a4")
const BRASS := Color("#d38a30")
const BRONZE := Color("#854410")
const RED := Color("#d62419")
const DARK := Color("#661c16")
const IVORY := Color("#fff5d5")
const INK := Color("#29170e")
const BLUE := Color("#0b3940")
const SIDES := 96

const STACK_OFFSETS := [0., -2.1, 1.2, -.7, 1.9, -1.2]
# Seat the lock and ornaments below the 9.9-unit rim so the next token lies flat.
const RECESS := 4.45

static var _token: ArrayMesh
static var _contact: QuadMesh

var _camera: Camera3D
var _coins: Array[MeshInstance3D] = []
var _shadow: MeshInstance3D
var _die: SurfaceTool


func setup(camera: Camera3D) -> void:
	_camera = camera
	if _token == null:
		_die = SurfaceTool.new()
		_die.begin(Mesh.PRIMITIVE_TRIANGLES)
		_mint()
		_chest()
		_die.index()
		_die.set_material(_finish())
		_token = _die.commit()
		_die = null
		_contact = _make_shadow()


func _instance(label: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func show_stack(at: Vector2, count: int, lift: float, size := 1.) -> void:
	if _camera == null:
		setup(get_parent() as Camera3D)
	count = clampi(count, 0, STACK_OFFSETS.size())
	visible = count > 0 and size > 0.
	if not visible:
		return
	if _shadow == null:
		_shadow = _instance("Felt shadow", _contact)
	while _coins.size() < count:
		_coins.append(_instance("Cargo%d" % (_coins.size() + 1), _token))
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
			var offset := Vector3(STACK_OFFSETS[i], i * THICKNESS, 0.)
			coin.transform = Transform3D(basis_at_coin * spin, ray * DEPTH + basis_at_coin * offset)
	var distance := DEPTH + 36.
	var shadow_size := distance / pixels * (1. + t * .23) * size
	_shadow.transform = Transform3D(
		Basis.IDENTITY * shadow_size,
		ray * distance + Vector3(5. + t * 12., -11. - t * 23., 0) * size * distance / pixels
	)
	_shadow.set_instance_shader_parameter("lift", t)


# Blend a single chip into the stack in projected screen space. The bend
# of the short arc and the lean of its edge disappear as it lands.
func gather(index: int, source: Vector2, progress: float) -> void:
	var unit := DEPTH * tan(deg_to_rad(_camera.fov) * .5) / (VIEW.y * .5)
	var start := Vector3((source.x - 800.) * unit, (500. - source.y) * unit, -DEPTH)
	var part := _coins[index]
	var arc := sin(PI * progress)
	var pose := part.transform
	pose.origin = start.lerp(pose.origin, progress) + Vector3(-15., 72., 35.) * arc * unit
	pose.basis = pose.basis.rotated(Vector3.BACK, .37 * arc).scaled(
		Vector3.ONE * lerpf(.72, 1., progress)
	)
	part.transform = pose


func _finish() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	# Fixed studio highlights keep the engraved details legible at night.
	shader.code = """
shader_type spatial;
render_mode unshaded;
varying vec3 point;
varying vec3 normal;
varying vec3 local;
void vertex() {
	// The z row is unaffected by the camera shear. Recover the token's
	// rotation from it so that a lamp reflects in the whole stack at once.
	vec2 axis = normalize(vec2(MODELVIEW_MATRIX[2].z, MODELVIEW_MATRIX[0].z));
	mat2 turn = mat2(vec2(axis.x,axis.y),vec2(-axis.y,axis.x));
	local = VERTEX;
	point = VERTEX;
	point.xz = turn * VERTEX.xz;
	normal = NORMAL;
	normal.xz = turn * NORMAL.xz;
}
void fragment() {
	float metal = 1.-COLOR.a;
	vec3 n = normalize(normal);
	vec2 p = point.xz/65.;
	float radius = length(p);
	float grain = fract(52.982*fract(dot(floor(local.xz*1.85+local.y),vec2(.06711,.005837))))-.5;
	float key = dot(n,normalize(vec3(-.68,.84,.22)));
	float light = .57 + .43 * key + .09 * n.y + .09 * n.z - .09 * p.x - .045 * p.y;
	// Dark contact under the lip and along the recess around the enamel.
	float base = smoothstep(-9.5,-2.,point.y);
	float inset = smoothstep(.505,.675,radius)*(1.-smoothstep(.675,.708,radius));
	float ao = (.54+.46*base)*(1.-.36*inset);
	vec2 shadow = abs(local.xz-vec2(1.,2.)) - vec2(29.,25.);
	float edge = max(shadow.x,shadow.y);
	ao *= 1.-.52*(1.-smoothstep(-1.,4.,edge))*(1.-smoothstep(4.6,5.2,local.y));
	float silk = pow(max(0.,dot(n,normalize(vec3(-.49,.73,.48)))),22.);
	float glint = pow(max(0.,dot(n,normalize(vec3(.86,.34,.33)))),32.);
	float strip = pow(max(0.,dot(normalize(n.xz+vec2(.001)),vec2(-.61,.792))),65.);
	strip *= 1.-smoothstep(.05,.74,abs(n.y));
	float ribbon = pow(max(0.,1.-abs(p.x+.44*p.y+.16)),7.);
	float burnish = .5 + .5*cos(9.*p.x + 4.*p.y);
	vec3 c = COLOR.rgb*(light+.071*grain)*ao;
	c += vec3(1.,.92,.82)*(.36*silk+.31*glint+.063*ribbon+.109*strip)*ao;
	c += metal * (COLOR.rgb*(.22*burnish-.115)+vec3(1.,.93,.65)*(.20*ribbon+.41*silk+.13*burnish));
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
}
"""
	material.shader = shader
	return material


func _make_shadow() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(182., 133.)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
instance uniform float lift = 0.;
void fragment(){
	float r=length(UV*2.-1.);
	ALBEDO=vec3(.04,.009,.004);
	float cast = .49*(1.-smoothstep(.55-.35*lift,.98,r));
	float contact = .32*(1.-smoothstep(.64,.79,r));
	ALPHA = cast*(1.-.24*lift) + contact*(1.-lift);
}
"""
	quad.material = mat
	return quad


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
	# Revolve the rounded clay edge. Each section gives radius, height,
	# normal elevation and the material of the strip above it.
	var profile := [
		[61., -9.9, -90., INK],
		[63.3, -9.4, -58., RED],
		[64.6, -8., -27., RED],
		[65., -6.2, 0., RED],
		[65., 5.8, 0., RED],
		[64.65, 7.55, 25., RED],
		[63.6, 8.95, 54., RED],
		[62., 9.65, 76., RED],
		[60.5, 9.9, 90., RED],
		[59.5, 9.16, 113., RED],
		[48.5, 9.16, 90., DARK],
		[47.4, 8.95, 125., BRONZE],
		[46., 9.82, 42., GILT],
		[44., 9.82, 90., BRASS],
		[42.8, 6.95, 139., BLUE],
		[40.7, 5.05, 130., BRASS],
		[39.6, 4.5, 90., BLUE]
	]
	var ring := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in SIDES + 1:
		var a := i % SIDES * TAU / SIDES
		var u := Vector3(cos(a), 0., sin(a))
		for row: Array in profile:
			ring.append(u * row[0] + Vector3.UP * row[1])
			var slope := deg_to_rad(row[2])
			normals.append(u * cos(slope) + Vector3.UP * sin(slope))
	var stride := profile.size()
	for i in SIDES:
		var a := i * TAU / SIDES
		var b := (i + 1) * TAU / SIDES
		for j in stride - 1:
			var color: Color = profile[j][3]
			if color == RED and i % 12 < 4:
				color = IVORY
			if color in [GILT, BRASS, BRONZE]:
				color.a = 0.
			_die.set_color(color)
			var k := i * stride + j
			for idx: int in [k, k + stride, k + stride + 1, k + stride + 1, k + 1, k]:
				_die.set_normal(normals[idx])
				_die.add_vertex(ring[idx])
		_tri(Vector3.UP * 4.5, _at(39.6, 4.5, a), _at(39.6, 4.5, b), BLUE)
		_tri(Vector3.DOWN * 9.9, _at(61, -9.9, b), _at(61, -9.9, a), INK)
		if i % 12 == 7:
			var axis := b
			var tip := _at(54., 9.87, axis)
			var l := _at(54., 9.18, axis - .085)
			var r := _at(54., 9.18, axis + .085)
			var outer := _at(59., 9.18, axis)
			var inner := _at(49., 9.18, axis)
			_tri(l, outer, tip, PALE)
			_tri(outer, r, tip, GILT)
			_tri(r, inner, tip, BRASS)
			_tri(inner, l, tip, GILT)


func _bar(x: float, z: float, w: float, d: float, h: float, paint: Color, angle := 0.) -> void:
	# Chamfered strips for the timber planks, brass straps and escutcheon.
	var corners := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	h -= RECESS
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
			var rivet := Vector3(s * 20, 13.1 - RECESS, t * 15)
			for i in 8:
				var a := rivet + _at(2.3, -1., TAU * i / 8.)
				var b := rivet + _at(2.3, -1., TAU * (i + 1) / 8.)
				_tri(rivet, a, b, BRASS)
	_bar(0, -1.8, 18, 19, 12, INK)
	_bar(0, -2.2, 15, 16, 13.1, GILT)
	var lock := Vector3(0, 14 - RECESS, -4)
	for i in 12:
		_tri(lock, lock + _at(3.6, 0, TAU * i / 12.), lock + _at(3.6, 0, TAU * (i + 1) / 12.), INK)
	_bar(0, .75, 4.6, 7., 14.12, INK)
