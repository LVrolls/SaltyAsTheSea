extends RefCounted
## A portable board set on the canal chart. Hits and hover previews use
## identical cell ids. Only the red settlement button commits a draft.
const Fair = preload("res://game/canal_fair.gd")
const Back = preload("res://ui/sea_back.gd")
const Surface = preload("res://ui/market_surface.gd")
const REEF = preload("res://art/cuts/reef.svg")
const SAIL = preload("res://art/cards/sail.svg")
const PORT = preload("res://art/cuts/port.svg")
const INK := Color("1b3738")
const WAX := Color("9d361d")
const TEAL := Color("165653")
const GREEN := Color("a6ddbd")
const GOLD := Color("efbd68")
const LIT := Color("ffe99d")
const BROWN := Color("4e2014")
const DARK := Color("0d292f")
const CARGO := {
	"米": Color("b46a28"),
	"布": Color("376794"),
	"茶": Color("277562"),
	"盐": Color("6f7982"),
	"木": Color("934026")
}
const Quotes = preload("res://game/river_quotes.gd")
const TITLES := {"配载": "配载  ·  货板入舱", "竞拍": "竞拍  ·  四封暗标", "开坊": "开坊  ·  借料做工", "闯滩": "闯滩  ·  两汊押运"}
const HELP := {
	"配载": "点右边挑货板，再点船格落下金钉。点已装的板取回。",
	"竞拍": "点铜钱出价，换钱改价，再点撤标。可投多批，中标才付钱。",
	"开坊": "按顺序点单，先用公料，不足才用舱货。回礼可接下一单。",
	"闯滩": "点牌过滩，暗礁会撞断护缆。无缆再撞，丢掉这趟全部脚钱。",
}


static func _draft(r) -> Dictionary:
	var s: Dictionary = r.state
	var d: Dictionary = r.fair_draft
	if d.get("step", -1) != s.step or d.get("seed", -1) != s.seed:
		d.clear()
		d.merge({"step": s.step, "seed": s.seed, "values": [], "pick": 0, "spin": 0, "tip": ""})
		match Fair.title(s):
			"配载":
				d.board = Fair.board(s)
				d.values.resize(d.board.pieces.size())
				d.values.fill(-1)
			"竞拍":
				d.sale = Fair.lots(s)
				d.values = [0, 0, 0, 0]
			"开坊":
				d.shop = Fair.shop(s)
			"闯滩":
				d.flipped = Fair.progress(s).seen.size()
	if Fair.done(s):
		d.values = Fair.progress(s).values.duplicate()
	return d


static func _lift(d: Dictionary, i: int) -> void:
	d.pick = i
	d.spin = maxi(0, floori(d.values[i] / 20.))
	d.values[i] = -1


static func _place(d: Dictionary, cell: int) -> void:
	var now := Fair.manifest(d.board, d.values)
	if cell < 0 or cell >= now.cells.size():
		return
	if now.cells[cell] >= 0:
		_lift(d, now.cells[cell])
		return
	if d.pick < 0:
		return
	var attempt: Array = d.values.duplicate()
	attempt[d.pick] = cell + d.spin * 20
	if Fair.manifest(d.board, attempt).is_empty():
		d.tip = "这里放不下。转一转货板，避开桅杆和别的货。"
		return
	d.values = attempt
	d.pick = d.values.find(-1)
	d.spin = 0


# Return false for printed transaction ids. The controller passes those
# to Fair.act, which validates them independently against the live hold.
static func stage(r, id: String) -> bool:
	if not id.begins_with("fair_ui_") or Fair.done(r.state):
		return false
	var d := _draft(r)
	var rest := id.trim_prefix("fair_ui_")
	var args := rest.split("_")
	d.tip = ""
	match args[0]:
		"pick":
			if d.has("board") and args.size() == 2 and int(args[1]) in range(d.values.size()):
				var i := int(args[1])
				if d.pick == i:
					d.spin = (d.spin + 1) % 4
				else:
					_lift(d, i)
		"cell":
			if d.has("board") and args.size() == 2:
				_place(d, int(args[1]))
		"turn":
			if d.has("board") and d.pick >= 0:
				d.spin = (d.spin + 1) % 4
		"price":
			if d.has("sale") and args.size() == 3 and int(args[1]) in range(4):
				var i := int(args[1])
				var price := int(args[2])
				if price in range(1, 7):
					d.values[i] = 0 if d.values[i] == price else price
		"serve":
			if d.has("shop") and args.size() == 2:
				var order: Array = d.values + [int(args[1])]
				if not Fair.cook(r.state, d.shop, order).is_empty():
					d.values = order
		"undo":
			if d.has("shop") and d.values:
				d.values.pop_back()
		"clear":
			d.clear()
	return true


