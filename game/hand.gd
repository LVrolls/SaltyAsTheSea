extends Node3D
## Five individually lifted playing cards sharing one atlas. The extra margin
## on each quad holds the cut paper edge and its soft shadow on the table.
const SIZE := Vector2(215, 231)
const MARGIN := 23.
const FACE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D artwork : source_color, filter_linear, repeat_disable;
uniform float start;
uniform float lift;

float edge(vec2 p) {
	vec2 q = abs(p) - vec2(95.5, 103.5);
	return min(max(q.x,q.y), 0.) + length(max(q, vec2(0.))) - 12.;
}

void fragment() {
	vec2 size = vec2(215., 231.);
	vec2 p = (UV - .5) * (size + 46.);
	vec2 tex = (p + .5 * size + vec2(start, 0.)) / vec2(1130., 245.);
	vec3 ink = texture(artwork, tex).rgb;
	float contact = edge(p - vec2(3. + lift * 3., 6. + lift * 5.));
	float shadow = .69 * (1. - smoothstep(-6., 6. + lift * 7., contact));
	float body = 1. - smoothstep(-.6,.6, edge(p - vec2(1.3, 3.1)));
	float face = 1. - smoothstep(-.6,.6, edge(p));
	vec3 rim = mix(vec3(.29,.135,.071),vec3(.89,.66,.35),.5+.5*sin(2.4*p.y));
	float warm = .98 - .052 * UV.x + .065 * (1. - UV.y) + .035 * lift;
	float sheen = pow(max(0.,1.-abs(UV.x + .45 * UV.y - .26 - .74 * lift)),9.);
	vec3 paper = ink * warm + vec3(.047,.037,.017) * sheen;
	ALBEDO = mix(mix(vec3(.045,.016,.011),rim,body),paper,face);
	ALPHA = max(max(face, body),shadow);
}
"""
var atlas := SubViewport.new()
var cards: Array[MeshInstance3D] = []
var faces
var _active := -1
var _camera: Camera3D
var _lift := PackedFloat32Array([0, 0, 0, 0, 0])


func setup(camera: Camera3D, artwork: Control) -> void:
	_camera = camera
	faces = artwork
	atlas.size = Vector2i(1130, 245)
	atlas.transparent_bg = true
	atlas.disable_3d = true
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(atlas)
	atlas.add_child(faces)
	var shader := Shader.new()
	shader.code = FACE_SHADER
	for i in 5:
		var card := MeshInstance3D.new()
		var plane := QuadMesh.new()
		plane.size = SIZE + Vector2.ONE * 2. * MARGIN
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("artwork", atlas.get_texture())
		material.set_shader_parameter("start", float(i * 226))
		plane.material = material
		card.mesh = plane
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(card)
		cards.append(card)
	visible = false


func update_cards(enabled: bool) -> void:
	visible = enabled
	if enabled:
		faces.queue_redraw()
		atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_active = -1
		_lift.fill(0.)


func set_hover(key: String) -> void:
	_active = int(key[-1]) if visible and key.begins_with("card") else -1


func card_rect(i: int) -> Rect2:
	var center := Vector2([434, 610, 800, 990, 1166][i], 898 + absi(i - 2))
	# This stationary HUD fallback stays inside every pose. The full visible
	# extent, including the moving and rounded edges, is tested below.
	return Rect2(center - Vector2(34, 78), Vector2(68, 156))


func _center(i: int, t: float) -> Vector2:
	var rest := card_rect(i).get_center()
	var x := rest.x
	# Make room for the wider face without hiding the text of its neighbours.
	# Each lift opens 26 px on either side, all within the wheel and deck.
	for j in _lift.size():
		var gap := 26. * signi(i - j)
		x += _lift[j] * (800. + (i - 2) * 171.5 + gap - rest.x)
	return Vector2(x, lerpf(rest.y, 869., t))


func _angle(i: int, t: float) -> float:
	return deg_to_rad((i - 2) * 1.18 * (1. - t))


func raised_card_at(p: Vector2) -> String:
	if not visible or p.y < 750.:
		return ""
	# Match the inverse transform and 12-pixel radius of the cut stock.
	# During a change of focus the nearer card owns any overlap.
	var closest := -1
	var height := -1.
	for i in cards.size():
		var t := _lift[i]
		if t < height:
			continue
		var local := (p - _center(i, t)).rotated(-_angle(i, t)) / lerpf(.77, 1., t)
		var corner := (local.abs() - SIZE * .5 + Vector2.ONE * 12.).max(Vector2.ZERO)
		if corner.length_squared() <= 144.:
			closest = i
			height = t
	return "card%d" % closest if closest >= 0 else ""


func _process(delta: float) -> void:
	if not visible:
		return
	var focal := 500. / tan(deg_to_rad(_camera.fov) * .5)
	for i in 5:
		var target: float = 1.0 if _active == i else 0.
		_lift[i] = lerpf(_lift[i], target, 1. - exp(-18. * delta))
	for i in 5:
		var t := _lift[i]
		var card := cards[i]
		var d := 340.0 - t * 67.0
		var pos := _center(i, t) - Vector2(800, 500)
		card.position = Vector3(pos.x * d / focal, -pos.y * d / focal, -d)
		card.rotation.z = -_angle(i, t)
		card.scale = Vector3.ONE * lerpf(.77, 1., t) * d / focal
		card.mesh.material.set_shader_parameter("lift", t)
