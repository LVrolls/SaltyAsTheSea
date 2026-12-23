extends RefCounted
## Drag a single counter, trade a batch at the posted rate with Shift,
## or drop a matching counter on a waybill to deliver its whole manifest.
const Freight = preload("res://game/freight.gd")
const Market = preload("res://game/canal_market.gd")
const Waterways = preload("res://game/waterways.gd")
const Surface = preload("res://ui/market_surface.gd")
const INK := Color("193636")
const RED := Color("9b371f")
const GREEN := Color("136052")
const PAPER := Color("ffedc6")
const GOLD := Color("ffcf79")
const SHADE := Color("1a0b0866")
const PANEL := Rect2(75, 161, 1450, 785)
const RAIL := Rect2(130, 611, 1340, 226)
const STALLS := Rect2(128, 246, 1344, 324)
const FLIGHT := &"river_shop_flight"

# Small engraved trade signs. Cache the impressions once at double size.
const PLATE := """<svg xmlns="http://www.w3.org/2000/svg" width="120" height="92"
	fill="none" stroke="#18333d" stroke-width="2.2"
	stroke-linejoin="round" stroke-linecap="round">
	<circle cx="60" cy="44" r="36" fill="#dfab52" stroke="none"/>
	<path fill="#18333d" stroke="none"
	d="M4 80l24-6h65l23 6-20 2 7 3-47 4-35-4 10-2z"/>
	%s</svg>"""
static var _plates: Array[Texture2D] = []


static func _piece(i: int) -> Vector2:
	return Vector2(198 + 270 * i, 316)


static func _slot(i: int) -> Vector2:
	return Vector2(780 + 51 * i, 61)


static func _ticket(i: int) -> Rect2:
	return Rect2(154 + i * 657, 630, 634, 184)


static func _goods(i: int) -> Rect2:
	return Rect2(_piece(i) - Vector2(48, 50), Vector2(219, 98))


static func pick(r, at: Vector2) -> bool:
	var n := 0
	var quotes := Market.market(r.state)
	for i in quotes.size():
		var q: Dictionary = quotes[i]
		if q.can_buy and _goods(i).has_point(at):
			r.holding = "buy%d" % i
			return true
		for k in q.count:
			if q.can_sell and at.distance_to(_slot(n)) <= 27:
				r.holding = "sell%d" % i
				r.grabbed = n
				return true
			n += 1
	return false


static func drop_action(r, at: Vector2) -> String:
	var id: String = r.holding
	if id.is_empty():
		return ""
	var i := int(id[-1])
	var quotes := Market.market(r.state)
	if i >= quotes.size():
		return ""
	var q: Dictionary = quotes[i]
	if id == "buy%d" % i and q.can_buy and r.Face.HOLD.has_point(at):
		return id
	if id == "sell%d" % i and q.can_sell:
		if STALLS.has_point(at):
			return id
		var orders := Market.orders(r.state)
		for j in orders.size():
			if _ticket(j).has_point(at) and orders[j].available and orders[j].need.has(q.good):
				return "fulfil%d" % j
	return ""


# Run this only after the receipt is accepted. Motion is purely visual and
# never holds up another purchase, a menu change or a save.
static func deal(h: Control, r, id: String, release := Vector2.INF, count := 1) -> void:
	var chips := []
	var n := 0
	var order := id.begins_with("fulfil")
	var i := int(id[-1])
	var need: Dictionary = Market.orders(r.state)[i].need if order else {}
	var quotes := Market.market(r.state)
	for j in quotes.size():
		var q: Dictionary = quotes[j]
		if order:
			for k in need.get(q.good, 0):
				var to := _ticket(i).position + Vector2(80 + 52 * chips.size(), 91)
				chips.append([j, _slot(n + k), to])
			n += need.get(q.good, 0)
		elif j == i:
			var buying := id.begins_with("buy")
			var first: int = n + q.count - (count if buying else 0)
			for k in count:
				var berth := _slot(first + k)
				var start := _piece(j) if buying else berth
				var finish := berth if buying else _piece(j)
				chips.append([j, release if release.is_finite() else start, finish])
		n += q.count
	var motion := {"chips": chips, "progress": 0., "step": r.state.step, "batch": count > 1}
	h.set_meta(FLIGHT, motion)
	var tween := h.create_tween()
	tween.tween_method(
		func(t: float):
			motion.progress = t
			h.queue_redraw(),
		0.,
		1.,
		.19 if release.is_finite() and not order else .28 + .035 * (count - 1)
	)


