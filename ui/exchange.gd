extends Node
## One chip per vacant berth. Committing a stack reserves capacity atomically.
## Animations are presentation only, so leaving the exchange never repeats a sale.
const Chips = preload("res://game/chip_stack.gd")
const WOOD = preload("res://art/walnut.png")
const INK := Color("29201a")
const GOLD := Color("f1c875")
const EDGE := Color("ac7340")
const PAPER := Color("f7e4bc")
const FELT := Color("0d4438")
const WINE := Color("922f21")
const EFFECT := ["补给 +2", "船体 +2", "下次遇险抵消 2 点船损"]
const HOME_Y := 645.
const DEAL_END := .78
const PLAY_END := .48
const RESET_END := .21
const BRIGHT := Color("ffe7a4")
const BLUE := Color("81dbec")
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
var _returning := -1
var _cancelled := -1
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
		var stack := Chips.new()
		eye.add_child(stack)
		stack.setup(eye)
		_stacks.append(stack)


func open(rehearse := false) -> void:
	_clear_motion()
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
	_clear_motion()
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
	_clear_motion()
	if _glass:
		_glass.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _spot(i: int) -> Vector2:
	return Vector2(448 + i * 352, HOME_Y)


func _offer(i: int) -> Rect2:
	return Rect2(_spot(i).x - 135, 190, 270, 310)


func _rack(i: int) -> Rect2:
	return Rect2(_spot(i).x - 135, 530, 270, 235)


func _clear_motion() -> void:
	_returning = -1
	_cancelled = -1
	dealing = -1
	_time = 0.
	set_process(false)


func _hand(i: int) -> Rect2:
	# The player takes the same physical card. Its bottom rests on the tray.
	var card := _offer(i)
	card.position.y = _rack(i).end.y - card.size.y
	return card


func _berth(index: float) -> Vector2:
	var pitch := minf(37., 394. / maxi(1, v.capacity))
	return Vector2(695. + (index - (v.capacity - 1) * .5) * pitch, 120.)


func _targeted(i: int) -> bool:
	return dragging == i and _offer(i).grow(14.).has_point(_pointer)


func _update() -> void:
	for i in 3:
		var at := _spot(i)
		var lift := 0.
		var scale_factor := 1.
		var count := i + 1 if v.can_exchange(i) else 0
		if dragging == i:
			at += _pointer - _start
			lift = 1.
		elif _cancelled == i:
			var u := smoothstep(0., RESET_END, _time)
			at = _origin.lerp(at, u)
			lift = 1. - u
		elif dealing == i and _time < .31:
			count = i + 1
			var u := smoothstep(0., .27, _time)
			at = _origin.lerp(_offer(i).get_center(), u)
			lift = 1. - u
			scale_factor -= .68 * smoothstep(.21, .31, _time)
		elif _returning == i:
			# Released chips fly back to the first newly vacant berths.
			count = i + 1
			var u := smoothstep(.035, PLAY_END, _time)
			at = at.lerp(_berth(v.loot + v.reserved() + i * .5), u)
			lift = sin(PI * u)
			at.x += (1 if i == 0 else -1) * lift * 48.
			scale_factor -= .81 * u
		elif selected == i and dragging < 0:
			lift = .55
			at.y -= 12.
		_stacks[i].show_stack(at, count, lift, scale_factor)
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
				_clear_motion()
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
			_purchase(i, _spot(i) + p - _start)
		elif p.distance_to(_start) < 10.:
			if selected == i:
				_purchase(i, _spot(i))
			else:
				selected = i
				receipt = "再点一次筹码，或把它推向上方的物资牌。"
				g.sound.play("place")
		else:
			_retract(i, p)
		_update()
		return true
	return false


func _retract(i: int, p: Vector2) -> void:
	_cancelled = i
	_time = 0.
	_origin = _spot(i) + p - _start
	selected = -1
	receipt = "筹码已收回。推向同一列的物资牌即可成交。"
	set_process(true)


func cancel_drag() -> void:
	if dragging >= 0:
		_retract(dragging, _pointer)
	dragging = -1
	selected = -1
	_update()


func choose(i: int) -> void:
	if dragging >= 0 or dealing >= 0:
		return
	if v.stores[i] == 1:
		if v.use_store(i):
			_clear_motion()
			selected = -1
			_returning = i
			set_process(true)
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
	_clear_motion()
	dealing = i
	selected = -1
	_origin = at
	receipt = v.note + ("  点手中的牌打出，收回筹码。" if v.can_use_store(i) else "  留在舱中，需要时再打出。")
	if not practice:
		g.message = v.note
		g.story.note(v.note)
		g._refresh()
	g.sound.play("coin")
	set_process(true)


