extends Node
## One chip per vacant berth. Committing a stack reserves capacity atomically.
## Animations are presentation only, so leaving the exchange never repeats a sale.
const Chips = preload("res://game/chip_stack.gd")
const WOOD = preload("res://art/walnut.png")
const INK := Color("29201a")
const GOLD := Color("f1c875")
const EDGE := Color("ac7340")
const PAPER := Color("f7e4bc")
const FELT := Color("194644")
const WINE := Color("922f21")
const EFFECT := ["补给 +2", "船体 +2", "下次遇险抵消 2 点船损"]
const HOME_Y := 657.
var g
var v
var _glass: SubViewport
var _stacks := []
var _art := []
var _start := Vector2.ZERO
var _pointer := Vector2.ZERO
var dragging := -1
var selected := -1
var receipt := ""
var dealing := -1
var practice := false
var _time := 0.


func setup(controller) -> void:
	g = controller
	v = g.v
	set_process(false)


func _build() -> void:
	_glass = SubViewport.new()
	_glass.size = Vector2i(1600, 1000)
	_glass.transparent_bg = true
	_glass.own_world_3d = true
	_glass.msaa_3d = Viewport.MSAA_2X
	add_child(_glass)
	var eye := Camera3D.new()
	eye.fov = 48.5
	_glass.add_child(eye)
	for name in ["ration", "timber", "fender"]:
		_art.append(load("res://art/cards/" + name + ".svg"))
		var stack := Chips.new()
		eye.add_child(stack)
		stack.setup(eye)
		_stacks.append(stack)


func open(rehearse := false) -> void:
	practice = rehearse
	if practice:
		# A separate voyage lets the captain handle every token in the village.
		v = preload("res://game/voyage.gd").new()
		v.begin()
		v.hull -= 2
		v.food -= 2
		v.loot = 4
	if not _glass:
		_build()
	receipt = ""
	selected = -1
	_update()


func resize_sample() -> void:
	if not practice or dealing >= 0 or dragging >= 0:
		return
	if v.large_hull:
		open(true)
	else:
		v.improve_hull()
		receipt = "换上观潮号，增加 4 枚空舱筹码。原有船货和物资随船转移。"
		_update()
	g.sound.play("place")


func close() -> void:
	practice = false
	v = g.v
	selected = -1
	dragging = -1
	dealing = -1
	set_process(false)
	if _glass:
		_glass.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _spot(i: int) -> Vector2:
	return Vector2(448 + i * 352, HOME_Y)


func _offer(i: int) -> Rect2:
	return Rect2(_spot(i).x - 135, 190, 270, 310)


func _rack(i: int) -> Rect2:
	return Rect2(_spot(i).x - 135, 530, 270, 235)


func _update() -> void:
	for i in 3:
		var at := _spot(i)
		var lift := 0.
		var count := i + 1 if v.can_exchange(i) else 0
		if dragging == i:
			at += _pointer - _start
			lift = 1.
		elif dealing == i and _time < .33:
			count = i + 1
			at = _start.lerp(_offer(i).get_center(), smoothstep(0., .33, _time))
			lift = sin(PI * _time / .33)
		elif selected == i:
			lift = .55
			at.y -= 12.
		_stacks[i].show_stack(at, count, lift)
	_glass.render_target_update_mode = SubViewport.UPDATE_ONCE
	g.hud.queue_redraw()


func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and dragging >= 0:
		_pointer = event.position
		_update()
		return true
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and dragging >= 0:
		cancel_drag()
		return true
	if not event is InputEventMouseButton:
		return false
	if event.button_index == MOUSE_BUTTON_RIGHT and dragging >= 0:
		cancel_drag()
		return true
	if event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if event.pressed:
		if dealing >= 0:
			return true
		for i in 3:
			if v.can_exchange(i) and _rack(i).has_point(event.position):
				_start = event.position
				_pointer = _start
				dragging = i
				receipt = ""
				_update()
				return true
	elif dragging >= 0:
		var i := dragging
		var p: Vector2 = event.position
		dragging = -1
		if _offer(i).grow(14.).has_point(p):
			_purchase(i, p)
		elif p.distance_to(_start) < 10.:
			if selected == i:
				_purchase(i, _spot(i))
			else:
				selected = i
				receipt = "再点一次筹码，或把它推向上方的物资牌。"
				g.sound.play("place")
		else:
			selected = -1
			receipt = "筹码已收回。推向同一列的物资牌即可成交。"
		_update()
		return true
	return false


