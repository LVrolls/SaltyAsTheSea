extends Control
## Canvas coordinates match the fixed camera. Hit areas are registered by
## the same functions that draw them, so keyboard and pointer share actions.
const BOOK = preload("res://art/type/NotoSerifCJK-Bold.otf")
const BODY = preload("res://art/type/NotoSansCJK-Regular.otf")
const HARBOR = preload("res://art/harbor.png")
const EMBLEM = preload("res://art/emblem.svg")
const ICON = {
	"anchor": preload("res://art/cards/anchor.svg"),
	"crate": preload("res://art/cards/crate.svg"),
	"compass": preload("res://art/cards/compass.svg"),
	"sail": preload("res://art/cards/sail.svg"),
	"fish": preload("res://art/cards/fish.svg"),
	"repair": preload("res://art/cards/repair.svg")
}
const INK := Color("102d36")
const SEA := Color("1c4b50")
const WATER := Color("286963")
const FOAM := Color("add8c9")
const WHITE := Color("fff1d2")
const GOLD := Color("edbf71")
const EDGE := Color("ad8045")
const RED := Color("b44426")
const PAPER := Color("f2dfb7")
const DIM := Color("a8bcb2")
const CREW := ["天文学者", "商人", "探险家"]
const SKILL := ["观星测绘 · 每回合可用", "沿途交易 · 大货舱", "跳帮夺货 · 加固船体"]
const TOOLS := ["定向", "画航线", "墨笔", "题注", "撤销", "清线", "擦除", "摆船", "旗", "锚", "礁", "海怪"]
const FACES := ["fisher", "pilot", "wright", "keeper"]
const Atlas = preload("res://game/atlas.gd")
const Story = preload("res://game/story.gd")
var faces := []
var tabletop := preload("res://ui/tabletop.gd").new()
const HEADINGS := ["东", "东南", "南", "西南", "西", "西北", "北", "东北"]
var g
var v
var hits := {}
var hover := ""
var focus_text: LineEdit
var as_hand := false
var _prop := ""
var _cruise_area := Rect2()
var _cruise_hint := false


func build(controller) -> void:
	g = controller
	v = g.v
	for face in FACES:
		var path := "res://art/portraits/%s.svg" % face
		faces.append(load(path) if ResourceLoader.exists(path) else EMBLEM)
	size = Vector2(1600, 1000)
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_text = LineEdit.new()
	add_child(focus_text)
	focus_text.position = Vector2(565, 464)
	focus_text.size = Vector2(470, 56)
	focus_text.placeholder_text = "输入地名或提示，最多 10 个字"
	focus_text.add_theme_font_override("font", BODY)
	focus_text.add_theme_font_size_override("font_size", 23)
	focus_text.max_length = 10
	focus_text.visible = false
	focus_text.text_submitted.connect(func(_s): g.act("mark_ok"))


func _box(r: Rect2, bg: Color, edge := Color.TRANSPARENT, radius := 6, w := 1) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(w if edge.a > 0 else 0)
	style.set_corner_radius_all(radius)
	draw_style_box(style, r)


func _type(
	x: float,
	y: float,
	t: String,
	sz: int,
	c: Color = WHITE,
	width: float = 360,
	align: int = 0,
	bold := false
) -> void:
	var f: Font = BOOK if bold else BODY
	var actual := sz
	while actual > 13 and f.get_string_size(t, 0, -1, actual).x > width:
		actual -= 1
	draw_string(f, Vector2(x, y), t, align, width, actual, c)


func _center(r: Rect2, t: String, sz: int, col: Color, bold := false) -> void:
	_type(r.position.x + 4, r.get_center().y + sz * .36, t, sz, col, r.size.x - 8, 1, bold)


func _wrap(x: int, y: int, t: String, sz: int, c: Color, width: int) -> void:
	# Wrap explicitly so the release build and the editor use the same CJK breaks.
	var row := ""
	for ch in t:
		var exceeds := BODY.get_string_size(row + ch, 0, -1, sz).x > width
		if ch == "\n" or (exceeds and not "”，、。！？」".contains(ch)):
			_type(x, y, row, sz, c, width)
			y += sz + 8
			row = ""
		if ch != "\n":
			row += ch
	if not row.is_empty():
		_type(x, y, row, sz, c, width)


func _line(x: int, y: int, w: int, col := EDGE) -> void:
	draw_line(Vector2(x, y), Vector2(x + w, y), col, 1.2, true)


func _diamond(p: Vector2, r: int, col: Color) -> void:
	draw_colored_polygon(
		[p + Vector2.UP * r, p + Vector2.RIGHT * r, p + Vector2.DOWN * r, p + Vector2.LEFT * r], col
	)


func _button(id: String, r: Rect2, t: String, active := true, style := "plain", sz := 19) -> void:
	var bg := SEA
	var fg := WHITE
	var rim := Color("668078")
	match style:
		"action":
			bg = RED
			rim = GOLD
		"chosen":
			bg = WATER
			rim = GOLD
		"quiet":
			bg = INK
			rim = Color("567170")
		"paper":
			bg = Color("f1dbac")
			rim = Color("a07c47")
			fg = INK
	if active:
		hits[id] = r
		if hover == id:
			bg = bg.lightened(.13)
			rim = WHITE
	else:
		bg = Color("253e41")
		rim = Color("3c5552")
		fg = Color("91a59c")
	_box(r, bg, rim, 5, 2 if style in ["action", "chosen"] else 1)
	if style == "action" and active:
		_box(r.grow(-6), Color.TRANSPARENT, Color("f2d5a077"), 3)
		_diamond(Vector2(r.position.x + 24, r.get_center().y), 4, GOLD)
		_diamond(Vector2(r.end.x - 24, r.get_center().y), 4, GOLD)
	_center(r, t, sz, fg, style in ["action", "chosen"])


func hit(p: Vector2) -> String:
	if g.travelling or g.previewing:
		for id in ["skip", "stop"]:
			if hits.has(id) and hits[id].has_point(p) and (id == "skip" or g.cruising):
				return id
		return ""
	var raised: String = g.hand.raised_card_at(p)
	if raised != "" and hits.has(raised):
		return raised
	for k in hits:
		if k not in ["skip", "stop"] and hits[k].has_point(p):
			return k
	return ""