static func _pin(h, p: Vector2, radius: float = 6.) -> void:
	h.draw_circle(p + Vector2(1, 2), radius + 1, BROWN, true, -1, true)
	h.draw_circle(p, radius, Color("bd7327"), true, -1, true)
	h.draw_circle(p - Vector2(.5, 1), radius * .78, LIT, true, -1, true)
	h.draw_line(p + Vector2(-.5, .5) * radius, p + Vector2(.5, -.5) * radius, BROWN, 1.4, true)


static func _chip(h, p: Vector2, good: String, radius: int = 25) -> void:
	var tint: Color = CARGO[good]
	h.draw_circle(p + Vector2(1, 4), radius, tint.darkened(.58), true, -1, true)
	h.draw_circle(p, radius, tint, true, -1, true)
	for j in [2, 5]:
		h.draw_arc(p, radius - j, 0, TAU, 40, GOLD, 1.5 if j == 2 else .8, true)
	h._center(
		Rect2(p - Vector2.ONE * radius, Vector2.ONE * 2 * radius), good, radius - 1, h.WHITE, true
	)


static func _table(h, name: String, closed: bool) -> void:
	h.draw_rect(Rect2(0, 132, 1600, 868), Color("120d0e55"))
	Surface.draw(
		h, Rect2(65, 152, 1470, 810), Rect2(92, 177, 1416, 760), Rect2(120, 813, 1360, 100)
	)
	h._box(Rect2(131, 823, 1338, 80), Color("25160d8a"))
	h._slip(Rect2(121, 198, 1358, 85))
	h.draw_texture_rect(PORT, Rect2(146, 205, 71, 71), false, WAX)
	h._type(230, 251, TITLES[name], 29, INK, 265, 0, true)
	h._type(505, 249, HELP[name] if not closed else "钱货已入账。收起桌面还能逛集市，或开船去别处。", 21, INK, 921)


static func _footer(
	h, s: Dictionary, line: String, tip: String, label: String, id: String, active: bool
) -> void:
	var closed := Fair.done(s)
	if closed:
		line = Fair.progress(s).result
		if Fair.title(s) != "竞拍":
			tip = "这笔生意已办妥。"
	h._type(151, 855, line, 25, GOLD, 980, 0, true)
	h._type(153, 891, tip, 20, h.WHITE, 980)
	h._button(
		"back" if closed else id,
		Rect2(1156, 830, 294, 66),
		"回河图   Esc" if closed else label,
		closed or active,
		"action",
		22
	)


static func draw(h, r) -> void:
	var s: Dictionary = r.state
	var name := Fair.title(s)
	if name == "" or not Fair.started(s):
		return
	var d := _draft(r)
	var closed := Fair.done(s)
	_table(h, name, closed)
	match name:
		"配载":
			_packing(h, s, d, closed)
		"竞拍":
			_auction(h, s, d, closed, r.bid_quotes, Quotes.outstanding(r))
		"开坊":
			_workshop(h, s, d, closed)
		"闯滩":
			_rapids(h, s, closed, d)


# Longitudinal planks, rubbing strakes and bollards surround the usable grid.
static func _hull(h, center: Vector2, half: Vector2) -> void:
	var sides := [
		Vector2(-1, -.61),
		Vector2(-.89, -.88),
		Vector2(-.68, -1),
		Vector2(.59, -1),
		Vector2(.81, -.84),
		Vector2(.95, -.51),
		Vector2(1, 0),
		Vector2(.95, .51),
		Vector2(.81, .84),
		Vector2(.59, 1),
		Vector2(-.68, 1),
		Vector2(-.89, .88),
		Vector2(-1, .61)
	]
	for i in 12:
		var start := Vector2(143 + 31 * i % 97, 387 + i * 32)
		h.draw_line(start, start + Vector2(708, 0), Color("98d1b22e"), 1.3, true)
	for i in 7:
		var vertices := PackedVector2Array()
		for unit in sides:
			vertices.append(
				(
					center
					+ unit * (half - Vector2.ONE * i * 4)
					+ (Vector2(2, 10) if i == 0 else Vector2.ZERO)
				)
			)
		var tint: Color = [
			Color("170e0c91"), BROWN, GOLD, Color("86391d"), Color("bd6532"), BROWN, Color("633421")
		][i]
		h.draw_colored_polygon(vertices, tint)
		if i == 6:
			var uv := PackedVector2Array()
			for xy in vertices:
				uv.append(xy / Surface.WOOD.get_size())
			h.draw_colored_polygon(vertices, Color("fff0d5a0"), uv, Surface.WOOD)
	for side in [-1, 1]:
		var p := center + Vector2((half.x - 68) * side, 0)
		for i in range(-3, 4):
			var a := p + Vector2(i * 8, 0)
			var dy := Vector2(0, 105 - 13 * absi(i))
			h.draw_line(a - dy, a + dy, Color("a96836"), 1.4, true)
		for y in [-48, 48]:
			_pin(h, p + Vector2(0, y), 9)
		for radius in range(18, 28, 3):
			h.draw_arc(p, radius, 0, TAU, 40, GOLD, 1.8, true)
		h.draw_line(p + Vector2(-20, 18), p + Vector2(16, -20), GOLD, 3, true)


