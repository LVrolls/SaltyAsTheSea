extends RefCounted
## The merchant's scale and the five wooden cargo tiles stay in sight at
## the top rail. The near edge holds either the letter or the day's rates.
const INK := Color("213837")
const RED := Color("8d301e")
const SEAL := Color("a43b22")
const STOCK := Color("ebd4a4")
const FACE := Color("102d36")
const COLORS := [
	Color("ac6835"), Color("385a76"), Color("326354"), Color("818789"), Color("723b29")
]

const HOLD := Rect2(765, 21, 292, 84)
const Freight = preload("res://game/freight.gd")
const Market = preload("res://game/canal_market.gd")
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
	var track := (
		"白帆港  ·  立船契"
		if s.step == 80
		else (
			("回运" if s.river.extra else "运河 · 第 %d 折" % (s.river.leaf + 1))
			+ "  ·  已过 %d 刻" % s.river.clock
		)
	)
	h._type(48, 92, track, 19, RED, 300)
	h._box(Rect2(389, 13, 820, 102), Color("2c170f"), h.EDGE, 10, 2)
	h._box(Rect2(395, 19, 808, 90), FACE, h.EDGE, 6)
	h._type(
		414, 56, "船资  %d / %d 文" % [r.rules.capital(s), r.rules.PRICE], 24, h.GOLD, 281, 0, true
	)
	h._type(
		415,
		91,
		(
			"现钱%d   货抵%d   信义%d抵%d"
			% [s.coins, r.rules.used(s) * 2, s.reputation, maxi(0, s.reputation) * 2]
		),
		18,
		h.WHITE,
		293
	)
	h._type(714, 67, "货舱", 19, h.FOAM, 58)
	var k := 0
	for i in 5:
		var good: String = r.rules.GOODS[i]
		for unit in s.cargo[good]:
			if r.grabbed != k:
				_counter(h, Vector2(803 + k * 55, 61), good, COLORS[i])
			k += 1
	for slot in range(k, 5):
		h.draw_circle(Vector2(803 + slot * 55, 62), 23, Color("081b20"), true, -1., true)
		h.draw_arc(Vector2(803 + slot * 55, 62), 22, 0, TAU, 42, Color("987148"), 1.5, true)
	h._button(
		"market",
		Rect2(1065, 33, 123, 59),
		"收摊  E" if r.page == "market" else "集市  E",
		s.step < 80 and not r.flying,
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
	var next := "回船坞  G" if s.river.extra or s.river.leaf == 7 else "去下游  G"
	h._tab("goto10", Rect2(1400, 247, 183, 60), next, Color("195457"), 21)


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
	var swapped: bool = i == 1 and s.river.chartered
	var choice: bool = i == 1 and not o.done and not s.river.extra
	var title: String = (
		"包船 · " + r.charter.name if swapped else "%s  ·  %s" % [o.title, r.place(o.to)]
	)
	var pay: int = r.charter.pay if swapped else o.pay
	h._type(x + 80, 799, title, 24, INK, 254, 0, true)
	h._type(x + 319, 799, "%d 文" % pay, 23, tint, 114, 2, true)
	h._line(x + 21, 812 if choice else 822, 411)
	var y := 841 if choice else 861
	var button := Rect2(x + 27, 853, 403, 47) if choice else Rect2(x + 27, 879, 403, 67)
	if choice:
		var label: String = (
			("可领  ·  " if r.charter.ready else "或  ")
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
		goods.append(
			(
				"%s × %d" % [good, o.need[good]]
				if o.done
				else "%s %d/%d" % [good, mini(s.cargo[good], o.need[good]), o.need[good]]
			)
		)
	h._type(x + 27, y, "    ".join(goods), 21, INK, 288, 0, true)
	h._type(x + 308, y, "限第 %d 刻" % o.time, 18, tint, 122, 2)
	if closed:
		h._box(button, Color("e5cda2"), tint, 4)
		h._center(button, "交讫   +%d 文" % o.pay if o.done else "过时 · 余货可另卖", 23, tint, true)
		return
	var lot := Freight.bundle(s, o)
	var label := "找货源"
	var accent := false
	var here: int = s.step % 10
	if r.express == i:
		var turn: Dictionary = r.detour()
		if turn:
			id = "detour"
			var delay := "多 %d 刻" % turn.extra if turn.extra else "不绕路"
			label = "先停%s  ·  %s" % [r.place(turn.quay), "会误单" if turn.late else delay]
		else:
			h._center(button, "货已齐  ·  空格送货", 21, tint, true)
			return
	elif o.available:
		label = "交货   +%d 文" % o.pay
		accent = true
	elif o.missing.is_empty():
		label = "送到" + r.place(o.to)
		accent = true
	elif lot and (here in o.sources or not r._has_source(o)):
		label = "装%s   ·   花 %d 文" % [lot.label, lot.cost]
		accent = s.coins >= lot.cost and r.rules.used(s) + lot.items.size() <= 5
	else:
		for at in o.sources:
			if Freight.bundle(s, o, at):
				label = "去%s备货" % r.place(at)
				break
	var cost := Freight.Water.cost(s.river.leaf, here, o.to)
	if s.river.clock + cost > o.time:
		h._center(button, "赶不上了  ·  直达也要 %d 刻" % cost, 19, RED, true)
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


static func _salt_offer(r) -> bool:
	var s: Dictionary = r.state
	return (
		s.river.leaf == 0
		and 1 in r.letter.targets
		and not (s.flags.has("upper_fish") or s.flags.has("upper_scale"))
	)


static func _sailing(h, r) -> void:
	var s: Dictionary = r.state
	var target: int = r.dest
	var here: int = s.step % 10
	var packet := Rect2(1000, 749, 562, 225)
	h._box(packet, Color("0e2e32"), h.GOLD, 10, 2)
	h._box(packet.grow(-7), Color.TRANSPARENT, h.EDGE, 5)
	if target < 0:
		h._type(1036, 799, "点河图上的码头，自选去处", 24, h.WHITE, 492, 0, true)
		h._type(1036, 844, _quotes(r, here), 20, h.FOAM, 495)
		if not s.river.extra and r.letter.targets:
			var line: String = "捎信  ·  " + r.letter.title
			if r.letter.actions:
				line = "回信  ·  " + r.letter.title
			elif _salt_offer(r):
				line = "葛嫂收一包盐，出 7 文  ·  看信"
			h._button("read_note", Rect2(1033, 882, 496, 66), line, true, "quiet", 20)
		else:
			var tip := "按 G 选下游，出闸后换新货单。"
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
		note = "出闸后本折货单作废，钱和余货随船。"
		if plan.late:
			note = "错过闸时，收 %d 文夜航费。" % plan.fee
	else:
		note = _quotes(r, target)
	h._type(1032, 839, note, 20, h.FOAM, 492)
	var tip := ""
	var go := "开船    空格"
	if target == 10:
		tip = "此行直抵船坞。" if title == "白帆港船坞" else r.next_bill
		go = "过闸    空格"
	elif not plan.allowed:
		tip = "来不及了。可就地做生意，或选下游出闸。"
	elif r.express >= 0 and plan.arrival <= r.bills[r.express].time:
		go = "送货  +%d 文    空格" % r.bills[r.express].pay
		tip = "到埠即交单，按右键撤回航线。"
		if r.express == 0 and _salt_offer(r) and here == 0:
			if s.cargo["盐"] > 2:
				tip = "多的一包盐，银鱼汊的葛嫂出 7 文。"
			elif Market.market(s)[3].can_buy:
				tip = "想顺路赚 5 文？按 E 多买一包盐，先停银鱼汊。"
			else:
				tip = "盐刚好够交单。匀给葛嫂就缺一包。"
	elif target in r.letter.targets and not plan.late:
		tip = "靠岸按 L 回信  ·  " + r.letter.title
		if target == 1 and _salt_offer(r):
			tip = "葛嫂收一包盐，出 7 文。靠岸按 L 回信。"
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
	var p: int = r.mouse_quay
	if p >= 0 and p < 10 and p != r.state.step % 10:
		var path := Freight.trip(r.state, p)
		msg = "%s   ·   %d 刻能到    /    %s" % [r.place(p), path.cost, _quotes(r, p)]
	elif p == 10:
		msg = "过闸去" + r.place(10) + "。未交的货单就此作废。"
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
		["选航路", "点河图上的码头，看收价和耗时。空格开船，沿途不靠岸。右键撤线。"],
		["看行情", "圆印是特产，方印是紧俏货。按 E 打开集市，拖筹码进舱买货，拖回摊上卖。"],
		["接急单", "点单备货，货齐后按空格送达。若改过航线，再点货单。最后一刻交货也算。"],
		["看旗子", "红旗处按 L 回信。T 逛行市，D 找人，J 查账。B 看包船，能顶第二单。"],
		["赶船闸", "一折十二刻。按 G 选下游，出闸后货单作废。过时每刻收四文，最多收走现钱。"],
		["换海船", "到船坞时，余货、信义各抵两文。八折付清另得一银。若有短缺，可回运补款。"],
	]
	for i in lines.size():
		var y := 360 + 69 * i
		h._type(250, y, lines[i][0], 24, RED, 155, 0, true)
		h._type(416, y, lines[i][1], 22, INK, 927)
	h._button("back", Rect2(1088, 769, 244, 70), "回河图   Esc", true, "chosen", 22)


static func _yard(h, r) -> void:
	var s: Dictionary = r.state
	var capital: int = r.rules.capital(s)
	var ready: bool = r.rules.ready(s)
	h.draw_rect(Rect2(0, 130, 1600, 870), Color("2116109d"))
	h._slip(Rect2(149, 165, 1302, 747))
	h._type(220, 249, "白帆港   ·   归燕号", 40, INK, 674, 0, true)
	h._type(
		861,
		246,
		"交单 %d    /    停靠 %d 次    /    夜航费 %d 文" % [s.river.orders, s.river.stops, s.river.fees],
		22,
		RED,
		505,
		2,
		true
	)
	h._line(215, 282, 1152)
	h._wrap(219, 336, r.letter.text, 25, INK, 1140)
	for i in 4:
		var vals := [
			["现钱", s.coins],
			["余货折价", r.rules.used(s) * 2],
			["乡亲担保", s.reputation * 2],
			["合计", capital]
		]
		var x := 220 + i * 291
		h._box(Rect2(x, 415, 269, 111), FACE if i == 3 else Color("e9cd9d"), h.EDGE, 5, 2)
		h._center(Rect2(x, 424, 269, 37), vals[i][0], 19, h.FOAM if i == 3 else INK, true)
		h._center(Rect2(x, 461, 269, 55), "%d 文" % vals[i][1], 29, h.WHITE if i == 3 else RED, true)
	if ready:
		var extra: String = "八折付清，船行多赠一枚银币。" if not s.river.extra else "船行结清了回程的脚钱。"
		h._type(218, 609, "船契三百文。" + extra, 27, INK, 1152, 1, true)
		h._type(222, 675, "余钱每七十文换一银，最多带三银出海。", 22, RED, 1145, 1)
		var label := (
			"买下归燕号  ·  带 %d 银出海" % r.rules.projected_bonus(s) if h.g.story.inland() else "交清船款，结束重游"
		)
		h._button("pay", Rect2(499, 744, 602, 82), label, true, "action", 25)
	else:
		h._type(220, 599, "船款还差 %d 文。挑一折回运，船行每单多付二十文。" % (300 - capital), 26, RED, 1150, 0, true)
		h._type(220, 642, "货留在船上。出闸直接回船坞，不用再走全程。", 21, INK, 1104)
		for i in 8:
			h._button(
				"extra%d" % i,
				Rect2(219 + 292 * (i % 4), 687 + 87 * (i / 4), 269, 71),
				"%d   %s" % [i + 1, r.rules.CHAPTERS[i]],
				true,
				"chosen",
				23
			)


static func draw(h, r) -> void:
	_header(h, r)
	if r.flying:
		h._slip(Rect2(171, 788, 1258, 163))
		h._type(212, 855, "往  " + r.heading, 29, RED, 827, 0, true)
		h._type(212, 910, r.notice, 23, INK, 918)
		h._button("canal_skip", Rect2(1160, 836, 220, 69), "靠岸  空格", true, "chosen")
		return
	match r.page:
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
