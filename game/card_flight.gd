extends TextureRect
## A camera dedicated to the two flying cards. No voyage or time progression
## waits for this camera. The paper and both reverses are printed on demand.
const Hud = preload("res://ui/hud.gd")
const Case = preload("res://ui/deck_case.gd")
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D face : source_color, filter_linear, repeat_disable;
uniform sampler2D reverse_side : source_color, filter_linear, repeat_disable;
uniform vec4 box;
uniform float bend;
void vertex(){
	VERTEX.z += bend * (1. - 4. * (UV.x - .5) * (UV.x - .5));
}
void fragment(){
	vec2 paper = vec2(FRONT_FACING ? UV.x : 1. - UV.x, UV.y);
	vec2 uv = box.xy + paper * box.zw;
	vec4 ink = FRONT_FACING ? texture(face,uv) : texture(reverse_side,uv);
	float glint = pow(max(0.,1.-abs(paper.x + .44*paper.y - .14 - abs(bend)*.074)),7.);
	ALBEDO = ink.rgb * (1.025 - .095*UV.y - .009*abs(bend))
		+ vec3(.13,.113,.069)*glint;
	ALPHA = ink.a;
}
"""
const STACK := Vector2(179, 876)
const LANDING := Vector2(390, 467)
var mode := ""
var _g
var _world: SubViewport
var _printed: SubViewport
var _art: Control
var _cards: Array[MeshInstance3D] = []
var _record: Dictionary
var _landing := LANDING
var _shadows: Array[Panel] = []
var _seconds := 0.
var _fast_arrival := false
var _origin := Vector2.ZERO
var _start_scale := .77
var _focal := 0.
var _dealt := false
var _bounds := Rect2()


func setup(game) -> void:
	_g = game
	size = Vector2(1600, 1000)
	expand_mode = EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


func _build() -> void:
	_world = SubViewport.new()
	_world.transparent_bg = true
	_world.own_world_3d = true
	_world.gui_disable_input = true
	_world.size = Vector2i(size)
	_world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_world)
	texture = _world.get_texture()
	var eye := Camera3D.new()
	eye.fov = 46.
	_focal = 500. / tan(deg_to_rad(eye.fov) * .5)
	_world.add_child(eye)
	_printed = _press(false)
	var back := _press(true)
	var shader := Shader.new()
	shader.code = SHADER
	for i in 2:
		var plane := QuadMesh.new()
		plane.size = Vector2(356, 458) if i == 0 else Vector2(215, 231)
		plane.subdivide_width = 18
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("face", _printed.get_texture())
		material.set_shader_parameter("reverse_side", back.get_texture())
		var at := 0. if i == 0 else 362.
		material.set_shader_parameter(
			"box", Vector4(at / 580., 0., plane.size.x / 580., plane.size.y / 460.)
		)
		plane.material = material
		var card := MeshInstance3D.new()
		card.mesh = plane
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.sorting_offset = float(i * 160)
		_world.add_child(card)
		_cards.append(card)
		var shadow := Panel.new()
		var ink := StyleBoxFlat.new()
		ink.bg_color = Color("1b0d06a8")
		ink.shadow_color = Color("190b0480")
		ink.shadow_size = 16
		ink.set_corner_radius_all(14)
		shadow.add_theme_stylebox_override("panel", ink)
		shadow.show_behind_parent = true
		shadow.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(shadow)
		_shadows.append(shadow)


func _press(back: bool) -> SubViewport:
	var press := SubViewport.new()
	press.size = Vector2i(1160, 920)
	press.transparent_bg = true
	press.gui_disable_input = true
	press.disable_3d = true
	press.render_target_update_mode = SubViewport.UPDATE_ONCE
	_world.add_child(press)
	var h := Hud.new()
	h.as_hand = true
	h.v = _g.v
	h.scale = Vector2(2, 2)
	press.add_child(h)
	h.draw.connect(_print_cards.bind(h, back))
	if not back:
		_art = h
	return press


func _print_cards(h, back: bool) -> void:
	if back:
		Case.Back.draw(h, Rect2(0, 0, 356, 458), false)
		Case.Back.draw(h, Rect2(362, 0, 215, 231), true)
		return
	if _record.has("event"):
		Case.Reveal.draw(h, _record)
	if _record.card:
		h.draw_set_transform(Vector2(362, 0))
		Case.Face._print(h, _record.card, Case.RED, false, true)
		h.draw_set_transform(Vector2.ZERO)
	else:
		Case.Back.draw(h, Rect2(362, 0, 215, 231), true)


func _show(kind: String, data: Dictionary) -> void:
	stop()
	if DisplayServer.get_name() == "headless":
		return
	_record = data
	if not _world:
		_build()
	_art.queue_redraw()
	_printed.render_target_update_mode = SubViewport.UPDATE_ONCE
	mode = kind
	_seconds = 0.
	_dealt = false
	visible = true
	_cards[0].visible = mode != "discard"
	_cards[1].visible = true
	if mode == "arrive":
		_g.hand.cards[2].visible = false
	set_process(true)
	_process(0.)


func turn_over(data: Dictionary) -> void:
	_show("case", data)


func arrive(data: Dictionary, fast := false) -> void:
	_fast_arrival = fast
	# Give the player's own pieces priority. Only use marks on the sheet.
	_landing = LANDING
	for mark in [_g.chart.marker, _g.chart.last_target]:
		if mark.is_finite() and _g.chart.contains(mark):
			var pixel: Vector2 = _g.desk.screen_for(_g.chart.pixel(mark))
			if absf(pixel.x - LANDING.x) < 253.:
				_landing.x = 1600. - LANDING.x
				break
	_show("arrive", data)


func discard(data: Dictionary) -> void:
	var card: MeshInstance3D = _g.hand.cards[2]
	if card.position.z >= 0.:
		return
	_origin = (
		Vector2(800, 500)
		+ Vector2(card.position.x, -card.position.y) * _g.hand._focal() / -card.position.z
	)
	_start_scale = card.scale.x * _g.hand._focal() / -card.position.z
	_show("discard", {"card": data.duplicate()})


func intercept(event: InputEvent) -> bool:
	if mode == "" or mode == "case":
		return false
	if event is InputEventMouseButton and event.pressed:
		var cover: bool = (
			mode == "arrive"
			and event.button_index == MOUSE_BUTTON_LEFT
			and _bounds.has_point(event.position)
			and _g.hud.hit(event.position) == ""
		)
		stop()
		return cover
	if event is InputEventKey and event.pressed and not event.echo:
		var dismiss: bool = mode == "arrive" and event.keycode == KEY_ESCAPE
		stop()
		return dismiss
	return false


func stop() -> void:
	if mode == "":
		return
	mode = ""
	visible = false
	_g.hand.cards[2].visible = true
	_g.hud.queue_redraw()
	set_process(false)


func _process(delta: float) -> void:
	_seconds += delta * (2.5 if mode == "arrive" and _fast_arrival else 1.)
	match mode:
		"case":
			if _seconds >= .69:
				stop()
				return
			_flip(0, Case.SEA.get_center(), 1., smoothstep(.06, .61, _seconds))
			_flip(1, Case.CHANCE.get_center(), 1.5, smoothstep(.16, .69, _seconds))
		"discard":
			if _seconds >= .59:
				stop()
				return
			var t := smoothstep(0., .59, _seconds)
			var arc := sin(t * PI)
			var p := _origin.lerp(STACK, t) - Vector2(0., arc * 196.)
			_pose(1, p, lerpf(_start_scale, .48, t) + .27 * arc, t * PI, -.23 * arc, arc)
		"arrive":
			if _seconds >= 2.52:
				stop()
				return
			_arrival()
	for i in 2:
		_shadows[i].visible = _cards[i].visible
	_world.render_target_update_mode = SubViewport.UPDATE_ONCE


func _arrival() -> void:
	var up := smoothstep(.0, .61, _seconds)
	var down := smoothstep(2.08, 2.52, _seconds)
	var t := up - down
	var arc := sin(PI * t)
	var p := STACK.lerp(_landing, t) - Vector2(0., 98. * arc)
	var zoom := .38 + .66 * t + .17 * arc
	_pose(0, p, zoom, PI * (1. - t), -.14 * arc + .018 * t, arc)
	var extent := zoom * Vector2(356, 458)
	_bounds = Rect2(p - extent * .5, extent)
	var deal := smoothstep(.48, 1.29, _seconds)
	if deal > 0. and not _dealt:
		_dealt = true
		_g.sound.play("draw")
	_cards[1].visible = deal > 0. and deal < 1.
	if deal >= 1.:
		_g.hand.cards[2].visible = true
	elif deal > 0.:
		var rise := sin(PI * deal)
		var hand: Vector2 = _g.hand.card_rect(2).get_center()
		var target := STACK.lerp(hand, deal) - Vector2(0., 118. * rise)
		_pose(1, target, .37 + .4 * deal + .45 * rise, PI * (1. - deal), .17 * rise, rise)


func _flip(i: int, p: Vector2, zoom: float, t: float) -> void:
	var arc := sin(PI * t)
	_pose(i, p - Vector2(0, 8. * arc), zoom * (1. - .09 * arc), PI * (1. - t), -.035 * arc, arc)


func _pose(i: int, p: Vector2, zoom: float, yaw: float, roll: float, arc: float) -> void:
	var ray := Vector3(p.x - 800., 500. - p.y, -_focal) / _focal
	var axial := Basis(Vector3.RIGHT, Vector3.UP, -ray)
	var spin := Basis.from_euler(Vector3(-.13 * arc, yaw, roll))
	var depth := (520. if i == 0 else 365.) - 40. * arc
	_cards[i].transform = Transform3D(axial * spin * (depth * zoom / _focal), ray * depth)
	_cards[i].mesh.material.set_shader_parameter("bend", arc * 12.)
	var shadow := _shadows[i]
	var extent: Vector2 = _cards[i].mesh.size * zoom
	extent.x *= .12 + .88 * absf(cos(yaw))
	shadow.size = extent
	shadow.pivot_offset = extent * .5
	shadow.rotation = -roll
	shadow.position = p - shadow.pivot_offset + Vector2(8., 11.) * (1. + arc)
	shadow.modulate.a = .7 - .36 * arc