static func _crate(h, pos: Vector2, span: float, good: String, stud: bool, ghost := false) -> void:
	var r := Rect2(pos, Vector2.ONE * span).grow(-1.5)
	var tint: Color = CARGO[good]
	if ghost:
		h._box(r, Color(tint.lightened(.25), .55), LIT, 6, 2)
		var dash := r.grow(-6)
		var v := Vector2(dash.size.x, 0)
		for start in [dash.position, dash.end]:
			var delta := v if start == dash.position else -v
			h.draw_dashed_line(start, start + delta, LIT, 2, 7, true, true)
			h.draw_dashed_line(start, start + Vector2(0, delta.x), LIT, 2, 7, true, true)
		h._center(r, good, 29, h.WHITE, true)
		if stud:
			_pin(h, r.position + Vector2(15, 15), 9)
		return
	var big := span > 50
	h._box(Rect2(r.position + Vector2(0, 3), r.size), tint.darkened(.7), Color.TRANSPARENT, 5)
	h._box(r, tint, tint.lightened(.4), 5, 2)
	if big:
		h._box(r.grow(-6), Color.TRANSPARENT, tint.darkened(.47), 3, 2)
		for k in [1, 2, 3]:
			h.draw_line(
				r.position + Vector2(k * r.size.x * .25, 6),
				r.position + Vector2(k * r.size.x * .25, r.size.y - 6),
				tint.darkened(.19),
				1.5,
				true
			)
		for sign_x in [-1, 1]:
			var v := (r.size.x / 2 - 7) * Vector2(sign_x, 1)
			h.draw_line(r.get_center() - v, r.get_center() + v, tint.darkened(.38), 6., true)
			h.draw_line(r.get_center() - v, r.get_center() + v, tint.lightened(.22), 3., true)
		_chip(h, r.get_center(), good, 25)
		if stud:
			_pin(h, r.position + Vector2(12, 12), 7)
	else:
		h.draw_line(r.position + Vector2(5, 5), r.end - Vector2(5, 5), tint.darkened(.42), 3, true)
		h.draw_line(
			r.position + Vector2(5, r.size.y - 5),
			r.end - Vector2(5, r.size.y - 5),
			tint.darkened(.42),
			3,
			true
		)
		if stud:
			_pin(h, r.get_center(), 7)


static func _rack(h, d: Dictionary, i: int, closed: bool) -> void:
	var card := Rect2(987 + (i % 2) * 236, 354 + floori(i / 2.) * 149, 222, 137)
	var id := "fair_ui_pick_%d" % i
	if not closed:
		h.hits[id] = card
	var placed: bool = d.values[i] >= 0
	var selected: bool = d.pick == i and not closed
	var bg: Color = h.PAPER if selected else (TEAL if not placed else DARK)
	h._box(Rect2(card.position + Vector2(1, 5), card.size), Color("100e0c75"))
	h._box(
		card,
		bg.lightened(.12) if h.hover == id else bg,
		LIT if selected or h.hover == id else h.EDGE,
		8,
		2
	)
	var part: Dictionary = d.board.pieces[i]
	var turn: int = d.spin if selected else maxi(0, floori(d.values[i] / 20.))
	var c := card.get_center()
	_chip(h, c + Vector2(-65, -17), part.good, 25)
	var text := "已装" if placed else ("在手" if selected else "待装")
	h._type(c.x - 102, c.y + 38, text, 17, INK if selected else h.WHITE, 74, 1, true)
	var offsets: Array = part.offsets.map(func(v): return Fair._turn(v, turn))
	var bounds := Rect2i()
	for v in offsets:
		bounds = bounds.expand(v)
	var start := (
		c
		+ Vector2(39, 0)
		- Vector2(bounds.position) * 34
		- Vector2(bounds.size + Vector2i.ONE) * 17
	)
	for v in offsets:
		_crate(h, start + Vector2(v) * 34, 34, part.good, v == Vector2i.ZERO)
	if placed:
		h._box(card.grow(-3), Color("0d292f5b"))


