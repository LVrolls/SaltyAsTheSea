extends RefCounted
## One spread of the pilot's handbook. The example is a hypothetical sighting,
## drawn independently of the passage and the player's own chart.
const Gear = preload("res://ui/sea_fittings.gd")
const INK := Color("183636")
const FADE := Color("6c482a")
const RUST := Color("943820")
const RED := Color("862414")
const EDGE := Color("a37040")
const PAPER := Color("f5e1b4")
const DARK := Color("36170e")
const GREEN := Color("115452")


static func draw(h) -> void:
	_covers(h)
	_heading(h, 280, "航海手册", "白帆港")
	_heading(h, 853, "辨认船位", "阿澜记")
	var primer: String = "先跟纪伯过闸，找阿澜跑商攒船钱。" if h.g.story.inland() else "每段航程耗一份补给。靠港卸货，货物换成银币。"
	h._type(280, 244, primer, 19, FADE, 466)
	_entry(h, 280, 303, "定向", "点虚线圈里的目标。\n按 Tab 打开绘图盒，选船员、画航线。")
	_entry(h, 280, 390, "出牌", "点牌或按 1 至 5，花过行动点再开船。\n空格航行，不另耗行动点。")
	_entry(h, 280, 477, "摆船", "红叉是上段目标。看水流和岸影估船位。\n点图摆船，按住拖向下一站可同时定向。")
	_entry(h, 280, 564, "再航", "风平浪静时，看船舵旁的「弃牌快航」。\n按 F 略过这一手，照常花一份补给。")
	_rule(h, 280, 640)
	h._type(280, 682, "练手", 22, RUST, 95, 0, true)
	h._type(362, 682, "下列练习不记入航历", 17, FADE, 370)
	for i in 3:
		var id: String = ["try_decks", "rule_lesson", "practice"][i]
		var title: String = ["试翻牌", "领航练习", "推筹码"][i]
		h._button(id, Rect2(280 + i * 159, 705, 149, 50), title, true, "plain", 19)
	_sample(h)
	_entry(h, 853, 447, "换图", "驶入外海，按 I 看引水笺。\n替阿澜校灯，或在当地测绘、登岸捎信。")
	_entry(h, 853, 538, "拼图", "点桌上的卷轴，展开大海图。\n拖动新图，对准旧图的骑缝印松手。")
	_rule(h, 853, 611)
	var pairs := [
		["R", "量距", "P", "印章", "L", "观物镜"],
		["S", "登岸", "E", "交易", "D", "查弃牌"],
		["M", "展图", "J", "日志", "G", "看船模"]
	]
	for y in pairs.size():
		for x in 3:
			var row: Array = pairs[y]
			var key := Rect2(853 + x * 156, 633 + y * 46, 35, 33)
			h._box(key, GREEN, INK, 5)
			h._center(key, row[2 * x], 19, PAPER, true)
			h._type(key.end.x + 12, key.position.y + 24, row[2 * x + 1], 18, INK, 96)
	h._type(282, 805, "绘图盒    滚轮缩放    右拖移图    Home 找船", 17, FADE, 465, 1)
	var keys := "W 寻宝    C 运河    H 净景    F11 全屏"
	if h.g.has_menu:
		keys += "      F10 菜单"
	h._type(853, 805, keys, 17, FADE, 465, 1)
	h._button("trial", Rect2(220, 892, 282, 55), "暴风试航  B · 不存档", true, "chosen", 20)
	h._button("preview", Rect2(516, 892, 256, 55), "预览风暴与海怪", true, "quiet", 19)
	var level: String = "柔和" if h.g.desk.watch.soft else "标准"
	h._button("soft_light", Rect2(787, 892, 280, 55), "风浪与闪电 · " + level, true, "quiet", 19)
	h._button("back", Rect2(1083, 892, 297, 55), "回到航海桌", true, "action", 21)


static func _covers(h) -> void:
	var r := Rect2(206, 86, 1188, 772)
	h._box(
		Rect2(r.position + Vector2(4, 12), r.size + Vector2(6, 7)),
		Color("120706b8"),
		Color.TRANSPARENT,
		21
	)
	h._box(r, Color("743112"), DARK, 17, 3)
	h._box(r.grow(-6), Color("682412"), Color("d79d50"), 14, 2)
	for side in [-1, 1]:
		var p := Rect2(246 if side < 0 else 801, 104, 553, 725)
		for i in range(5, 0, -1):
			var block := Rect2(p.position + Vector2(3 * i * side, i * 2.8), p.size)
			h._box(block, Color("d9b780"), EDGE if i % 2 == 0 else DARK, 6, 1)
		h._box(p, PAPER, EDGE, 7, 2)
		h.tabletop._wash(h, p.grow(-3), Color("fff6bb28"), Color("b2734121"))
		h._box(p.grow(-15), Color.TRANSPARENT, Color("bd8749bb"), 2)
		for i in 215:
			var pos := p.position + Vector2(12 + (i * 89) % 510, 11 + (i * 113) % 697)
			h.draw_line(pos, pos + Vector2(3 + i % 14, 0), Color("79502813"))
		for i in 32:
			var x: int = 800 + (31 - i) * side
			var tint := Color(DARK, .43 * pow(float(i) / 32., 2.))
			h.draw_line(Vector2(x, 108), Vector2(x, 828), tint, 1.)
		for y in [128, 805]:
			h._diamond(Vector2(800 + side * 530, y), 5, RUST)
	h.draw_line(Vector2(800, 105), Vector2(800, 839), DARK, 2.)
	for y in [163, 335, 584, 763]:
		h.draw_line(Vector2(795, y + 4), Vector2(805, y), DARK, 4., true)
		h.draw_line(Vector2(795, y + 3), Vector2(805, y - 1), Color("c79361"), 2., true)
	h.draw_colored_polygon(
		[
			Vector2(1227, 84),
			Vector2(1260, 84),
			Vector2(1260, 145),
			Vector2(1244, 132),
			Vector2(1227, 145)
		],
		RED
	)
	h._diamond(Vector2(1244, 113), 7, Gear.GOLD)


