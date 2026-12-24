extends RefCounted
## The merchant's scale and the wooden cargo tiles stay in sight at
## the top rail. The near edge holds either the letter or the day's rates.
const INK := Color("213837")
const RED := Color("8d301e")
const SEAL := Color("a43b22")
const STOCK := Color("ebd4a4")
const FACE := Color("102d36")
const COLORS := [
	Color("ac6835"), Color("385a76"), Color("326354"), Color("818789"), Color("723b29")
]

const HOLD := Rect2(750, 21, 310, 84)
const Routes = preload("res://game/river_routes.gd")
const Network = preload("res://ui/river_network.gd")
const Seals = preload("res://ui/river_seals.gd")
const GuestBook = preload("res://ui/river_guest.gd")
const Freight = preload("res://game/freight.gd")
const Market = preload("res://game/canal_market.gd")
const Quotes = preload("res://game/river_quotes.gd")
const Fair = preload("res://game/canal_fair.gd")
const Shop = preload("res://ui/river_shop.gd")
const FairFace = preload("res://ui/canal_fair.gd")


static func _counter(h, at: Vector2, label: String, tint: Color) -> void:
	h.draw_circle(at + Vector2(1, 5), 24, Color("240f06"), true, -1., true)
	h.draw_circle(at + Vector2(0, 3), 24, tint.darkened(.42), true, -1., true)
	h.draw_circle(at, 24, tint, true, -1., true)
	h.draw_arc(at, 22, 0, TAU, 48, h.GOLD, 1.5, true)
	h.draw_arc(at, 18.5, 0, TAU, 48, h.GOLD, .7, true)
	h._type(at.x - 22, at.y + 8, label, 22, h.WHITE, 44, 1, true)


static func _header(h, r) -> void:
	var s: Dictionary = r.state
	h._slip(Rect2(20, 13, 352, 102))
	var place: String = r.stop.place if not r.flying else "往 " + r.heading
	h._type(47, 58, place, 30, INK, 294, 0, true)
	var n: Dictionary = s.river.net
	var track := "第 %d 趟  ·  %s" % [n.lap + 1, "回村" if n.reverse else "去港"]
	track += "  ·  结账" if s.step == 80 else "  ·  已过 %d 刻" % s.river.clock
	h._type(48, 92, track, 19, RED, 300)
	h._box(Rect2(389, 13, 820, 102), Color("2c170f"), h.EDGE, 10, 2)
	h._box(Rect2(395, 19, 808, 90), FACE, h.EDGE, 6)
	h._type(
		414, 56, "买船折算  %d / %d 文" % [r.rules.capital(s), r.rules.PRICE], 24, h.GOLD, 281, 0, true
	)
	h._type(
		415,
		91,
		(
			"现钱%d  货抵%d  信义%d抵%d  印抵%d"
			% [
				s.coins,
				r.rules.used(s) * 2,
				s.reputation,
				maxi(0, s.reputation) * 2,
				n.seals.size() * Routes.VALUE
			]
		),
		17,
		h.WHITE,
		330
	)
	h._type(700, 66, "货舱", 19, h.FOAM, 50)
	var k := 0
	for i in 5:
		var good: String = r.rules.GOODS[i]
		for unit in s.cargo[good]:
			if r.grabbed != k:
				_counter(h, Vector2(780 + k * 51, 61), good, COLORS[i])
			k += 1
	for slot in range(k, Market.capacity(s)):
		h.draw_circle(Vector2(780 + slot * 51, 62), 23, Color("081b20"), true, -1., true)
		h.draw_arc(Vector2(780 + slot * 51, 62), 22, 0, TAU, 42, Color("987148"), 1.5, true)
	if n.guest:
		_counter(h, Vector2(780 + 51 * Market.capacity(s), 61), "客", SEAL)
	h._button(
		"market",
		Rect2(1065, 33, 123, 59),
		"收摊  E" if r.page == "market" else ("靠岸逛摊 E" if r.flying and r.dest < 10 else "集市  E"),
		s.step < 80 and (not r.flying or r.dest < 10),
		"chosen",
		19
	)
	h._button(
		"ledger",
		Rect2(1223, 22, 108, 57),
		"账本 J" if r.page != "book" else "合上 J",
		not r.flying,
		"chosen",
		18
	)
	h._button(
		"canal_close",
		Rect2(1340, 22, 231, 57),
		(
			"靠岸   空格"
			if r.flying
			else (
				("收线  Esc" if r.dest >= 0 else "泊船存档   Esc") if r.page == "landing" else "回河图   Esc"
			)
		),
		true,
		"quiet",
		18
	)
	if h.g.has_menu:
		h._button(
			"menu",
			Rect2(1340, 84, 231, 43),
			"菜单   F10" if h.g.story.inland() else "重游  ·  菜单   F10",
			true,
			"quiet",
			17
		)
	elif not h.g.story.inland():
		h._type(1345, 108, "重游 · 不动海船货款", 18, h.WHITE, 236, 1)


static func _book(h, r) -> void:
	h.draw_rect(Rect2(0, 130, 1600, 870), Color("170c065a"))
	h._slip(Rect2(156, 166, 1288, 756))
	h._type(216, 242, "逢五船  ·  往来账", 33, INK, 486, 0, true)
	h._type(
		750,
		242,
		"起本 8 文    ·    现钱 %d 文    ·    船资 %d 文" % [r.state.coins, r.rules.capital(r.state)],
		21,
		RED,
		621,
		2,
		true
	)
	h._line(212, 272, 1162)
	var first: int = r.leaf * 6
	if r.accounts.is_empty():
		h._type(216, 370, "开张以后，每笔买卖和人情都记在这里。", 24, INK, 950)
	for i in range(first, mini(first + 6, r.accounts.size())):
		var row: Dictionary = r.accounts[i]
		var y := 316 + (i - first) * 84
		h._type(218, y, row.place, 22, RED, 196, 0, true)
		h._type(427, y, row.who, 21, INK, 639, 0, true)
		h._type(
			1090,
			y,
			"%+d 文" % row.change if row.change else "—",
			22,
			RED if row.change < 0 else INK,
			115,
			2,
			true
		)
		h._type(1216, y, "余 %d" % row.money, 20, INK, 145, 2)
		h._type(219, y + 32, row.text, 19, INK, 1138)
		h._line(212, y + 48, 1162)
	var count := maxi(1, ceili(r.accounts.size() / 6.))
	h._button("older", Rect2(217, 818, 200, 58), "往前翻  ←", r.leaf + 1 < count, "quiet", 19)
	h._button("newer", Rect2(437, 818, 200, 58), "往后翻  →", r.leaf > 0, "quiet", 19)
	h._type(670, 855, "%d / %d" % [r.leaf + 1, count], 23, RED, 240, 1, true)
	h._button("back", Rect2(1142, 818, 225, 58), "回码头   J", true, "chosen", 20)


