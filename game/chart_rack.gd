extends Node
## The chart rolls on the desk. A pickup never touches voyage or story data.
const Folio = preload("res://game/folio.gd")
const Atlas = preload("res://game/atlas.gd")
const Portrait = preload("res://ui/chart_rack.gd")
const TABLE := Rect2(201, 135, 1198, 676)
const DRAG_DISTANCE := 8.
const FLIGHT := .32
var dragging := false
var _game
var _held := -1
var _press := Vector2.ZERO
var _pointer := Vector2.ZERO
var _moved := false
var _shelf := Rect2()
var _mesh: ArrayMesh
var _portraits: Dictionary[int, Portrait] = {}
var _rests: Dictionary[int, Vector4] = {}
var _shadow := GradientTexture2D.new()
var _overlay: Node2D
var _over := -1
var _lift := 0.
var _grip := 0.
var _launch := -1
var _age := 0.
var _from := Vector4.ZERO


func setup(g) -> void:
	_game = g
	set_process(false)
	_shadow.fill = GradientTexture2D.FILL_RADIAL
	_shadow.fill_from = Vector2(.5, .5)
	_shadow.fill_to = Vector2(1., .5)
	_shadow.width = 160
	_shadow.height = 80
	_shadow.gradient = Gradient.new()
	_shadow.gradient.offsets = PackedFloat32Array([0., .58, 1.])
	_shadow.gradient.colors = PackedColorArray(
		[Color("140a06cc"), Color("140a0688"), Color("140a0600")]
	)
	_overlay = Node2D.new()
	_overlay.z_index = 10
	_overlay.draw.connect(_draw_flight)
	g.hud.add_child(_overlay)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		cancel()


func cancel() -> void:
	_from = Vector4.ZERO
	if dragging:
		dragging = false
		_held = -1
		_over = -1
		_grip = 0.
		_game.hud.clear_hover()
		_game.hud.queue_redraw()
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if _launch >= 0:
		_launch = -1
		_overlay.queue_redraw()
	set_process(false)


func _track(p: Vector2) -> void:
	_pointer = p
	_moved = _moved or p.distance_to(_press) >= DRAG_DISTANCE
	Input.set_default_cursor_shape(
		Input.CURSOR_DRAG if not _moved or _on_desk() else Input.CURSOR_FORBIDDEN
	)
	_game.hud.queue_redraw()


func _on_desk() -> bool:
	return TABLE.has_point(_pointer) and not _shelf.has_point(_pointer)


func input(g, e: InputEvent) -> int:
	if not dragging:
		if not (
			e is InputEventMouseButton
			and e.button_index == MOUSE_BUTTON_LEFT
			and e.pressed
			and not e.canceled
			and not e.double_click
		):
			return -1
		var key: String = g.hud.hit(e.position)
		if not key.match("scroll?") or key[-1] not in "012345678":
			return -1
		var id := int(key[-1])
		if id not in g.story.rolls or not _rests.has(id):
			return -1
		_held = id
		dragging = true
		_press = e.position
		_moved = false
		_grip = 0.
		_track(_press)
		set_process(true)
		g.sound.play("draw")
	elif e is InputEventMouseMotion:
		_track(e.position)
	elif e is InputEventMouseButton:
		if e.canceled or (e.pressed and e.button_index == MOUSE_BUTTON_RIGHT):
			cancel()
		elif e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_track(e.position)
			var open := not _moved or _on_desk()
			var chosen := _held
			var origin := _carried()
			cancel()
			if open and chosen in g.story.rolls:
				_from = origin
				return chosen
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		cancel()
	return -2


func _portrait(id: int) -> Portrait:
	if not _portraits.has(id):
		if not _mesh:
			_mesh = Portrait.Turning.new().make()
		var roll := Portrait.new()
		add_child(roll)
		roll.build(_mesh, Atlas.title(Folio.sheet(id)), id)
		_portraits[id] = roll
	return _portraits[id]


# Position, scale and angle of the roll at rest. The input rectangles do not
# follow the lift, so the pointer can stay still while the roll moves.
func _rest(r: Rect2, count: int, i: int) -> Vector4:
	var p := r.get_center()
	var w := r.size.x
	var area := r.size.y - 39.
	p.y = r.position.y + .49 * area
	if count == 1:
		return Vector4(p.x, p.y, w / 203., -.40)
	if count == 2:
		return Vector4(p.x, p.y + (i - .5) * area * .47, w / 240., -.07 + .11 * i)
	var inset := maxf(18., .5 * w / count)
	p.x = r.position.x + lerpf(inset, w - inset, float(i) / (count - 1))
	p.y += (i % 2 - .5) * 5.
	var lean := (i - (count - 1) * .5) * .014
	return Vector4(p.x, p.y, area / 213., PI * .5 + lean)


func draw(h, rect: Rect2) -> void:
	_shelf = rect
	var rolls: Array[int] = _game.story.rolls
	if rolls.is_empty():
		return
	var count := rolls.size()
	var hover := -1
	for i in count:
		var id := rolls[i]
		var key := "scroll%d" % id
		var slot := rect
		if count == 2:
			var split := (rect.size.y - 39.) * .49
			slot.position.y += i * split
			slot.size.y = split if i == 0 else rect.size.y - split
		elif count > 2:
			slot.size.x /= count
			slot.position.x += slot.size.x * i
		h.hits[key] = slot
		_rests[id] = _rest(rect, count, i)
		if h.hover == key and not dragging:
			hover = id
	if hover != _over:
		_over = hover
		_lift = 0.
		set_process(hover >= 0 or dragging)
	var width := minf(1., 5.8 / count)
	for id in rolls:
		if id != _held and id != _over:
			_show(h, id, _rests[id], 0., 0., 1., width)
	if _over >= 0:
		var pose := _rests[_over]
		var lift := smoothstep(0., 1., _lift)
		pose.y -= 7. * lift
		pose.z *= 1. + lift * (.21 if count > 2 else .065)
		pose.w += .095 * lift
		if count > 2:
			pose.x = lerpf(pose.x, clampf(pose.x, rect.position.x + 31., rect.end.x - 31.), lift)
		_show(h, _over, pose, lift * .6, 0., 1., lerpf(width, 1., lift))
	_band(h, rect)
	if dragging:
		_show(h, _held, _carried(), 1., -.17 * sin(PI * _grip))