func clear_hover() -> void:
	_prop = ""
	_cruise_hint = false
	hover = ""
	g.tray.point("")
	g.hand.set_hover("")
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func point(p: Vector2) -> void:
	var key := hit(p)
	var on_deck: bool = not g.travelling and not g.previewing and g.modal == ""
	var hint: bool = on_deck and _cruise_area.has_point(p)
	var prop: String = g.desk.prop_at(p) if on_deck and not hint and key == "" else ""
	if hover != key or prop != _prop or hint != _cruise_hint:
		_cruise_hint = hint
		_prop = prop
		hover = key
		g.tray.point(key)
		if not g.travelling:
			g.hand.set_hover(key)
		queue_redraw()
	var cursor := Input.CURSOR_ARROW
	if hover != "" or _prop != "":
		cursor = Input.CURSOR_POINTING_HAND
	elif on_deck and not hint and g.on_sheet(p):
		cursor = Input.CURSOR_CROSS
	Input.set_default_cursor_shape(cursor)


func _draw() -> void:
	if not g:
		return
	hits.clear()
	_cruise_area = Rect2()
	# The next encounter can already be resolved while the ship is moving.
	# Keep both this overlay and the card atlas independent of that state.
	if g.previewing:
		if not as_hand and not g.hidden_ui:
			_box(Rect2(525, 902, 550, 70), INK, EDGE)
			_watch(Vector2(537, 915))
			_type(689, 945, "昼夜与海怪投影", 20, WHITE, 175)
			_button("skip", Rect2(879, 914, 181, 46), "结束预览  Esc", true, "quiet", 17)
		return
	if g.travelling:
		if not as_hand and not g.hidden_ui:
			_travel_view()
		return
	if as_hand:
		draw_set_transform(Vector2(-35, -745))
		_cards()
		return
	if g.hidden_ui or g.desk.inspecting:
		return
	if g.tray.visible:
		for id in g.tray.IDS:
			hits[id] = g.tray.slot_rect(id)
	if g.story.inland():
		_river()
	elif g.desk.focused:
		_chart_view()
	else:
		_captain()
	if g.modal != "":
		_modal()
	if not g.save_warning.is_empty():
		_box(Rect2(260, 86, 660, 39), RED, GOLD)
		_center(Rect2(260, 86, 660, 39), g.save_warning, 17, WHITE)


func _watch(at: Vector2) -> void:
	var night: bool = g.desk.watch.night > .53
	var icon := at + Vector2(25, 22)
	_box(Rect2(at, Vector2(130, 44)), INK, EDGE)
	if night:
		draw_circle(icon, 12, FOAM, true, -1, true)
		draw_circle(icon + Vector2(5, -4), 10.5, INK, true, -1, true)
		_diamond(icon + Vector2(6, -3), 3, GOLD)
	else:
		draw_circle(icon, 7, GOLD, true, -1, true)
		for i in 8:
			var u := Vector2.from_angle(i * TAU / 8.)
			draw_line(icon + u * 10, icon + u * 14, GOLD, 2., true)
	_type(at.x + 49, at.y + 30, g.desk.watch.label(), 21, WHITE, 74, 0, true)


func _travel_view() -> void:
	_watch(Vector2(735, 21))
	var width := 764 if g.cruising else 614
	var x := 800.0 - width * 0.5
	var y := 902.0
	var panel := Rect2(x, y, width, 72)
	_box(Rect2(panel.position + Vector2(0, 4), panel.size), Color("160e0877"), Color.TRANSPARENT, 9)
	_box(panel, Color("542614"), EDGE, 9, 2)
	draw_texture_rect_region(tabletop.WOOD, panel.grow(-4), Rect2(56, 180, width - 8, 64))
	_box(panel.grow(-5), Color("23110791"), Color("cd945a"), 6)

	var center := Vector2(x + 36, y + 36)
	draw_circle(center, 24, INK, true, -1, true)
	draw_circle(center, 22, EDGE, false, 1.3, true)
	for i in 8:
		var tick := Vector2.from_angle(i * PI / 4.0)
		draw_line(center + tick * 19, center + tick * 22, GOLD if i % 2 == 0 else DIM, 1.4, true)
	var forward := Vector2.from_angle(g.travel_heading)
	var across := forward.orthogonal() * 5
	draw_colored_polygon([center + across, center - across, center - forward * 15], FOAM)
	draw_colored_polygon([center + across, center - across, center + forward * 18], GOLD)
	draw_circle(center, 2.5, INK)

	var heading: String = HEADINGS[posmod(roundi(g.travel_heading / (PI / 4.0)), 8)]
	var label := ("快航" if g.cruising else "航行") + " · " + heading
	_type(x + 72, y + 33, label, 19, GOLD, 106, 0, true)
	_type(x + 182, y + 33, "已航 %.2f 海里" % g.travel_miles, 16, DIM, 124)
	_type(x + 310, y + 33, "余程 %.2f 海里" % g.travel_target, 16, WHITE, 140, 2)
	var start := Vector2(x + 72, y + 51)
	var end := Vector2(x + 450, y + 51)
	var marker := start.lerp(end, clampf(g.travel_progress, 0.0, 1.0))
	# Etched brass ruler and a sliding red peg.
	_box(Rect2(x + 67, y + 43, 388, 17), Color("d2a766"), Color("663016"), 3, 1)
	for i in 41:
		var tick := start.lerp(end, i / 40.)
		draw_line(
			tick + Vector2.UP * 7,
			tick + Vector2.DOWN * (6 if i % 5 == 0 else -1),
			Color("4d2611"),
			1.5
		)
	draw_line(start, end, Color("4e2818"), 2., true)
	draw_circle(marker + Vector2(1, 2), 9, Color("31190e"), true, -1, true)
	draw_circle(marker, 8, WHITE, true, -1, true)
	draw_circle(marker, 6.5, RED, true, -1, true)
	draw_circle(marker - Vector2(2, 2), 2, GOLD, true, -1, true)
	_button("skip", Rect2(x + 470, y + 15, 128, 42), "跳过本段  空格", true, "quiet", 16)
	if g.cruising:
		_button("stop", Rect2(x + 607, y + 15, 141, 42), "恢复常速  Esc", true, "plain", 16)


func _face(i: int, r: Rect2) -> void:
	_box(r.grow(4), INK, EDGE, 4, 2)
	draw_texture_rect(faces[i], r, false)
	draw_rect(r, Color("f2d395"), false, 1.)


