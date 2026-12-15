extends Node
## A second casting of the tabletop model, with no reference to the navigation state.
## Costs and capacity come from the same rules as the actual departure.
const Ship = preload("res://game/ship.gd")
const Story = preload("res://game/story.gd")
const WOOD = preload("res://art/walnut.png")
const STAND := Rect2(260, 246, 518, 452)
const CASE := Rect2(198, 111, 1204, 778)
const BRASS := Color("f2c370")
const BRONZE := Color("956432")
const LINING := Color("0c3034")
const TOBACCO := Color("642516")
const TITLES := ["河口小舟", "近海帆船", "远洋帆船"]
var stage := 0
var angle := 0.
var dragging := false
var _grab := Vector2.ZERO
var _bearing := 0.
var _view: SubViewport
var _camera: Camera3D
var _cast: Node3D


func _prepare() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(777, 678)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -30, 0)
	sun.light_energy = 1.05
	_view.add_child(sun)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff2db")
	env.ambient_light_energy = .7
	_camera = Camera3D.new()
	_camera.environment = env
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_cast = Ship.new()
	_view.add_child(_cast)


func show_model(index: int) -> void:
	if not _view:
		_prepare()
	dragging = false
	stage = index
	_cast.set_stage(index)
	_camera.size = [77., 91., 96.][stage]
	var center := Vector3.UP * float([24., 32., 35.][stage])
	_camera.position = center + Vector3(0, 54, 124)
	_camera.look_at(center)
	_turn(deg_to_rad(-23.))


func _turn(value: float) -> void:
	angle = wrapf(value, -PI, PI)
	_cast.rotation.y = angle
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func handle(event: InputEvent, table) -> bool:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_G:
				if not event.echo:
					table.act("back")
			KEY_LEFT, KEY_RIGHT:
				table.act("model%d" % posmod(stage + (-1 if event.keycode == KEY_LEFT else 1), 3))
			KEY_A, KEY_D:
				_turn(angle + (.17 if event.keycode == KEY_D else -.17))
			_:
				return false
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and STAND.has_point(event.position):
			dragging = true
			_grab = event.position
			_bearing = angle
			return true
		if not event.pressed and dragging:
			_turn(_bearing + (event.position.x - _grab.x) * .012)
			dragging = false
			return true
	if event is InputEventMouseMotion and dragging:
		_turn(_bearing + (event.position.x - _grab.x) * .012)
		return true
	return false


func _case(h) -> void:
	h._box(
		Rect2(CASE.position + Vector2(0, 13), CASE.size), Color("0d0806c0"), Color.TRANSPARENT, 20
	)
	h._box(CASE, Color("381709"), BRASS, 15, 3)
	h.draw_texture_rect(WOOD, CASE.grow(-6), false)
	h._box(CASE.grow(-14), Color("28120855"), BRONZE, 9, 2)
	h._box(CASE.grow(-27), LINING, BRASS, 9, 3)
	h._box(CASE.grow(-34), Color.TRANSPARENT, BRONZE, 6)
	for p in [Vector2(219, 132), Vector2(1381, 132), Vector2(219, 868), Vector2(1381, 868)]:
		h.draw_circle(p, 6, BRASS)
		h.draw_line(p - Vector2(3, 2), p + Vector2(3, 2), TOBACCO, 2)
	h._type(281, 214, "白帆船坞", 37, BRASS, 235, 0, true)
	for i in 3:
		var name: String = Story.HULLS[i] + ("  ·  当前" if i == h.g.story.ship else "")
		h._button(
			"model%d" % i,
			Rect2(667 + 223 * i, 161, 210, 67),
			name,
			true,
			"paper" if stage == i else "plain",
			22
		)
	h._line(271, 243, 1058)
	var center := STAND.get_center()
	for j in range(24, 0, -1):
		h.draw_circle(center, 9 * j, LINING.lerp(Color("286362"), 1. - j / 24.))
	for j in 96:
		var ray := Vector2.from_angle(j * TAU / 96)
		var length := 18. if j % 12 == 0 else (10. if j % 4 == 0 else 5.)
		h.draw_line(
			center + ray * (220. - length), center + ray * 220., Color("ad8550ac"), 1.6, true
		)
	h.draw_arc(center, 224, 0, TAU, 144, BRONZE, 1.5, true)
	h.draw_texture_rect(_view.get_texture(), STAND, false)
	h._center(Rect2(272, 703, 494, 40), "左右拖动转台    ·    ←  →  换船模", 19, h.FOAM)
	h._line(271, 757, 1058)


func _token(h, p: Vector2, extra: bool) -> void:
	h.draw_circle(p + Vector2(0, 2), 13, Color("5c3819"), true, -1, true)
	h.draw_circle(p, 12, Color("dc331e") if not extra else Color("08746d"), true, -1, true)
	for j in 6:
		var a := j * PI / 3.
		h.draw_arc(p, 10, a, a + .64, 7, h.WHITE, 3.6, true)
	h.draw_circle(p, 7, Color("3e2116"), true, -1, true)
	h.draw_circle(p, 5, BRASS, true, -1, true)
	h.draw_circle(p, 3, LINING, true, -1, true)