static func _label(h, where: Rect2, text: String, size: int, color: Color) -> void:
	h._box(
		Rect2(where.position + Vector2(1, 4), where.size), Color("150b07a0"), Color.TRANSPARENT, 6
	)
	h._box(where, FACE, h.EDGE, 5, 2)
	h._center(where, text, size, color, true)


static func _clock(h, r) -> void:
	var time: int = r.state.river.clock
	h._box(Rect2(16, 146, 192, 107), Color("21160f"), h.GOLD, 9, 2)
	h._box(Rect2(22, 152, 180, 95), Color("123437"), h.EDGE, 6)
	h._center(
		Rect2(22, 156, 180, 34), "余 %d 刻" % (12 - time) if time < 12 else "已入夜", 22, h.WHITE, true
	)
	for j in 12:
		var p := Vector2(39 + (j % 6) * 29, 205 + int(j / 6) * 23)
		h.draw_circle(p, 9, Color("081817"), true, -1, true)
		h.draw_arc(p, 9, 0, TAU, 28, h.EDGE, 1., true)
		if j >= time:
			h.draw_circle(p, 7, h.GOLD if j < 10 else Color("ec9063"), true, -1, true)
			h.draw_circle(p + Vector2(-2, -2), 2, h.WHITE, true, -1, true)


static func _gate_label(r) -> String:
	if r.state.river.leaf == Routes.endpoint(r.state):
		return "看%s航线" % r.sheet.outlet_label
	return "看出闸航线" if r.next_region >= 0 else "选下段商路"


static func _tabs(h, r) -> void:
	_clock(h, r)
	var s: Dictionary = r.state
	var done: bool = s.step in s.river.served
	h._tab("guide", Rect2(18, 272, 168, 53), "跑商手册  H", h.INK, 18)
	if not done:
		h._tab("deals", Rect2(18, 338, 168, 54), "找" + r.stop.speaker + "  D", Color("255452"), 19)
	if not s.river.extra:
		var active: bool = not r.letter.actions.is_empty()
		h._tab(
			"letter",
			Rect2(18, 404, 168, 57),
			"拆信  L" if not active else "回信  L",
			Color("9c411e") if active else Color("695034"),
			21
		)
	if r.rules.can_pilot(s):
		var work: String = {"tow": "牵缆", "sound": "试水", "fish": "捞货"}[r.rules.pilot_action(s)]
		h._tab("pilot", Rect2(18, 472, 168, 56), work + "  R", h.WATER, 19)
	var title := Fair.title(s)
	if title != "":
		h._tab(
			"fair",
			Rect2(1400, 162, 183, 69),
			title + "  已结" if Fair.done(s) else "副业 · " + title + "  T",
			Color("695034"),
			18
		)
	h._tab("goto10", Rect2(1400, 247, 183, 60), _gate_label(r) + "  G", Color("195457"), 21)
	h._tab("network", Rect2(1400, 322, 183, 60), "商路图  N", Color("903f25"), 21)
	if r.can_board or r.guest:
		var label: String = "捎客" if r.can_board else r.guest.name
		if r.can_board and not s.river.net.at_start:
			label = "闸口捎客"
		elif r.guest.get("call", {}):
			label = "送" + r.guest.name
		h._tab(
			"manifest",
			Rect2(1400, 397, 183, 60),
			label + "  P",
			SEAL if r.guest.get("ready", false) else h.WATER,
			20
		)
	var stamp := "船印 · 未领"
	if s.river.leaf in s.river.net.seals:
		stamp = "船印 · 已领"
	elif Routes.earns_seal(s):
		stamp = "出闸抵 15 文"
	h._tab("seals", Rect2(1400, 474, 183, 51), stamp, Color("744126"), 18)
	h.g.rack.draw(h, Rect2(10, 550, 189, 179))


# Pin a local invitation to the paid invoice. Looking at either route
# never books freight, accepts a favour or casts off.
static func _paid_slip(h, r, i: int, x: int) -> bool:
	if not r.afternoon or r.dest >= 0:
		return false
	var id := "last_call" if i == 0 else "last_trade"
	var item: Dictionary = r.afternoon.news if i == 0 else r.afternoon.sale
	if not item:
		return false
	var at: int = item.at
	var here: bool = at == r.state.step % 10
	var ink := RED if i == 0 else Color("11544f")
	var label := "顺路" if item.extra == 0 else "绕%d刻" % item.extra
	var line := ""
	var action := ""
	var title := "买家"
	if i == 0:
		title = "回信" if item.kind == "read_note" else "副业"
		line = item.label
		if item.get("effect", ""):
			line += "   " + item.effect
		action = "回信   L" if item.kind == "read_note" else "逛摊   T"
		if not here:
			action = "看%s航线" % r.place(at)
	else:
		line = (
			"%s%d  ·  买%d文，卖%d文" % [item.good, item.n, item.cost, item.total]
			if item.cost
			else "舱里%s%d  ·  收%d文" % [item.good, item.n, item.total]
		)
		action = "看买家  ·  %s" % r.place(at)
		if r.afternoon.news.get("at", -1) == at:
			label = "同趟可办"
			if item.cost:
				id = "last_join%d" % item.index
				action = "装%s%d   −%d 文   ·   空格开船" % [item.good, item.n, item.cost]
	h._type(x + 80, 799, title + "  ·  " + r.place(at), 24, INK, 242, 0, true)
	h._type(x + 323, 799, "本埠" if here else label, 20, ink, 110, 2, true)
	h._line(x + 21, 817, 411)
	h._type(x + 24, 861, line, 22, INK, 409, 0, true)
	h._button(id, Rect2(x + 24, 882, 410, 67), action, true, "paper" if i == 0 else "chosen", 21)
	return true