func _river() -> void:
	var chapter: int = g.story.river
	var who := 1 if chapter == 3 else 0
	var briefing: bool = not g.story.briefed or chapter == 3
	var planned: bool = not g.chart.route.is_empty()
	var verb: String = (
		("与%s交谈" % Story.PEOPLE[who]) if briefing else ("顺流出发" if planned else "俯身看图")
	)
	var target: String = Story.STOPS[mini(3, chapter + 1)]
	var tagline: String = ["纪伯指了指海图上画好的那片河口。", "柳堤下，鱼群正在抢水。", "前方的水闸已经打开。", "阿澜把一把铜钥匙放在桌角。"][chapter]
	if g.desk.focused:
		_box(Rect2(0, 0, 1600, 86), INK, GOLD, 0)
		_type(47, 55, "陆地篇    /    " + Story.STOPS[chapter], 27, WHITE, 500, 0, true)
		_button(
			"estuary",
			Rect2(949, 20, 261, 45),
			"白帆海  /  看全图" if g.chart.zoomed else "白帆海  /  放大河口",
			true,
			"paper",
			18
		)
		_button("help", Rect2(1224, 20, 155, 45), "航海手册", true, "quiet")
		_button("view", Rect2(1394, 20, 171, 45), "回到座位  Tab", true, "chosen", 17)
		_box(Rect2(1171, 112, 394, 834), Color("0b2429fa"), GOLD, 10, 2)
		_face(who, Rect2(1236, 155, 264, 264))
		_tag(475, Story.PEOPLE[who] + "  ·  " + Story.JOBS[who])
		_line(1203, 505, 325)
		_type(1204, 562, Story.LESSONS[chapter][0], 28, WHITE, 333, 0, true)
		_wrap(1204, 618, g.message if not briefing else tagline, 21, FOAM, 330)
		if not briefing and not planned:
			_button("talk", Rect2(1204, 806, 328, 68), "再听一次", true, "chosen")
		else:
			_button("river", Rect2(1204, 806, 328, 68), verb, true, "action", 24)
		_center(
			Rect2(1200, 885, 335, 34), "航向  /  " + target if chapter < 3 else "换船  ·  出海", 17, DIM
		)
		_box(Rect2(49, 793, 1091, 148), Color("0b2429f0"), EDGE)
		_type(83, 849, "0%d    %s" % [chapter + 1, Story.STOPS[chapter]], 29, GOLD, 329, 0, true)
		_type(83, 900, g.lesson_help(), 22, WHITE, 800)
		if chapter < 3:
			_button("tool4", Rect2(924, 833, 179, 61), "撤销  ·  右键", true, "quiet", 17)
		return
	_header(Story.STOPS[chapter], "白帆海  ·  芦叶舟")
	_tab("practice", Rect2(1415, 241, 192, 58), "试推筹码", Color("25605a"), 20)
	_slip(Rect2(210, 848, 1180, 135))
	_face(who, Rect2(232, 867, 96, 96))
	_type(357, 903, Story.PEOPLE[who], 26, INK, 150, 0, true)
	_type(465, 901, Story.LESSONS[chapter][0], 19, Color("88391b"), 484, 0, true)
	_line(357, 915, 707)
	_type(357, 951, tagline if briefing else g.message, 22, INK, 705)
	_tab("river", Rect2(1102, 879, 262, 74), verb, Color("963520"), 24)


func _slip(r: Rect2) -> void:
	_box(Rect2(r.position + Vector2(3, 7), r.size), Color("170d0cb0"), Color.TRANSPARENT, 11)
	_box(r, Color("b17a40"), Color("3d170e"), 10, 2)
	_box(r.grow(-4), PAPER, Color("ffeebd"), 7, 2)
	_box(r.grow(-9), Color.TRANSPARENT, EDGE, 5)
	for i in 56:
		var at := (
			r.position + Vector2(15 + fmod(97 * i, r.size.x - 40), 14 + fmod(i * 77, r.size.y - 28))
		)
		draw_line(at, at + Vector2(5 + i % 12, -1), Color("ad825826"), 1.)


func _move_buttons(r: Rect2) -> void:
	var enabled: bool = g.can_sail()
	var w := (r.size.x - 10) * .5
	_cruise_area = Rect2(r.position.x + w + 10, r.position.y, w, r.size.y)
	_button("step", Rect2(r.position, Vector2(w, r.size.y)), "航 行", enabled, "action", 20)
	_button("cruise", _cruise_area, "加速航行  F", enabled, "chosen", 18)


func _chart_view() -> void:
	_header()
	_tools()
	_box(Rect2(1174, 157, 399, 814), Color("190e08a0"), Color.TRANSPARENT, 14)
	_box(Rect2(1169, 152, 399, 814), INK, GOLD, 11, 2)
	_box(Rect2(1177, 160, 383, 798), Color.TRANSPARENT, Color("8f7248"), 7)
	for x in [1181, 1556]:
		for y in [164, 953]:
			_diamond(Vector2(x, y), 5, GOLD)
	if v.phase == "port":
		_planning()
		_crews()
	elif v.phase == "sailing":
		_sailing()
		_cards()
	else:
		_settle()


func _tab(id: String, r: Rect2, title: String, colour: Color, sz := 18) -> void:
	# Cloth tabs sewn around the desk and stamped with a brass eyelet.
	if hover == id:
		colour = colour.lightened(.12)
	_box(Rect2(r.position + Vector2(1, 5), r.size), Color("150b06a9"), Color.TRANSPARENT, 7)
	_box(r, colour, Color("522e1f"), 7, 2)
	_box(r.grow(-4), Color.TRANSPARENT, Color("f7cb859b"), 6)
	for side in [-1, 1]:
		var at := r.get_center() + Vector2((r.size.x * .5 - 12) * side, 0)
		draw_circle(at, 4, EDGE, true, -1, true)
		draw_circle(at - Vector2(1, 1), 2.4, GOLD, true, -1, true)
	_center(Rect2(r.position + Vector2(15, 0), r.size - Vector2(30, 0)), title, sz, WHITE, true)
	hits[id] = r