static func _packing(h, s: Dictionary, d: Dictionary, closed: bool) -> void:
	var b: Dictionary = d.board
	var info := Fair.manifest(b, d.values)
	var span := 107 if b.height == 3 else 91
	var center := Vector2(552, 571)
	var origin := center - Vector2(5, b.height) * span / 2.
	h._type(
		151, 329, "每板 1 文    ·    盖住同字货印 +1 文    ·    满载再得 2 文、信义 +1", 21, h.WHITE, 799, 1, true
	)
	h._type(987, 329, "码头货板" if closed else "码头货板   /   点在手的板也能旋转", 20, GOLD, 458, 1, true)
	_hull(h, center, Vector2(408, span * b.height * .5 + 32))
	h._box(Rect2(origin, Vector2(5, b.height) * span).grow(6), BROWN, Color("de9751"), 6, 2)
	var ghost := []
	var bad := -1
	var tip: String = d.tip
	if h.hover.begins_with("fair_ui_cell_") and not closed:
		var pos: int = h.hover.get_slice("_", 3).to_int()
		if pos in range(info.cells.size()) and info.cells[pos] >= 0:
			tip = "点击取回整块货板。"
		elif d.pick >= 0:
			ghost = Fair.footprint(b, d.pick, pos + d.spin * 20)
			if ghost.is_empty() or ghost.any(func(k): return info.cells[k] != -1):
				ghost.clear()
				bad = pos
				tip = "这里放不下。转一转货板，避开桅杆和别的货。"
			else:
				tip = "点击放下这块货板。"
	for j in info.cells.size():
		var p := origin + Vector2(j % 5, floori(j / 5.)) * span
		var cell := Rect2(p, Vector2.ONE * span)
		var mid := cell.get_center()
		var id := "fair_ui_cell_%d" % j
		if not closed:
			h.hits[id] = cell
		h._box(cell.grow(-2), Color("a45a46") if bad == j else Color("875333"), Color("be7c48"), 5)
		h.draw_texture_rect_region(Surface.WOOD, cell.grow(-4), cell, Color("fce0ab4d"))
		for y in [-19, 19]:
			h.draw_line(
				mid + Vector2(5 - span / 2., y),
				mid + Vector2(span / 2. - 5, y),
				Color("653f2b"),
				1.2,
				true
			)
		var index: int = info.cells[j]
		if index == -2:
			for k in 5:
				var col: Color = [BROWN, GOLD, Color("713c26"), Color("502317"), Color("f7c98a")][k]
				h.draw_circle(mid, 33 - k * 3, col, true, -1, true)
			h._center(cell, "桅", 22, BROWN, true)
		elif index >= 0:
			_crate(h, p, span, b.pieces[index].good, d.values[index] % 20 == j)
			if h.hover == id:
				h._box(cell.grow(-2), Color("f7db9d24"), LIT, 5, 3)
		elif j in ghost:
			_crate(h, p, span, b.pieces[d.pick].good, j == int(h.hover.get_slice("_", 3)), true)
		else:
			h._diamond(mid, 4, Color("d19b61"))
		for part in b.pieces:
			if part.stamp != j:
				continue
			if index == -1 and j not in ghost:
				h.draw_circle(mid, 33, h.PAPER, true, -1, true)
				_chip(h, mid, part.good, 28)
			else:
				var fit: bool = b.pieces[d.pick if j in ghost else index].good == part.good
				h._box(Rect2(p + Vector2(span - 40, 6), Vector2(34, 28)), LIT if fit else h.PAPER)
				h._type(
					p.x + span - 40,
					p.y + 27,
					"+1" if fit else part.good,
					18,
					INK if fit else WAX,
					34,
					1,
					true
				)
	for i in b.pieces.size():
		_rack(h, d, i, closed)
	if not closed:
		var short_hull: bool = b.pieces.size() == 4
		var turn := Rect2(987, 679, 222, 71) if short_hull else Rect2(1223, 652, 222, 65)
		var clear := Rect2(1223, 679, 222, 71) if short_hull else Rect2(1223, 728, 222, 60)
		h._button("fair_ui_turn", turn, "顺时针转 90°", d.pick >= 0, "chosen", 20)
		h._button("fair_ui_clear", clear, "重新摆放", true, "quiet", 19)
	var line := (
		"已装 %d / %d 板     ·     合印 %d / 2     ·     脚钱 %d 文"
		% [info.n, b.pieces.size(), info.stamps, info.coins]
	)
	if tip == "":
		tip = "船装满啦！可再调整货印，或直接领钱。" if info.rep else "金钉对着所点的格子。带「桅」的格子放不下货。可提前交船。"
	_footer(h, s, line, tip, "交船领钱" if info.rep else "照此交船", Fair.claim("配载", d.values), info.n > 0)