static func _manifest(h, r, i: int, x: int) -> void:
	var o: Dictionary = r.bills[i]
	var s: Dictionary = r.state
	var id := "bill%d" % i
	var closed: bool = o.done or o.late
	var rct := Rect2(x, 751, 457, 220)
	h._box(Rect2(x + 2, 758, 457, 220), Color("27100b"), h.EDGE, 7, 1)
	h._slip(rct)
	var tint := Color("6e6253") if closed else (RED if i == 0 else Color("11544f"))
	h._box(Rect2(x + 19, 768, 46, 43), tint, h.EDGE, 3)
	h._center(Rect2(x + 19, 767, 46, 43), str(i + 1), 23, h.WHITE, true)
	if o.done and _paid_slip(h, r, i, x):
		return
	var swapped: bool = i == 1 and s.river.chartered
	var choice: bool = i == 1 and not o.done and not r.charter.is_empty()
	var title: String = (
		"包船 · " + r.charter.name if swapped else "%s  ·  %s" % [o.title, r.place(o.to)]
	)
	var pay: int = r.charter.pay if swapped else o.pay
	h._type(x + 80, 799, title, 24, INK, 254, 0, true)
	h._type(x + 319, 799, "已收%d文" % pay if o.done else "%d 文" % pay, 23, tint, 114, 2, true)
	h._line(x + 21, 812 if choice else 822, 411)
	var y := 841 if choice else 861
	var button := Rect2(x + 27, 853, 403, 47) if choice else Rect2(x + 27, 879, 403, 67)
	if choice:
		var label: String = (
			("可领  ·  " if r.charter.ready else "看包船  ·  ")
			+ r.charter.name
			+ "   %d 文    B" % r.charter.pay
		)
		if r.charter.missed:
			label = r.charter.name + "  ·  已错过    B"
		h._button(
			"patron",
			Rect2(x + 27, 906, 403, 46),
			label,
			true,
			"action" if r.charter.ready else "paper",
			19
		)
	if swapped:
		h._type(x + 27, y, "已替代「%s」" % o.title, 21, INK, 390)
		h._center(button, "交讫   +%d 文" % pay, 23, tint, true)
		return
	var goods := PackedStringArray()
	for good in o.need:
		var held: int = s.cargo[good]
		if r.express >= 0 and r.express != i:
			held = maxi(0, held - r.bills[r.express].need.get(good, 0))
		goods.append(
			(
				"%s × %d" % [good, o.need[good]]
				if o.done
				else "%s %d/%d" % [good, mini(held, o.need[good]), o.need[good]]
			)
		)
	h._type(x + 27, y, "    ".join(goods), 21, INK, 288, 0, true)
	h._type(x + 308, y, "限第 %d 刻" % o.time, 18, tint, 122, 2)
	if closed:
		h._box(button, Color("e5cda2"), tint, 4)
		h._center(button, "交讫   +%d 文" % o.pay if o.done else "过时 · 余货可另卖", 23, tint, true)
		return
	var advice: String = r.hold_advice(i)
	if advice:
		h._box(button, Color("e5cda2"), tint, 4)
		h._center(button, advice, 20, INK, true)
		return
	var lot: Dictionary = r.supplies[i]
	var label: String
	var accent := false
	var here: int = s.step % 10
	if r.express == i:
		var turn: Dictionary = r.detour()
		if turn:
			id = "detour"
			var delay := "多 %d 刻" % turn.extra if turn.extra else "不绕路"
			label = "可选停靠  %s  ·  %s" % [r.place(turn.quay), "会误单" if turn.late else delay]
		else:
			h._center(button, "货已齐  ·  空格送货", 21, tint, true)
			return
	elif o.available:
		label = "交货   +%d 文" % o.pay
		accent = true
	elif o.missing.is_empty():
		label = "送到" + r.place(o.to)
		accent = true
	elif lot and lot.at == here:
		accent = s.coins >= lot.cost
		label = "本埠装%s   ·   花 %d 文" % [lot.label, lot.cost]
		if not accent:
			label = "差 %d 文  ·  去集市" % (lot.cost - s.coins)
	elif lot:
		var first := "先买" if lot.items.size() < r.space_needed(o) - r.rules.used(s) else "到埠买"
		label = (
			"看航线 · %s %d刻 · %s %d文" % [r.place(lot.at), r.distance(here, lot.at), first, lot.cost]
		)
		accent = r.dest < 0 and (i == 0 or r.bills[0].done or r.bills[0].late)
	else:
		h._center(button, "货已售罄  ·  看工坊或拍场", 19, RED, true)
		return
	var cost: int = r.distance(here, o.to)
	if r.space_needed(o) > Market.capacity(s):
		label = "腾出货舱  ·  去集市"
		accent = false
	if s.river.clock + cost > o.time:
		h._center(button, "赶不上了  ·  直达也要 %d 刻" % cost, 19, RED, true)
	elif r.local_lots[i]:
		var price: int = r.local_lots[i].cost
		var gap: int = price - s.coins
		var left := Rect2(button.position, Vector2(180, button.size.y))
		h._button(
			"local%d" % i,
			left,
			"本埠装齐 %d 文" % price if gap <= 0 else "本埠差 %d 文" % gap,
			gap <= 0,
			"paper",
			19
		)
		var far := Rect2(button.position + Vector2(190, 0), button.size - Vector2(190, 0))
		var full: bool = lot.items.size() == r.local_lots[i].items.size()
		var quote: String = (
			"看路 %s %d文" % [r.place(lot.at), lot.cost] if full else "看路 " + r.place(lot.at) + " 先备"
		)
		if r.stocking == i:
			h._center(far, "空格去" + r.place(lot.at), 19, tint, true)
		else:
			h._button(id, far, quote, true, "chosen", 19)
	elif r.stocking == i:
		h._center(button, "往%s  ·  空格开船" % r.place(lot.at), 21, tint, true)
	else:
		h._button(id, button, label, true, "action" if accent else "chosen", 20 if choice else 22)