static func _animate(h, r) -> void:
	var flight: Dictionary = h.get_meta(FLIGHT, {})
	if flight.is_empty() or flight.progress >= 1. or flight.step != r.state.step:
		return
	var stagger := .075 if flight.batch else 0.
	var length: float = 1. - stagger * (flight.chips.size() - 1)
	for i in flight.chips.size():
		var chip: Array = flight.chips[i]
		var t := smoothstep(i * stagger, i * stagger + length, flight.progress)
		if t <= 0. or t >= 1.:
			continue
		var from: Vector2 = chip[1]
		var height := minf(46., from.distance_to(chip[2]) * .16)
		var at := from.lerp(chip[2], t) - Vector2(.65, 1.) * height * sin(PI * t)
		_token(h, r, at, chip[0], 24. + 9. * sin(PI * t))


static func _token(h, r, p: Vector2, i: int, radius: float) -> void:
	var tint: Color = r.Face.COLORS[i].darkened(.18 if i == 3 else .05)
	var unit := radius / 24.
	h.draw_set_transform(p, 0., Vector2.ONE * unit)
	h.draw_circle(Vector2(2, 5), 25, SHADE, true, -1., true)
	r.Face._counter(h, Vector2.ZERO, r.rules.GOODS[i], tint)
	h.draw_arc(Vector2.ZERO, 23.5, PI, 1.87 * PI, 38, Color("ffeeb7"), 1.6, true)
	h.draw_arc(Vector2.ZERO, 21., .14, 2.55, 38, tint.darkened(.45), 1.1, true)
	for k in 20:
		var axis := Vector2.from_angle(k * TAU / 20.)
		h.draw_line(axis * 19.4, axis * 21.3, Color("fff5c083"), .9, true)
	h.draw_set_transform(Vector2.ZERO)


static func _comparison(r, orders: Array, hover: String) -> int:
	# Looking at a bill temporarily quotes that quay, without changing course.
	for i in orders.size():
		var o: Dictionary = orders[i]
		if hover in ["goto%d" % o.to, "bill%d" % i] and not o.done and not o.late:
			return o.to
	if r.dest >= 0 and r.dest < 10 and r.dest != r.state.step % 10:
		return r.dest
	var best := -1
	var price := -1
	for o in orders:
		if not o.done and not o.late and o.to != r.state.step % 10 and o.pay > price:
			best = o.to
			price = o.pay
	return best


static func _paper(h, area: Rect2, color: Color, hot: bool) -> void:
	h._box(Rect2(area.position + Vector2(4, 8), area.size).grow(2), SHADE, Color.TRANSPARENT, 9)
	h._box(Rect2(area.position + Vector2(1, 4), area.size), Color("b47c3e"), INK, 7)
	h._box(area, PAPER.lightened(.21) if hot else PAPER, Color("fff4d2"), 6, 2)
	h.draw_texture_rect_region(
		Surface.WOOD, area.grow(-4), Rect2(area.position * .5, area.size), Color("bf863919")
	)
	h._box(area.grow(-6), Color.TRANSPARENT, color, 4, 2 if hot else 1)
	if hot:
		h._box(area.grow(3), Color.TRANSPARENT, GOLD, 9, 3)


static func _rivet(h, p: Vector2) -> void:
	h.draw_circle(p + Vector2(1, 2), 7, SHADE, true, -1., true)
	h.draw_circle(p, 6, Color("5f3316"), true, -1., true)
	h.draw_circle(p, 4.5, Color("de9b49"), true, -1., true)
	h.draw_circle(p - Vector2(1, 1), 3.5, GOLD, true, -1., true)
	h.draw_line(p + Vector2(-2, 2), p + Vector2(2, -2), INK, 1.6, true)


# A warning is for a single sale at this price. A spare bag can still
# be traded freely, and a completed or unreachable order has no claim.
static func _needed_for(r, good: String) -> int:
	var s: Dictionary = r.state
	if not s.cargo[good]:
		return -1
	var match_id := -1
	for i in r.bills.size():
		var o: Dictionary = r.bills[i]
		if o.done or o.late or s.cargo[good] > o.need.get(good, 0):
			continue
		if s.river.clock + _distance(s, o.to) > o.time:
			continue
		if i == r.express:
			return i
		if match_id < 0 or o.missing.is_empty():
			match_id = i
	return match_id