# Only the three prices with distinct winning odds are strung on the cord.
static func _bid_coins(
	h, s: Dictionary, lot: Dictionary, i: int, x: int, price: int, total: int
) -> void:
	var first: int = lot.lo + 1 - int(Fair.priority(s))
	var preview := price
	var cord := Vector2(x + 29, 630)
	for offset in [0, 3]:
		var start := cord + Vector2(0, offset)
		h.draw_line(start, start + Vector2(254, 0), BROWN if offset else WAX, 3, true)
	for k in 3:
		var amount := first + k
		var id := "fair_ui_price_%d_%d" % [i, amount]
		var picked := amount == price
		var over: bool = h.hover == id
		var mid := Vector2(x + 66 + k * 90, 629)
		h.hits[id] = Rect2(mid - Vector2(42, 40), Vector2(84, 111))
		if over:
			preview = amount
		if picked or over:
			mid.y -= 6
		var face := WAX if picked else (LIT if over else GOLD)
		var ink: Color = h.WHITE if picked else BROWN
		h.draw_circle(mid + Vector2(0, 4), 31, BROWN, true, -1, true)
		h.draw_circle(mid + Vector2(0, 2), 30, Color("b67329"), true, -1, true)
		h.draw_circle(mid, 30, face, true, -1, true)
		h.draw_arc(mid, 28, 0, TAU, 48, LIT, 2, true)
		h.draw_arc(mid, 24, 0, TAU, 48, ink, 1.3, true)
		for side in [-1, 1]:
			h._diamond(mid + Vector2(19 * side, 0), 2, ink)
		h._center(Rect2(mid - Vector2(20, 20), Vector2(40, 40)), str(amount), 29, ink, true)
		var odds: String = ["", "33%", "67%", "稳中"][Fair.chance(s, lot, amount)]
		h._type(mid.x - 40, 693, odds, 21, WAX if picked else INK, 80, 1, true)
	var label := "已投" if price else "稳中需"
	if preview == 0:
		preview = first + 2
	elif preview != price:
		label = "试投"
	var selected := price > 0 and price == preview
	var text := "%s %d 文   ·   差价 %+d 文" % [label, preview, total - preview]
	var panel := Rect2(x + 18, 711, 276, 56)
	h._box(panel, TEAL if selected else Color("e5c795"), Color("ae864e"))
	h._center(panel, text, 21, h.WHITE if selected else INK, true)


static func _bid_quote(h, x: int, lot: Dictionary, q: Dictionary, local: bool) -> void:
	# Overlapping parcels leave room for the full price, even for a pair.
	for j in lot.count:
		_crate(h, Vector2(x + 22 + 16 * j, 421 + (lot.count - 1 - j) * 13), 72, lot.good, false)
	var where := "本埠现卖" if local else "%s  ·  %d 刻" % [q.place, q.cost]
	h._type(x + 112, 452, where, 21, INK, 182, 1, true)
	h._type(x + 112, 490, "整批收 %d 文" % q.total, 25, TEAL, 182, 1, true)
	var compare := "本埠整批 %d 文" % q.home if not local else "不用开船"
	if q.late > 0:
		compare += "  ·  夜航最多 %d 文" % q.late
	h._type(x + 17, 537, compare, 20, WAX if q.late else INK, 278, 1)


