extends Node3D
## A corked message riding the swell. The centre of the foot marks the chart point.

const BRASS := Color("ce8e35")
const GILT := Color("ffe792")
const BRONZE := Color("793617")
const JADE := Color("007560")
const SEA := Color("005475")
const CREST := Color("12c6bc")
const FOAM := Color("d9fff4")
const PAPER := Color("ffedb2")
const EDGE := Color("c68135")
const SILK := Color("ec1a10")
const GLASS := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	float facing = clamp(dot(VIEW,NORMAL),0.,1.);
	float edge = 1.-smoothstep(.16,.79,facing);
	vec3 tint = mix(vec3(.04,.94,.65),vec3(.002,.22,.17),edge);
	float band = local.y / max(.001,length(local.yz));
	float glint = 1.-smoothstep(.042,.123,abs(band-.71));
	glint *= .32+.68*smoothstep(-.25,.6,cos(local.x*.33+.34));
	glint += .38*(1.-smoothstep(.024,.07,abs(band+.81)));
	glint += pow(max(0.,dot(NORMAL,normalize(vec3(-.44,.28,.85)))),32.);
	float strength = clamp(glint,0.,1.);
	vec3 base = mix(tint,vec3(.90,1.,.98),strength);
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
	ALPHA = max(strength,.11+.86*edge);
}
"""

var _tool := SurfaceTool.new()
var _tilt := Basis(Vector3.UP, .58) * Basis(Vector3.BACK, .195) * Basis(Vector3.RIGHT, -1.25)
var _centre := Vector3(0, 22.8, 0)


func _ready() -> void:
	var shadow := PlaneMesh.new()
	shadow.size = Vector2(66, 51)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://game/contact.gdshader")
	shadow.material = shade
	var contact := MeshInstance3D.new()
	contact.mesh = shadow
	contact.position.y = .25
	contact.rotation.y = .48
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)

	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_base()
	_letter()
	_turn(
		[[22, 0], [22, 3.8], [26, 4.35], [27, 5.2], [32, 5.55], [33, 4.9], [33, 0]],
		[BRONZE, BRONZE, BRONZE, Color("bc6326"), Color("efaa52"), Color("e89442")]
	)
	# Opaque green inner lining behind the letter keeps it legible against the grid.
	var shell := [
		[-28, 0],
		[-28, 10.3],
		[-27, 12],
		[-25, 12.6],
		[-23, 12.2],
		[3, 12.2],
		[7, 11.55],
		[10, 10],
		[13, 6.75],
		[16, 5.5],
		[21, 5.5],
		[22, 7],
		[25, 7],
		[26, 6],
		[26, 0]
	]
	_turn(
		shell,
		[JADE, JADE, CREST, JADE, JADE, JADE, JADE, JADE, JADE, JADE, JADE, CREST, JADE, JADE],
		true
	)
	_commit("Letter", preload("res://game/ship.gd").finish())
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_turn(shell, [])
	var glass := ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = GLASS
	_commit("SeaGlass", glass)
	_tool = null


func _commit(label: String, material: Material) -> void:
	_tool.index()
	var model := MeshInstance3D.new()
	model.name = label
	model.mesh = _tool.commit()
	model.material_override = material
	if label == "SeaGlass":
		model.transform = Transform3D(_tilt, _centre)
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	if color in [GILT, BRASS, BRONZE]:
		color.a = 0.
	_tool.set_color(color)
	_tool.set_normal((d - a).cross(b - a).normalized())
	for v in [a, b, c, a, c, d]:
		_tool.add_vertex(v)


func _turn(profile: Array, colors: Array, lining := false) -> void:
	for j in profile.size() - 1:
		var a: Array = profile[j]
		var b: Array = profile[j + 1]
		var dx: float = b[0] - a[0]
		var dr: float = b[1] - a[1]
		for i in range(16 if lining else 0, 32):
			for k in [0, 1, 3, 0, 3, 2]:
				var row: Array = a if k % 2 == 0 else b
				var radial := Vector3.UP.rotated(Vector3.RIGHT, TAU * (i + (k >> 1)) / 32.)
				var pos := Vector3.RIGHT * float(row[0]) + radial * float(row[1])
				var normal := (radial * dx - Vector3.RIGHT * dr).normalized()
				if colors.is_empty():
					_tool.set_normal(normal)
					_tool.add_vertex(pos)
				else:
					_tool.set_color(colors[j])
					_tool.set_normal(_tilt * normal * (-1. if lining else 1.))
					_tool.add_vertex(_centre + _tilt * pos)


func _letter() -> void:
	_turn(
		[
			[-23, 3],
			[-23, 6.7],
			[-22, 7],
			[-19, 6.4],
			[-11, 5.7],
			[-6, 5.7],
			[4, 6.7],
			[5, 6.7],
			[5, 3]
		],
		[EDGE, EDGE, PAPER, PAPER, PAPER, PAPER, EDGE, EDGE]
	)
	_turn(
		[[-11, 5.7], [-11, 6.4], [-10, 6.65], [-6, 6.65], [-5, 6.4], [-5, 5.7]],
		[SILK, Color("ffa332"), SILK, Color("ffa332"), SILK]
	)
	for s in [-1., 1.]:
		var knot := Vector3(-8, 0, 8.7)
		var end := Vector3(-8 + 4. * s, -4.9, 5.7)
		var width := Vector3.RIGHT * 1.15
		_quad(
			_centre + _tilt * (knot - width),
			_centre + _tilt * (knot + width),
			_centre + _tilt * (end + width),
			_centre + _tilt * (end - width),
			SILK
		)
		var p := Vector3(-8, 0, 7)
		for i in 10:
			var a := TAU * (i + 1) / 10.
			var q := Vector3(-8 + s * 3.1 * (1 - cos(a)), s * 2.7 * sin(a), 7.1 + .7 * sin(a))
			var w := Vector3.BACK * .8 + Vector3.UP * .81
			_quad(
				_centre + _tilt * (p - w),
				_centre + _tilt * (q - w),
				_centre + _tilt * (q + w),
				_centre + _tilt * (p + w),
				SILK
			)
			p = q


func _base() -> void:
	var rim := [[23, 0], [24, 1.1], [24, 3.3], [23, 4.4], [21, 4.4], [20, 3.6], [0, 3.6]]
	var paint := [BRONZE, BRASS, GILT, BRASS, BRONZE, SEA]
	var turn := Basis(Vector3.UP, .48).scaled_local(Vector3(1, 1, .77))
	for i in 56:
		var p := turn * Vector3.RIGHT.rotated(Vector3.DOWN, TAU * i / 56.)
		var q := turn * Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (i + 1) / 56.)
		for j in paint.size():
			var a: Array = rim[j]
			var b: Array = rim[j + 1]
			_quad(
				p * a[0] + Vector3.UP * a[1],
				q * a[0] + Vector3.UP * a[1],
				q * b[0] + Vector3.UP * b[1],
				p * b[0] + Vector3.UP * b[1],
				BRONZE if j == 1 and i % 2 else paint[j]
			)
		var low := _wave(p, i)
		var high := _wave(q, i + 1)
		for j in 4:
			_quad(low[j], high[j], high[j + 1], low[j + 1], [SEA, CREST, FOAM, JADE][j])


func _wave(p: Vector3, i: int) -> Array[Vector3]:
	var t := TAU * i / 56.
	var h := 6. + 3.4 * sin(t * 4.) + 4.3 * cos(t)
	return [
		p * 20 + Vector3.UP * 3.6,
		p * 17 + Vector3.UP * (4. + h * .61),
		p * 15 + Vector3.UP * (4. + h),
		p * 13 + Vector3.UP * (4.4 + h),
		p * 6 + Vector3.UP * 3.6
	]