static func _quotes(r, at: int) -> String:
	var parts := PackedStringArray()
	for q in Market.market(r.state, at):
		if q.low and q.stock:
			parts.insert(0, "售%s %d文 · 余%d" % [q.good, q.buy, q.stock])
		if q.high:
			parts.append("收%s %d文 · 限%d" % [q.good, q.sell, q.demand])
	return "    /    ".join(parts) if parts else "特产售罄，集市照常收货。"


# Keep the outgoing order tickets on the table. This slip is a lead
# for the next buyer, never a bid or a binding sale.
static func _auction_slip(h, r, finished: bool) -> bool:
	var s: Dictionary = r.state
	if not r.bid_quotes or r.guest.get("ready", false) or s.river.clock >= Freight.BELLS:
		return false
	var closed := Fair.done(s)
	var best := -1
	var margin := 0
	for i in r.bid_quotes.size():
		var q: Dictionary = r.bid_quotes[i]
		if closed and not q.aboard:
			continue
		if not closed and (q.count + r.rules.used(s) > Market.capacity(s) or q.sure > s.coins):
			continue
		var worth: int = q.total - q.late - (0 if closed else q.sure)
		if worth > margin:
			best = i
			margin = worth
	if best < 0:
		return false
	var pick: Dictionary = r.bid_quotes[best]
	var lead := (
		"信义 %d · 同价你先拿" % s.reputation
		if Fair.priority(s)
		else "竞拍 · 信义满 %d 同价优先" % (Fair.threshold(s.river.leaf))
	)
	if closed:
		lead = "已装船 · %s × %d" % [pick.good, pick.count]
	var where := "本埠" if not pick.cost else "%s · %d 刻" % [pick.place, pick.cost]
	var detail := "%s收%s%d件，共 %d 文" % [where, pick.good, pick.count, pick.total]
	if not closed:
		detail = (
			"%s%d件稳拍 %d 文 · %s收 %d 文" % [pick.good, pick.count, pick.sure, pick.place, pick.total]
		)
	h._type(1036, 800, lead, 23, h.WHITE, 495, 0, true)
	h._type(1036, 847, detail, 20, h.GOLD, 495)
	var label := "看四批货   T"
	if closed:
		label = "本埠卖价" if not pick.cost else "看%s航线" % pick.place
	var side: bool = finished or not r.letter.actions.is_empty()
	h._button(
		"bid_route%d" % best if closed else "view_bids",
		Rect2(1033, 882, 240 if side else 496, 66),
		label,
		true,
		"chosen",
		20
	)
	if finished:
		h._button("gate", Rect2(1284, 882, 245, 66), _gate_label(r) + "  G", true, "quiet", 19)
	elif side:
		h._button("read_note", Rect2(1284, 882, 245, 66), "回信  L", true, "quiet", 20)
	return true


static func _quay_offer(h, r, finished: bool) -> bool:
	# The same cargo may be sold now or kept for its recipient. Quote
	# only the quantity the buyer will take at the current price.
	if r.guest.get("ready", false) or r.state.river.clock >= Freight.BELLS:
		return false
	for q in Market.market(r.state):
		if not q.high or not q.can_sell:
			continue
		var n: int = mini(q.count, q.demand)
		h._type(
			1036,
			799,
			"%s货栈  ·  %s每件 %d 文" % [r.stop.place, q.good, q.sell],
			23,
			h.WHITE,
			495,
			0,
			true
		)
		var subtitle := "按高价收 %d 件，共 %d 文" % [n, n * q.sell]
		if r.salt_offer() and q.good == "盐":
			subtitle = "散卖 %d 包得 %d 文  ·  葛嫂出 %d 文换一包" % [n, n * q.sell, r.Letters.GE_PRICE]
		if not r.salt_offer() and Quotes.unpromised(r, q.good) < q.count:
			var reserved: int = q.count - Quotes.unpromised(r, q.good)
			subtitle = "已留 %d 件交单  ·  想拆单可去集市" % reserved
		h._type(1036, 846, subtitle, 19, h.GOLD, 490)
		var letter: bool = not r.letter.actions.is_empty() and not finished
		var sale := Quotes.sale(r)
		if sale and not (r.salt_offer() and sale.good == "盐"):
			var label := "卖%s%d件  +%d 文" % [sale.good, sale.count, sale.total]
			h._button(
				"quay_sale%d" % sale.index, Rect2(1033, 882, 240, 66), label, true, "chosen", 20
			)
			if finished:
				h._button(
					"gate", Rect2(1284, 882, 245, 66), _gate_label(r) + "  G", true, "quiet", 19
				)
			elif letter:
				h._button("read_note", Rect2(1284, 882, 245, 66), "回信  L", true, "quiet", 20)
			else:
				h._button("market_here", Rect2(1284, 882, 245, 66), "集市  E", true, "quiet", 20)
			return true
		h._button(
			"market_here",
			Rect2(1033, 882, 240 if letter or finished else 496, 66),
			"去集市  E",
			true,
			"chosen",
			20
		)
		if finished:
			h._button("gate", Rect2(1284, 882, 245, 66), _gate_label(r) + "  G", true, "quiet", 19)
		elif letter:
			var reply := "找葛嫂  L" if r.salt_offer() else "回信  L"
			h._button("read_note", Rect2(1284, 882, 245, 66), reply, true, "quiet", 20)
		return true
	return false