static func _tag(h, r, i: int, q: Dictionary, there: Dictionary) -> void:
	var pos := _piece(i)
	var x := int(pos.x) - 62
	var tag := Rect2(x, 255, 248, 307)
	var buy := "buy%d" % i
	var sell := "sell%d" % i
	var handle := "goods%d" % i
	var hot: bool = h.hover in [buy, sell, handle] or r.holding == sell
	var accent := GREEN if q.low else (RED if q.high else Color("956935"))
	_paper(h, tag, accent, hot)
	_rivet(h, Vector2(x + 124, 268))
	_picture(h, i, Vector2(x + 149, 319))
	if q.low or q.high:
		var flag := Rect2(x + 199, 255, 33, 61)
		h._box(flag, accent, GOLD, 1)
		h._type(x + 200, 280, "特" if q.low else "紧", 19, PAPER, 31, 1, true)
		h._type(x + 200, 303, "产" if q.low else "俏", 19, PAPER, 31, 1, true)
	if q.can_buy:
		h.hits[handle] = _goods(i)
	if r.holding == buy:
		h.draw_circle(pos, 35, Color("77422b26"), true, -1., true)
		h.draw_arc(pos, 35, 0, TAU, 44, accent, 1.4, true)
	else:
		_token(h, r, pos + Vector2.UP * (5 if hot else 0), i, 37.)
	var stock := "高价收 %d 件" % q.demand if q.high else "摊上 %d" % q.stock
	h._type(
		x + 13, 383, "%s    ·    舱里 %d" % [stock, q.count], 20, RED if q.high else INK, 222, 1, true
	)
	var tag_buy := Rect2(x + 15, 397, 218, 51)
	var tag_sell := Rect2(x + 15, 455, 218, 51)
	if q.stock == 0:
		var empty := "收足后每件 %d 文" % q.base_sell if q.high else "无货可买"
		h._box(tag_buy, Color("bf88361c"), Color("b9925699"), 5)
		h._center(tag_buy, empty, 19, RED if q.high else INK)
	else:
		var price := "买入    %d 文" % q.buy
		if not q.can_buy and q.buy > r.state.coins:
			price = "买 %d 文  ·  差 %d 文" % [q.buy, q.buy - r.state.coins]
		h._button(buy, tag_buy, price, q.can_buy, "chosen", 22)
	var needed := _needed_for(r, q.good)
	if needed >= 0:
		var warning := "散卖 %d文 · 第%d单要用" % [q.sell, needed + 1]
		h._button(sell, tag_sell, warning, q.can_sell, "paper", 19)
	else:
		h._button(sell, tag_sell, "卖出    %d 文" % q.sell, q.can_sell, "chosen", 22)
	if there:
		var margin: int = there.sell - q.buy
		var rate := "收 %d 文" % there.sell
		if there.high:
			rate += " 限%d件" % there.demand
		var tint := GREEN if margin > 0 and q.stock else INK
		if q.stock:
			var amount := "差价 %+d" % margin if margin else "平价"
			h._type(x + 14, 539, rate, 18, tint, 135, 1, true)
			h._type(x + 152, 539, amount, 18, tint, 80, 1, true)
		else:
			h._type(x + 17, 539, rate, 19, INK, 214, 1, true)
	else:
		var status := "本埠特产" if q.low else ("高价收货" if q.high else "按件计价")
		h._type(x + 16, 539, status, 19, accent, 216, 1, true)


static func _distance(s: Dictionary, to: int) -> int:
	var reverse: bool = s.river.get("net", {}).get("reverse", false)
	return Waterways.cost(s.river.leaf, s.step % 10, to, reverse)


