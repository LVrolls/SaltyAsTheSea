extends Node
## One chip per vacant berth. Committing a stack reserves capacity atomically.
## Animations are presentation only, so leaving the exchange never repeats a sale.
const Chips = preload("res://game/chip_stack.gd")
const Surface = preload("res://ui/market_surface.gd")
const INK := Color("29201a")
const GOLD := Color("f1c875")
const EDGE := Color("ac7340")
const PAPER := Color("f7e4bc")
const PURSE := Rect2(295, 545, 414, 201)
const WINE := Color("922f21")
const EFFECT := ["补给 +2", "船体 +2", "下次遇险抵消 2 点船损"]
const HOME := Vector2(502, 662)
const DEAL_END := .78
const PLAY_END := .48
const RESET_END := .21
const BRIGHT := Color("ffe7a4")
const BLUE := Color("81dbec")
var g
var v
var dragging := -1
var selected := -1
var receipt := ""
var dealing := -1
var practice := false
var _glass: SubViewport
var _stacks := []
var _art := []
var _start := Vector2.ZERO
var _pointer := Vector2.ZERO
var _time := 0.
var _returning := -1
var _cancelled := 0
var _armed := false
var _lifting := false
var _moved := false
var _held := -1
var _count := 0
var _gather_start := -1
var _wells := PackedVector2Array()
var _first := 0
var _origin := Vector2.ZERO
var _grain: Texture2D


func setup(controller) -> void:
	g = controller
	v = g.v
	set_process(false)


func _build() -> void:
	# Shared fine nap on the baize and the printed stock. Generated once,
	# independent of the voyage seed and of the frame rate.
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = .53
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_grain = ImageTexture.create_from_image(noise.get_image(936, 720))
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
	for i in 5:
		_add_stack()


func open(rehearse := false) -> void:
	_clear_motion()
	_first = 0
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
	_reset_hand()
	_update()


func resize_sample() -> void:
	if not practice or dealing >= 0 or _lifting or _held >= 0:
		return
	_clear_motion()
	_reset_hand()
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
	_reset_hand()
	_clear_motion()
	if _glass:
		_glass.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _offer(i: int) -> Rect2:
	return Rect2(313 + i * 352, 186, 270, 310)


func _hand(i: int) -> Rect2:
	return Rect2(748 + i * 188, 556, 174, 191)


func _clear_motion() -> void:
	_returning = -1
	_gather_start = -1
	_cancelled = 0
	dealing = -1
	_time = 0.
	set_process(false)


func _berth(index: float) -> Vector2:
	var pitch := minf(37., 394. / maxi(1, v.capacity))
	return Vector2(695. + (index - (v.capacity - 1) * .5) * pitch, 120.)


func _offer_at(p: Vector2) -> int:
	for i in 3:
		if (
			_offer(i).grow(12.).has_point(p)
			and (selected < 0 or selected == i)
			and v.can_exchange(i)
		):
			return i
	return -1


func _can_shop() -> bool:
	return v.can_exchange(v.stores.find(0))


func _targeted(i: int) -> bool:
	return _lifting and dragging == i


func _in_play(p: Vector2) -> bool:
	return Rect2(280, 175, 1040, 335).has_point(p)


func _reset_hand() -> void:
	_lifting = false
	_armed = false
	_held = -1
	_moved = false
	selected = -1
	dragging = -1
	_count = 0


