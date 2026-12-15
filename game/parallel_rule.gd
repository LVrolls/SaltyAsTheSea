extends Node3D
## Parallel rule in desk millimetres. The line between its points is local +X.
const BRASS := preload("res://art/instruments/aged_metal.gdshader")
const PATINA := Color("562b17")
const BRONZE := Color("b46222")
const GOLD := Color("ffbf52")
const GLINT := Color("ffedab")
const INK := Color("152932")
const BLUE := Color("09686f")
const INDIGO := Color("4c389d")
const UP := Vector3.UP
const X := Vector3.RIGHT
const SETBACK := Vector3.BACK * 3.

# The rails stretch in X. Measure graduations in nautical miles and wood grain
# in millimetres so neither needs a new mesh or texture during a drag.
const FINISH := """
shader_type spatial;
render_mode cull_disabled;
uniform float span;
uniform float distance_nm;
varying vec2 p;

void vertex() {
	p = VERTEX.xz * vec2(span, 1.);
}

float stripe(float x, float radius, float aa) {
	return 1. - smoothstep(radius-aa, radius+aa, abs(x));
}

void fragment() {
	float x = p.x;
	float z = p.y;
	float nm = x * distance_nm / span;
	float pitch = span / distance_nm;
	float aa = max(.16, fwidth(x) * .47);
	float az = max(.16, fwidth(z) * .47);
	float grain = 7. * z + .83 * sin(.098 * x + z) + .6 * sin(.043 * x - z);
	float wood = .46 + .17 * sin(.44 * grain) + .13 * sin(grain)
		+ .12 * sin(2.71 * grain + x * .077) + .10 * cos(.061 * x - z);
	vec3 base = mix(vec3(.34,.071,.025), vec3(.82,.33,.092), wood);
	vec3 gold = vec3(1.,.74,.31);
	vec3 ink = vec3(.125,.048,.026);
	vec3 red = vec3(.79,.05,.016);
	float metal = 0.;
	if (z < 13.) {
		base = mix(vec3(.86,.49,.18), vec3(1.,.88,.51), wood);
		base = mix(base, gold, .65 * stripe(z - 4.2,.55,az));
		// The long ticks count miles, the medium ticks halves.
		float whole = abs(fract(nm+.5)-.5) * pitch;
		float half_mile = abs(fract(nm)-.5) * pitch;
		float fine = abs(fract(nm * 10.+.5)-.5) * pitch * .1;
		float tick = stripe(fine,.69,aa) * smoothstep(3.6,4.6,z) * (1.-smoothstep(7.4,8.4,z));
		tick = max(tick,stripe(half_mile,.99,aa) * (1.-smoothstep(9.,10.,z)));
		base = mix(base,ink,tick);
		base = mix(base,red,stripe(whole,1.55,aa));
		base = mix(base,ink,smoothstep(10.6,11.4,z));
		base = mix(base,ink,1.-smoothstep(3.,4.,z));
	} else {
		float trim = stripe(abs(z-19.)-1.88,.4,az);
		float diamond = abs(fract(nm+.5)-.5)*pitch*.62 + abs(z-19.);
		metal = max(trim, stripe(diamond,1.85,aa*.72));
		base = mix(base,gold,metal);
		base = mix(base,ink,smoothstep(2.3,3.,abs(z-19.)));
	}
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
	ROUGHNESS = .44;
	METALLIC = .16 * metal;
	EMISSION = ALBEDO * (.108 + metal*.24);
}
"""

var _rails: MeshInstance3D
var _finish := ShaderMaterial.new()
var _metal := ShaderMaterial.new()
var _ends: Array[MeshInstance3D] = []
var _links: Array[MeshInstance3D] = []
var _tool := SurfaceTool.new()


func lay(a: Vector3, b: Vector3, miles: float) -> void:
	if _ends.is_empty():
		_build()
	var axis := b - a
	var span := Vector2(axis.x, axis.z).length()
	visible = span > .01 and miles > 0.
	if not visible:
		return
	position = a
	rotation.y = -atan2(axis.z, axis.x)
	_rails.scale.x = span
	_finish.set_shader_parameter("span", span)
	_finish.set_shader_parameter("distance_nm", miles)
	_ends[1].position.x = span
	for shoe in _ends:
		shoe.scale.x = minf(1., span / 8.)
	# Fold down to a single pair of pivots for a very short measurement.
	_links[0].visible = span >= 34.
	_links[1].visible = span >= 62.
	_links[0].position.x = span * (.23 if _links[1].visible else .5)
	_links[1].position.x = span * .77


