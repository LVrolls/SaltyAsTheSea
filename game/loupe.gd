extends Node
## A second optical viewpoint over the same physical table. Only objects the
## captain can already see on this sheet can be selected or photographed.
const Frame = preload("res://ui/lens_frame.gd")
const History = preload("res://game/story.gd")
const Woodcuts = preload("res://game/seal_art.gd")
const Folio = preload("res://game/folio.gd")
const PHOTOGRAPH := Vector2i(1920, 1200)
const TIMES := [12., 17.75, 22.]
const NAMES := ["信号旗", "船锚", "礁石", "海怪"]
const MIN_ZOOM := .48
const MAX_ZOOM := 2.35
var items: Array[Dictionary] = []
var index := 0
var yaw := 0.
var pitch := 28.
var zoom := 1.
var light := 0
var quiet := false
var dragging := false
var busy := false
var notice := ""
var last_file := ""
var eye := Camera3D.new()
var _g
var _start_hour := 0.
var _sun_depth := 3600.
var _film := ShaderMaterial.new()
var _offset := Vector3.ZERO
var _previous := Vector2.ZERO
var _anchor := Vector2.ZERO
var _moved := false
var _pan := false
var _span := 1.
var _browse: Tween
var _center := Vector3.ZERO
var _focus := Vector3.ZERO


func setup(game) -> void:
	_g = game
	eye.name = "Loupe"
	eye.near = 3.
	eye.far = 5200.
	add_child(eye)
	_film.shader = preload("res://game/macro.gdshader")
	_film.render_priority = -118
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.material = _film
	glass.mesh = quad
	glass.layers = 1 << 19
	glass.position.z = -8.
	glass.extra_cull_margin = 9999.
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eye.add_child(glass)
	eye.cull_mask |= 1 << 19
	_g.desk.camera.cull_mask &= ~(1 << 19)
	eye.current = false
	glass.hide()


func _collect() -> void:
	var sheet = _g.chart
	var desk = _g.desk
	items.clear()
	if desk.boat.visible:
		var s: float = desk.boat.scale.y
		var stage: int = _g.story.ship
		_add(
			"ship",
			History.HULLS[stage],
			desk.boat.position,
			s * [21., 25., 29.][stage],
			s * [93., 105., 116.][stage],
			desk.boat.rotation_degrees.y + (30. if stage == 2 else -29.),
			27.
		)
	if desk.village.visible:
		_add("village", History.STOPS[0], desk.village.position, 18., 98., 15., 30.)
	if desk.harbor.visible:
		_add("harbor", History.STOPS[3], desk.harbor.position, 27., 97., -26., 27.)
	for pin in sheet.pins:
		if sheet.contains(pin.pos):
			_add("pin", NAMES[pin.kind], desk._on_table(sheet.pixel(pin.pos)), 18., 67., -20., 28.)
	for mark in sheet.marks:
		if sheet.contains(mark.pos):
			var title: String = mark.name
			if title.is_empty() and mark.has("cut"):
				title = Woodcuts.NAMES[mark.cut]
			_add("mark", title, desk._on_table(sheet.pixel(mark.pos)), 0., 198., 0., 67.)
	if items.is_empty():
		_add("paper", "本页手稿", desk._on_table(desk.SHEET * .5), 0., 458., 0., 61.)


func _add(
	kind: String, title: String, at: Vector3, h: float, span: float, angle: float, tilt: float
) -> void:
	items.append(
		{
			"kind": kind,
			"title": title,
			"at": at,
			"height": h,
			"width": span,
			"yaw": angle,
			"pitch": tilt
		}
	)