static func _order(h, r, i: int, o: Dictionary, places: Array, planned: String) -> void:
	var s: Dictionary = r.state
	var here: bool = s.step % 10 == o.to
	var route := "goto%d" % o.to
	var hand := "fulfil%d" % i
	var cost := _distance(s, o.to)
	var too_far: bool = s.river.clock + cost > o.time
	var closed: bool = o.late or o.done
	var ticket := _ticket(i)
	var x := int(ticket.position.x)
	var y := int(ticket.position.y)
	var hot: bool = h.hover in [route, hand, "bill%d" % i] or planned == hand
	var stamp := RED if i == 0 else GREEN
	_paper(h, ticket, stamp, hot)
	# A perforation separates the cargo manifest from the pay stub.
	for k in 18:
		var a := Vector2(x + 414, y + k * 9 + 13)
		h.draw_line(a, a + Vector2(0, 5), h.EDGE, 1.4, true)
	for offset in [0, 184]:
		h.draw_circle(Vector2(x + 414, y + offset), 9, Color("4b2613"), true, -1., true)
	h._box(Rect2(x + 17, y + 16, 38, 37), stamp, GOLD, 2)
	h._type(x + 18, y + 43, str(i + 1), 23, PAPER, 36, 1, true)
	if i == 1 and s.river.get("chartered", false):
		var paid := Freight.Charters.offer(s)
		h._type(x + 68, y + 43, "包船  ·  " + paid.name, 24, INK, 330, 0, true)
		h._line(x + 19, y + 63, 374)
		h._type(x + 22, y + 114, "已替代「%s」" % o.title, 21, INK, 374)
		h._type(x + 426, y + 76, "酬  %d 文" % paid.pay, 28, stamp, 188, 1, true)
		h._type(x + 426, y + 131, "已 交 割", 22, stamp, 188, 1, true)
		return
	var port: String = places[s.river.leaf * 10 + o.to]
	h._type(x + 68, y + 43, "%s   ·   %s" % [o.title, port], 24, INK, 330, 0, true)
	h._line(x + 19, y + 63, 374)
	h._type(x + 20, y + 105, "备货", 18, INK, 49)
	var p := x + 100
	for good in o.need:
		var count: int = o.need[good]
		var packed: int = count - o.missing.get(good, 0) if not o.done else count
		_token(h, r, Vector2(p, y + 97), r.rules.GOODS.find(good), 20.)
		h._type(
			p + 25,
			y + 105,
			"%d/%d" % [packed, count],
			22,
			GREEN if packed == count else RED,
			60,
			0,
			true
		)
		p += 106
	h._line(x + 19, y + 130, 374)
	var timing := "已到埠" if here else "船程 %d 刻" % cost
	if not closed and too_far:
		timing = "船程 %d 刻，赶不上" % cost
	elif not closed and not here and s.river.clock + cost == o.time:
		timing += "，正好"
	h._type(
		x + 20,
		y + 162,
		"限第 %d 刻    ·    %s" % [o.time, timing],
		19,
		RED if too_far and not closed else INK,
		376,
		0,
		true
	)
	h._type(x + 426, y + 51, "酬  %d 文" % o.pay, 28, stamp, 188, 1, true)
	var trust := "信义 +%d" % o.rep if o.rep else "现钱结清"
	var local: Dictionary = r.local_lots[i]
	if local:
		h._button(
			"local%d" % i,
			Rect2(x + 432, y + 62, 181, 49),
			"本埠装齐 %d 文" % local.cost,
			local.cost <= s.coins,
			"paper",
			18
		)
	else:
		h._type(x + 426, y + 85, trust, 20, INK, 188, 1)
	var action := Rect2(x + 432, y + 115, 181, 49) if local else Rect2(x + 432, y + 104, 181, 57)
	if closed:
		var tint := RED if o.late else GREEN
		h.draw_set_transform(action.get_center(), -.073)
		var mark := Rect2(-66, -23, 132, 46)
		h._box(mark, Color.TRANSPARENT, tint, 2, 3)
		h._box(mark.grow(-5), Color.TRANSPARENT, tint, 2)
		h._center(mark, "已 交 割" if o.done else "已 逾 期", 21, tint, true)
		h.draw_set_transform(Vector2.ZERO)
	elif o.available:
		h._button(hand, action, "整单交货", true, "action", 21)
	else:
		# The manifest still previews the buyer for free. Only the separate
		# priced stub (or its numbered key) may authorise loading a lot.
		if not here:
			h.hits[route] = Rect2(ticket.position, Vector2(413, ticket.size.y))
		var lot: Dictionary = r.supplies[i]
		var label := "看送货航线"
		var active := true
		if too_far:
			label = "已赶不上"
			active = false
		elif r.space_needed(o) > Market.capacity(s):
			label = "先送客" if r.guest and r.load_size(o) > Market.capacity(s) else "先腾舱"
			active = false
		elif lot:
			if lot.at != s.step % 10:
				var full: bool = lot.items.size() == r.space_needed(o) - r.rules.used(s)
				label = (
					"去%s %d 文" % [r.place(lot.at), lot.cost] if full else "去%s先备货" % r.place(lot.at)
				)
			elif lot.cost > s.coins:
				label = "差 %d 文" % (lot.cost - s.coins)
				active = false
			else:
				label = "装%s · 花%d文" % [lot.label, lot.cost]
		elif o.missing:
			label = "已断货"
			active = false
		var style := "action" if o.missing.is_empty() else "chosen"
		h._button("bill%d" % i, action, label, active, style, 19)