func _occupied(h, p: Vector2, supplies: bool) -> void:
	var edge := Color("155973") if supplies else Color("783216")
	var fill := Color("268aa7") if supplies else Color("ba6533")
	h._box(Rect2(p - Vector2(12, 12), Vector2(24, 24)), fill, edge, 3, 2)
	for x in [-1., 1.]:
		var arm := Vector2(0, 8) if x < 0 else Vector2(8, 0)
		if not supplies:
			arm = Vector2(x * 8, 8)
		h.draw_line(p - arm, p + arm, h.WHITE if supplies else BRASS, 3., true)


func _manifest(h) -> void:
	var g = h.g
	var v = g.v
	var current: bool = stage == g.story.ship
	var sea: bool = v.phase == "sailing"
	h._slip(Rect2(798, 274, 527, 453))
	h._type(840, 347, Story.HULLS[stage], 38, h.INK, 225, 0, true)
	h._type(
		1040, 342, TITLES[stage] + ("  ·  在用" if current else "  ·  样船"), 20, TOBACCO, 243, 2, true
	)
	h._line(840, 368, 443)
	if stage == 0:
		h._face(0, Rect2(847, 412, 126, 126))
		h._type(1005, 445, "纪伯的河口课", 26, h.INK, 280, 0, true)
		h._wrap(1005, 489, "顺流经过柳堤和旧水闸，沿河到白帆港。", 21, h.INK, 265)
		h._type(840, 598, "这艘小舟只走河道，不占用海上补给。", 21, h.INK, 448)
		h._line(840, 628, 443)
		h._type(840, 677, "跟阿澜跑完长河，攒三百文买归燕号。", 21, TOBACCO, 455, 0, true)
		return
	var bonus: int = (2 if v.sponsored else 0) if sea else g.bonus()
	var crew: int = v.build_id if sea else g.crew
	var spec: Dictionary = v.loadout(crew, stage == 2, bonus)
	h._type(841, 408, "%s   ·   改装 %d 级" % [h.CREW[crew], v.level], 20, TOBACCO, 235)
	h._type(1066, 408, "单段 %s 海里" % Story.MILES[stage], 22, h.INK, 217, 2, true)
	h._type(841, 456, "货舱容量   %d 格" % spec.capacity, 24, h.INK, 240, 0, true)
	# Teal only appears in the comparison. A ship in service shows its real
	# crates, reserved supplies and spendable chips, just like the desk tray.
	var preview: bool = stage == 2 and not current
	var live: bool = sea and current
	var key := "青色为新增 4 格" if preview else "一枚筹码一格"
	if live:
		key = "可用空舱 %d 格" % v.free_slots()
	elif stage == 1 and current:
		key = "同级观潮号多 4 格"
	h._type(1078, 456, key, 18, Color("076458") if preview else TOBACCO, 205, 2, true)
	for i in spec.capacity:
		var pos := Vector2(858 + i % 12 * 37, 490 + floori(i / 12.) * 32)
		if live and i < v.loot + v.reserved():
			_occupied(h, pos, i >= v.loot)
		else:
			_token(h, pos, preview and i >= spec.capacity - 4)
	h._line(840, 552, 443)
	h._type(
		840,
		590,
		(
			"船体 %d/%d   补给 %d/%d   船桨 %d 支" % [v.hull, v.max_hull, v.food, v.max_food, v.oars]
			if live
			else "船体 %d     补给 %d     船桨 %d 支" % [spec.hull, spec.food, spec.oars]
		),
		23,
		h.INK,
		443,
		1,
		true
	)
	var line := "每级加 2 舱、1 桨，港口补给牌多补 1 份。出海后按 E，用空舱筹码换物资。"
	if not current:
		line = (
			"比归燕号多 4 格。抵达外海后找鲁克，用 3 份船货或 4 枚银币换船。"
			if stage == 2
			else "在白帆港找阿澜领取。观潮号比它多 4 格货舱，船体和补给各多 2 格。"
		)
	elif sea:
		line = "木箱装货 %d 格，蓝十字物资占 %d 格。回桌按 E 交易，出牌后收回筹码。" % [v.loot, v.reserved()]
	h._wrap(840, 642, line, 20, TOBACCO, 442)


func draw_case(h) -> void:
	_case(h)
	_manifest(h)
	var g = h.g
	var v = g.v
	if g.story.inland():
		h._type(280, 811, "船模仅供查看，回到海图继续河口课。", 20, h.FOAM, 649)
		h._button("practice", Rect2(768, 774, 267, 62), "试推筹码", true, "chosen", 20)
	elif v.phase == "port":
		var full: bool = v.level >= v.MAX_LEVEL
		var own: bool = g.story.ship == stage
		var need: int = v.upgrade_cost()
		var label := ("改装已满" if full else "交 %d 银币  ·  增加两格货舱" % need) if own else "仅可改装当前船"
		h._type(277, 811, "银币 %d 枚" % v.coins, 21, BRASS, 176, 0, true)
		h._button(
			"upgrade",
			Rect2(427, 774, 342, 62),
			label,
			own and not full and v.coins >= need,
			"action",
			20
		)
		h._button("ship_plan", Rect2(786, 774, 261, 62), "招募船员与规划", true, "paper", 20)
	else:
		h._button("stores", Rect2(277, 774, 346, 62), "打开物资交易盘", true, "action", 21)
		h._button("people", Rect2(652, 774, 346, 62), "联系同行者", true, "chosen", 21)
	h._button("back", Rect2(1066, 774, 260, 62), "回到航海桌  Esc", true, "paper", 20)