static func _sailing(h, r) -> void:
	var s: Dictionary = r.state
	var target: int = r.dest
	var here: int = s.step % 10
	var packet := Rect2(1000, 749, 562, 225)
	h._box(packet, Color("0e2e32"), h.GOLD, 10, 2)
	h._box(packet.grow(-7), Color.TRANSPARENT, h.EDGE, 5)
	if target < 0:
		var finished: bool = r.bills.all(
			func(o): return o.done or s.river.clock + r.distance(here, o.to) > o.time
		)
		if _quay_offer(h, r, finished) or _auction_slip(h, r, finished):
			return
		var caption := "点河图上的码头，自选去处"
		if r.guest.get("ready", false):
			var when := ("回村" if s.river.net.reverse else "到港") if r.guest.through else "下船"
			caption = "%s  ·  %s收 %d 文" % [r.guest.name, when, r.guest.fee]
		elif r.guest and r.guest.action:
			caption = (
				"%s  ·  %s要去%s"
				% [
					r.rules.CHAPTERS[r.guest.leaf],
					r.guest.name,
					r.rules.STOPS[r.guest.leaf * 10 + r.guest.quay][1]
				]
			)
		elif r.state.river.clock >= 12:
			caption = "天已黑，按 G " + _gate_label(r)
		elif r.afternoon:
			caption = "扣掉出闸水程，还余 %d 刻" % r.afternoon.free
		elif finished:
			caption = "本段货单已结束，还能做散货"
		else:
			for i in r.bills.size():
				var bill: Dictionary = r.bills[i]
				if bill.done or s.river.clock + r.distance(here, bill.to) > bill.time:
					continue
				var lot: Dictionary = r.supplies[i]
				if r.space_needed(bill) > Market.capacity(s):
					continue
				if lot and lot.at != here:
					caption = "%s可装%s  ·  需 %d 文" % [r.place(lot.at), lot.label, lot.cost]
				elif bill.missing.is_empty():
					caption = "第 %d 单已齐  ·  %s收货" % [i + 1, r.place(bill.to)]
				elif lot and lot.items.size() == r.space_needed(bill) - r.rules.used(s):
					caption = "第 %d 单  ·  花 %d 文，交货收 %d 文" % [i + 1, lot.cost, bill.pay]
				break
		h._type(1036, 799, caption, 24, h.WHITE, 492, 0, true)
		h._type(1036, 844, _quotes(r, here), 20, h.FOAM, 495)
		if r.guest.get("ready", false):
			h._button("visit", Rect2(1033, 882, 496, 66), r.guest.action, true, "action", 21)
		elif finished or s.river.clock >= Freight.BELLS:
			h._button(
				"gate", Rect2(1033, 882, 496, 66), _gate_label(r) + "    G", true, "action", 21
			)
		elif not s.river.extra and r.letter.targets:
			var line: String = "捎信  ·  " + r.letter.title
			if r.letter.actions:
				line = "回信  ·  " + r.letter.title
			elif r.salt_offer() and s.cargo["盐"] > 0:
				line = "葛嫂收一包盐，出 7 文  ·  看信"
			h._button("read_note", Rect2(1033, 882, 496, 66), line, true, "quiet", 20)
		else:
			var tip := "按 N 看商路图，G " + _gate_label(r)
			if Fair.title(s) and not Fair.done(s):
				tip = "副业  ·  " + Fair.hint(s) + "   T"
			h._type(1036, 914, tip, 20, h.GOLD, 490)
		return
	var plan: Dictionary = r.route
	var title: String = r.place(target)
	h._type(1030, 799, title, 27, h.WHITE, 306, 0, true)
	h._type(1337, 798, "行 %d 刻 · 第 %d 刻到" % [plan.cost, plan.arrival], 18, h.GOLD, 193, 2, true)
	var note: String
	if target == 10:
		note = "出闸后货单作废，钱和余货随船。"
		if plan.late:
			note = "错过闸时，收 %d 文夜航费。" % plan.fee
	else:
		note = _quotes(r, target)
	if target == 1 and r.salt_offer():
		var buyer: Dictionary = Market.market(s, 1)[3]
		note = "货栈收盐 %d 文／包" % buyer.sell
		if buyer.high:
			note += " · 高价限 %d 包" % buyer.demand
	h._type(1032, 839, note, 20, h.FOAM, 492)
	var tip := ""
	var go := "开船    空格"
	if target == 10:
		tip = r.next_bill
		if Routes.earns_seal(s):
			tip = "船印抵15文  ·  " + tip
		if (
			r.guest
			and r.guest.action
			and r.guest.leaf != r.next_region
			and not (
				r.next_region in range(1, 7)
				and s.river.net.path.size() == 1
				and r.guest.leaf == Routes.CROSS[r.next_region]
			)
		):
			var quay: String = r.rules.STOPS[r.guest.leaf * 10 + r.guest.quay][1]
			tip = (
				"错过%s，%s只付%d文，少收%d文。"
				% [quay, r.guest.name, r.guest.direct, r.guest.fee - r.guest.direct]
			)
		go = "过闸    空格"
	elif not plan.allowed:
		tip = "来不及了。可就地做生意，或按 G " + _gate_label(r)
	elif r.express >= 0 and plan.arrival <= r.bills[r.express].time:
		go = "送货  +%d 文    空格" % r.bills[r.express].pay
		tip = "到埠即交单，按右键撤回航线。"
		if r.express == 0 and r.salt_offer() and here == 0:
			if s.cargo["盐"] > 2:
				tip = "银鱼汊  ·  " + r.salt_buyers()
			elif Market.market(s)[3].can_buy:
				tip = "交单得 %d 信义，鱼鲞街竞拍同价优先。" % r.bills[0].rep
			else:
				tip = "盐刚好够交单。匀给葛嫂就缺一包。"
	elif r.stocking >= 0:
		var lot: Dictionary = r.supplies[r.stocking]
		var bill: Dictionary = r.bills[r.stocking]
		go = "去备货    空格"
		tip = "靠岸按 %d 装%s，花 %d 文。" % [r.stocking + 1, lot.label, lot.cost]
		if plan.arrival + r.distance(target, bill.to) > bill.time:
			tip = "从这里再去%s会误单，可另找货源。" % r.place(bill.to)
		elif s.coins < lot.cost:
			tip = "装%s需 %d 文，还差 %d 文。" % [lot.label, lot.cost, lot.cost - s.coins]
	elif r.passenger_at(target):
		tip = (
			r.guest.call.hint
			if r.guest.get("call", {})
			else "到埠后找%s  ·  %s" % [r.guest.name, r.guest.action]
		)
	elif target in r.letter.targets and not plan.late:
		tip = "靠岸按 L 回信  ·  " + r.letter.title
		if target == 1 and r.salt_offer():
			tip = "葛嫂用 %d 文和碗样换一包盐  ·  靠岸按 L" % r.Letters.GE_PRICE
	elif plan.late:
		tip = "再去渡口要晚 %d 刻，夜航费最多 %d 文。" % [plan.late / 4, plan.late]
	else:
		var fair := Fair.title(s, target)
		tip = (
			("可玩" + fair + "   ·   " if fair and not Fair.done(s, target) else "")
			+ "再到渡口需 %d 刻" % plan.exit
		)
	h._type(1032, 876, tip, 18, h.GOLD, 498)
	h._button("back", Rect2(1032, 896, 121, 55), "撤线", true, "quiet", 19)
	h._button(
		"sail", Rect2(1166, 896, 363, 55), go if plan.allowed else "已入夜", plan.allowed, "action", 21
	)