func _process(dt: float) -> void:
	var last := _time
	_time += dt
	if dealing >= 0 and last < .29 and _time >= .29:
		g.sound.play("card")
	if _returning >= 0 and last < .36 and _time >= .36:
		g.sound.play("coin")
	var end := DEAL_END if dealing >= 0 else (PLAY_END if _returning >= 0 else RESET_END)
	if _time >= end:
		_clear_motion()
	_update()


func _bolt(h, p: Vector2) -> void:
	h.draw_circle(p + Vector2(0, 1), 6., Color("23130d"), true, -1., true)
	h.draw_circle(p, 5., EDGE, true, -1., true)
	h.draw_circle(p - Vector2(1, 1), 3.8, GOLD, true, -1., true)
	h.draw_line(p - Vector2(2, 2), p + Vector2(2, 2), INK, 1.7, true)


func _board(h) -> void:
	var panel := Rect2(230, 55, 1140, 887)
	h._box(Rect2(228, 63, 1156, 903), Color("100b09a8"), Color.TRANSPARENT, 23)
	h._box(panel.grow(8), Color("452115"), Color("22140c"), 19, 3)
	h._box(panel.grow(5), Color("8b4823"), Color("c68242"), 16, 2)
	h.draw_texture_rect_region(WOOD, panel, Rect2(201, 0, 1140, 887), Color("ccaa91"))
	h._box(panel.grow(-8), Color.TRANSPARENT, Color("e4a75caa"), 13, 2)
	var mat := panel.grow(-20)
	h._box(mat.grow(4), Color("311508"), Color("b3763d"), 18, 2)
	h._box(mat, FELT, Color("062b27"), 14, 5)
	h.draw_texture_rect(_grain, mat.grow(-5), false, Color("7fbd9e25"))
	h._box(mat.grow(-10), Color.TRANSPARENT, Color("c3ae70a3"), 10)
	for x in [244, 1356]:
		for y in [69, 928]:
			_bolt(h, Vector2(x, y))
	# Recessed walnut rail for three stacks, with a brass lip front and back.
	var rail := Rect2(272, 524, 1056, 244)
	h._box(Rect2(274, 532, 1056, 244), Color("051b1abe"), Color.TRANSPARENT, 18)
	h._box(rail.grow(4), Color("402111"), Color("1e140f"), 16, 2)
	h.draw_texture_rect_region(WOOD, rail, Rect2(190, 134, 1280, 272), Color("cca787"))
	h._box(rail, Color("371b135a"), EDGE, 10, 3)
	h._box(rail.grow(-7), Color.TRANSPARENT, Color("cc9153bf"), 6)
	for x in [290, 1310]:
		for y in [542, 750]:
			_bolt(h, Vector2(x, y))
	for x in [624, 976]:
		h.draw_line(Vector2(x, 539), Vector2(x, 754), Color("28100bb2"), 4.)
		h.draw_line(Vector2(x + 2, 539), Vector2(x + 2, 754), Color("d997586b"), 2.)


func _well(h, i: int, active: bool) -> void:
	var p := _spot(i) - Vector2(0, 16)
	h.draw_set_transform(p, 0., Vector2(1., .69))
	h.draw_circle(Vector2(0, 5), 115., Color("32190c"), true, -1., true)
	h.draw_circle(Vector2.ZERO, 114., GOLD if active else Color("b7854a"), true, -1., true)
	h.draw_circle(Vector2.ZERO, 109., Color("061f1e"), true, -1., true)
	h.draw_circle(
		Vector2(0, 5), 104., Color("10413b") if active else Color("10312d"), true, -1., true
	)
	h.draw_circle(
		Vector2(0, 4), 97., Color("ebc682a3") if active else Color("bead7177"), false, 1.8, true
	)
	h.draw_set_transform(Vector2.ZERO)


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
	var half := r.size * .5
	h.draw_set_transform(r.get_center() - half.rotated(roll), roll)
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
		h._diamond(Vector2(x, 33), 6, GOLD)
		h._diamond(Vector2(x, 33), 3, ink)
	_picture(h, i, Rect2(12, 59, 246, 147))
	h._line(25, 211, 220, EDGE)
	h._diamond(Vector2(135, 211), 5, ink)
	h._center(Rect2(10, 215, 250, 37), EFFECT[i], 19, INK, true)
	var strip := Rect2(15, 257, 240, 37)
	var text := "占舱 %d 格 · 每航次限换 1 张" % (i + 1)
	if held:
		text = "打出 · 收回 %d 枚" % (i + 1) if usable else ["补给已满", "船体完好", "已经装备"][i]
	elif dealing == i:
		text = "已换得  ·  占舱 %d 格" % (i + 1)
	elif not v.can_exchange(i):
		text = "舱位不足"
	elif dragging == i:
		text = "松手换牌" if ready else "推到这里"
	elif selected == i and dragging < 0:
		text = "点此成交"
	var strong := usable or ready or (selected == i and dragging < 0)
	h._box(strip, (WINE if usable else Color("175c50")) if strong else Color("e2be7c8e"), EDGE, 3)
	h._center(strip, text, 19, PAPER if strong else INK, true)
	h.draw_set_transform(Vector2.ZERO)