static func _bid_result(
	h, x: int, i: int, price: int, rival: int, won: bool, q: Dictionary, local: bool
) -> void:
	var mine := "你出 %d 文" % price if price else "未投标"
	h._type(x + 17, 591, "%s    ·    同行 %d 文" % [mine, rival], 22, INK, 278, 1, true)
	var stamp := Rect2(x + 84, 614, 144, 67)
	var ink := WAX if won else INK
	h._box(stamp, Color.TRANSPARENT, ink, 3, 3)
	h._box(stamp.grow(-6), Color.TRANSPARENT, ink, 2)
	h._center(stamp, "中  标" if won else ("落  标" if price else "未  投"), 29, ink, true)
	var panel := Rect2(x + 18, 711, 276, 56)
	if won and q.aboard:
		var label := "本埠卖价" if local else "看%s航线" % q.place
		h._button("bid_route%d" % i, panel, label, true, "chosen", 22)
	else:
		h._center(panel, "舱里已不足整批" if won else "未花钱", 20, INK)


static func _auction(
	h, s: Dictionary, d: Dictionary, closed: bool, quotes: Array, orders: String
) -> void:
	var trusted := Fair.priority(s)
	var tie := "同价你先拿" if trusted else "同价归同行"
	var terms := (
		"同行三档出价机会均等   ·   信义满 %d 同价优先，现有 %d，%s   ·   散卖差价未扣夜航费"
		% [Fair.threshold(s.river.leaf), s.reputation, tie]
	)
	if closed:
		terms = "揭标时%s    ·    整批收价按当前行情计算" % tie
	h._type(144, 326, terms, 22, h.WHITE, 1310, 1, true)
	var cost := 0
	var size := 0
	var room := Fair.Market.capacity(s)
	for good in Fair.GOODS:
		room -= s.cargo[good]
	var tip := orders if orders else "差价按整批散卖估算。换一枚铜钱改价，再点红钱撤标。"
	var routes := 0
	for i in d.sale.size():
		var lot: Dictionary = d.sale[i]
		var q: Dictionary = quotes[i]
		var local: bool = q.at == s.step % 10
		var price: int = d.values[i]
		var x: int = 144 + 333 * i
		var tint: Color = CARGO[lot.good]
		var rival := Fair.rival(s, lot, i) if closed else 0
		var won := closed and price > 0 and price + int(trusted) > rival
		if price:
			cost += price
			size += lot.count
		h._slip(Rect2(x, 348, 312, 441))
		var strip := Rect2(x + 15, 363, 282, 47)
		h._box(strip, tint, tint.darkened(.4))
		h._center(
			strip, "%s标   ·   %s  ×  %d" % ["甲乙丙丁"[i], lot.good, lot.count], 25, h.WHITE, true
		)
		for side in [-1, 1]:
			_pin(h, strip.get_center() + Vector2(side * 122, 0), 5)
		if not closed or (won and q.aboard):
			_bid_quote(h, x, lot, q, local)
		else:
			for j in lot.count:
				_crate(
					h, Vector2(x + 104 - (lot.count - 1) * 55 + j * 110, 427), 104, lot.good, false
				)
		h._line(x + 22, 552, 268)
		if closed:
			_bid_result(h, x, i, price, rival, won, q, local)
			if won and q.aboard:
				routes += 1
			continue
		h._type(x + 15, 582, "同行暗标    %d ~ %d 文" % [lot.lo, lot.hi], 21, WAX, 282, 1, true)
		_bid_coins(h, s, lot, i, x, price, q.total)
	if closed:
		tip = "点中标单查看航线或本埠卖价，不会自动卖货。" if routes else "收起标单，可回河图继续行船。"
		_footer(h, s, "", tip, "", "", false)
		return
	var err := Fair.bid_error(s, d.sale, d.values)
	if err != "" and (cost > 0 or orders.is_empty()):
		tip = err
	var line := "若全中   ·   付 %d / %d 文   ·   占用空舱 %d / %d 格" % [cost, s.coins, size, room]
	if room < 3 or size > room:
		h._button("bid_market", Rect2(873, 832, 248, 60), "去集市腾舱  E", true, "chosen", 19)
	_footer(h, s, line, tip, "封标揭价", Fair.claim("竞拍", d.values), err == "")