static func _landing(h, r) -> void:
	_tabs(h, r)
	var msg: String = r.notice
	if (
		r.state.step == 0
		and r.state.river.net.lap == 0
		and r.dest == -1
		and r.state.river.net.at_start
		and r.rules.used(r.state) == 0
		and r.state.coins >= 4
		and Market.market(r.state)[3].stock >= 2
	):
		msg = "点左下货单或按 1 装两包盐。空格送到鱼鲞街，净赚 14 文。"
	elif r.dest == 10:
		if r.next_region >= 0:
			var leg := "末段" if r.next_region == Routes.endpoint(r.state) else "下段"
			msg = "空格过闸  ·  %s从%s起，重新计时" % [leg, r.place(10)]
		else:
			msg = "空格过闸去%s。按 Esc 收线，留在本埠。" % r.place(10)
	elif r.express >= 0 and r.can_board:
		msg = "货已齐，空格直送%s。按 P 看客票。" % r.place(r.dest)
	elif r.guest.get("call", {}) and r.dest < 0:
		msg = "%s想去%s  ·  %s  ·  客票 P" % [r.guest.name, r.place(r.guest.quay), r.guest.call.hint]
	var p: int = r.mouse_quay
	if p >= 0 and p < 10 and p != r.state.step % 10:
		var path := Freight.trip(r.state, p)
		msg = "%s   ·   %d 刻能到    /    %s" % [r.place(p), path.cost, _quotes(r, p)]
	elif p == 10:
		msg = "选好商路再过闸，本段未交货单作废。" if r.place(10) == "选商路" else "过闸去" + r.place(10) + "。未交的货单就此作废。"
	elif h.hover == "seals":
		msg = "每地限一次。交一单，或高价卖给两处、在一处高价卖出三件。"
	elif h.hover == "manifest":
		msg = "捎客占一格货舱。船客会替你指路，绕行多得船钱。" if r.can_board else r.guest.text
	elif h.hover == "network":
		msg = "下一段 · " + r.place(10) + "    按 N 看商路和行情。"
	elif h.hover.begins_with("scroll"):
		msg = "点开海图，或把卷轴拖到桌上。"
	elif h.hover == "patron":
		msg = r.charter.missed if r.charter.missed else r.charter.text
	elif h.hover == "fair" and not Fair.done(r.state):
		msg = Fair.hint(r.state)
	elif h.hover == "detour":
		var turn: Dictionary = r.detour()
		if turn:
			msg = (
				"%s  ·  在%s回信，再送货，第 %d 刻到%s%s"
				% [
					r.letter.title,
					r.place(turn.quay),
					r.route.arrival + turn.extra,
					r.place(r.dest),
					"，会误单。" if turn.late else "，来得及。"
				]
			)
	elif r.state.river.clock >= 12:
		msg = "天黑了。这里还能交易，按 G 选渡口。"
	var extra: Dictionary = r.spare_salt()
	var spare := Quotes.spare(r)
	if r.dest >= 0 and r.afternoon and r.afternoon.sale and r.afternoon.sale.at == r.dest:
		var lot: Dictionary = r.afternoon.sale
		if lot.cost:
			var offer := (
				"%s收%s%d，给%d文  ·  赚%d文"
				% [r.place(r.dest), lot.good, lot.n, lot.total, lot.total - lot.cost]
			)
			_label(h, Rect2(318, 132, 675, 52), offer, 20, h.WHITE)
			h._button(
				"last_buy%d" % lot.index,
				Rect2(1001, 132, 281, 52),
				"装%s%d  −%d 文" % [lot.good, lot.n, lot.cost],
				true,
				"chosen",
				20
			)
		else:
			var offer := "船上有%s%d  ·  %s收%d文，靠岸再卖" % [lot.good, lot.n, r.place(r.dest), lot.total]
			_label(h, Rect2(318, 132, 964, 52), offer, 20, h.WHITE)
	elif r.together:
		var pack: Dictionary = r.together
		var diff := (
			"同价"
			if pack.saving == 0
			else ("省%d文" % pack.saving if pack.saving > 0 else "多花%d文" % -pack.saving)
		)
		var time := "省%d刻，" % pack.time if pack.time else "同刻到，"
		var line := "给%s备货，可跳过%s  ·  %s%s" % [pack.title, r.place(pack.skip), time, diff]
		_label(
			h,
			Rect2(318, 132, 675, 52),
			line if h.hover in ["", "sail", pack.id] and p < 0 else msg,
			20,
			h.WHITE
		)
		h._button(
			pack.id,
			Rect2(1001, 132, 281, 52),
			"捎上%s   −%d 文" % [pack.label, pack.cost],
			true,
			"chosen",
			20
		)
	elif spare:
		var line := (
			"多带一件%s，%s收 %d 文，赚 %d 文。"
			% [spare.good, r.place(r.dest), spare.sell, spare.sell - spare.buy]
		)
		_label(
			h,
			Rect2(318, 132, 675, 52),
			line if h.hover in ["", "sail", "ship_extra%d" % spare.index] and p < 0 else msg,
			20,
			h.WHITE
		)
		h._button(
			"ship_extra%d" % spare.index,
			Rect2(1001, 132, 281, 52),
			"加一件%s  −%d 文" % [spare.good, spare.buy],
			true,
			"chosen",
			19
		)
	elif extra:
		var arrival: int = r.state.river.clock + r.distance(0, 1) + r.distance(1, r.bills[0].to)
		var offer := "%s  ·  第%d刻交单，限第%d刻" % [r.salt_buyers(), arrival, r.bills[0].time]
		if (
			h.hover in ["detour", "gate", "seals", "manifest", "network", "patron", "fair"]
			or h.hover.begins_with("scroll")
		):
			offer = msg
		_label(h, Rect2(318, 132, 675, 52), offer, 20, h.WHITE)
		h._button(
			"spare_salt", Rect2(1001, 132, 281, 52), "加盐去银鱼汊  −%d 文" % extra.buy, true, "chosen", 19
		)
	else:
		if h.hover in ["local0", "local1", "bill0", "bill1"]:
			var i := int(h.hover[-1])
			if r.local_lots[i]:
				var at: int = r.supplies[i].at
				var clock: int = (
					r.state.river.clock
					+ r.distance(r.state.step % 10, at)
					+ r.distance(at, r.bills[i].to)
				)
				msg = (
					"本埠直接装船，或去%s再买。经%s第 %d 刻到%s%s"
					% [
						r.place(at),
						r.place(at),
						clock,
						r.place(r.bills[i].to),
						"，会误单。" if clock > r.bills[i].time else "。"
					]
				)
		_label(h, Rect2(318, 132, 964, 52), msg, 20, h.WHITE)
	for i in 2:
		_manifest(h, r, i, 38 + i * 480)
	_sailing(h, r)