func _header(title: String = "", subtitle: String = "") -> void:
	if title == "":
		title = Story.HULLS[g.story.ship]
		subtitle = (
			"第 %02d 回合" % v.turn
			if v.phase == "sailing"
			else "白帆港  ·  待发" if v.phase == "port" else "航次结束"
		)
	var top := Rect2(14, 17, 232, 80)
	_box(top, Color("573826"), Color("b98543"), 8, 3)
	_box(top.grow(-6), Color("ead3a1"), EDGE, 6)
	draw_texture_rect(EMBLEM, Rect2(28, 30, 52, 52), false)
	_type(88, 51, title, 22, INK, 142, 0, true)
	_type(88, 79, subtitle, 16, INK, 142)
	_tab("help", Rect2(1305, 16, 168, 51), "航海手册", Color("255051"))
	_tab("sound", Rect2(1482, 16, 106, 51), "声音开" if g.audio_on else "静音", Color("634531"), 16)
	_watch(Vector2(1451, 81))


func _captain() -> void:
	_header()
	for i in 3:
		_tab(
			["atlas", "journal", "people"][i],
			Rect2(-5, 237 + i * 53, 148, 47),
			["海图册  M", "日志  J", "同行者"][i],
			[Color("246264"), Color("754128"), Color("7e3932")][i]
		)
	if v.phase == "sailing":
		_tab("view", Rect2(1415, 241, 192, 58), "绘图盒  Tab", Color("206062"), 20)
		_tab("stores", Rect2(1415, 305, 192, 58), "物资交易  E", Color("923d22"), 20)
		_store_tabs()
		_live_hand()
	elif v.phase == "port":
		_tab("tray_coins", Rect2(1415, 241, 192, 58), "船坞改装  E", Color("833e27"), 20)
		_slip(Rect2(24, 851, 489, 126))
		draw_texture_rect(ICON[["compass", "crate", "sail"][g.crew]], Rect2(40, 870, 96, 89), false)
		_type(154, 904, "随船  ·  %s" % CREW[g.crew], 22, INK, 333, 0, true)
		_line(153, 917, 323)
		_type(154, 950, "上方红白筹码可在出海后换物资", 17, Color("88391b"), 332)
		_tab("view", Rect2(583, 877, 434, 76), "规划航线  ·  绘图盒  Tab", Color("9c3e26"), 24)
		_slip(Rect2(1087, 851, 489, 126))
		if g.chart.route.is_empty():
			_type(1115, 904, "边海来信" if g.story.licensed else "失落的海图", 22, INK, 424, 0, true)
			_line(1115, 917, 429)
			_type(1115, 950, g.story.objective(), 18, Color("88391b"), 432)
		else:
			_type(1114, 907, "航线 %.1f 海里" % g.remaining(), 21, INK, 207, 0, true)
			_type(1114, 943, "商会补给 +2" if g.bonus() else "俯身可招募、接委托", 17, Color("88391b"), 212)
			_tab("begin", Rect2(1337, 879, 209, 70), "扬帆出港", Color("963520"), 22)
	else:
		_slip(Rect2(338, 838, 924, 135))
		_type(375, 889, "平安靠岸" if v.phase == "banked" else "航行失利", 27, INK, 260, 0, true)
		_type(375, 934, v.note + " 海图已保留。", 20, INK, 531)
		_tab("home", Rect2(947, 870, 283, 72), "回到白帆港", Color("963520"), 22)


func _store_tabs() -> void:
	var n := 0
	for i in 3:
		if v.stores[i] != 1 and not (i == 2 and v.guard):
			continue
		var r := Rect2(-6, 589 + 54 * n, 171, 49)
		_tab(
			"supply%d" % i,
			r,
			"已系护舷索" if v.stores[i] == 2 else v.STORE_TITLES[i] + "  ×1",
			Color("1e6565") if v.can_use_store(i) else Color("5d4935"),
			17
		)
		n += 1


func _live_hand() -> void:
	for i in v.cards.size():
		if v.can_play(i):
			hits["card%d" % i] = g.hand.card_rect(i)
	for i in 3:
		if g.hand._active in [[0, 1], [2], [3, 4]][i]:
			continue
		var r := Rect2([376, 715, 966][i], 784, [302, 170, 268][i], 35)
		_box(r, Color("45261c"), EDGE, 7, 2)
		_box(r.grow(-4), [Color("22534f"), Color("a24629"), Color("553954")][i], Color("bd9956"), 5)
		_center(r, ["基础手牌   1 · 2", "机缘牌   3", "港口与永久   4 · 5"][i], 17, WHITE, true)
	tabletop.draw_footer(self)


func _tools() -> void:
	_box(Rect2(32, 150, 1119, 52), Color("102d36f7"), EDGE)
	var x := 43
	for i in [0, 1, 7, 8, 9, 10, 11, 2, 3, 6, 4, 5]:
		var w := 83 if i == 1 else (44 if i in [8, 9, 10] else 63)
		var enabled: bool = (
			(i != 7 or v.phase == "sailing")
			and (i not in [0, 1] or (not g.story.pending and v.phase in ["port", "sailing"]))
		)
		_button(
			"tool%d" % i,
			Rect2(x, 155, w, 41),
			TOOLS[i],
			enabled,
			"chosen" if g.tool == i else "paper",
			18
		)
		x += w + 6
	_button("view", Rect2(971, 155, 165, 41), "回到座位  Tab", true, "chosen", 17)
	_type(
		x, 182, "%.2f  /  %s 里" % [g.remaining(), g.chart.range_limit], 16, GOLD, 966 - x, 1, true
	)
	_box(Rect2(36, 687, 1115, 47), Color("0b2429fa"), EDGE, 6)
	var name: String = Atlas.title(g.chart.page)
	if g.chart.zoomed:
		name += " · 河口"
	elif g.chart.official and g.chart.page == Vector2i.ZERO:
		name += " · 正本"
	_button("atlas", Rect2(45, 692, 217, 37), "图册   /   " + name, true, "chosen", 17)
	_button("journal", Rect2(271, 692, 106, 37), "日志  J", true, "quiet", 16)
	_button("people", Rect2(386, 692, 105, 37), "人物", true, "quiet", 16)
	if g.chart.zoomed:
		_button("estuary", Rect2(955, 692, 184, 37), "返回白帆海全图", true, "paper", 16)
	elif not g.chart.contains(g.chart.marker):
		_button("find", Rect2(955, 692, 184, 37), "回到船棋所在页", true, "paper", 16)
	_type(
		508,
		717,
		g.story.objective(),
		17,
		GOLD,
		436 if g.chart.zoomed or not g.chart.contains(g.chart.marker) else 610
	)


