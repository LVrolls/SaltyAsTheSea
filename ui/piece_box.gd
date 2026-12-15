extends Node
## A removable wooden rack for the four reusable chart pieces. Its portraits come
## from the same casts as the pieces on the table. No world state enters the rack.
const Pins = preload("res://game/pins.gd")
const WOOD = preload("res://art/walnut.png")
const BRASS := Color("d8a65c")
const RIM := Color("653218")
const VELVET := Color("133839")
const TILE := 128.
const BOX := Rect2(1427, 501, 185, 248)
var _portrait: SubViewport
var _over_paper := false
var _kind := -1
var _at := Vector2.ZERO
var _start := Vector2.ZERO
var g


func setup(table) -> void:
	g = table


func _prepare() -> void:
	if _portrait:
		return
	_portrait = SubViewport.new()
	_portrait.transparent_bg = true
	_portrait.size = Vector2i(TILE * 4, TILE)
	_portrait.own_world_3d = true
	_portrait.msaa_3d = Viewport.MSAA_4X
	add_child(_portrait)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -32, 0)
	light.light_energy = 1.08
	_portrait.add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff4d4")
	env.ambient_light_energy = .68
	var camera := Camera3D.new()
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 62.
	camera.position = Vector3(0, 92, 132)
	_portrait.add_child(camera)
	camera.look_at(Vector3(0, 16, 0))
	var sample := Pins.new()
	_portrait.add_child(sample)
	var entries := []
	for i in 4:
		entries.append({"at": Vector3((i - 1.5) * 62., 0, 0), "kind": i})
	sample.sync(entries)
	_portrait.render_target_update_mode = SubViewport.UPDATE_ONCE


func _icon(h, kind: int, center: Vector2, r: float) -> void:
	_prepare()
	h.draw_texture_rect_region(
		_portrait.get_texture(),
		Rect2(center - Vector2.ONE * r, Vector2.ONE * 2 * r),
		Rect2(kind * TILE, 0, TILE, TILE)
	)


func button(h, i: int, r: Rect2, compact := true) -> void:
	var id := "tool%d" % (i + 8)
	var active: bool = g.tool == i + 8 or _kind == i
	var over: bool = h.hover == id
	h.hits[id] = r
	h._box(r, Color("593920"), BRASS if active else RIM, 7, 2)
	h._box(r.grow(-3), Color("306464") if active or over else VELVET, Color("b58544"), 5)
	if _kind != i:
		var center := r.get_center() + (Vector2(-13., -1.) if compact else Vector2(0, -11))
		if over:
			center.y -= 4.
		_icon(h, i, center, 24. if compact else 31.)
	var title := (
		Rect2(r.position + Vector2(r.size.x - 34., 0), Vector2(33, r.size.y))
		if compact
		else Rect2(r.position.x, r.end.y - 25, r.size.x, 22)
	)
	h._center(title, h.TOOLS[i + 8], 15 if compact else 16, Color("ffebbd"), true)


func shelf(h) -> void:
	var box := BOX
	h._box(Rect2(box.position + Vector2(-5, 9), box.size), Color("140c0990"), Color.TRANSPARENT, 15)
	h._box(box, Color("402211"), BRASS, 13, 3)
	h.draw_texture_rect_region(WOOD, box.grow(-6), Rect2(166, 77, 173, 236))
	h._box(box.grow(-7), Color("401b1460"), Color("f0c48b"), 8)
	var label := Rect2(1440, 516, 148, 34)
	h._box(label, Color("f8d993"), RIM, 5, 2)
	var text: String = "拖到海图"
	if _kind >= 0:
		text = "松手落子" if _over_paper else "移到图内"
	elif g._drag >= 0:
		text = "拖回收起"
	elif g.chart.pins.size() >= 180:
		text = "棋盒已空"
	elif g.tool >= 8:
		text = "点图放" + h.TOOLS[g.tool]
	h._center(label, text, 18, Color("361e16"), true)
	for i in 4:
		button(h, i, Rect2(1439 + 78 * (i % 2), 555 + 90 * (i / 2), 75, 88), false)


func draw_pickup(h) -> void:
	if _kind >= 0 and not _over_paper:
		_icon(h, _kind, _at - Vector2(0, 19), 42.)


func is_return_target(p: Vector2) -> bool:
	if not g.desk.focused:
		return g.v.phase in ["port", "sailing"] and BOX.has_point(p)
	return g.hud.hit(p) in ["tool8", "tool9", "tool10", "tool11"]


func _valid(p: Vector2) -> bool:
	return g.on_sheet(p) and g.hud.hit(p) == "" and g.chart.pins.size() < 180


func _release() -> void:
	_kind = -1
	_over_paper = false
	g.hud.clear_hover()
	g.hud.queue_redraw()


func cancel() -> void:
	if _kind >= 0:
		if _over_paper:
			g.desk.arrange(g.chart)
		_release()


func input(event: InputEvent) -> bool:
	if _kind < 0:
		if not (
			event is InputEventMouseButton
			and event.button_index == MOUSE_BUTTON_LEFT
			and event.pressed
		):
			return false
		if (
			g.modal != ""
			or g.story.inland()
			or g.hidden_ui
			or g.desk.inspecting
			or g._drag != -1
			or g._right_down
			or not g.chart.draft.is_empty()
		):
			return false
		var key: String = g.hud.hit(event.position)
		if key not in ["tool8", "tool9", "tool10", "tool11"]:
			return false
		_kind = int(key.substr(4)) - 8
		_start = event.position
		_at = _start
		g.hud.queue_redraw()
		g.sound.play("click")
		return true
	if event is InputEventMouseMotion:
		_at = event.position
		if _valid(_at):
			_over_paper = true
			var point: Vector2 = g.chart.point(g.desk.paper_at(_at))
			g.desk.arrange(g.chart, g.chart.pins.size(), point, _kind)
		elif _over_paper:
			_over_paper = false
			g.desk.arrange(g.chart)
		g.hud.queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel()
		elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			var i := _kind
			var p: Vector2 = event.position
			if _start.distance_to(p) < 7.:
				cancel()
				if not g.desk.focused and g.tool == 8 + i:
					g.act("tool7" if g.story.pending else "tool0")
				else:
					g.act("tool%d" % (8 + i))
			elif _valid(p):
				_release()
				g.put_pin(i, g.chart.point(g.desk.paper_at(p)))
				g._refresh()
			else:
				cancel()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel()
	return true
