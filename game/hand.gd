extends Node3D
## Five individually lifted playing cards sharing one atlas. The extra margin
## on each quad holds the cut paper edge and its soft shadow on the table.
signal guide_changed

const SIZE := Vector2(215, 231)
const MARGIN := 48.
const CLICK_SECONDS := .34
const DRAG_DISTANCE := 9.
const FACE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D artwork : source_color, filter_linear, repeat_disable;
uniform float start;
uniform float lift;
uniform float grip;

float edge(vec2 p) {
	vec2 q = abs(p) - vec2(95.5, 103.5);
	return min(max(q.x,q.y), 0.) + length(max(q, vec2(0.))) - 12.;
}

void fragment() {
	vec2 size = vec2(215., 231.);
	vec2 p = (UV - .5) * (size + 96.);
	vec2 tex = (p + .5 * size + vec2(start, 0.)) / vec2(1130., 245.);
	vec3 ink = texture(artwork, tex).rgb;
	float contact = edge(p - vec2(3. + lift * 3. + grip * 9., 6. + lift * 5. + grip * 11.));
	float shadow = (.69 - grip * .22) * (1. - smoothstep(-6. - grip * 12., 6. + lift * 7. + grip * 12., contact));
	float body = 1. - smoothstep(-.6,.6, edge(p - vec2(1.3 - grip, 3.1 + grip * 1.1)));
	float face = 1. - smoothstep(-.6,.6, edge(p));
	vec3 rim = mix(vec3(.29,.135,.071),vec3(.89,.66,.35),.5+.5*sin(2.4*p.y));
	float warm = .98 - .052 * UV.x + .065 * (1. - UV.y) + .035 * lift;
	float sheen = pow(max(0.,1.-abs(UV.x + .45 * UV.y - .26 - .74 * lift - grip * .37)),9.);
	vec3 paper = ink * warm + vec3(.047,.037,.017) * sheen;
	ALBEDO = mix(mix(vec3(.045,.016,.011),rim,body),paper,face);
	ALPHA = max(max(face, body),shadow);
}
"""
var atlas := SubViewport.new()
var cards: Array[MeshInstance3D] = []
var faces
var held := -1
var over_chart := false
var _start := Vector2.ZERO
var _dragged := false
var _seconds := 0.
var _aim := Vector2.ZERO
var _side := 1.
var _active := -1
var _camera: Camera3D
var _lift := PackedFloat32Array([0, 0, 0, 0, 0])
# Each card settles independently so a second pickup never teleports the first.
var _grip := PackedFloat32Array([0, 0, 0, 0, 0])
var _reach := PackedFloat32Array([0, 0, 0, 0, 0])
var _tap := PackedFloat32Array([0, 0, 0, 0, 0])
var _at := PackedVector2Array()


func setup(camera: Camera3D, artwork: Control) -> void:
	_camera = camera
	faces = artwork
	atlas.size = Vector2i(1130, 245) * 2
	artwork.scale = Vector2.ONE * 2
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
		_at.append(card_rect(i).get_center())
	visible = false


func update_cards(enabled: bool) -> void:
	visible = enabled
	if enabled:
		faces.queue_redraw()
		atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		release()
		_active = -1
		_lift.fill(0.)
		_grip.fill(0.)
		_reach.fill(0.)
		_tap.fill(0.)


func set_hover(key: String) -> void:
	_active = int(key[-1]) if visible and key.begins_with("card") else -1


func card_rect(i: int) -> Rect2:
	var center := Vector2([434, 610, 800, 990, 1166][i], 898 + absi(i - 2))
	# Stable slot for the shortcut and the paper guide. Pick the rounded
	# face itself first whenever it moves beyond this area.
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


func pickup(index: int, p: Vector2) -> void:
	held = index
	_active = index
	_dragged = false
	_start = p
	_seconds = 0.
	_tap[index] = 0.
	track(p, false)
	if _grip[index] == 0.:
		_at[index] = _aim
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)


func track(p: Vector2, valid: bool, ship := Vector2.INF) -> void:
	# A drag back to its origin is a cancellation even if the last event
	# arrives in exactly the same place and frame as the initial press.
	_dragged = _dragged or _start.distance_to(p) >= DRAG_DISTANCE
	# Read close to the lens. Once over the paper, hold to one side of
	# the pointer so the pawn and the place to release stay visible.
	var was_over := over_chart
	over_chart = valid and _dragged
	if not over_chart:
		_aim = (p - Vector2(0, 57)).clamp(Vector2(327, 330), Vector2(1273, 570))
		return
	# Hysteresis at the centre keeps small hand movements from flipping sides.
	if not was_over or absf(p.x - 800.) > 65.:
		_side = 1. if p.x >= 800. else -1.
	_aim = _beside(p, _side)
	if absf(_aim.x - ship.x) < 171. and absf(_aim.y - ship.y) < 190.:
		_aim = _beside(p, -_side)


func _beside(p: Vector2, side: float) -> Vector2:
	var x := clampf(p.x + side * 192., 288., 1312.)
	# Near either rail there is more room above or below the grab point.
	var inset := 1. - smoothstep(0., 142., absf(x - p.x))
	var y := p.y - 32. + inset * (-133. if p.y >= 455. else 197.)
	return Vector2(x, clampf(y, 298., 607.))


func wants_play() -> bool:
	return over_chart if _dragged else _seconds < CLICK_SECONDS


func release() -> void:
	if held < 0:
		return
	held = -1
	over_chart = false
	_active = -1
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func played(index: int) -> void:
	if visible:
		_tap[index] = 1.


func raised_card_at(p: Vector2) -> String:
	if not visible or held >= 0:
		return ""
	# Pick the nearest actual face, including the tilted cards on their
	# return flight. The transparent stock margin never steals a click.
	var ray := Vector3(p.x - 800., 500. - p.y, -_focal())
	var nearest := INF
	var result := ""
	for i in cards.size():
		var pose := cards[i].transform
		var normal := pose.basis.z
		var distance := pose.origin.dot(normal) / ray.dot(normal)
		if distance <= 0. or distance >= nearest:
			continue
		var point := pose.affine_inverse() * (ray * distance)
		var local := Vector2(point.x, point.y)
		var corner := (local.abs() - SIZE * .5 + Vector2.ONE * 12.).max(Vector2.ZERO)
		if corner.length_squared() <= 144.:
			result = "card%d" % i
			nearest = distance
	return result


func _focal() -> float:
	return 500. / tan(deg_to_rad(_camera.fov) * .5)


func _process(delta: float) -> void:
	if not visible:
		return
	var previous := _guide_state()
	if held >= 0:
		_seconds += delta
		_at[held] = _at[held].lerp(_aim, 1. - exp(-34. * delta))
	for i in cards.size():
		var target := 1. if _active == i else 0.
		_lift[i] = lerpf(_lift[i], target, 1. - exp(-18. * delta))
		_grip[i] = move_toward(_grip[i], 1. if held == i else 0., delta / .225)
		var reach := 1. if held == i and over_chart else 0.
		_reach[i] = lerpf(_reach[i], reach, 1. - exp(-19. * delta))
		_tap[i] = maxf(0., _tap[i] - delta / .32)
	anchor_to_lens()
	if previous != _guide_state():
		guide_changed.emit()


# Hide the printing on the rail as a card flies across it. Only reveal the
# paper guide after the lifted card clears its slot.
func _guide_state() -> int:
	if held >= 0 and _grip[held] >= .86:
		return 2 if wants_play() else 1
	for i in cards.size():
		if _grip[i] > 0. or _tap[i] > 0.:
			return 0
	return -1


func show_groups() -> bool:
	return _guide_state() == -1


func anchor_to_lens() -> void:
	if not visible:
		return
	var focal := _focal()
	for i in cards.size():
		var t := _lift[i]
		var card := cards[i]
		var grip := smoothstep(0., 1., _grip[i])
		var tap := sin(PI * _tap[i])
		var reach := _reach[i] * grip
		var sway := clampf((_aim.x - _at[i].x) / 350., -1., 1.) if i == held else 0.
		var d := lerpf(340. - t * 67., 185., grip) + 45. * reach - tap * 30.
		var pos := _center(i, t).lerp(_at[i], grip) - Vector2(800, 500)
		pos.y -= 55. * tap * (1. - grip)
		var roll := lerpf(-_angle(i, t), .043 - .095 * sway, grip) - .06 * tap
		card.position = Vector3(pos.x * d / focal, -pos.y * d / focal, -d)
		card.rotation = Vector3(
			-.13 * grip - .21 * tap - .09 * reach, grip * (.085 + sway * .24), roll
		)
		var size := lerpf(lerpf(.77, 1., t), 1.39, grip) - .36 * reach + tap * (.12 - .28 * grip)
		card.scale = Vector3.ONE * size * d / focal
		card.mesh.material.set_shader_parameter("lift", t)
		card.mesh.material.set_shader_parameter("grip", grip)


func draw_guide(h) -> void:
	if _grip[held] < .86:
		return
	# Keep the instructions in the empty slot so the moving face stays clear.
	var can: bool = h.v.can_play(held)
	var ready := over_chart and can
	var center := card_rect(held).get_center()
	var slot := Rect2(center - Vector2(77, 86), Vector2(154, 172))
	var ink := Color("184841") if can else Color("682d1f")
	h._box(slot, Color("20110bb0"), h.GOLD, 11, 2)
	h._box(slot.grow(-6), Color("123739") if ready else Color("39271f"), h.EDGE, 7)
	h._type(center.x - 70, center.y - 43, h.v.cards[held].title, 21, h.WHITE, 140, 1, true)
	h._line(center.x - 53, center.y - 30, 106, h.EDGE)
	h._diamond(center + Vector2(0, -30), 5, h.GOLD)
	var sign := Rect2(center - Vector2(69, 18), Vector2(138, 43))
	h._box(sign, Color("bcf2cf") if ready else Color("ffe2a8"), h.GOLD, 4, 2)
	var label := "松手打出" if ready else ("拖到海图" if can else "仅供查看")
	h._center(sign, label, 23, ink, true)
	var detail := "右键收回" if can and wants_play() else "松手收回"
	h._type(center.x - 70, center.y + 58, detail, 19, h.WHITE, 140, 1)
	var action := "松手打出  ·  拖回手牌取消" if ready else "拖进海图松手出牌"
	if not can:
		action = h.g.Flow.card_reason(h.v, held)
	h._type(441, 783, action + "     ◆     Esc 收回", 20, Color("ffe9ba"), 718, 1, true)
	if not can:
		return
	# The four brass corners follow the very same projection used for drops.
	var area: Rect2 = h.g.chart.AREA
	var corners := PackedVector2Array()
	for pt in [
		area.position,
		Vector2(area.end.x, area.position.y),
		area.end,
		Vector2(area.position.x, area.end.y)
	]:
		corners.append(h.g.desk.screen_for(pt))
	for i in 4:
		var p := corners[i]
		if p.distance_to(_aim) < 225.:
			continue
		var a := p.direction_to(corners[(i + 1) % 4])
		var b := p.direction_to(corners[(i + 3) % 4])
		var corner := PackedVector2Array([p + a * 52, p, p + b * 52])
		h.draw_polyline(corner, Color("482610"), 9., true)
		h.draw_polyline(corner, Color("37cb97") if ready else h.GOLD, 5., true)
		h._diamond(p, 10, Color("633a22"))
		h._diamond(p, 7, Color("ffe9a0"))