static func _heading(h, x: int, title: String, caption: String) -> void:
	h._type(x, 179, title, 35, INK, 315, 0, true)
	h._type(x + 325, 176, caption, 18, RUST, 136, 2, true)
	_rule(h, x, 203)


static func _rule(h, x: int, y: int) -> void:
	h._line(x, y, 465, RUST)
	h._line(x, y + 4, 465, Color("c48947"))
	h._diamond(Vector2(x + 233, y + 2), 6, RUST)


static func _entry(h, x: int, y: int, topic: String, copy: String) -> void:
	h._type(x, y, topic, 21, RUST, 72, 0, true)
	h._wrap(x + 68, y, copy, 19, INK, 393)


static func _sample(h) -> void:
	h._type(853, 244, "若灯塔在船东一里，船就在灯塔西一里。", 19, FADE, 465)
	var origin := Vector2(1258, 339)
	var fix := Vector2(927, 339)
	h.draw_texture_rect(Gear.BEACON, Rect2(1209, 265, 98, 98), false, GREEN)
	h.draw_texture_rect(h.ICON.sail, Rect2(841, 272, 176, 84), false)
	var a := Vector2(1202, 326)
	var b := Vector2(1004, 326)
	h.draw_dashed_line(a, b, RUST, 2.6, 8., true, true)
	h.draw_colored_polygon([b - Vector2(9, 0), b + Vector2(10, 9), b + Vector2(10, -9)], RUST)
	for p in [origin, fix]:
		h.draw_circle(p + Vector2(0, 28), 5., RUST, true, -1., true)
	h.draw_line(origin + Vector2(0, 28), fix + Vector2(0, 28), RUST, 1., true)
	for i in range(1, 10):
		var p := fix.lerp(origin, .1 * i)
		h.draw_line(p + Vector2(0, 28), p + Vector2(0, 18 if i == 5 else 23), RUST, 1.4, true)
	h._type(1001, 309, "往西量一里", 19, RUST, 191, 1, true)
	h._type(850, 397, "摆船", 18, GREEN, 155, 1, true)
	h._type(1185, 397, "灯塔", 18, GREEN, 140, 1, true)


static func dispatch(h) -> void:
	var first: bool = h.g.modal == "crossing"
	var delivered: bool = h.g.modal == "charter"
	var author := 1 if first else 3
	var heading := "外海来信" if first else ("航约盖印" if delivered else "边海来信")
	var sender := "白帆港   ·   阿澜" if first else "星图馆   ·   弥拉"
	var note := "白帆海正本送到了，收好。\n\n边港缺粮，烦你带两份货物往东南去。靠了岸，把货交给港里的人。"
	if first:
		note = "照引水笺替我校准灯位，这片海的图卷就归你。也能拿当地的测绘稿和岸上口信来换。\n\n换大船找鲁克，打听正本找弥拉。"
	elif delivered:
		note = "货到了。港里今晚能开灶，给你留了碗鱼汤。\n\n航约盖了印。往后手稿添了新地名，也捎我看看。"
	# An envelope, its folded note, and an impression of the sender's seal.
	h.draw_set_transform(Vector2(800, 482), -.055)
	h._slip(Rect2(-490, -239, 980, 490))
	h.draw_set_transform(Vector2.ZERO)
	h._slip(Rect2(313, 226, 974, 512))
	h._face(author, Rect2(364, 286, 247, 247))
	h._type(348, 584, sender, 23, RUST, 282, 1, true)
	h._line(385, 607, 205, EDGE)
	var c := Vector2(488, 647)
	for row in [[33., DARK], [31., RUST], [29., Color("b63214")], [25., RED]]:
		h.draw_circle(c, row[0], row[1], true, -1., true)
	h.draw_arc(c, 30., -2.9, -.4, 21, Color("fc9b62"), 2., true)
	h.draw_texture_rect(Gear.BEACON, Rect2(c - Vector2(21, 21), Vector2(42, 42)), false, Gear.LIT)
	h.draw_set_transform(Vector2(0, 152))
	_heading(h, 686, heading, "致船长")
	h.draw_set_transform(Vector2.ZERO)
	h._wrap(685, 414, note, 23, INK, 533)
	h._button("back", Rect2(1021, 627, 210, 60), "回到航海桌", true, "quiet", 19)
	if delivered:
		h._button("atlas", Rect2(687, 627, 310, 60), "展开大海图", true, "chosen", 21)
	elif first and h.g.story.has_letters():
		h._button("pilotage", Rect2(666, 627, 186, 60), "接引水笺  I", true, "action", 19)
		h._button("people", Rect2(864, 627, 145, 60), "人物", true, "chosen", 19)
	else:
		h._button("people", Rect2(687, 627, 310, 60), "查看人物", true, "chosen", 21)