func _tag(y: int, caption: String) -> void:
	_diamond(Vector2(1211, y - 6), 5, GOLD)
	_type(1229, y, caption, 18, GOLD, 305, 0, true)


func _postcard() -> void:
	_box(Rect2(1197, 176, 343, 149), PAPER, EDGE, 2, 2)
	draw_texture_rect_region(HARBOR, Rect2(1203, 182, 331, 137), Rect2(0, 0, 1672, 864))


func _planning() -> void:
	_postcard()
	_type(1200, 378, "航行计划", 34, WHITE, 209, 0, true)
	_type(1398, 375, Story.HULLS[g.story.ship], 20, GOLD, 134, 2)
	_tag(431, "领航员  ·  阿澜")
	_wrap(1202, 472, "拾贝滩在正东三海里。再往东三海里，就能看见灯塔。", 19, WHITE, 330)
	_button("npc1", Rect2(1200, 536, 337, 46), "与领航员交谈", true, "quiet", 17)
	_line(1202, 606, 333)
	_tag(646, "东行委托  ·  商会赞助")
	_type(1200, 681, "首段向东至少 1.5 里，偏差 ≤ 0.65 里", 17, WHITE, 339)
	var offer := (
		"接受委托" if not g.sponsor else ("已接受   ·   补给 +2" if g.bonus() else "已接受   ·   航向尚未符合")
	)
	_button(
		"sponsor", Rect2(1200, 702, 337, 45), offer, true, "chosen" if g.sponsor else "quiet", 17
	)
	_wrap(1201, 789, g.message, 18, FOAM, 336)
	_button(
		"begin", Rect2(1199, 850, 339, 77), "扬 帆 出 港", not g.chart.route.is_empty(), "action", 26
	)


func _crews() -> void:
	_box(Rect2(35, 744, 1120, 224), Color("102d36f7"), EDGE, 8)
	_type(56, 781, "招募船员", 22, GOLD, 127, 0, true)
	_type(192, 780, "三选一  ·  基础手牌与物资随之改变", 17, DIM, 470)
	var title := "改装 %d 级   /   花 %d 银币升级" % [v.level, v.upgrade_cost()] if v.level < 3 else "船只已满级"
	_button(
		"upgrade",
		Rect2(836, 753, 296, 39),
		title,
		v.level < 3 and v.coins >= v.upgrade_cost(),
		"quiet",
		16
	)
	for i in 3:
		var id := "crew%d" % i
		var r := Rect2(54 + i * 363, 807, 352, 141)
		hits[id] = r
		var x := int(r.position.x)
		var selected: bool = g.crew == i
		_box(
			r,
			PAPER if selected else (WATER if hover == id else SEA),
			GOLD if selected or hover == id else Color("487072"),
			6,
			2
		)
		var c := INK if selected else WHITE
		var icon: String = ["compass", "crate", "sail"][i]
		draw_texture_rect(ICON[icon], Rect2(x + 2, 838, 147, 71), false)
		_type(x + 145, 855, CREW[i], 26, c, 165, 0, true)
		_type(x + 144, 891, SKILL[i], 16, c, 199)
		_type(
			x + 144,
			919,
			(
				"船体 %d  /  补给 %d"
				% [
					v.CREWS[i].hull + (2 if v.large_hull else 0),
					v.CREWS[i].food + (2 if v.large_hull else 0)
				]
			),
			15,
			RED if selected else FOAM,
			199
		)
		draw_circle(Vector2(x + 322, 834), 9, RED if selected else DIM, false, 1.5, true)
		if selected:
			draw_circle(Vector2(x + 322, 834), 5, RED)


func _sailing() -> void:
	_tag(194, "第 %02d 回合    /    %s" % [v.turn, g.location_label()])
	_type(1200, 239, v.event_title, 32, WHITE, 334, 0, true)
	_wrap(1200, 265, v.event_text, 18, WHITE, 334)
	_line(1200, 324, 336)
	_tag(367, "水流与岸影")
	_wrap(1200, 405, g.nav.hint, 19, WHITE, 333)
	_wrap(1200, 484, g.story.sight if g.story.sight != "" else "打出测绘牌，取得更多辨位线索。", 18, FOAM, 334)
	_line(1200, 552, 336)
	_tag(591, "行动记录")
	_wrap(1200, 631, g.message, 18, WHITE, 335)
	_type(1200, 711, CREW[g.crew], 19, DIM, 121, 0, true)
	_tab("decks", Rect2(1300, 679, 106, 47), "牌堆", Color("77452b"), 17)
	_tab("stores", Rect2(1414, 679, 122, 47), "交易  E", Color("21615c"), 17)
	var advice := "打出一张消耗行动点的牌才能航行。"
	if g.nav.port != "":
		advice = "已靠港。卸货结算，或摆船后继续。"
	elif g.story.pending:
		advice = "请推测位置，再点图摆船。红叉仅指上次的目标。" if g.tool == 7 else "记好线索后，选上方「摆船」，点图放下船棋。"
	elif g.nav.route.is_empty():
		advice = "以船棋为起点，在虚线圈内选目标。"
	elif v.can_move():
		advice = "航行消耗一份补给。加速只缩短航行动画。"
	_wrap(1200, 765, advice, 18, GOLD, 336)
	if g.nav.port != "":
		_button("dock", Rect2(1200, 826, 336, 55), "靠 港 卸 货", true, "action", 23)
		_button("step", Rect2(1200, 897, 164, 42), "继续航行", g.can_sail(), "quiet", 17)
		_button("retire", Rect2(1375, 897, 161, 42), "放弃本轮", true, "quiet", 16)
	else:
		_move_buttons(Rect2(1200, 826, 336, 65))
		_button("retire", Rect2(1200, 905, 336, 37), "放弃本轮", true, "quiet", 16)


