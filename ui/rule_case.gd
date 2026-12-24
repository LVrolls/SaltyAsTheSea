extends RefCounted
## The instrument's scale, reciprocal bearing and a loose pilot's card.
const WOOD = preload("res://art/walnut.png")
const GREEN := Color("103d3e")
const DEEP := Color("0a292d")
const BRASS := Color("ebb962")
const CREAM := Color("fff0c7")
const LINE := Color("9d6d37")
const OXIDE := Color("9a361d")
const QUESTIONS := [
	"白帆港向东 2 海里有一只漂流瓶。把尺尾 B 放在瓶子的位置。",
	"从船上看，白礁在正南约 1 海里。把 B 放在你推测的船位。",
	"两座浮标距船各 2.5 海里。船在浮标东面。把 B 放在推测的船位。"
]
const HINTS := [
	"点「从白帆港起」，选 2 海里，再点罗盘的东。也可直接向右拖尺。", "从白礁反过来量。想一想，礁石在南边，船在哪边？", "以两座浮标为圆心，各画一个半径 2.5 海里的圆。用右侧交点。"
]


static func _trim(h, box: Rect2) -> void:
	h._box(Rect2(box.position + Vector2(2, 8), box.size), Color("17110abe"), Color.TRANSPARENT, 12)
	h._box(box, Color("491c0a"), BRASS, 11, 2)
	h.draw_texture_rect(WOOD, box.grow(-5), false)
	h._box(box.grow(-9), GREEN, BRASS, 7, 2)
	h._box(box.grow(-15), Color.TRANSPARENT, LINE, 4)
	for p in [
		box.position + Vector2(9, 9),
		box.end - Vector2(9, 9),
		box.position + Vector2(9, box.size.y - 9),
		box.position + Vector2(box.size.x - 9, 9)
	]:
		h.draw_circle(p, 5, BRASS)
		h.draw_line(p - Vector2(2, 2), p + Vector2(2, 2), LINE, 1.5)


static func _compass(h, r) -> void:
	var c := Vector2(1370, 280)
	for i in [
		[129, DEEP],
		[125, LINE],
		[122, BRASS],
		[116, DEEP],
		[112, Color("ecc989")],
		[109, Color("fae7b9")]
	]:
		h.draw_circle(c, i[0], i[1], true, -1, true)
	for j in 72:
		var ray := Vector2.from_angle(TAU * j / 72)
		h.draw_line(c + ray * 104, c + ray * (92 if j % 3 == 0 else 99), LINE, 1.5, true)
	for i in 8:
		var d := Vector2.from_angle(PI * i / 4. - PI / 2.)
		var side := d.orthogonal() * 12
		var point := c + d * (70 if i % 2 == 0 else 52)
		h.draw_colored_polygon([c, c + side, point], Color("498083"))
		h.draw_colored_polygon([c, c - side, point], Color("d49549"))
		if r.a.is_finite() and not r.passed:
			var id := "bearing%d" % i
			h.hits[id] = Rect2(c + d * 82 - Vector2.ONE * 26, Vector2.ONE * 52)
			if h.hover == id:
				h.draw_circle(c + d * 82, 20, BRASS, true, -1, true)
		if i % 2 == 1:
			h._center(
				Rect2(c + d * 79 - Vector2(21, 12), Vector2(42, 24)), r.NAMES[i], 14, DEEP, true
			)
		else:
			h._center(
				Rect2(c + d * 83 - Vector2(17, 15), Vector2(34, 30)),
				r.NAMES[i],
				18,
				OXIDE if i == 0 else DEEP,
				true
			)
	if r.valid_pair():
		var arrow: Vector2 = (r.b - r.a).normalized()
		var crosswise := arrow.orthogonal() * 7
		h.draw_line(c - arrow * 64, c + arrow * 67, DEEP, 3, true)
		h.draw_colored_polygon([c + arrow * 70, c + crosswise, c - crosswise], OXIDE)
		h.draw_colored_polygon([c - arrow * 64, c + crosswise, c - crosswise], GREEN)
	h.draw_circle(c, 12, DEEP)
	h.draw_circle(c, 9, BRASS)
	h.draw_circle(c - Vector2(2, 2), 4, CREAM)


static func _notes(h, r) -> void:
	_trim(h, Rect2(1172, 36, 396, 920))
	var caption := "阿澜的领航课" if r.practice else "船长的量尺"
	h._center(Rect2(1200, 75, 340, 51), caption, 30, BRASS, true)
	h._line(1212, 135, 316, LINE)
	_compass(h, r)
	if r.a.is_finite() and not r.passed:
		h._center(Rect2(1201, 404, 339, 28), "点方位转尺", 16, BRASS, true)
	h._button("back", Rect2(1209, 861, 321, 59), "收尺回桌   Esc", true, "paper", 20)
	if not r.practice:
		r.slips.draw(h, r)
		return
	h._slip(Rect2(1201, 434, 339, 399))
	var heading: String = ["一  ·  拾漂流瓶", "二  ·  隔礁望船", "三  ·  两圆辨位"][r.lesson]
	var first: String = QUESTIONS[r.lesson]
	var other: String = HINTS[r.lesson]
	h._type(1228, 491, heading, 23, OXIDE, 284, 0, true)
	h._line(1229, 510, 281)
	h._wrap(1230, 553, first, 21, DEEP, 280)
	h._line(1229, 656, 281)
	if r.passed:
		h._type(1230, 702, "阿澜  ·  批注", 23, h.WATER, 281, 1, true)
		h._wrap(1230, 744, r.reply, 19, DEEP, 280)
	else:
		h._wrap(1230, 703, other, 19, GREEN, 279)