# The four wells are shared by every quote. A long voyage can earn extra
# berths from cards, so extend with another row rather than dropping chips.
func _update() -> void:
	var left: int = v.free_slots()
	var size := 1.
	var at := HOME
	var count := 0
	var lift := 0.
	if _lifting:
		count = _count
		at = _pointer + Vector2(0., 9.)
		lift = 1.
		left -= count
	elif _cancelled > 0:
		count = _cancelled
		left -= count
		var u := smoothstep(0., RESET_END, _time)
		at = _origin.lerp(HOME, u)
		lift = 1. - u
		size -= .28 * u
	elif dealing >= 0 and _time < .32:
		count = dealing + 1
		var u := smoothstep(0., .26, _time)
		at = _origin.lerp(_offer(dealing).get_center(), u) + Vector2(-25., -37.) * sin(PI * u)
		lift = 1. - u
		size -= .85 * smoothstep(.2, .32, _time)
	elif _returning >= 0:
		count = _returning + 1
		left -= count
		var u := smoothstep(.02, PLAY_END, _time)
		lift = sin(PI * u)
		at = _origin.lerp(HOME, u) + Vector2(0., -103. * lift)
		size = .68 + .3 * lift
	elif selected >= 0:
		count = selected + 1
		left -= count
		at = Vector2(HOME.x + 143., 656.)
		lift = .68
		size = .81
	# The header keeps the exact total. Bound the mesh pool even for a
	# legacy save with capacity exceeding a lifetime of refits.
	left = mini(left, 72)
	var order := int(selected >= 0 and not _lifting)
	var columns := 4 - order
	# Slots keep their positions when a purchase removes their neighbours.
	var stock := mini(72, v.capacity - v.loot)
	var rows := maxi(1, ceili(stock / float(6 * columns)))
	while _stacks.size() < columns * rows + 1:
		_add_stack()
	var total := clampi(ceili(stock / 3.), mini(stock, 2), columns * rows)
	var across := mini(columns, total)
	var pitch := minf(146., (408. - order * 120.) / maxi(across, 1))
	var scale_factor := minf(.9, pitch / 150.) / (1. + .88 * (rows - 1))
	var high := ceili(stock / float(maxi(total, 1)))
	scale_factor = minf(scale_factor, 134. / (92. + 15. * (high - 1)))
	_wells.resize(total)
	for i in _stacks.size() - 1:
		if i >= total:
			_stacks[i].visible = false
			continue
		var rank := posmod(i - _first, total)
		var height := ceili((left - rank) / float(total))
		var point := HOME
		point.x += ((i % across) - (across - 1) * .5) * pitch - order * 57.
		point.y += (floori(i / float(across)) - (rows - 1) * .5) * 145. / rows
		point.y += 7. * (high - 2) * scale_factor
		_wells[i] = point
		_stacks[i].show_stack(point, height, 0., scale_factor)
	_stacks[-1].show_stack(at, count, lift, size)
	if _lifting and _gather_start >= 0 and total > 0:
		for i in range(_gather_start, count):
			var k := clampi(v.free_slots() - 1 - i, 0, 71)
			var point := _wells[posmod(k + _first, total)]
			point.y -= floorf(k / float(total)) * 14. * scale_factor
			var delay := .041 * (i - _gather_start)
			_stacks[-1].gather(i, point, smoothstep(delay, .193 + delay, _time))
	_glass.render_target_update_mode = SubViewport.UPDATE_ONCE
	g.hud.queue_redraw()


func _take_more(count: int) -> void:
	_gather_start = _count if count > _count else -1
	_count = count
	_time = 0.
	set_process(_gather_start >= 0)
	g.sound.play("chips%d" % _count)


func _add_stack() -> void:
	var stack := Chips.new()
	var eye := _glass.get_camera_3d()
	eye.add_child(stack)
	stack.setup(eye)
	_stacks.append(stack)


func _choose_key(event: InputEventKey) -> bool:
	if event.keycode == KEY_ESCAPE and (_lifting or _held >= 0 or selected >= 0 or _armed):
		cancel_drag()
		return true
	if _lifting or _held >= 0:
		return true
	if event.echo or dealing >= 0:
		return false
	if event.keycode >= KEY_1 and event.keycode <= KEY_3:
		var i := int(event.keycode - KEY_1)
		if v.can_exchange(i):
			_select(i)
		else:
			cancel_drag()
			receipt = "这张牌已换过。" if v.stores[i] != 0 else "空舱不足，换一张试试。"
		return true
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and selected >= 0:
		_purchase(selected, HOME + Vector2(143, -12))
		return true
	return false