func _cards() -> void:
	for i in v.cards.size():
		var data: Dictionary = v.cards[i]
		var id := "card%d" % i
		var can: bool = v.can_play(i)
		var x: int = 35 + 226 * i
		var y := 745 - (12 if can and hover == id else 0)
		var r := Rect2(x, y, 215, 231)
		if can:
			hits[id] = Rect2(x, 732, 215, 244)
		_box(Rect2(x + 4, y + 6, 215, 231), Color("120e0bb0"))
		_box(r, WHITE if can and hover == id else PAPER, GOLD if can else EDGE, 10, 2)
		_box(r.grow(-6), Color.TRANSPARENT, EDGE, 6)
		var band: Color = {"机缘": RED, "港口": SEA, "永久": Color("634663"), "基础": WATER}[data.kind]
		_box(Rect2(x + 12, y + 11, 58, 27), band)
		_center(Rect2(x + 12, y + 11, 58, 27), data.kind, 15, WHITE)
		draw_circle(Vector2(x + 187, y + 27), 16, INK)
		_center(Rect2(x + 171, y + 10, 32, 32), str(data.cost), 18, WHITE, true)
		draw_texture_rect(ICON[data.icon], Rect2(x + 25, y + 35, 165, 79), false)
		_type(x + 10, y + 137, data.title, 22, INK, 195, 1, true)
		_line(x + 28, y + 149, 159, EDGE)
		var lines: PackedStringArray = data.text.split("\n")
		for n in lines.size():
			_type(x + 8, y + 172 + 22 * n, lines[n], 16, INK, 199, 1)
		if data.rate > 0:
			_type(x + 10, y + 216, "成功率 %d%%" % data.rate, 15, RED, 195, 1, true)
		if not can:
			_box(r, Color("1927285e"), Color.TRANSPARENT, 9)
			var reason := "行动点不足"
			if data.used:
				reason = "已使用"
			elif data.key == "supply":
				reason = "补给已满"
			elif data.key == "journal":
				reason = "暂无判定"
			if data.cooldown > 0:
				reason = "%d 回合后可用" % data.cooldown
			_box(Rect2(x + 22, y + 68, 171, 38), Color("152f35ea"))
			_center(Rect2(x + 22, y + 68, 171, 38), reason, 17, WHITE)


func _settle() -> void:
	_postcard()
	_type(1200, 393, "平安靠岸" if v.phase == "banked" else "航行失利", 34, WHITE, 334, 0, true)
	_wrap(1200, 448, v.note, 21, GOLD, 334)
	_tag(560, "本轮航行")
	_type(
		1200, 606, "%.1f 海里    /    %d 回合" % [g.nav.distance, maxi(1, v.turn - 1)], 20, WHITE, 334
	)
	_type(1200, 657, "银币  +%d    /    现有 %d" % ([v.last_gain, v.coins]), 20, WHITE, 334)
	_wrap(1200, 730, "手绘海图、题注与棋子都已保留。下轮从白帆港重新规划。", 18, FOAM, 333)
	_button("home", Rect2(1200, 850, 337, 76), "回 到 白 帆 港", true, "action", 23)
	_box(Rect2(35, 744, 1120, 224), INK, EDGE)
	_type(75, 817, "航海札记", 28, GOLD, 680, 0, true)
	_type(75, 873, "趁记忆还清楚，用墨笔勾出海岸，或给陌生的海域起个名字。", 23, WHITE, 1000)
	_type(75, 922, "红色航线会在下轮擦去，墨迹将一直留在纸上。", 18, DIM, 1000)