static func draw(h, r) -> void:
	_notes(h, r)
	var head := Rect2(42, 26, 1084, 144)
	_trim(h, head)
	var title: String = "领航练习  ·  不存档" if r.practice else "海图量距  ·  " + h.g.location_label()
	h._type(77, 80, title, 23, BRASS, 336, 0, true)
	var cue := "在纸上拖动量尺，也可以依次点起点 A 和终点 B。"
	if r.passed:
		cue = "本课完成，看看阿澜留下的批注。" if r.lesson < 2 else "三课完成！收尺回桌，到自己的图上试试吧。"
	elif r.reply != "":
		cue = r.reply
	elif r.sight_line:
		if r.locked():
			cue = "拖动 B 微调，确定后把船棋放到 B。" if r.sight_line.reverse else "拖动 B 微调，写下地名。落笔不改航线。"
		elif r.sight_line.reverse:
			cue = "A 是你标的%s。从这里倒着量，B 是估计船位。" % r.sight_line.name
		else:
			cue = "A 是估计船位。选尺长、点罗盘，或直接点出%s。" % r.sight_line.name
	elif r.locked():
		cue = "拖动 B 针微调，点别处重测，右键清空。"
	elif r.a.is_finite():
		cue = "选尺长后点右侧罗盘定向，也可以在海图上直接选 B。"
	h._type(404, 79, cue, 20, CREAM, 677, 2)
	h._type(78, 132, "定距", 19, BRASS, 67, 0, true)
	for i in 6:
		var length: float = r.notch(i + 1)
		var text := str(int(length)) if floorf(length) == length else str(length)
		var chosen := is_equal_approx(length, r.span)
		h._button(
			"length%d" % (i + 1),
			Rect2(144 + 90 * i, 100, 82, 42),
			text,
			r.a.is_finite() and not r.passed,
			"action" if chosen else "paper",
			19
		)
	h._type(688, 130, "海里", 19, BRASS, 62, 0, true)
	var info := "先选 A，再定尺长" if not r.a.is_finite() else "点罗盘的八个方位可转尺"
	if r.span > 0.:
		info = "已定 %.1f 海里  ·  再点解锁" % r.span
	h._type(754, 130, info if not r.passed else "阿澜  ·  白帆港领航员", 18, h.FOAM, 327, 2)
	_trim(h, Rect2(42, 749, 1084, 207))
	var has: bool = r.valid_pair()
	var ready: bool = r.locked() and not r.passed
	h._type(80, 816, "%.2f 海里" % r.miles() if has else "—  海里", 31, BRASS, 206, 0, true)
	h._type(300, 813, "A → B    " + (r.heading() if has else "—"), 21, CREAM, 228, 0, true)
	h._type(554, 813, "B → A    " + (r.heading(true) if has else "—"), 21, CREAM, 225, 0, true)
	h._line(79, 839, 1007, LINE)
	var start := "从船棋起"
	if r.practice:
		start = ["从白帆港起", "从白礁起", "从北浮标起"][r.lesson]
	h._button(
		"rule_base",
		Rect2(795, 776, 145, 51),
		start,
		not r.passed and (r.practice or r._sheet.contains(r._sheet.marker)),
		"chosen",
		18
	)
	if r.practice and r.lesson == 2:
		h._button("rule_target", Rect2(949, 776, 144, 51), "从南浮标起", not r.passed, "chosen", 18)
	elif r.slips.ticket and ready:
		h._button("rule_relay", Rect2(949, 776, 144, 51), "从 B 接量", true, "chosen", 18)
	elif not r.practice and r._sheet.contains(r._sheet.last_target):
		h._button("rule_target", Rect2(949, 776, 144, 51), "从红叉起", true, "chosen", 18)
	else:
		h._button(
			"rule_reset",
			Rect2(949, 776, 144, 51),
			"重新量",
			r.a.is_finite() and not r.passed,
			"quiet",
			18
		)
	var ink_label := "青线已落墨" if r._inked else "画直线"
	h._button("rule_ink", Rect2(77, 860, 156, 61), ink_label, ready and not r._inked, "paper", 20)
	h._button(
		"rule_circle", Rect2(246, 860, 162, 61), "以 A 画圆", ready and not r._circled, "paper", 20
	)
	h._button(
		"rule_undo", Rect2(421, 860, 143, 61), "撤回笔迹", r._own_ink > 0 and not r.passed, "quiet", 19
	)
	if r.practice:
		h._type(590, 898, "第 %d / 3 课" % (r.lesson + 1), 19, h.FOAM, 196, 1)
		if r.passed:
			h._button(
				"rule_next",
				Rect2(809, 860, 285, 61),
				"下一课" if r.lesson < 2 else "重新练习",
				true,
				"action",
				22
			)
		else:
			h._button("rule_trial", Rect2(809, 860, 285, 61), "核对 B 点", ready, "action", 22)
	else:
		var naming: bool = r.sight_line and not r.sight_line.reverse
		var title_b := "记下%s" % r.sight_line.name if naming else "给 B 写题注"
		h._button(
			"rule_label",
			Rect2(577, 860, 156, 61),
			title_b,
			ready,
			"action" if naming else "paper",
			18
		)
		h._button("rule_stamp", Rect2(743, 860, 137, 61), "给 B 盖章", ready, "chosen", 18)
		if h.v.phase == "sailing":
			h._button(
				"rule_place",
				Rect2(890, 860, 204, 61),
				"把船棋放到 B",
				ready,
				"paper" if naming else "action",
				19
			)
		else:
			h._type(890, 898, "手稿跨航次保留", 17, h.FOAM, 204, 1)