static func _route_hint(r, i: int, buyer: bool) -> String:
	var s: Dictionary = r.state
	var o: Dictionary = r.bills[i]
	if s.river.clock + _distance(s, o.to) > o.time:
		return "直达也赶不上这单。上方是散货收价。"
	if buyer:
		return "只看%s航线。点右侧价签备货或安排送货。" % r.place(o.to)
	if o.missing.is_empty():
		return "看去%s的航线。按空格开船，到埠交货。" % r.place(o.to)
	var lot: Dictionary = r.supplies[i]
	if lot and lot.at != s.step % 10:
		return "%s可装%s，需 %d 文。靠岸再买。" % [r.place(lot.at), lot.label, lot.cost]
	if lot:
		return "只补%s，共 %d 文。装好后回河图。" % [lot.label, lot.cost]
	return "这批货已断市。看看工坊和拍场。"


static func _guide(h, r, orders: Array, planned := "") -> String:
	var s: Dictionary = r.state
	for i in orders.size():
		var o: Dictionary = orders[i]
		if "fulfil%d" % i in [h.hover, planned]:
			var list := PackedStringArray()
			for good in o.need:
				list.append("%s %d 件" % [good, o.need[good]])
			var credit := "，信义 +%d" % o.rep if o.rep else ""
			return "交出%s。整单收 %d 文%s。" % ["、".join(list), o.pay, credit]
		if h.hover == "local%d" % i and r.local_lots[i]:
			return "本埠装齐，回河图看去%s的航线。按空格才开船。" % r.place(o.to)
		if h.hover in ["goto%d" % o.to, "bill%d" % i]:
			return _route_hint(r, i, h.hover.begins_with("goto"))
	var action: String = r.holding if r.holding else h.hover
	if action.begins_with("sell"):
		var good: String = r.rules.GOODS[int(action[-1])]
		var needed := _needed_for(r, good)
		if needed >= 0:
			var o: Dictionary = orders[needed]
			return "这件%s可交「%s」。整单酬 %d 文，散卖后需补货。" % [good, o.title, o.pay]
	for o in orders:
		if o.available:
			return "拖一枚所需货筹到货单上，整单交货。"
	for i in orders.size():
		var o: Dictionary = orders[i]
		if not o.done and o.missing.is_empty() and s.river.clock + _distance(s, o.to) <= o.time:
			return "「%s」已备齐，按 %d 看航线。交货收 %d 文。" % [o.title, i + 1, o.pay]
	if r.rules.used(r.state) == Market.capacity(r.state):
		return "货舱已满。把舱内货筹拖回摊位，卖出一件。"
	return "货筹拖进舱买入，拖回摊位卖出。也可点价签。"