func _modal() -> void:
	draw_rect(Rect2(0, 0, 1600, 1000), Color("061319ac"))
	hits.clear()
	match g.modal:
		"exchange":
			g.exchange.draw(self)
		"ship":
			_ship_manifest()
		"decks":
			_decks()
		"talk":
			_dialogue()
		"people":
			_panel("同行者", "见过的故人会写信，远海的船也能送达。")
			for i in 4:
				var pos := Vector2(343 + (i % 2) * 467, 337 + (i / 2) * 200)
				var active: bool = i < 2 or not g.story.oceans.is_empty()
				var r := Rect2(pos, Vector2(444, 178))
				_box(r, SEA if active else Color("172e31"), EDGE if active else Color("45605b"))
				if active:
					_face(i, Rect2(pos + Vector2(18, 18), Vector2(142, 142)))
					_type(pos.x + 182, pos.y + 49, Story.PEOPLE[i], 26, GOLD, 215, 0, true)
					_type(pos.x + 182, pos.y + 85, Story.JOBS[i], 17, WHITE, 244)
					var label: String = [
						"请教",
						"打听线索",
						"船坞换船" if g.story.ship == 1 else "交谈",
						"领取正本" if g.story.can_claim() else "星图馆"
					][i]
					_button(
						"npc%d" % i,
						Rect2(pos + Vector2(182, 106), Vector2(239, 50)),
						label,
						true,
						"chosen"
					)
				else:
					_center(r, "抵达外海后结识  ·  " + ["造船师", "守图人"][i - 2], 19, DIM)
		"charter":
			_panel("航约盖印  ·  九海相连", "第二章已完成   /   海图、船只与航海日志继续保留")
			_face(3, Rect2(362, 364, 286, 286))
			_type(695, 402, "星图馆  /  弥拉的回信", 25, GOLD, 502, 0, true)
			_wrap(
				695,
				469,
				"最后一艘引水船带回了你的港印。孩子们把整张海图拼在地板上，在你画过的每条航线上摆满了纸船。

接下来的空白，留给你来填。",
				22,
				WHITE,
				516
			)
			_button("atlas", Rect2(928, 687, 285, 50), "查看我的海图", true, "chosen")
		"crossing", "chapter":
			var second: bool = g.modal == "chapter"
			_panel("第二章  ·  边海来信" if second else "外海  ·  两封信", g.story.objective())
			_face(3, Rect2(362, 364, 286, 286))
			_type(695, 405, "弥拉  /  星图馆", 25, GOLD, 498, 0, true)
			var lines := "海图正本已交到你手里。打开图册，就能在正本与自己的手稿之间切换。四角海域传来了断粮的消息，送两份货去任一座边港，换取九海航约。东南的黑石港大约在母港东八里半、南五里。"
			if not second:
				lines = "你终于离开内海了。造船师鲁克愿用三份船货或四枚银币换给你一艘远洋船。\n\n我这里还存着一份白帆海正本。打开「人物」找我，看看换取它需要哪些凭据。"
			_wrap(695, 462, lines, 21, WHITE, 533)
			_button("people", Rect2(925, 687, 288, 50), "查看人物", true, "chosen")
		"atlas":
			_atlas()
		"journal":
			_panel("航海日志", g.story.objective())
			var names: String = "、".join(g.story.samples)
			_type(
				349,
				341,
				"已测海岸   /   " + ("靠近白帆海地标，打出测绘牌" if names.is_empty() else names),
				19,
				FOAM,
				903
			)
			for i in 6:
				var n: int = g.log_page * 6 + i
				if n >= g.story.logbook.size():
					break
				_line(349, 367 + 51 * i, 900, Color("506560"))
				_type(353, 401 + 51 * i, g.story.logbook[n], 18, WHITE, 897)
			_button("newer", Rect2(351, 691, 144, 43), "较新", g.log_page > 0, "quiet")
			_button(
				"older",
				Rect2(510, 691, 144, 43),
				"较早",
				(g.log_page + 1) * 6 < g.story.logbook.size(),
				"quiet"
			)
			_button("people", Rect2(1009, 691, 235, 43), "联系同行者", true, "chosen")
		"help":
			_panel("航海手册", "滚轮或 Tab 切换视角   /   右键拖动抬头环顾   /   H 隐藏界面   /   F11 全屏")
			_button("practice", Rect2(971, 194, 285, 49), "试推筹码  ·  不存档", true, "paper", 19)
			_button("preview", Rect2(341, 766, 286, 56), "预览昼夜与海怪", true, "chosen", 20)
			_button(
				"soft_light",
				Rect2(972, 766, 286, 56),
				"闪电  ·  " + ("柔和" if g.desk.watch.soft else "标准"),
				true,
				"quiet",
				20
			)
			var tips := [
				["学徒", "先与纪伯交谈。点柳堤、拖画到水闸、用墨笔标浅滩，再到白帆港领船。"],
				["规划", "选「定向」或「画航线」。从船棋起算，超出虚线圈的部分自动截掉。"],
				["出航", "基础牌 1、2，机缘牌 3，港口与永久牌 4、5。先花行动点，再按空格航行。"],
				["推断", "真实船位受水流影响。红叉只记目标，没看到陆地也是线索。J 查看日志。"],
				["落子", "先点纸面摆船，再选目标。可拖动船棋改判，实际的船不会跟着棋子走。"],
				["绘图", "墨笔、题注和四种棋子跨局保留。右键撤销。擦除工具能收回棋子。"],
				["跨页", "按 M 打开九图。航至页边可翻到相邻页，目标距船棋仍受航程限制。"],
				["交易", "出港后按 E 推筹码换牌。打出后释放舱位。点左下遭遇卡翻看弃牌堆。"],
				["正本", "真正驶入外海后，打开「人物」找弥拉领任务，找鲁克换大船。"]
			]
			for i in tips.size():
				_type(351, 341 + 46 * i, tips[i][0], 20, GOLD, 90, 0, true)
				_type(441, 341 + 46 * i, tips[i][1], 19, WHITE, 799)
		_:
			_box(Rect2(508, 365, 584, 278), INK, GOLD, 9, 2)
			var marking: bool = g.modal == "mark"
			_type(564, 434, "给这里起个名字" if marking else "确定放弃本轮航行？", 27, GOLD, 468, 0, true)
			if not marking:
				_type(564, 498, "本轮货物将遗失，海图与已有银币保留。", 20, WHITE, 470)
			_button("back", Rect2(565, 552, 220, 55), "取消")
			_button(
				"mark_ok" if marking else "confirm",
				Rect2(812, 552, 220, 55),
				"落笔" if marking else "放弃航行",
				true,
				"action"
			)


func _ship_manifest() -> void:
	_panel(Story.HULLS[g.story.ship] + "  ·  船坞", "每枚红白筹码代表一格空舱。出海后按 E，推出筹码换物资。")
	var hold: int = (
		v.CREWS[g.crew].capacity + 2 * v.level + (4 if v.large_hull else 0)
		if v.phase == "port"
		else v.capacity
	)
	_box(Rect2(348, 340, 905, 211), PAPER, EDGE, 6, 3)
	_type(
		384,
		390,
		"改装 %d 级    /    货舱 %d 格    /    银币 %d 枚" % [v.level, hold, v.coins],
		24,
		INK,
		805,
		0,
		true
	)
	_wrap(384, 436, "改装一级增加 2 个舱位和 1 支船桨，港口补给牌多补 1 份。更换观潮号还能再多装 4 份货，船体和补给各多 2 格。", 20, INK, 812)
	_type(384, 524, "木箱装载货物     ·     蓝色十字预留物资     ·     红白筹码可交易", 19, RED, 802)
	if v.phase == "port":
		var full: bool = v.level >= v.MAX_LEVEL
		_button(
			"upgrade",
			Rect2(360, 605, 408, 73),
			"改装已满" if full else "交 %d 银币  ·  增加两格货舱" % v.upgrade_cost(),
			not full and v.coins >= v.upgrade_cost(),
			"action",
			20
		)
		_button("ship_plan", Rect2(825, 605, 408, 73), "招募船员与规划", true, "paper", 20)
	else:
		_button("stores", Rect2(360, 605, 408, 73), "打开物资交易盘", true, "paper", 20)
		_button("people", Rect2(825, 605, 408, 73), "联系同行者", true, "chosen", 20)


func _decks() -> void:
	_panel("船长的牌堆", "每回合发两枚行动筹码。基础牌冷却后回手，机缘牌每段航行后重抽。")
	var labels := ["当前遭遇", "机缘牌堆", "弃牌堆  ·  %d" % v.discards.size()]
	for i in 3:
		var x := 344 + i * 308
		for k in range(4, -1, -1):
			_box(
				Rect2(x + k * 2, 340 + k * 3, 275, 324),
				PAPER if k == 0 else Color("be9559"),
				Color("724b29"),
				11,
				2
			)
		_box(Rect2(x + 8, 348, 259, 308), Color.TRANSPARENT, EDGE, 6)
		_center(Rect2(x + 10, 360, 255, 40), labels[i], 22, INK, true)
		_line(x + 23, 411, 229)
		if i == 0:
			_type(x + 21, 455, v.event_title, 23, RED, 235, 1, true)
			_wrap(x + 24, 494, v.event_text, 17, INK, 226)
			_wrap(x + 24, 571, g.nav.hint, 17, SEA, 226)
		elif i == 1:
			draw_texture_rect(EMBLEM, Rect2(x + 81, 426, 113, 113), false)
			_wrap(x + 25, 578, "下一张由沿途遭遇决定。本回合的牌在用完或换牌时进入弃牌堆。", 16, INK, 225)
		else:
			if v.discards.is_empty():
				_center(Rect2(x + 10, 468, 255, 91), "尚无弃牌", 20, RED)
			for j in 6:
				var n: int = v.discards.size() - 1 - 6 * g.discard_page - j
				if n >= 0:
					_type(x + 25, 450 + 35 * j, "%02d   %s" % [n + 1, v.discards[n]], 18, INK, 222)
	_button("newer_cards", Rect2(957, 689, 130, 44), "较新", g.discard_page > 0, "quiet", 17)
	_button(
		"older_cards",
		Rect2(1096, 689, 130, 44),
		"较早",
		(g.discard_page + 1) * 6 < v.discards.size(),
		"quiet",
		17
	)