func cancel_drag() -> void:
	dragging = -1
	selected = -1
	_update()


func choose(i: int) -> void:
	if dragging >= 0 or dealing >= 0:
		return
	if v.stores[i] == 1:
		if v.use_store(i):
			g.sound.play("card")
			receipt = v.note + "  收回 %d 枚筹码。" % (i + 1)
			if not practice:
				g.message = v.note
				g.story.note(receipt)
				g._refresh()
	elif v.can_exchange(i):
		if selected == i:
			_purchase(i, _spot(i))
		else:
			selected = i
			receipt = "选中%s，点击下方 %d 枚筹码即可推出。" % [v.STORE_TITLES[i], i + 1]
	_update()


func _purchase(i: int, at: Vector2) -> void:
	if not v.exchange(i):
		return
	dealing = i
	selected = -1
	_time = 0.
	_start = at
	receipt = v.note + "  点下方物资牌打出，收回筹码。"
	if not practice:
		g.message = v.note
		g.story.note(v.note)
		g._refresh()
	g.sound.play("coin")
	set_process(true)


func _process(dt: float) -> void:
	var last := _time
	_time += dt
	if _time >= .33 and last < .33:
		g.sound.play("card")
	if _time >= .85:
		dealing = -1
		set_process(false)
	_update()


func _well(h, rect: Rect2) -> void:
	h._box(rect, Color("102e2b"), Color("63846d"), 14, 2)
	h._box(rect.grow(-8), Color.TRANSPARENT, Color("385949"), 10)


func _card(h, i: int, r: Rect2, held: bool, highlight: bool) -> void:
	h._box(Rect2(r.position + Vector2(5, 9), r.size), Color("0c17159c"), Color.TRANSPARENT, 13)
	h._box(r, PAPER, GOLD if highlight else Color("93623c"), 12, 4 if highlight else 2)
	h._box(r.grow(-8), Color.TRANSPARENT, EDGE, 6, 2)
	h._box(
		Rect2(r.position + Vector2(12, 13), Vector2(r.size.x - 24, 36)),
		[WINE, Color("205550"), Color("4c4059")][i],
		EDGE,
		3
	)
	h._center(
		Rect2(r.position + Vector2(12, 13), Vector2(r.size.x - 24, 36)),
		v.STORE_TITLES[i],
		21,
		PAPER,
		true
	)
	var area := Rect2(r.position + Vector2(20, 52), Vector2(r.size.x - 40, r.size.y - 147))
	h.draw_texture_rect(_art[i], area, false)
	h._line(r.position.x + 20, r.end.y - 92, r.size.x - 40, EDGE)
	h._center(Rect2(r.position.x + 10, r.end.y - 87, r.size.x - 20, 34), EFFECT[i], 19, INK, true)
	var strip := Rect2(r.position.x + 12, r.end.y - 48, r.size.x - 24, 34)
	var text: String = "占用 %d 格货舱" % (i + 1)
	if held:
		text = "打出 · 收回 %d 枚" % (i + 1) if v.can_use_store(i) else ["补给已满", "船体完好", "已经装备"][i]
	elif not v.can_exchange(i):
		text = "舱位不足"
	elif dragging == i or selected == i:
		text = "松手换牌" if dragging == i else "点此成交"
	h._box(strip, WINE if held and v.can_use_store(i) else Color("e4c58b"), EDGE, 4)
	h._center(strip, text, 17, PAPER if held and v.can_use_store(i) else INK, true)