static func _workshop(h, s: Dictionary, d: Dictionary, closed: bool) -> void:
	var preview := s.duplicate(false)
	if closed:
		# Reconstruct the consumed inputs for the final tableau without
		# changing inventory or persisting a second copy of the purse.
		preview.cargo = s.cargo.duplicate()
		for good in Fair.GOODS:
			preview.cargo[good] = 5
	var report := Fair.cook(preview, d.shop, d.values)
	var error := report.is_empty()
	if error:
		report = Fair.cook(s, d.shop, [])
	h._type(148, 341, "余下公料", 20, GOLD, 126, 0, true)
	for i in report.free.size():
		_chip(h, Vector2(295 + 62 * i, 335), report.free[i])
	h._type(
		521, 341, "动用舱货   " + "、".join(report.used) if report.used else "不动舱货", 21, h.WHITE, 303
	)
	h._type(850, 341, "三单加信义 1", 20, GOLD, 213, 1, true)
	if not closed:
		h._button(
			"fair_ui_undo",
			Rect2(1087, 309, 177, 53),
			"撤回上一单",
			not d.values.is_empty(),
			"chosen",
			19
		)
		h._button(
			"fair_ui_clear", Rect2(1278, 309, 165, 53), "清空", not d.values.is_empty(), "quiet", 19
		)
	var tip := "每单只能接一次。回礼和没用完的公料留在店里。"
	for i in d.shop.cards.size():
		var job: Dictionary = d.shop.cards[i]
		var x: int = 144 + 266 * i
		var id := "fair_ui_serve_%d" % i
		var picked: int = d.values.find(i)
		var next := Fair.cook(s, d.shop, d.values + [i])
		var can := not closed and not next.is_empty()
		if h.hover == id and can:
			var delta: Array = next.used.slice(report.used.size())
			var fee := "用舱货" + "、".join(delta) if delta else "只用公料"
			tip = "%s%s，得%d文，回礼是%s。" % [job.name, fee, job.pay, job.tip]
		var y := 383 if h.hover == id and can else 391
		var rect := Rect2(x, y, 246, 393)
		if can:
			h.hits[id] = Rect2(x, 381, 246, 405)
		h._slip(rect)
		var strip := WAX if picked >= 0 else (TEAL if can else INK)
		h._box(Rect2(x + 15, y + 15, 216, 57), strip)
		h._type(x + 20, y + 54, job.name, 26, h.WHITE, 206, 1, true)
		h._type(x + 18, y + 109, "备  料", 18, BROWN, 210, 1)
		_chip(h, Vector2(x + 70, y + 156), job.need[0], 30)
		_chip(h, Vector2(x + 176, y + 156), job.need[1], 30)
		h._type(x + 103, y + 163, "+", 25, INK, 40, 1, true)
		h._line(x + 22, y + 207, 202)
		h._type(x + 23, y + 248, "工钱  %d 文" % job.pay, 24, WAX, 200, 1, true)
		h._type(x + 42, y + 296, "回礼", 20, INK, 69, 2)
		_chip(h, Vector2(x + 155, y + 287), job.tip, 23)
		var label := "第 %d 单" % (picked + 1) if picked >= 0 else "点此接单"
		if not can and picked < 0:
			var short := []
			for good in job.need:
				if good not in report.free and s.cargo[good] <= report.used.count(good):
					short.append(good)
			label = "缺" + "、".join(short)
			if closed or d.values.size() >= 3 or error:
				label = "未接"
		h._box(Rect2(x + 23, y + 325, 200, 47), strip if can or picked >= 0 else Color("d5b789"))
		h._type(x + 25, y + 356, label, 21, h.WHITE if can or picked >= 0 else INK, 196, 1, true)
	var names := []
	for i in d.values:
		names.append(d.shop.cards[i].name)
	var line := (
		"空着灶台   ·   先用公料做一单"
		if not names
		else "  →  ".join(names) + "     ·     得%d文" % report.coins
	)
	if error:
		tip = "舱货变了，做不齐这几单。请撤回或清空重选。"
	_footer(
		h, s, line, tip, "交货收钱", Fair.claim("开坊", d.values), not error and not d.values.is_empty()
	)


# The ledger already contains the draw. Turn only the newest card over,
# without delaying the other hit areas or replaying a draw when reopening.
static func _reveal(h, view: Dictionary, count: int) -> float:
	var now := Time.get_ticks_msec()
	if count != view.flipped:
		view.at = now if count == view.flipped + 1 else -500
		view.flipped = count
	var t := clampf((now - view.get("at", -500)) / 240., 0., 1.)
	if t < 1. and not h.get_tree().process_frame.is_connected(h.queue_redraw):
		h.get_tree().process_frame.connect(h.queue_redraw, CONNECT_ONE_SHOT)
	return t


