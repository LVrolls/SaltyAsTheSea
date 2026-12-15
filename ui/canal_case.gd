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
const MARKET := Rect2(155, 393, 1272, 337)


static func drop(id: String, at: Vector2) -> bool:
	return HOLD.has_point(at) if id.begins_with("buy") else MARKET.has_point(at)


static func pick(r, at: Vector2) -> bool:
	var n := 0
	var quotes: Array = r.rules.market(r.state)
	for i in quotes.size():
		var item: Dictionary = quotes[i]
		if item.can_buy and at.distance_to(Vector2(206 + 257 * i, 438)) <= 36:
			r.holding = "buy%d" % i
			return true
		for count in item.count:
			if at.distance_to(Vector2(803 + n * 55, 61)) <= 27:
				r.holding = "sell%d" % i
				r.grabbed = n
				return true
			n += 1
	return false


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
	h._type(47, 58, r.stop.place, 30, INK, 294, 0, true)
	var track := "第 %02d 站   /   80" % (s.step + 1) if s.step < 80 else "付船款"
	h._type(48, 92, r.stop.kind + "   ·   " + track, 19, RED, 300)
	h._box(Rect2(389, 13, 820, 102), Color("2c170f"), h.EDGE, 10, 2)
	h._box(Rect2(395, 19, 808, 90), FACE, h.EDGE, 6)
	h._type(
		414, 56, "船资  %d / %d 文" % [r.rules.capital(s), r.rules.PRICE], 24, h.GOLD, 281, 0, true
	)
	h._type(415, 91, "现钱 %d 文    信义 %d" % [s.coins, s.reputation], 19, h.WHITE, 285)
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
		"泊船存档   Esc" if r.page == "landing" else "回码头   Esc",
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


static func _market(h, r) -> void:
	var quotes: Array = r.rules.market(r.state)
	h._box(Rect2(113, 278, 1374, 652), Color("230f0bc0"), h.EDGE, 14, 2)
	h._slip(Rect2(108, 269, 1374, 649))
	h._type(167, 334, r.stop.place + "  ·  今日行价", 34, INK, 518, 0, true)
	h._type(696, 331, "集市还能买 %d 件，码头生意另算" % quotes[0].stock, 21, RED, 466, 2)
	h._button("market", Rect2(1199, 291, 223, 61), "回码头  E", true, "chosen", 21)
	h._line(161, 367, 1263)
	for i in quotes.size():
		var item: Dictionary = quotes[i]
		var x := 158 + 257 * i
		h._box(Rect2(x, 396, 237, 333), Color("f6e3be"), h.EDGE, 6, 2)
		_counter(h, Vector2(x + 48, 438), item.good, COLORS[i])
		h._type(x + 86, 447, "持有 %d 件" % item.count, 22, INK, 137, 0, true)
		h._line(x + 15, 479, 205)
		h._type(
			x + 14,
			518,
			("船坞折 %d 文" if r.state.step == 79 else "下站集市收 %d 文") % item.next,
			22,
			RED if item.next > item.buy else INK,
			208,
			1,
			true
		)
		h._button(
			"buy%d" % i,
			Rect2(x + 15, 547, 207, 70),
			"买入   %d 文" % item.buy,
			item.can_buy,
			"chosen",
			21
		)
		h._button(
			"sell%d" % i,
			Rect2(x + 15, 632, 207, 70),
			"卖出   %d 文" % item.sell,
			item.can_sell,
			"action",
			21
		)
	h._type(163, 793, r.notice, 21, RED, 708, 0, true)
	h._type(881, 793, r.stop.forecast, 20, INK, 533, 2, true)
	h._type(
		163,
		856,
		"拖筹码进舱买货，拖回集市卖货。船坞收余货每件 %d 文，信义每点抵 %d 文。" % [r.rules.SALVAGE, r.rules.SURETY],
		21,
		INK,
		1244
	)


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


static func draw(h, r) -> void:
	_header(h, r)
	if r.page == "book":
		_book(h, r)
		return
	if r.page == "market":
		_market(h, r)
		if r.holding != "":
			var i := int(r.holding[-1])
			h.draw_rect(
				HOLD if r.holding.begins_with("buy") else MARKET,
				h.GOLD if drop(r.holding, r.pointer) else RED,
				false,
				4.
			)
			_counter(h, r.pointer, r.rules.GOODS[i], COLORS[i])
		return
	if r.flying:
		h._slip(Rect2(171, 835, 1258, 137))
		h._type(212, 889, "往  " + r.rules.places(r.state)[r.state.step], 23, RED, 570, 0, true)
		h._type(212, 939, r.notice, 24, INK, 937, 0, true)
		h._button("canal_skip", Rect2(1175, 872, 207, 65), "靠岸  空格", true, "chosen")
		return
	var scene: Dictionary = r.stop
	var job: bool = r.page == "work"
	var heading: String = r.puzzle.title if job else scene.speaker
	var body: String = r.puzzle.text if job else scene.text
	var choices: Array = r.puzzle.labels if job else scene.choices
	h._box(Rect2(78, 700, 1456, 287), Color("26130caa"), Color.TRANSPARENT, 9)
	h._slip(Rect2(72, 693, 1456, 287))
	h._type(111, 746, heading, 25, RED, 319, 0, true)
	h._type(428, 743, r.notice, 19, INK, 771, 0)
	if job:
		h._button("back", Rect2(1212, 707, 273, 52), "先不接", true, "quiet")
	elif r.rules.can_pilot(r.state):
		var key: String = {1: "tow", 4: "sound", 8: "fish"}[int(r.state.step) % 10]
		var amount: int = r.rules.pilot_amount(r.state, key)
		var name: String = {
			"tow": "牵缆   +%d 文" % amount,
			"sound": "试水   +%d 信义" % amount,
			"fish": "捞货   +1 " + r.rules.pilot_good(r.state)
		}[key]
		h._button("pilot", Rect2(1212, 707, 273, 52), name + "   R", true, "action", 18)
	h._line(109, 770, 1374)
	h._wrap(112, 811, body, 23, INK, 766)
	h._type(112, 942, scene.forecast if not job else "接活不耽误开船。", 20, RED, 764, 0, true)
	for i in choices.size():
		var active: bool = job or choices[i].available
		var label: String = choices[i] if job else choices[i].label
		var y := 789 + i * 58
		var style := "action" if r.state.step == 80 and r.rules.ready(r.state) else "chosen"
		h._button(
			"pick%d" % i, Rect2(905, y, 306, 51), "%d   %s" % [i + 1, label], active, style, 20
		)
		if not job:
			var terms: String = choices[i].effect if active else choices[i].reason
			h._type(1226, y + 33, terms, 18, INK if active else RED, 266)