func _build() -> void:
	_metal.shader = BRASS
	_finish.shader = Shader.new()
	_finish.shader.code = FINISH
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rail(3., 12.)
	_rail(16., 22.)
	_rails = MeshInstance3D.new()
	_rails.position = SETBACK
	_rails.name = "Boxwood and rosewood"
	_rails.mesh = _tool.commit()
	_rails.material_override = _finish
	add_child(_rails)
	_ends = [_shoe("A", BLUE), _shoe("B", INDIGO)]
	_tool.clear()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two matching waisted swing arms, mounted above the end shoes.
	var a := Vector3(-8, 4.1, 8)
	var b := Vector3(8, 4.1, 19)
	var profile: Array[Vector3] = []
	for t: float in [0., .21, .35, .5, .65, .79, 1.]:
		profile.append(a.lerp(b, t))
	_plate(profile, [3., 2.1, 2.76, 1.42, 2.76, 2.1, 3.])
	_pivot(a - UP * 3.6, INK)
	_pivot(b - UP * 3.6, INK)
	var link := _tool.commit()
	_links = [_part("Swing arm 1", link), _part("Swing arm 2", link)]
	for arm in _links:
		arm.position = SETBACK
	_tool = null


func _shoe(label: String, enamel: Color) -> MeshInstance3D:
	_tool.clear()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Spear tips go all the way to the paper, outside the graduated edge.
	_plate(
		[
			Vector3(0, .3, 0),
			Vector3(0, 3.6, 8),
			Vector3(0, 3.6, 14),
			Vector3(0, 3.6, 16),
			Vector3(0, 3.6, 19),
			Vector3(0, 3.6, 24),
			Vector3(0, 3.6, 25.3)
		],
		[.08, 3.5, 3.5, 2., 3.5, 3.5, 2.]
	)
	_tri(Vector3(0, .88, .1), Vector3(2.26, 4.2, 8), Vector3(-2.26, 4.2, 8), enamel)
	_pivot(Vector3(0, 0, 11), enamel)
	_pivot(Vector3(0, 0, 22), INK)
	return _part("Needle " + label, _tool.commit())


func _part(label: String, model: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = model
	part.material_override = _metal
	add_child(part)
	return part


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	_tool.set_normal((c - a).cross(b - a).normalized())
	_tool.set_color(color)
	_tool.add_vertex(a)
	_tool.add_vertex(b)
	_tool.add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(a, c, d, color)


func _rail(front: float, back: float) -> void:
	var points := [
		Vector3(0, .26, front),
		Vector3(0, 2., front),
		Vector3(0, 3., front + .9),
		Vector3(0, 3., back - .9),
		Vector3(0, 2., back),
		Vector3(0, .26, back)
	]
	for i in points.size():
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		_quad(a, a + X, b + X, b, Color.WHITE)


# Cross-sections of a forged strap, including its rolled and polished edges.
func _plate(path: Array[Vector3], widths: Array) -> void:
	var side := UP.cross(path[-1] - path[0]).normalized()
	var colors := [PATINA, GLINT, GOLD, BRONZE, GOLD, PATINA]
	var previous: Array[Vector3] = []
	for i in path.size():
		var p := path[i]
		var w: Vector3 = side * widths[i]
		var row: Array[Vector3] = [
			p - w - UP * .64,
			p - w,
			p - w * .7 + UP * .34,
			p + UP * .46,
			p + w * .7 + UP * .34,
			p + w,
			p + w - UP * .64
		]
		if i:
			for j in colors.size():
				_quad(previous[j], previous[j + 1], row[j + 1], row[j], colors[j])
		previous = row


func _pivot(p: Vector3, enamel: Color) -> void:
	var profile := [
		Vector2(4.7, 3.),
		Vector2(4.7, 4.2),
		Vector2(3.9, 4.95),
		Vector2(2.18, 4.95),
		Vector2(1.86, 5.62),
		Vector2(1.21, 6.)
	]
	var colors := [PATINA, GOLD, enamel, BRONZE, GLINT]
	for i in 16:
		var u := X.rotated(UP, -TAU * i / 16.)
		var v := X.rotated(UP, -TAU * (i + 1) / 16.)
		for j in colors.size():
			var a: Vector2 = profile[j]
			var b: Vector2 = profile[j + 1]
			var s := p + UP * a.y
			var t := p + UP * b.y
			_quad(s + u * a.x, s + v * a.x, t + v * b.x, t + u * b.x, colors[j])
		var top := p + UP * 6.
		_tri(top, top + u * 1.21, top + v * 1.21, GOLD)
	var slot := p + UP * 6.06
	var across := Vector3(.98, 0, -.47)
	var along := Vector3(.098, 0, .21)
	_quad(
		slot - across - along,
		slot + across - along,
		slot + across + along,
		slot - across + along,
		PATINA
	)