static func _rapids(h, s: Dictionary, closed: bool, view: Dictionary) -> void:
	var d := Fair.progress(s)
	var deck := Fair.shoals(s)
	var t := _reveal(h, view, d.seen.size())
	for row in 2:
		var y := 325 + 237 * row
		var left := 0
		var danger := 0
		var rewards := []
		for j in 4:
			var i := row * 4 + j
			var revealed: bool = i in d.seen
			if not revealed:
				left += 1
				danger += int(deck[i] == 0)
				if deck[i] > 0:
					rewards.append(deck[i])
			var x := 369 + 171 * j
			var id := "fair_flip%d" % i
			var r := Rect2(x, y, 153, 198)
			if not revealed and not closed:
				h.hits[id] = Rect2(x, y - 9, 153, 209)
				if h.hover == id:
					r.position.y -= 9
			h._box(Rect2(r.position + Vector2(2, 6), r.size), Color("1c0f0c7e"))
			var turning: bool = t < 1. and revealed and d.seen[-1] == i
			if turning:
				var scale_x := maxf(.04, absf(cos(PI * t)))
				var lift := -10. * sin(PI * t)
				if t < .5:
					var narrowing := r.size.x * (1. - scale_x) * .5
					r.position.y += lift
					Back.draw(h, r.grow_individual(-narrowing, 0, -narrowing, 0), row == 1)
					continue
				h.draw_set_transform(
					Vector2(r.get_center().x * (1. - scale_x), lift), 0, Vector2(scale_x, 1)
				)
			if revealed or closed:
				h._slip(r)
				if deck[i] == 0:
					h.draw_texture_rect(REEF, Rect2(x + 17, y + 20, 119, 119), false, WAX)
					h._type(x + 13, y + 163, "暗  礁", 27, WAX, 127, 1, true)
				else:
					h.draw_texture_rect(SAIL, Rect2(x + 12, y + 42, 129, 63), false)
					h._type(x + 13, y + 162, "+%d 文" % deck[i], 28, INK, 127, 1, true)
				if not revealed:
					h._box(r, Color("1b211f88"))
				elif d.seen[-1] == i:
					h._box(r.grow(3), Color.TRANSPARENT, LIT, 12, 3)
			else:
				Back.draw(h, r, row == 1)
			if turning:
				h.draw_set_transform(Vector2.ZERO)
		h._type(147, y + 53, "内  汊" if row == 0 else "外  江", 29, GOLD, 189, 1, true)
		h._type(147, y + 104, "剩 %d 张" % left, 23, h.WHITE, 189, 1, true)
		h._type(147, y + 142, "暗礁 %d 张" % danger, 22, h.WHITE if danger else GREEN, 189, 1)
		rewards.sort()
		h._type(147, y + 182, "、".join(rewards) + " 文" if rewards else "脚钱取尽", 19, GREEN, 189, 1)
	h._slip(Rect2(1073, 315, 383, 458))
	var condition := "有缆护船" if d.guard else "护缆已断"
	if closed:
		condition = "五趟全通" if d.safe == 5 else "见好就收"
		if d.get("bust", false):
			condition = "遇险折返"
	h._type(1097, 375, condition, 28, INK if d.guard else WAX, 335, 1, true)
	h._line(1107, 403, 314)
	h._type(
		1097,
		452,
		"过滩 %d / 5   ·   脚钱 %d 文" % [d.safe, 0 if d.get("bust", false) else d.pot],
		23,
		INK,
		335,
		1,
		true
	)
	if closed:
		h._type(1097, 498, "暗下的牌是没走过的水路", 19, WAX, 335, 1)
		h.draw_texture_rect(
			REEF if d.get("bust", false) else PORT, Rect2(1174, 539, 184, 184), false, WAX
		)
	else:
		h._type(1097, 498, "走通五趟再得信义 1", 19, WAX, 335, 1)
		var allowed: bool = not d.guard and not d.repaired
		var note := "补缆仅一次，断缆后可补。" if not d.repaired else "这趟已经补过缆了。"
		h._type(1097, 555, note, 19, INK, 335, 1)
		h._button(
			"fair_timber",
			Rect2(1116, 589, 296, 60),
			"用舱货补船   ·   木 1",
			allowed and s.cargo["木"] > 0,
			"chosen",
			19
		)
		h._button(
			"fair_rope",
			Rect2(1116, 665, 296, 60),
			"买新缆   ·   3 文",
			allowed and s.coins >= 3,
			"chosen",
			19
		)
	var line := "护缆能挡一次暗礁。翻哪一张，由你挑。" if d.guard else "再撞就丢脚钱。想好再翻。"
	_footer(h, s, line, "左边写着两汊还剩多少张牌、几张暗礁和各趟脚钱。", "收下 %d 文" % d.pot, "fair_bank", d.pot > 0)