static func _drag(h, r, quotes: Array, orders: Array, target: String) -> void:
	var i := int(r.holding[-1])
	var q: Dictionary = quotes[i]
	var buying: bool = r.holding.begins_with("buy")
	var area: Rect2 = r.Face.HOLD if buying else STALLS
	var hint := "拖到货舱买入" if buying else "拖回摊位卖出"
	if target.begins_with("fulfil"):
		var ticket := int(target[-1])
		area = _ticket(ticket)
		hint = "松手交整单   +%d 文" % orders[ticket].pay
	elif not target.is_empty():
		hint = (
			("松手买%s   -%d 文" % [q.good, q.buy]) if buying else ("松手卖%s   +%d 文" % [q.good, q.sell])
		)
	elif not buying:
		for j in orders.size():
			var o: Dictionary = orders[j]
			if o.available and o.need.has(q.good):
				h._box(_ticket(j).grow(4), Color.TRANSPARENT, h.FOAM, 9, 3)
			elif _ticket(j).has_point(r.pointer):
				hint = o.reason if o.reason else "这张货单不收" + q.good
	var ready := not target.is_empty()
	h._box(area, Color("ffd06513"), GOLD if ready else h.FOAM, 10, 4)
	var point: Vector2 = r.pointer.clamp(Vector2(37, 37), Vector2(1563, 956))
	var y := point.y + 48 if point.y < 880 else point.y - 95
	var label := Rect2(clampf(point.x - 116, 8, 1360), y, 232, 46)
	h._box(label, RED if target.begins_with("fulfil") else h.INK, GOLD, 7, 2)
	h._center(label, hint, 20, PAPER, true)
	_token(h, r, point, i, 32.)


static func draw(h, r) -> void:
	var s: Dictionary = r.state
	var quotes := Market.market(s)
	var orders := Market.orders(s)
	var places: Array = r.rules.places(s)
	var planned := drop_action(r, r.pointer)
	var target := _comparison(r, orders, h.hover)
	var remote: Array = Market.market(s, target) if target >= 0 else []
	h.draw_rect(Rect2(0, 133, 1600, 867), Color("180d0a67"))
	Surface.draw(h, PANEL, PANEL.grow(-22), RAIL)
	h._type(141, 234, r.stop.place + "  ·  集市", 31, GOLD, 289, 0, true)
	var note := "本埠行价    ·    卖出的货不再上架"
	if target >= 0:
		var place: String = places[s.river.leaf * 10 + target]
		note = "散货比价    ·    %s收价  −  本埠买价" % place
	h._type(432, 230, note, 20, PAPER, 412, 1, true)
	var shift := Rect2(886, 200, 73, 38)
	h._box(shift, Color("112f30"), h.EDGE, 5, 1)
	h._center(shift, "Shift", 20, GOLD, true)
	h._type(966, 227, "+ 点击价签，按现价批量买卖", 19, PAPER, 268)
	if r.bid_quotes and r.fair_draft.has("sale") and not r.Fair.done(s):
		h._button("fair", Rect2(1250, 196, 210, 49), "回竞拍桌  T", true, "chosen", 20)
	else:
		h._button("back", Rect2(1250, 196, 210, 49), "回河图  E", true, "paper", 21)
	var n := 0
	for i in quotes.size():
		_tag(h, r, i, quotes[i], remote[i] if remote else {})
		for k in quotes[i].count:
			h.hits["cargo%d" % n] = Rect2(_slot(n) - Vector2(26, 26), Vector2(52, 52))
			n += 1
	h._type(
		143,
		600,
		"限时货单    ·    本段余 %d 刻" % maxi(0, Freight.BELLS - s.river.clock),
		21,
		GOLD,
		525,
		0,
		true
	)
	var tip := "指向货单比价  ·  外埠先看航线，到埠再买"
	if (
		s.step == 1
		and s.river.net.lap == 0
		and s.cargo["盐"] > 0
		and not r.bills[0].done
		and not r.bills[0].late
		and s.river.clock + r.distance(1, r.bills[0].to) <= r.bills[0].time
	):
		tip = (
			"留两包交单得 %d 文和 1 信义 · 鱼鲞街竞拍同价优先" % r.bills[0].pay
			if s.cargo["盐"] >= 2
			else "还差一包盐才能交单。散卖不扣信义。"
		)
	elif s.step == 0 and r.salt_offer():
		tip = "银鱼汊收盐  ·  " + r.salt_buyers()
	elif orders.all(func(o): return o.done or o.late):
		tip = "本段货单已结束，仍可买卖散货。"
	h._type(730, 599, tip, 19, PAPER, 724, 2)
	for i in orders.size():
		_order(h, r, i, orders[i], places, planned)
	h._box(Rect2(135, 855, 1330, 49), Color("0b332e"), h.EDGE, 7)
	h._type(152, 887, "回执", 20, GOLD, 61, 0, true)
	h._type(218, 887, r.notice if r.notice else "买卖当场结清。", 19, PAPER, 572)
	h._type(821, 887, _guide(h, r, orders, planned), 19, h.FOAM, 620, 2, true)
	if r.holding:
		_drag(h, r, quotes, orders, planned)
	else:
		_animate(h, r)