static func _letter(h, r) -> void:
	var scene: Dictionary = r.letter if r.page == "letter" else r.stop
	var job: bool = r.page == "work"
	var title: String = (
		r.puzzle.title if job else (scene.title if r.page == "letter" else scene.speaker)
	)
	var body: String = r.puzzle.text if job else scene.text
	var choices: Array = (
		r.puzzle.labels if job else (scene.actions if r.page == "letter" else scene.choices)
	)
	h._slip(Rect2(67, 716, 1466, 268))
	h._type(110, 773, title, 26, RED, 400, 0, true)
	h._type(510, 768, r.notice, 19, INK, 743, 0)
	h._line(110, 790, 1374)
	h._button("back", Rect2(1265, 729, 221, 50), "收起   Esc", true, "quiet", 19)
	h._wrap(110, 835, body, 23, INK, 760)
	if r.page == "letter":
		var n := 0
		for at in r.letter.targets:
			if at != r.state.step % 10:
				h._button(
					"goto%d" % at,
					Rect2(112 + n * 254, 913, 239, 51),
					"往 " + r.place(at),
					true,
					"chosen",
					19
				)
				n += 1
		if not choices:
			h._type(910, 863, "点信上的地名选航线。" if n else "这一封信，已收好。", 23, RED, 535, 1, true)
			if not n:
				for i in r.bills.size():
					var o: Dictionary = r.bills[i]
					if (
						o.done
						or o.available
						or o.missing
						or r.state.river.clock + r.distance(r.state.step % 10, o.to) > o.time
					):
						continue
					h._button(
						"resume%d" % i,
						Rect2(906, 900, 536, 56),
						"接着去%s送货  ·  看航线" % r.place(o.to),
						true,
						"chosen",
						20
					)
					break
	elif not job:
		h._type(110, 954, "办完仍会留在这里。每个码头只接一件事。", 19, RED, 760)
	for i in choices.size():
		var active: bool = job or choices[i].available
		var label: String = choices[i] if job else choices[i].label
		var y := 806 + i * 55
		h._button(
			"pick%d" % i, Rect2(893, y, 323, 49), "%d  %s" % [i + 1, label], active, "chosen", 20
		)
		if not job:
			h._type(
				1227,
				y + 33,
				choices[i].effect if active else choices[i].reason,
				19,
				INK if active else RED,
				265
			)


static func _patron(h, r) -> void:
	var job: Dictionary = r.charter
	var other: Dictionary = r.bills[1]
	h._slip(Rect2(67, 716, 1466, 268))
	h._type(110, 773, "包船  ·  " + job.name, 26, RED, 396, 0, true)
	h._type(517, 770, "和第二单「%s」二选一。领钱才算定，过闸就作废。" % other.title, 20, INK, 735)
	h._line(110, 790, 1374)
	h._button("back", Rect2(1265, 729, 221, 50), "收起   Esc", true, "quiet", 19)
	h._wrap(110, 837, job.text, 23, INK, 837)
	h._type(110, 942, job.progress, 23, RED, 817, 0, true)
	if job.missed:
		h._wrap(994, 852, job.missed, 23, RED, 465)
	elif job.ready:
		var price := "领 %d 文" % job.pay
		if job.goods:
			price = ("交一包茶" if job.goods.size() == 1 else "交一米一盐") + "  ·  " + price
		h._button("charter", Rect2(995, 832, 463, 92), price, true, "action", 25)
	else:
		h._type(997, 854, "办妥后按 B 领 %d 文" % job.pay, 25, RED, 459, 1, true)
		var tip := [
			"T 配载交船    L 看信",
			"T 竞拍，钱串上点选出价",
			"L 看信，点信上的地名选航线",
			"L 看信，点锣船坞选航线",
			"按 E 进集市，找标着紧俏的货",
			"到蟹爪沙按 T 闯滩",
			"在百船埠按 T 开坊",
			"按 L 找小满的碗，按 E 补货"
		]
		h._type(997, 917, tip[r.state.river.leaf], 20, INK, 459, 1)