func _header(h) -> void:
	h._type(288, 133, "试推筹码" if practice else "物资交易盘", 32, BRIGHT, 197, 0, true)
	var first: int = v.loot + v.reserved()
	var chosen := dragging if dragging >= 0 else selected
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


func _column(h, i: int) -> void:
	var r := _offer(i)
	var slot := _rack(i)
	var key := "store%d" % i
	var stack := "stack%d" % i
	var active: bool = (
		dragging == i or (dragging < 0 and (selected == i or h.hover in [key, stack]))
	)
	var held: bool = v.stores[i] == 1
	var label := Rect2(slot.position.x, slot.end.y - 55, 270, 44)
	_well(h, i, active)
	if v.stores[i] == 0:
		_card(h, i, r, false, active)
		if v.can_exchange(i):
			h.hits[key] = r
			h.hits[stack] = slot
			var text := ("↑  推出 %d 枚" if active else "↑  报价 %d 枚") % (i + 1)
			h._center(
				Rect2(label.position + Vector2(1, 2), label.size), text, 21, Color("1f0c05"), true
			)
			h._center(label, text, 21, Color.WHITE if active else BRIGHT, true)
		else:
			h._center(slot, "还差 %d 格空舱" % (i + 1 - v.free_slots()), 20, PAPER, true)
		return
	h._box(r, Color("042a2773"), Color("d8c28c5c"), 14, 2)
	_picture(h, i, Rect2(r.position + Vector2(36, 26), Vector2(198, 120)), Color("efe9c687"))
	var stamp: String = (
		("已入舱 · 占 %d 格" % (i + 1)) if held else ("防护生效" if i == 2 and v.guard else "已使用")
	)
	h._center(
		Rect2(r.position + Vector2(4, 152), Vector2(262, 50)),
		stamp,
		23,
		BLUE if held else GOLD,
		true
	)
	if dealing == i:
		var u := smoothstep(.26, DEAL_END, _time)
		var bow := sin(PI * u)
		var at := r.position.lerp(_hand(i).position, u) + Vector2(14., 10.) * bow
		_card(h, i, Rect2(at, r.size), u > .6, false, .079 * bow)
	elif held:
		_card(h, i, _hand(i), true, active)
		if v.can_use_store(i):
			h.hits[key] = _hand(i)
	else:
		h._center(slot, "本航次已换过", 20, PAPER, true)


func _hint() -> String:
	if dragging >= 0:
		var title: String = v.STORE_TITLES[dragging]
		if _targeted(dragging):
			return (
				"松手换取%s  ·  空舱 %d → %d 格  ·  Esc 取消"
				% [title, v.free_slots(), v.free_slots() - dragging - 1]
			)
		return "向上推到「%s」再松手  ·  松在其他位置或按 Esc 收回筹码" % title
	if receipt:
		return receipt
	if not v.stores.has(0):
		return "本航次已换齐三种物资。" + ("点手中可用的牌打出，收回筹码。" if v.reserved() else "")
	if not v.can_exchange(v.stores.find(0)):
		return "空舱不足，打出物资牌可以收回筹码。" if v.reserved() else "剩余空舱不够换取物资。"
	var pool := "三种报价共用" if v.stores.count(0) == 3 else "还可用"
	return "%s %d 枚空舱筹码。把一摞推到正上方的牌上，或先点牌再点筹码。" % [pool, v.free_slots()]


func draw(h) -> void:
	_board(h)
	_header(h)
	for i in 3:
		_column(h, i)
	h.draw_texture_rect(_glass.get_texture(), Rect2(0, 0, 1600, 1000), false)
	h._center(Rect2(285, 785, 1030, 38), _hint(), 20, BRIGHT if dragging >= 0 else PAPER)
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