func draw(h) -> void:
	var panel := Rect2(230, 55, 1140, 887)
	h._box(panel.grow(8), Color("120c09df"), Color("733a1c"), 16, 5)
	h.draw_texture_rect(WOOD, panel, false, Color("8f684a"))
	h._box(panel.grow(-13), FELT, EDGE, 14, 3)
	h._box(panel.grow(-24), Color.TRANSPARENT, Color("788763"), 12)
	h._type(299, 135, "试推筹码" if practice else "物资交易盘", 33, GOLD, 237, 0, true)
	# One shared reserve behind the three example stacks, even when nearly full.
	var pitch := minf(35., 354. / maxi(1, v.capacity))
	var radius := minf(13., pitch * .46)
	for k in mini(v.capacity, 72):
		var p := Vector2(532. + k * pitch, 120.)
		h.draw_circle(p + Vector2(1, 2), radius, INK, true, -1., true)
		if k >= v.loot + v.reserved():
			h.draw_circle(p, radius, Color("b22318"), true, -1., true)
			for j in 8:
				var u := Vector2.from_angle(j * PI / 4.) * radius
				h.draw_line(p + u * .69, p + u * .97, PAPER, radius * .26, true)
			h.draw_circle(p, radius * .62, Color("123134"), true, -1., true)
			h.draw_line(
				p - Vector2(.32 * radius, 0), p + Vector2(.32 * radius, 0), GOLD, radius * .4, true
			)
		else:
			var held: bool = k >= v.loot
			var box := Rect2(p - Vector2.ONE * radius * .8, Vector2.ONE * radius * 1.6)
			h._box(
				box,
				Color("197e9e") if held else Color("ac5624"),
				Color("a5eeff") if held else GOLD,
				2
			)
			for j in 2:
				var u := Vector2.from_angle(j * PI * .5 + (0. if held else PI * .25)) * radius * .59
				h.draw_line(p - u, p + u, Color.WHITE if held else GOLD, 2., true)
	h._type(
		900,
		129,
		(
			"空舱 %d / %d    ·    船货 %d    ·    物资占舱 %d"
			% [v.free_slots(), v.capacity, v.loot, v.reserved()]
		),
		19,
		PAPER,
		400,
		1,
		true
	)
	h._line(297, 159, 1006, GOLD)
	for i in 3:
		var r := _offer(i)
		var slot := _rack(i)
		var key := "store%d" % i
		_well(h, r)
		_well(h, slot)
		var held: bool = v.stores[i] == 1
		if held or v.stores[i] == 2:
			h.draw_texture_rect(
				_art[i],
				Rect2(r.position + Vector2(36, 52), Vector2(198, 120)),
				false,
				Color("efe9c66d")
			)
			var stamp: String = "已收入舱" if held else ("防护生效" if i == 2 and v.guard else "已使用")
			h._center(Rect2(r.position + Vector2(4, 190), Vector2(262, 55)), stamp, 25, GOLD, true)
		if v.stores[i] == 0:
			_card(h, i, r, false, selected == i or dragging == i or h.hover == key)
			if v.can_exchange(i):
				h.hits[key] = r
				h.hits["stack%d" % i] = slot
				h._center(
					Rect2(slot.position.x, slot.end.y - 60, 270, 44),
					"↑  推出 %d 枚" % (i + 1),
					19,
					GOLD,
					true
				)
			else:
				h._center(slot, "还差 %d 格空舱" % (i + 1 - v.free_slots()), 20, PAPER)
		elif dealing == i:
			var u := smoothstep(.32, .85, _time)
			_card(
				h,
				i,
				Rect2(r.position.lerp(slot.position, u), r.size.lerp(slot.size, u)),
				u > .7,
				true
			)
		elif held:
			_card(h, i, slot, true, h.hover == key)
			if v.can_use_store(i):
				h.hits[key] = slot
		else:
			h._center(slot, "本航次已换过", 19, PAPER)
	h.draw_texture_rect(_glass.get_texture(), Rect2(0, 0, 1600, 1000), false)
	h._center(
		Rect2(285, 786, 1030, 38),
		receipt if receipt else "把一摞筹码拖到上方对应的牌上，或先点牌再点筹码。每种物资每航次限换一次。",
		20,
		PAPER
	)
	if practice:
		h._type(300, 877, "练习桌  ·  不消耗船货，不保存。", 18, GOLD, 382)
		h._button(
			"resize_sample",
			Rect2(669, 838, 296, 52),
			"重摆归燕号" if v.large_hull else "换大船  +4 枚筹码",
			dealing < 0 and dragging < 0,
			"chosen",
			20
		)
	else:
		h._type(300, 877, "物资不花行动点，打出后释放舱位。", 17, GOLD, 625)
	h._button("back", Rect2(998, 838, 300, 52), "收起交易盘  E", true, "paper", 20)