func open(pixel := Vector2.INF) -> void:
	if _g.modal != "" or _g.travelling or _g.previewing or _g.hidden_ui or _g.desk.inspecting:
		return
	if (
		_g._drag != -1
		or _g._right_down
		or not _g.chart.draft.is_empty()
		or _g.hand.held >= 0
		or _g.pieces._kind >= 0
	):
		return
	_g.modal = "loupe"
	_g.flight.stop()
	_g.hud.clear_hover()
	_g.hud.hits.clear()
	_g.hand.update_cards(false)
	_g.tray.visible = false
	_g.desk._stationery.reading_glass.hide()
	_g.desk.set_ink_resolution(_g.chart, 3)
	_collect()
	index = 0
	if pixel.is_finite():
		if items.size() == 1 and items[0].kind == "paper":
			items.clear()
		_add("paper", "海图局部", _g.desk._on_table(pixel), 0., 165., 0., 82.)
		index = items.size() - 1
	light = 0
	quiet = false
	notice = ""
	_start_hour = _g.desk.watch.hour
	var sun: DirectionalLight3D = _g.desk.scenery.sun
	_sun_depth = sun.directional_shadow_max_distance
	sun.directional_shadow_max_distance = 880.
	eye.get_child(0).show()
	eye.make_current()
	_frame(false)
	_g.sound.play("draw")
	_g.hud.queue_redraw()


func _frame(animated: bool) -> void:
	var item := items[index]
	zoom = 1.
	yaw = item.yaw
	pitch = item.pitch
	_offset = Vector3.ZERO
	_focus = item.at + Vector3.UP * item.height
	if _browse:
		_browse.kill()
	if animated and _center.distance_to(_focus) < 225.:
		_browse = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_browse.tween_method(_position, _center, _focus, .26)
	else:
		_position(_focus)


func _position(value: Vector3) -> void:
	_center = value
	_pose()


func _pose() -> void:
	_span = items[index].width / zoom
	var dist := maxf(225., _span * 2.65)
	eye.fov = rad_to_deg(2. * atan(.5 * _span / dist))
	var axis := Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(pitch)).rotated(
		Vector3.UP, deg_to_rad(yaw)
	)
	var at := _center + _offset
	eye.position = at + dist * axis
	eye.look_at(at)
	_film.set_shader_parameter("focus", dist)
	_film.set_shader_parameter("span", maxf(_span, items[index].width * .88))
	_film.set_shader_parameter("aperture", 1. - smoothstep(45., 78., pitch))
	_g.hud.queue_redraw()


func close() -> void:
	if _browse:
		_browse.kill()
	dragging = false
	quiet = false
	eye.get_child(0).hide()
	_g.desk._stationery.reading_glass.show()
	_g.desk.set_ink_resolution(_g.chart, 2)
	_g.desk.camera.make_current()
	_g.desk.scenery.sun.directional_shadow_max_distance = _sun_depth
	_g.desk.watch.show_hour(_start_hour)
	_g.modal = ""
	_g.hud.hits.clear()
	_g.hud.clear_hover()
	_g._refresh(false)
	_g.sound.play("click")


func input(e: InputEvent) -> void:
	if busy:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_L, KEY_ESCAPE:
				action("back")
			KEY_LEFT:
				action("lens_prev")
			KEY_RIGHT:
				action("lens_next")
			KEY_SPACE:
				action("lens_light")
			KEY_Q:
				action("lens_left")
			KEY_E:
				action("lens_right")
			KEY_H:
				action("lens_hide")
			KEY_R:
				action("lens_reset")
			KEY_ENTER, KEY_KP_ENTER:
				action("lens_photo")
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				action("lens_in")
			KEY_MINUS, KEY_KP_SUBTRACT:
				action("lens_out")
	elif e is InputEventMouseButton:
		_mouse(e)
	elif e is InputEventMouseMotion:
		_point(e.position)


func _mouse(e: InputEventMouseButton) -> void:
	if e.canceled:
		dragging = false
		return
	if not e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and dragging:
			_point(e.position)
			dragging = false
			if not _moved:
				_pick(e.position)
		return
	match e.button_index:
		MOUSE_BUTTON_RIGHT:
			action("back")
		MOUSE_BUTTON_WHEEL_UP:
			action("lens_in")
		MOUSE_BUTTON_WHEEL_DOWN:
			action("lens_out")
		MOUSE_BUTTON_LEFT:
			var key: String = "" if quiet else _g.hud.hit(e.position)
			if key != "":
				if not e.double_click:
					action(key)
				return
			dragging = true
			_moved = false
			_pan = e.shift_pressed
			_anchor = e.position
			_previous = _anchor
			_point(e.position)