static func _picture(h, i: int, point: Vector2) -> void:
	if _plates.is_empty():
		for plate in _cuts():
			var image := Image.new()
			image.load_svg_from_string(PLATE % plate, 2.)
			image.generate_mipmaps()
			_plates.append(ImageTexture.create_from_image(image))
	h.draw_texture_rect(_plates[i], Rect2(point - Vector2(60, 46), Vector2(120, 92)), false)


static func _cuts() -> Array:
	return [
		# Rice sack, with two ears of grain.
		"""<path fill="#ffce75" d="M44 69L16 22Q15 34 26 38Q28 50 39 54
		M31 48Q14 50 9 39Q28 39 31 48M26 37Q23 26 28 19Q34 32 26 37
		M18 26Q9 22 10 12Q18 14 18 26M39 55Q32 36 39 31Q43 49 39 55"/>
		<path fill="#fff0c6" d="M52 26L42 9 53 12 61 4 67 12 81 9 72 28
		Q102 51 94 69L101 77Q61 88 24 76L30 69Q24 53 52 26Z"/>
		<path fill="#d48b3b" stroke="none"
		d="M70 31Q98 56 90 70L96 76Q56 84 32 76L68 69Q83 60 70 31"/>
		<path stroke-width="1.5" d="M54 24L51 16M62 22L65 16M43 44L52 33
		M41 56L52 40M71 37L78 47M88 65L84 72M80 64L77 72"/>
		<path fill="#ce4829" d="M48 24Q59 20 75 24L74 31Q61 28 48 31Z
		M67 26Q84 10 92 20T67 26Q78 29 88 40"/>
		<path fill="#dfab52" d="M40 62L49 56 54 59 64 53 72 56 78 69
		62 75 35 72Z"/>
		<path stroke-width="3" stroke="#fff4ce" d="M46 65L49 63M56 69L59 67
		M55 62L57 63M63 59L66 60M69 68L71 65M40 70L43 69M62 71L65 72"/>""",
		# Indigo bolts with patterned selvedges.
		"""<path fill="#bf5931" d="M13 59L74 43 105 54 103 74 41 85 12 71Z"/>
		<path fill="#ffdb8c" d="M42 70L105 54 103 74 41 85Q33 78 42 70Z"/>
		<path stroke-width="1.5" d="M46 74L98 63M43 79L98 69M14 66L32 74"/>
		<path fill="#346080" d="M13 42L76 25 107 39 105 57 39 71 11 56Z"/>
		<path fill="#89c5bd" d="M44 56L107 39 105 57 39 71Q34 61 44 56Z"/>
		<path stroke-width="1.5" d="M43 64L99 50M16 51L32 59"/>
		<path fill="#346080" d="M16 23L78 9 104 22 105 42 42 56 13 43Q8 34 16 23Z"/>
		<path fill="#5089a1" d="M16 23L78 9 104 22 43 38Z"/>
		<path fill="#fff1cd" d="M43 38L104 22 105 42 42 56Q35 47 43 38Z"/>
		<path stroke-width="1.4" d="M51 44L100 32M46 49L84 40M17 30L36 39"/>
		<path stroke="#f5d792" stroke-width="1.6"
		d="M16 39L22 36 25 43 31 40 34 47M32 23L39 19 47 21 42 26Z
		M51 17L60 14 68 16 60 20Z"/>
		<path fill="#b73622" d="M29 19L39 17 68 32 65 80 55 82 58 35Z"/>
		<path d="M33 19L61 33 59 79" stroke="#f5b45f" stroke-width="1.7"/>""",
		# Tea jar with fresh leaves and a folded paper seal.
		"""<path fill="#267364" d="M36 21L76 21 90 33 88 74Q65 86 24 75L22 32Z"/>
		<path fill="#183e42" stroke="none" d="M74 24L88 34 86 73Q77 78 53 78
		L66 73 69 32Z"/>
		<path fill="#efac56" d="M31 11Q54 3 82 11L82 24Q55 31 31 23Z"/>
		<path d="M31 12Q54 19 82 12M24 35Q50 42 88 34M24 70Q48 77 87 69"/>
		<path d="M35 18L35 21M40 19L40 22M45 20L45 23M50 20L50 23
		M72 19L72 22M77 18L77 21" stroke-width="1.4"/>
		<path d="M30 39L31 60M35 45L36 52" stroke="#a2d2aa"/>
		<path fill="#ffefbf" d="M43 31L62 32 62 69 43 68Z"/>
		<path fill="#bc4227" d="M53 39L59 47 53 54 46 47Z"/>
		<path d="M48 60L56 60M48 64L54 64" stroke-width="1.4"/>
		<path fill="#81a640" d="M72 80Q57 60 69 40Q86 57 72 80Z
		M75 79Q77 50 111 44Q104 76 75 79Z"/>
		<path d="M69 85L98 56M86 70L89 59M92 64L101 63M72 79L69 53"
		stroke-width="1.7"/>""",
		# A salt pan, crystals and a small wooden scoop.
		"""<path fill="#f7f7dd" d="M16 47L29 35 38 33 50 15 54 18 61 9 75 22
		81 23 97 41 102 52 24 57Z"/>
		<path fill="#90bac3" stroke="none"
		d="M30 41L39 35 50 19 42 36 48 42 53 34 54 48 77 48 61 14
		76 26 81 26 98 46 93 53 24 53Z"/>
		<path stroke-width="1.5" d="M43 28L45 30M54 26L55 28M62 18L64 20
		M58 41L64 33 68 37M71 28L77 35M33 38L35 40"/>
		<path fill="#307580" d="M9 43Q57 55 108 42Q107 62 77 75L75 82 39 82
		37 75Q12 63 9 43Z"/>
		<path fill="#fff7dc" d="M12 50Q54 63 106 49L102 57Q56 71 16 57Z"/>
		<path d="M37 75Q57 78 77 75M30 54L34 61M38 56L42 63M46 57L50 64
		M55 58L59 64M64 57L68 64M73 56L77 62" stroke-width="1.5"/>
		<path fill="#ce763b" d="M59 48L73 31 91 31 108 14Q114 12 115 20L96 37
		91 46Z"/>
		<path d="M70 45L78 37 89 37M98 29L110 18" stroke="#ffdf91"/>
		<path fill="#fff7e2" d="M9 69L21 62 29 72 24 81 11 79Z
		M84 76L92 64 102 66 108 79 95 84Z"/>
		<path d="M10 69L19 73 21 63M19 73L24 81M84 76L98 75 102 67
		M98 75L95 84" stroke-width="1.5"/>""",
		# Three lashed logs, cut end facing the skipper.
		"""<path fill="#ac5328" d="M22 50L75 27Q91 23 93 42L92 59 34 77Z"/>
		<circle cx="29" cy="63" r="17" fill="#eeb466"/>
		<path fill="#be5d32" d="M43 50L96 29Q110 27 114 47L111 58 57 81Z"/>
		<path d="M50 53L101 33M77 66L106 54M94 45L103 42M62 61L80 53"
		stroke-width="1.6"/>
		<circle cx="53" cy="65" r="18" fill="#ffcd7a"/>
		<path fill="#d4793b" d="M29 23L77 6Q98 3 100 25L96 37 45 57Z"/>
		<path d="M36 27L81 11M39 34L65 24M62 40L93 29M62 45L85 37"
		stroke-width="2"/>
		<circle cx="39" cy="40" r="19" fill="#ffda8b"/>
		<g stroke-width="1.6"><circle cx="39" cy="40" r="13"/>
		<circle cx="53" cy="65" r="12"/><circle cx="39" cy="40" r="6"/>
		<circle cx="53" cy="65" r="5"/>
		<path d="M31 54Q14 58 21 69T36 71M30 60Q22 63 29 69
		M39 21L42 33M62 80L56 71"/></g>
		<path fill="#e9ba69" d="M54 14Q78 13 79 39Q94 44 89 68L81 71
		Q87 49 70 43Q72 20 46 17Z"/>
		<path stroke-width="1.6" d="M54 16Q75 19 74 41Q90 47 85 69
		M56 21L60 16M66 27L71 22M71 35L76 30M76 46L81 40M82 53L88 48M83 62L89 57"/>""",
	]