func _panel(title: String, sub: String) -> void:
	_box(Rect2(290, 157, 1020, 696), INK, GOLD, 10, 2)
	_box(Rect2(299, 166, 1002, 678), Color.TRANSPARENT, EDGE, 6)
	_type(344, 235, title, 34, GOLD, 898, 0, true)
	_type(347, 279, sub, 19, FOAM, 897)
	_line(347, 303, 902)
	_button("back", Rect2(656, 766, 288, 56), "回到航海桌", true, "action", 21)


func _atlas() -> void:
	_panel("九海图册", "可自由翻阅。船棋与红叉只表示你的判断。跨页时从原船棋量取距离。")
	for i in 9:
		var id := Vector2i(i % 3 - 1, i / 3 - 1)
		var r := Rect2(347 + 199 * (i % 3), 331 + 132 * (i / 3), 188, 121)
		var live: bool = g.chart.page == id
		var button := "page%d" % i
		hits[button] = r
		_box(
			r,
			PAPER if live else (WATER if hover == button else SEA),
			GOLD if live or hover == button else Color("74857c"),
			5,
			2
		)
		_type(
			r.position.x + 14,
			r.position.y + 37,
			Atlas.title(id),
			23,
			INK if live else WHITE,
			155,
			0,
			true
		)
		_type(
			r.position.x + 14,
			r.position.y + 69,
			"难度  %s" % str(Atlas.danger(id)).trim_suffix(".0"),
			17,
			RED if live else GOLD,
			155
		)
		var labels: PackedStringArray = []
		if Atlas.page(g.chart.marker) == id:
			labels.append("船棋")
		if g.chart.last_target.is_finite() and Atlas.page(g.chart.last_target) == id:
			labels.append("红叉")
		if (
			g.chart.pins.any(func(pin): return Atlas.page(pin.pos) == id)
			or g.chart.marks.any(func(m): return Atlas.page(m.pos) == id)
			or g.chart.strokes.any(func(line): return Atlas.page(line[0]) == id)
		):
			labels.append("笔记")
		_type(
			r.position.x + 14,
			r.position.y + 102,
			" · ".join(labels),
			16,
			INK if live else FOAM,
			162
		)
	if g.story.final_delivery:
		_box(Rect2(1012, 194, 222, 59), RED, GOLD, 3, 2)
		_center(Rect2(1012, 194, 222, 59), "九 海 航 约   ·   印", 20, WHITE, true)
	_type(971, 370, "白帆海正本", 24, GOLD, 269, 0, true)
	_wrap(
		971,
		417,
		"正本标明已知海岸。手稿和棋子始终保留，秘境仍需自己寻找。" if g.story.licensed else "抵达外海后，向星图馆提交航历、海岸测绘和外港凭据。",
		18,
		WHITE,
		273
	)
	_button(
		"official",
		Rect2(970, 532, 274, 54),
		("切回手稿" if g.chart.official else "展开正本") if g.story.licensed else "尚未获得",
		g.story.licensed,
		"chosen"
	)
	_button("find", Rect2(970, 604, 274, 54), "翻到船棋所在页", true, "paper", 18)

	_button(
		"estuary",
		Rect2(970, 676, 274, 54),
		"白帆海全图" if g.chart.zoomed else "放大白帆海河口",
		true,
		"quiet",
		18
	)


func _dialogue() -> void:
	var i: int = g.speaker
	var data: Array = g.story.conversation(i, v)
	_box(Rect2(249, 512, 1102, 416), Color("0b252afc"), GOLD, 10, 2)
	_box(Rect2(259, 522, 1082, 396), Color.TRANSPARENT, EDGE)
	_face(i, Rect2(291, 555, 327, 327))
	_type(662, 593, Story.PEOPLE[i], 32, GOLD, 162, 0, true)
	_type(810, 590, Story.JOBS[i], 19, FOAM, 477)
	_line(662, 614, 626)
	_type(662, 658, data[0], 23, GOLD, 602, 0, true)
	var copy: String = data[1]
	if g.alternate:
		copy = [
			"我年轻时也拿船棋当真。等到有一天，我在纸上靠了岸，抬头却只见了一片海。先看水流和岸上有什么，再决定往哪儿摆。",
			(
				"北有羽冰，南有金鱼，西有红树皮，东有蓝帆布。四角也能认，西北见鸦，东北闻铃，西南拾珊瑚，东南捞浮石。记在纸上吧。"
				if not g.story.inland()
				else "在纸上画向东两里，船会从它实际所在处向东航行两里，还会被潮水推偏。翻开图册，就能把目标定到隔壁的纸上。"
			),
			"先用船上的货物换。货不够，才动用你攒的银币。新船能多装四份货，船体和补给也各多两格。",
			"星图馆只认实地的航历。手挪船棋、翻看外海纸页都不算。边港在母港东西约八里半、南北约五里，各在一角。"
		][i]
	_wrap(662, 708, copy, 21, WHITE, 616)
	var enabled: bool = i != 2 or g.story.ship == 2 or g.story.can_build(v)
	_button("ask", Rect2(662, 824, 180, 57), "回到正题" if g.alternate else "再问一句", true, "quiet", 18)
	_button("back", Rect2(853, 824, 134, 57), "稍后", true, "quiet", 18)
	_button(
		"agree",
		Rect2(1000, 824, 296, 57),
		data[2] if enabled else "需要 3 货或 4 银币",
		enabled,
		"action",
		20
	)