func _point(p: Vector2) -> void:
	if not dragging:
		_g.hud.point(p)
		if _g.hud.hover == "":
			Input.set_default_cursor_shape(Input.CURSOR_DRAG)
		return
	if not _moved and p.distance_to(_anchor) < 4.:
		return
	_moved = true
	var delta := p - _previous
	_previous = p
	if _pan:
		var step := Vector3(-delta.x, 0., -delta.y / sin(deg_to_rad(pitch))) * (_span / 1000.)
		var pos := _focus + _offset + step.rotated(Vector3.UP, deg_to_rad(yaw))
		var desk = _g.desk
		_offset.x = clampf(pos.x, desk.ORIGIN.x, desk.ORIGIN.x + desk.SHEET.x) - _focus.x
		_offset.z = clampf(pos.z, desk.ORIGIN.z, desk.ORIGIN.z + desk.DEPTH) - _focus.z
	else:
		yaw = wrapf(yaw - delta.x * .28, -180., 180.)
		pitch = clampf(pitch + delta.y * .21, 18., 85.)
	_pose()


func _pick(p: Vector2) -> void:
	var closest := 85.
	var chosen := -1
	for i in items.size():
		var item := items[i]
		var pos := eye.to_local(item.at + Vector3.UP * item.height)
		if pos.z >= -eye.near:
			continue
		var projected := (
			Vector2(800, 500)
			+ Vector2(pos.x, -pos.y) * 500. / (-pos.z * tan(deg_to_rad(eye.fov) * .5))
		)
		var gap := p.distance_to(projected)
		if gap < closest:
			closest = gap
			chosen = i
	if chosen >= 0 and chosen != index:
		action("lens_pick%d" % chosen)


func action(id: String) -> void:
	if busy or _g.modal != "loupe":
		return
	dragging = false
	match id:
		"back":
			close()
			return
		"lens_photo":
			_photograph()
			return
		"lens_album":
			if not last_file.is_empty() and FileAccess.file_exists(last_file):
				if OS.shell_show_in_file_manager(last_file) != OK:
					OS.shell_open(last_file.get_base_dir())
			return
		"lens_hide":
			quiet = not quiet
			_g.hud.hits.clear()
		"lens_prev", "lens_next":
			index = posmod(index + (-1 if id == "lens_prev" else 1), items.size())
			_frame(true)
		"lens_light", "lens_reset":
			light = (light + 1) % 4 if id == "lens_light" else 0
			_g.desk.watch.show_hour(_start_hour if light == 0 else TIMES[light - 1])
			if id == "lens_reset":
				_frame(false)
		"lens_left", "lens_right":
			yaw = wrapf(yaw + (-22.5 if id == "lens_left" else 22.5), -180., 180.)
		"lens_in", "lens_out":
			zoom = clampf(zoom * (1.19 if id == "lens_in" else 1. / 1.19), MIN_ZOOM, MAX_ZOOM)
		_:
			if not id.begins_with("lens_pick") or not id.substr(9).is_valid_int():
				return
			var chosen := int(id.substr(9))
			if chosen < 0 or chosen >= items.size():
				return
			index = chosen
			_frame(true)
	notice = ""
	_g.hud.clear_hover()
	_g.sound.play("click")
	_pose()


func _photograph() -> void:
	if DisplayServer.get_name() == "headless":
		notice = "需要图形显示环境才能拍照。"
		_g.hud.queue_redraw()
		return
	busy = true
	notice = "正在冲印…"
	if _browse:
		_browse.kill()
	_position(_focus)
	var plate := SubViewport.new()
	plate.size = PHOTOGRAPH
	plate.gui_disable_input = true
	plate.msaa_3d = Viewport.MSAA_2X
	plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(plate)
	var camera := Camera3D.new()
	camera.fov = eye.fov
	camera.near = eye.near
	camera.far = eye.far
	camera.cull_mask = eye.cull_mask
	plate.add_child(camera)
	camera.global_transform = eye.global_transform
	camera.make_current()
	_g.sound.play("press")
	_g.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := plate.get_texture().get_image()
	plate.queue_free()
	var saved := Folio._write_image(image, "观物镜", _g.folio._directory())
	busy = false
	if saved.is_empty():
		notice = "冲印失败，请检查图片目录与磁盘空间。"
	else:
		last_file = saved
		notice = "照片已存入相册"
		_g.sound.play("place")
	_g.hud.queue_redraw()