func handle(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.canceled:
		cancel_drag()
		return true
	if event is InputEventKey and event.pressed:
		return _choose_key(event)
	if event is InputEventMouseMotion and (_lifting or _held >= 0):
		_pointer = event.position
		_moved = _moved or _start.distance_to(_pointer) >= 10.
		if _lifting:
			dragging = _offer_at(_pointer)
			if dragging >= 0 and _count != dragging + 1:
				_take_more(dragging + 1)
			_update()
		else:
			g.hud.queue_redraw()
		return true
	return _button(event) if event is InputEventMouseButton else false


func _button(event: InputEventMouseButton) -> bool:
	if (
		event.button_index == MOUSE_BUTTON_RIGHT
		and (_lifting or _held >= 0 or selected >= 0 or _armed)
	):
		if event.pressed:
			cancel_drag()
		return true
	if event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not event.pressed:
		var captured := _held >= 0 or _lifting
		if captured:
			_release(event.position)
		return captured
	return _press(event.position)


func _press(point: Vector2) -> bool:
	if dealing >= 0:
		return g.hud.hit(point) != "back"
	_pointer = point
	_start = _pointer
	_moved = false
	if PURSE.has_point(_pointer) and _can_shop():
		_clear_motion()
		_lifting = true
		_count = maxi(1, selected + 1)
		# If the stacks are even, start with the one under the pointer.
		if selected < 0 and not _wells.is_empty() and v.free_slots() % _wells.size() == 0:
			var nearest := 0
			for i in _wells.size():
				if (
					_start.distance_squared_to(_wells[i])
					< _start.distance_squared_to(_wells[nearest])
				):
					nearest = i
			_first = (nearest + 1) % _wells.size()
		receipt = ""
		g.sound.play("chips%d" % _count)
		_update()
		return true
	for i in 3:
		if _hand(i).has_point(_pointer) and v.can_use_store(i):
			_clear_motion()
			_reset_hand()
			_held = i
			receipt = ""
			_update()
			return true
	return false


func _release(p: Vector2) -> void:
	var tap := not _moved and p.distance_to(_start) < 10.
	if _held >= 0:
		var card := _held
		_reset_hand()
		if (tap and _hand(card).has_point(p)) or _in_play(p):
			_play(card)
		_update()
		return
	var target := _offer_at(p)
	if target >= 0:
		_purchase(target, p)
	elif tap and selected >= 0:
		_purchase(selected, p)
	elif tap:
		var take := not _armed
		_reset_hand()
		_armed = take
		_update()
	else:
		_pointer = p
		cancel_drag()


func cancel_drag() -> void:
	if _lifting:
		_cancelled = _count
		_origin = _pointer
		_time = 0.
		receipt = "筹码已收回。拖到物资牌上松手就能成交。"
		set_process(true)
	elif selected >= 0 or _armed:
		receipt = ""
	_reset_hand()
	_update()


func choose(i: int) -> void:
	if _lifting or _held >= 0 or dealing >= 0:
		return
	if v.stores[i] == 1:
		_play(i)
	elif v.can_exchange(i):
		if selected == i or _armed:
			_purchase(i, HOME + Vector2(143 if selected == i else 0, -12))
		else:
			_select(i)


func _select(i: int) -> void:
	_clear_motion()
	_reset_hand()
	selected = i
	receipt = ""
	g.sound.play("chips%d" % (i + 1))
	_update()


func _play(i: int) -> void:
	if not v.use_store(i):
		return
	_clear_motion()
	_reset_hand()
	_returning = i
	_origin = _hand(i).get_center()
	g.sound.play("card")
	receipt = v.note + "  收回 %d 枚筹码。" % (i + 1)
	if not practice:
		g.message = v.note
		g.story.note(receipt)
		g._refresh()
	set_process(true)
	_update()


func _purchase(i: int, at: Vector2) -> void:
	if not v.exchange(i):
		return
	_clear_motion()
	dealing = i
	_reset_hand()
	_origin = at
	receipt = v.note + ("  点右下方的牌打出，收回筹码。" if v.can_use_store(i) else "  留在舱中，需要时再打出。")
	if not practice:
		g.message = v.note
		g.story.note(v.note)
		g._refresh()
	g.sound.play("chips%d" % (i + 1))
	set_process(true)
	_update()


func _process(dt: float) -> void:
	var last := _time
	_time += dt
	if _gather_start >= 0 and _lifting:
		if _time >= .28:
			_gather_start = -1
			set_process(false)
		_update()
		return
	if dealing >= 0 and last < .29 and _time >= .29:
		g.sound.play("card")
	if _returning >= 0 and last < .36 and _time >= .36:
		g.sound.play("chips%d" % (_returning + 1))
	var end := DEAL_END if dealing >= 0 else (PLAY_END if _returning >= 0 else RESET_END)
	if _time >= end:
		_clear_motion()
	_update()


func _picture(h, i: int, area: Rect2, tint := Color.WHITE) -> void:
	var dimensions: Vector2 = _art[i].get_size()
	var size := dimensions * minf(area.size.x / dimensions.x, area.size.y / dimensions.y)
	h.draw_texture_rect(_art[i], Rect2(area.get_center() - size * .5, size), false, tint)


func _card(h, i: int, r: Rect2, held: bool, highlight: bool, roll := 0.) -> void:
	var ink: Color = [WINE, Color("185350"), Color("524360")][i]
	var usable: bool = held and v.can_use_store(i)
	var ready := _targeted(i)
	if highlight:
		r.position.y -= 5.
	var target := r.size
	r.size = Vector2(270, 310)
	h.draw_set_transform(
		r.position + target * .5 - (target * .5).rotated(roll), roll, target / r.size
	)
	var face := Rect2(Vector2.ZERO, r.size)
	var drop := 14. if highlight else 8.
	h._box(
		Rect2(Vector2(drop * .6, drop), r.size).grow(3.), Color("000b0b45"), Color.TRANSPARENT, 15
	)
	h._box(Rect2(Vector2(drop * .4, drop * .66), r.size), Color("010b0b84"), Color.TRANSPARENT, 12)
	h._box(Rect2(1, 4, 270, 310), Color("a97343"), Color("633316"), 12, 2)
	h._box(Rect2(1, 2, 270, 310), Color("e3b97e"), Color("eee0af"), 12)
	if highlight:
		h._box(face.grow(4), Color.TRANSPARENT, BLUE if ready else GOLD, 15, 4)
	h._box(face, Color("ffefc9"), Color("fff5da"), 11, 2)
	h.draw_texture_rect_region(
		_grain, face.grow(-4), Rect2(260 * i, 200, 262, 302), Color("ad753226")
	)
	h._box(face.grow(-7), Color.TRANSPARENT, ink, 7, 2)
	h._box(face.grow(-11), Color.TRANSPARENT, EDGE, 4)
	var band := Rect2(12, 12, 246, 42)
	h._box(band, ink, Color.TRANSPARENT, 3)
	h._center(band, v.STORE_TITLES[i], 23, Color("fff2cf"), true)
	for x in [32, 238]:
		if x == 32:
			h._center(Rect2(15, 14, 37, 37), str(i + 1), 21, GOLD, true)
		else:
			h._diamond(Vector2(x, 33), 6, GOLD)
	_picture(h, i, Rect2(12, 59, 246, 147))
	h._line(25, 211, 220, EDGE)
	h._diamond(Vector2(135, 211), 5, ink)
	h._center(Rect2(10, 215, 250, 37), EFFECT[i], 19, INK, true)
	var strip := Rect2(15, 257, 240, 37)
	var text := "占 %d 格    ·    每航次限一张" % (i + 1)
	if held:
		text = "打出 · 收回 %d 枚" % (i + 1) if usable else ["补给已满", "船体完好", "已经装备"][i]
	elif dealing == i:
		text = "已换得  ·  占舱 %d 格" % (i + 1)
	elif not v.can_exchange(i):
		text = "还差 %d 格空舱" % (i + 1 - v.free_slots())
	elif dragging == i:
		text = "松手换牌" if ready else "推到这里"
	elif selected == i and dragging < 0:
		text = "点筹码成交"
	var strong := usable or ready or (selected == i and dragging < 0)
	h._box(strip, (WINE if usable else Color("175c50")) if strong else Color("e2be7c8e"), EDGE, 3)
	if not held and dealing != i and not strong and v.can_exchange(i):
		for j in i + 1:
			var p := Vector2(36 + j * 23, 275)
			h.draw_circle(p + Vector2(1, 2), 12, INK, true, -1., true)
			h.draw_circle(p, 12, Color("bf2e1a"), true, -1., true)
			for k in 8:
				var axis := Vector2.from_angle(k * TAU / 8.)
				h.draw_line(p + axis * 8., p + axis * 12., PAPER, 3.5, true)
			h.draw_circle(p, 7., Color("154745"), true, -1., true)
		h._center(Rect2(98, 257, 149, 37), "%d 枚 · 占 %d 格" % [i + 1, i + 1], 20, INK, true)
	else:
		h._center(strip, text, 19, PAPER if strong else INK, true)
	h.draw_set_transform(Vector2.ZERO)


func _header(h) -> void:
	h._type(288, 133, "试推筹码" if practice else "物资交易盘", 32, BRIGHT, 197, 0, true)
	var first: int = v.loot + v.reserved()
	var chosen := _count - 1 if _lifting else selected
	var radius := minf(14., 168. / maxi(1, v.capacity))
	var rail := Rect2(484, 94, 422, 52)
	h._box(rail, Color("092521"), Color("967844"), 22, 2)
	h._box(rail.grow(-4), Color.TRANSPARENT, Color("1b5148"), 19)
	for k in mini(v.capacity, 72):
		var p := _berth(k)
		h.draw_circle(p + Vector2(1, 3), radius, Color("070f0d"), true, -1., true)
		if k >= first:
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
			h._box(box, Color("197e9e") if held else Color("ac5624"), BLUE if held else GOLD, 2)
			for j in 2:
				var u := Vector2.from_angle(j * PI * .5 + (0. if held else PI * .25)) * radius * .59
				h.draw_line(p - u, p + u, Color.WHITE if held else GOLD, 2., true)
		if k >= first and k <= first + maxi(chosen, _returning):
			h.draw_circle(p, radius + 3., BRIGHT, false, 2., true)
		elif k < first and k > first - 2 - dealing:
			h.draw_circle(p, radius + 3., BLUE, false, 2., true)
	h._type(914, 128, "可用空舱 %d / %d" % [v.free_slots(), v.capacity], 22, BRIGHT, 169, 1, true)
	h._type(1086, 128, "船货 %d" % v.loot, 20, PAPER, 94, 1, true)
	h._type(1180, 128, "物资占舱 %d" % v.reserved(), 20, BLUE, 143, 1, true)
	h._line(289, 161, 1021, Color("ebcb8899"))


func _tray(h) -> void:
	var available: int = v.free_slots() - (_count if _lifting else 0)
	var active: bool = _armed or _lifting or selected >= 0 or h.hover == "purse"
	h._box(PURSE.grow(4.), Color("301a12"), EDGE, 18, 2)
	h._box(PURSE, Color("0b2927"), BRIGHT if active else Color("77472a"), 16, 2)
	h._box(PURSE.grow(-8), Color("0e3832"), Color("a9945966"), 12)
	h.draw_texture_rect(_grain, PURSE.grow(-10), false, Color("ccdcaa17"))
	h._center(Rect2(303, 544, 395, 40), "空舱筹码    ·    %d 枚" % available, 21, BRIGHT, true)
	h._line(340, 586, 320, Color("d5bc7177"))
	if available <= 0:
		h._center(PURSE, "已拿起全部筹码" if _lifting else "货舱已满", 23, PAPER, true)
	if _can_shop():
		h.hits["purse"] = PURSE
	for i in 3:
		var r := _hand(i)
		h._box(r.grow(3.), Color("311608"), Color("c58d53"), 9)
		h._box(r, Color("48291f"), Color("1c0b03"), 8, 3)
		h.draw_texture_rect(_grain, r.grow(-4), false, Color("d9a67520"))
		h._box(r.grow(-7.), Color.TRANSPARENT, Color("cb96605e"), 4)
		_picture(h, i, Rect2(r.position + Vector2(10, 22), Vector2(154, 91)), Color("fcc47866"))
		h._center(
			Rect2(r.position + Vector2(6, 124), Vector2(162, 46)),
			"物资牌位" if v.stores[i] != 2 else "已用过",
			20,
			Color("e2b983"),
			true
		)


func _column(h, i: int) -> void:
	var r := _offer(i)
	var key := "store%d" % i
	var active: bool = dragging == i or (not _lifting and (selected == i or h.hover == key))
	if v.stores[i] == 0:
		_card(h, i, r, false, active and v.can_exchange(i))
		if v.can_exchange(i):
			h.hits[key] = r
		return
	h._box(r, Color("032c2966"), Color("dbbd7799"), 14, 2)
	h._box(r.grow(-8.), Color.TRANSPARENT, Color("a7aa7d62"), 9)
	_picture(h, i, Rect2(r.position + Vector2(34, 23), Vector2(202, 125)), Color("dfd8af88"))
	var held: bool = v.stores[i] == 1
	var text: String = (
		("已入舱 · 占 %d 格" % (i + 1)) if held else ("防护生效" if i == 2 and v.guard else "本航次已用")
	)
	h._center(
		Rect2(r.position + Vector2(4, 160), Vector2(262, 48)),
		text,
		24,
		BLUE if held else BRIGHT,
		true
	)
	h._center(Rect2(r.position + Vector2(4, 212), Vector2(262, 42)), EFFECT[i], 18, PAPER)
	if held and dealing != i and _held != i:
		_small(h, i, active)
		if v.can_use_store(i):
			h.hits[key] = _hand(i)


func _small(h, i: int, active: bool) -> void:
	var r := _hand(i)
	var usable: bool = v.can_use_store(i)
	var band: Color = [WINE, Color("185350"), Color("524360")][i]
	if active:
		r.position.y -= 6
	h._box(Rect2(r.position + Vector2(3, 6), r.size), Color("140a0599"), Color.TRANSPARENT, 9)
	h._box(r, Color("ffedc9"), BRIGHT if active else EDGE, 9, 3)
	h._box(r.grow(-6), Color.TRANSPARENT, band, 4, 2)
	var title := Rect2(r.position + Vector2(7, 7), Vector2(160, 37))
	h._box(title, band)
	h._center(title, v.STORE_TITLES[i], 21, PAPER, true)
	_picture(h, i, Rect2(r.position + Vector2(9, 43), Vector2(156, 99)))
	var strip := Rect2(r.position + Vector2(9, 142), Vector2(156, 39))
	h._box(strip, Color("195c49") if usable else Color("c49a5c55"), EDGE, 5)
	var caption: String = ("打出 · 收回 %d 枚" % (i + 1)) if usable else ["补给已满", "船体完好", "已经装备"][i]
	h._center(strip, caption, 18, PAPER if usable else INK, true)


func _moving_card(h) -> void:
	if _held >= 0:
		var play := _in_play(_pointer)
		if play:
			h._box(Rect2(285, 174, 1030, 332), Color("0a3728a6"), BRIGHT, 16, 3)
		var at := _pointer.clamp(Vector2(147, 165), Vector2(1453, 837))
		_card(h, _held, Rect2(at - Vector2(135, 155), Vector2(270, 310)), true, play, -.042)
	elif dealing >= 0:
		var u := smoothstep(.21, DEAL_END, _time)
		var bow := sin(PI * u)
		var origin := _offer(dealing)
		var center := (
			origin.get_center().lerp(_hand(dealing).get_center(), u) + Vector2(48, -50) * bow
		)
		var size := origin.size.lerp(_hand(dealing).size, u)
		_card(h, dealing, Rect2(center - size * .5, size), u > .6, false, .135 * bow)


func _hint() -> String:
	if _held >= 0:
		return (
			"松手打出%s，收回 %d 枚筹码。" % [v.STORE_TITLES[_held], _held + 1]
			if _in_play(_pointer)
			else "点按使用，或拖到上方绿毡打出。拖回原处取消。"
		)
	if _lifting:
		if dragging >= 0:
			return (
				"松手换取%s  ·  推出 %d 枚  ·  空舱 %d → %d 格     /     Esc 收回"
				% [v.STORE_TITLES[dragging], _count, v.free_slots(), v.free_slots() - _count]
			)
		if selected >= 0:
			return "已备好 %d 枚筹码，推到「%s」上松手。" % [selected + 1, v.STORE_TITLES[selected]]
		return "拖到想换的物资牌上，自动凑齐筹码。松在牌外取消。"
	return _order_hint()


func _order_hint() -> String:
	if _armed:
		return "已拿起筹码，点击上方物资牌成交。按 Esc 收回。"
	if selected >= 0:
		return "已为「%s」备好 %d 枚。点筹码或按回车成交，Esc 取消。" % [v.STORE_TITLES[selected], selected + 1]
	if receipt:
		return receipt
	if not v.stores.has(0):
		return "本航次已换齐三种物资。" + ("点舱中可用的牌打出，收回筹码。" if v.reserved() else "")
	if not _can_shop():
		return "空舱不足，打出物资牌可以收回筹码。" if v.reserved() else "剩余空舱不够换取物资。"
	return "从左下拖筹码到物资牌上，自动凑齐，松手成交。也可先选牌，再点筹码。"


func draw(h) -> void:
	var panel := Rect2(230, 55, 1140, 887)
	Surface.draw(h, panel, panel.grow(-20), Rect2(272, 524, 1056, 244))
	_header(h)
	_tray(h)
	for i in 3:
		_column(h, i)
	_moving_card(h)
	h.draw_texture_rect(_glass.get_texture(), Rect2(0, 0, 1600, 1000), false)
	h._center(Rect2(285, 781, 1030, 44), _hint(), 22, BRIGHT if _lifting or _held >= 0 else PAPER)
	if practice:
		h._type(300, 877, "练习桌  ·  不消耗船货，不保存。", 18, GOLD, 382)
		h._button(
			"resize_sample",
			Rect2(669, 838, 296, 52),
			"重摆归燕号" if v.large_hull else "换大船  +4 枚筹码",
			dealing < 0 and not _lifting and _held < 0,
			"chosen",
			20
		)
	else:
		h._type(300, 877, "物资不花行动点，打出后释放舱位。", 17, GOLD, 625)
	h._button("back", Rect2(998, 838, 300, 52), "收起交易盘  E", true, "paper", 20)
