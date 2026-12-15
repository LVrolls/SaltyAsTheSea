extends RefCounted
## Sealed dispatches from the pilot. Keep the pencil grid and the coloured
## marks on the actual chart, with the letter resting on the near rail.
const Cut = preload("res://game/seal_art.gd")
const TITLES := ["逆浪拍舷", "深海巨影", "破晓归航"]
const COURSES := ["向东两里，赶在风暴前出港。", "保持东向，再走两里。留神船舷！", "向西一里、向北两里。天快亮了。"]
const CLUES := ["暴雨把船推向南边。我们在红叉正南一海里。", "触手掀起了大浪。船比红叉向北偏了一海里。", "从船上看，北灯塔在正西两海里。它和船在同一条纬线上。"]
const INK := Color("17393a")
const RED := Color("982f1e")
const GOLD := Color("ffdb8a")


static func _stamps(h, t) -> void:
	for i in 3:
		var p := Vector2(116 + i * 65, 113)
		var filled: bool = i < t.leg or (i == t.leg and t.passed)
		h.draw_circle(p + Vector2(1, 3), 29, Color("210c0a90"), true, -1, true)
		h.draw_circle(p, 29, Color("663618") if filled else INK, true, -1, true)
		h.draw_circle(p, 27, RED if filled else Color("134c4d"), true, -1, true)
		h.draw_arc(p, 24, 0, TAU, 48, GOLD if i <= t.leg else Color("9e946d"), 1.5, true)
		var icon = Cut.FILES[[7, 5, 2][i]]
		h.draw_texture_rect(
			icon,
			Rect2(p - Vector2(21, 21), Vector2(42, 42)),
			false,
			GOLD if i <= t.leg else Color("9e946d")
		)
		if i == t.leg and not filled:
			h._diamond(p + Vector2.UP * 29, 5, GOLD)


static func draw(h, t) -> void:
	h._box(Rect2(34, 21, 304, 128), Color("201109a1"), Color.TRANSPARENT, 9)
	h._box(Rect2(30, 16, 304, 128), INK, h.EDGE, 9, 2)
	h._box(Rect2(35, 21, 294, 118), Color.TRANSPARENT, Color("90794a"), 7)
	h._type(44, 57, "暴风试航    /    第 %d 段" % (t.leg + 1), 22, GOLD, 276, 1, true)
	_stamps(h, t)
	h._button("back", Rect2(1366, 27, 206, 55), "收起试航  Esc", true, "quiet", 19)
	h._watch(Vector2(735, 21))
	if t.running:
		var rail := Rect2(355, 892, 890, 81)
		h._box(rail, INK, h.EDGE, 9, 2)
		h._box(rail.grow(-5), Color.TRANSPARENT, Color("987645"), 7)
		h._type(381, 942, TITLES[t.leg], 24, GOLD, 147, 0, true)
		h._type(531, 941, COURSES[t.leg], 21, h.WHITE, 450)
		h._button("trial_next", Rect2(1015, 907, 207, 51), "跳过航行  空格", true, "chosen", 18)
		return
	h._slip(Rect2(93, 831, 1414, 156))
	h._face(1, Rect2(119, 857, 104, 104))
	h._type(251, 877, "阿澜  ·  " + TITLES[t.leg], 23, RED, 292, 0, true)
	var title := (
		"航印 %d / 3   ·   复测 %d 次" % [t.leg + 1, t.misses] if t.passed else "每格一海里   ·   红叉记目标"
	)
	h._type(564, 877, title, 19, INK, 453)
	var text: String = t.reply if t.passed else CLUES[t.leg]
	h._type(250, 920, text, 24, INK, 827, 0, true)
	var hint := "点海图或拖动摆船，按空格核对。Shift 拖绘，右键撤笔。"
	if not t.passed and not t.reply.is_empty():
		hint = t.reply
	if t.passed:
		hint = "船棋由你摆放，青线连接你推断的船位。练习与正式航次分开。"
	h._type(251, 958, hint, 19, RED if not t.reply.is_empty() and not t.passed else INK, 804)
	var final: bool = t.passed and t.leg == 2
	if not t.passed:
		h._button("trial_replay", Rect2(1089, 875, 152, 67), "重看  R", true, "chosen", 19)
	elif final:
		h._button(
			"trial_print",
			Rect2(1089, 875, 152, 67),
			"印制海图" if t.photo == "" else "查看",
			not t.taking,
			"chosen",
			19
		)
	var verb := "完成" if final else ("下一段" if t.passed else "核对")
	h._button(
		"trial_next",
		Rect2(1252, 875, 226, 67),
		verb + "   空格",
		t.passed or t.guess.is_finite(),
		"action",
		20
	)