static func _manual(h) -> void:
	h.draw_rect(Rect2(0, 128, 1600, 872), Color("0b161cb0"))
	h._slip(Rect2(184, 177, 1232, 707))
	h._type(250, 264, "逢五船   ·   跑商手册", 39, INK, 728, 0, true)
	h._type(946, 258, "归燕号    /    三百文", 24, RED, 401, 2, true)
	h._line(251, 296, 1096)
	var lines := [
		["挑商路", "按 N 看商路，直航两段，走支流三段。过闸前能改道。起点或头两单交清后按 P 捎客，占一格舱。"],
		["做买卖", "圆印是特产，方印是紧俏货。按 E 进集市，按住 Shift 点价签，按现价整批买卖。"],
		["接急单", "点货单备货，空格送达。红旗处按 L 回信或 P 找船客。B 看包船，能顶第二单。"],
		["领船印", "交一单，或按高价卖满三件，或高价卖给两处。出闸领印抵十五文，每地一次。"],
		["赶船闸", "每段十二刻，超时每刻四文。按 G 看渡口，空格过闸。货跟船走，旧单作废。"],
		["换海船", "两岸都能签船契、扩舱、掉头再跑。按 M 展开大海图，历次出海的笔迹都在。"],
	]
	for i in lines.size():
		var y := 360 + 69 * i
		h._type(250, y, lines[i][0], 24, RED, 155, 0, true)
		h._type(416, y, lines[i][1], 22, INK, 927)
	h._button("back", Rect2(1088, 769, 244, 70), "回河图   Esc", true, "chosen", 22)


static func _yard(h, r) -> void:
	var s: Dictionary = r.state
	var n: Dictionary = s.river.net
	var money: int = r.rules.capital(s)
	var ready: bool = r.rules.ready(s)
	var route := PackedStringArray()
	for i in n.path:
		route.append(r.rules.CHAPTERS[i])
	h.draw_rect(Rect2(0, 130, 1600, 870), Color("21161085"))
	h._slip(Rect2(213, 163, 1260, 761))
	h._type(
		275,
		246,
		"第 %d 趟   ·   %s" % [n.lap + 1, "芦灯村" if n.reverse else "白帆港"],
		39,
		INK,
		602,
		0,
		true
	)
	h._type(
		885,
		244,
		(
			"现钱 %+d 文    /    交单 %d    /    夜航费 %d 文"
			% [s.coins - n.start_cash, s.river.orders - n.start_orders, s.river.fees - n.start_fees]
		),
		22,
		RED,
		520,
		2,
		true
	)
	h._line(274, 274, 1135)
	h._type(277, 320, "  →  ".join(route), 24, RED, 1126, 0, true)
	h._wrap(277, 369, r.letter.text, 22, INK, 1118)
	if n.fare:
		h._type(277, 439, n.fare, 21, RED, 1118)
	var vals := [
		["现钱", s.coins],
		["余货折价", r.rules.used(s) * 2],
		["乡亲担保", maxi(0, s.reputation) * 2],
		["船印 × %d" % n.seals.size(), n.seals.size() * Routes.VALUE],
		["总船资", money]
	]
	for i in vals.size():
		var x := 275 + i * 230
		h._box(Rect2(x, 475, 212, 113), FACE if i == 4 else Color("e9cd9d"), h.EDGE, 5, 2)
		h._center(Rect2(x, 483, 212, 40), vals[i][0], 20, h.FOAM if i == 4 else INK, true)
		h._center(Rect2(x, 520, 212, 54), "%d 文" % vals[i][1], 29, h.WHITE if i == 4 else RED, true)
	var label := "还差 %d 文" % (r.rules.PRICE - money)
	if ready:
		label = (
			"买船出海  ·  另得 %d 银" % r.rules.projected_bonus(s)
			if h.g.story.inland() and r.rules.projected_bonus(s)
			else ("买下归燕号" if h.g.story.inland() else "付清船款，结束重游")
		)
		label += "  回车"
	h._type(274, 661, "归燕号  ·  船契三百文", 32, INK, 543, 0, true)
	h._type(276, 710, "四印赠一银，余钱每七十文折一银，合计最多三银。", 21, RED, 620)
	Seals.strip(h, r, Vector2(949, 612))
	h._type(949, 714, "点印簿看进度  ·  每枚抵十五文", 20, INK, 456, 1)
	h._button(
		"turn",
		Rect2(276, 767, 332, 80),
		"带货去港  N" if n.reverse else "带货回村  N",
		true,
		"chosen" if ready else "action",
		24
	)
	h._button(
		"rig",
		Rect2(624, 767, 333, 80),
		"已扩为六格" if n.rig else "加一格舱  ·  16 文  R",
		not n.rig and s.coins >= Routes.RIG,
		"chosen",
		22
	)
	h._button("pay", Rect2(975, 767, 430, 80), label, ready, "action", 24)
	h.g.rack.draw(h, Rect2(10, 550, 189, 179))


static func draw(h, r) -> void:
	if r.page == "heirloom":
		r.heirloom.draw(h, r)
		return
	_header(h, r)
	if r.flying:
		h._slip(Rect2(171, 788, 1258, 163))
		h._type(212, 855, "往  " + r.heading, 29, RED, 827, 0, true)
		h._type(212, 910, r.notice, 23, INK, 918)
		h._button("canal_skip", Rect2(1160, 836, 220, 69), "靠岸  空格", true, "chosen")
		return
	match r.page:
		"seals":
			Seals.draw(h, r)
		"manifest":
			GuestBook.draw(h, r)
		"network":
			Network.draw(h, r)
			h.g.rack.draw(h, Rect2(10, 550, 189, 179))
		"book":
			_book(h, r)
		"market":
			Shop.draw(h, r)
		"fair":
			FairFace.draw(h, r)
		"patron":
			_patron(h, r)
		"guide":
			_manual(h)
		"deals", "work", "letter":
			_letter(h, r)
		_:
			if r.state.step == 80:
				_yard(h, r)
			else:
				_landing(h, r)