func on_board(h, id: int, box: Rect2, over: bool) -> void:
	if id not in _game.story.rolls:
		return
	var p := box.get_center() + Vector2(0., -11. if over else -7.)
	var pose := Vector4(p.x, p.y, minf(box.size.x / 236., 1.14), .028 * sin(id * 72.))
	_show(h, id, pose, .47 if over else 0., 0., 1., .71)


func _band(h, r: Rect2) -> void:
	var badge := Rect2(r.position.x + 11., r.end.y - 38., r.size.x - 22., 36.)
	var text := "大海图   M"
	if _over >= 0:
		text = Atlas.title(Folio.sheet(_over)) + "  ·  展开"
	if dragging:
		text = "松开展开" if _moved and _on_desk() else "拖到桌面"
	h._box(
		Rect2(badge.position + Vector2(2., 5.), badge.size), Color("100b09b0"), Color.TRANSPARENT, 7
	)
	h._box(badge, Color("693313"), Color("341709"), 7, 2)
	h._box(badge.grow(-2.), Color("cd9149"), Color("fde2a3"), 5)
	h._box(badge.grow(-4.), Color("852e1b" if _over >= 0 else "154546"), Color("523414"), 4)
	for x in [badge.position.x + 12., badge.end.x - 12.]:
		var p := Vector2(x, badge.get_center().y)
		h.draw_circle(p, 4., Color("774522"), true, -1., true)
		h.draw_circle(p - Vector2(.45, .8), 3., Color("f2c66f"), true, -1., true)
		h.draw_line(p - Vector2(1., -1.), p + Vector2(1., -1.), Color("885124"), 1., true)
	h._center(badge.grow_individual(-14., 0., -14., 0.), text, 19, Color("fff1ca"), true)


func _show(h, id: int, pose: Vector4, lift: float, spin := 0., opacity := 1., width := 1.) -> void:
	var roll := _portrait(id)
	roll.pose(pose.w > 1., pose.w, lift, spin)
	var p := Vector2(pose.x, pose.y)
	var size := Vector2(1., width) * pose.z
	var bounds := Rect2(-Portrait.ROLL * .5, Portrait.ROLL)
	var shade := Vector2(240. + lift * 33., 85. + lift * 42.)
	var offset := Vector2(4., 9.) * (1. + lift * 1.7) * pose.z
	h.draw_set_transform(p + offset, pose.w, size)
	h.draw_texture_rect(_shadow, Rect2(-shade * .5, shade), false, Color(1., 1., 1., opacity))
	h.draw_texture_rect(
		roll.get_texture(), bounds, false, Color(.074, .03, .01, opacity * (.45 - .32 * lift))
	)
	h.draw_set_transform(p, pose.w, size)
	h.draw_texture_rect(roll.get_texture(), bounds, false, Color(1., 1., 1., opacity))
	h.draw_set_transform(Vector2.ZERO)


func _carried() -> Vector4:
	var pose := _rests[_held]
	var t := smoothstep(0., 1., _grip)
	var p := Vector2(pose.x, pose.y) + _pointer - _press
	p = p.lerp(_pointer - Vector2(0., 37.), t * .86)
	# Keep the lifted roll clear of each screen edge without making the pickup jump.
	var inset := Vector2(168., 98.) * t
	p = p.clamp(inset, Vector2(1600., 1000.) - inset)
	return Vector4(p.x, p.y, lerpf(pose.z, 1.45, t), lerpf(pose.w, -.18, t))


# The reader takes over the curl when the spindle reaches the centre of the desk.
func animate(id := -1) -> void:
	if id == -1:
		id = 4
	if id not in _game.story.rolls:
		return
	_launch = id
	_age = 0.
	if _from == Vector4.ZERO:
		_from = _rests.get(id, Vector4(210., 500., .86, -.4))
	_overlay.queue_redraw()
	set_process(true)


func _draw_flight() -> void:
	if _launch < 0:
		return
	var t := _age / FLIGHT
	var u := smoothstep(0., .93, t)
	var pose := _from.lerp(Vector4(800., 488., 3.27, PI * .5), u)
	pose.y -= 76. * sin(PI * u)
	var turn := smoothstep(.14, .98, t)
	_show(_overlay, _launch, pose, 1., -PI * turn, 1. - smoothstep(.79, 1., t), 1. - .48 * u)


func _process(delta: float) -> void:
	if _launch >= 0:
		_age += delta
		if _age >= FLIGHT:
			_launch = -1
			_from = Vector4.ZERO
			set_process(false)
		_overlay.queue_redraw()
	elif dragging:
		_grip = minf(1., _grip + delta / .16)
		_game.hud.queue_redraw()
		set_process(_grip < 1.)
	else:
		_lift = minf(1., _lift + delta / .14)
		_game.hud.queue_redraw()
		set_process(_lift < 1.)
