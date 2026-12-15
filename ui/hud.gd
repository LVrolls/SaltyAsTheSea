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
	if g.modal == "ship" and g.yard.STAND.has_point(p):
		cursor = Input.CURSOR_HSIZE
	elif hover != "" or _prop != "":
		cursor = Input.CURSOR_POINTING_HAND
	elif (on_deck and not hint and g.on_sheet(p)) or g.modal in ["measure", "stamp"]:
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
			_type(689, 945, "风暴与深海巨影", 20, WHITE, 175)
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
	if g.modal == "canal":
		g.river_run.Face.draw(self, g.river_run)
		if not g.save_warning.is_empty():
			_box(Rect2(370, 121, 851, 42), RED, GOLD)
			_center(Rect2(370, 121, 851, 42), g.save_warning, 18, WHITE)
		return
	if g.modal == "shore":
		g.shore.draw(self)
		return
	if g.modal == "trial":
		g.trial.Face.draw(self, g.trial)
		return
	if g.modal == "loupe":
		g.loupe.Frame.draw(self, g.loupe)
		return
	if g.modal == "stamp":
		g.printshop.draw_case(self)
		return
	if g.modal == "measure":
		g.ruler.draw_case(self)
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
	else:
		g.pieces.draw_pickup(self)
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
	var tagline: String = ["纪伯指了指海图上画好的那片河口。", "柳堤下，鱼群正在抢水。", "前方的水闸已经打开。", "阿澜正替船行招揽脚力。"][chapter]
	if g.desk.focused:
		_box(Rect2(0, 0, 1600, 86), INK, GOLD, 0)
		if g.has_menu:
			_button("menu", Rect2(583, 20, 139, 45), "菜单   F10", true, "quiet", 17)
		_type(47, 55, "陆地篇    /    " + Story.STOPS[chapter], 27, WHITE, 500, 0, true)
		_button(
			"estuary",
			Rect2(949, 20, 261, 45),
			"白帆海  /  看全图" if g.chart.zoomed else "白帆海  /  放大河口",
			true,
			"paper",
			18
		)
		_button("loupe", Rect2(741, 20, 193, 45), "观物镜  L", true, "chosen")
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
		_center(Rect2(1200, 885, 335, 34), "航向  /  " + target if chapter < 3 else "去行栈挣船钱", 17, DIM)
		_box(Rect2(49, 793, 1091, 148), Color("0b2429f0"), EDGE)
		_type(83, 849, "0%d    %s" % [chapter + 1, Story.STOPS[chapter]], 29, GOLD, 329, 0, true)
		_type(83, 900, g.lesson_help(), 22, WHITE, 800)
		if chapter < 3:
			_button("tool4", Rect2(924, 833, 179, 61), "撤销  ·  右键", true, "quiet", 17)
		return
	_header(Story.STOPS[chapter], "白帆海  ·  芦叶舟")
	if chapter == 3:
		verb = "续跑运河   C" if not g.story.canal.is_empty() else "去行栈"
	_tab("trial", Rect2(1415, 673, 192, 58), "暴风试航  B", Color("953a1c"), 20)
	_tab("loupe", Rect2(1415, 169, 192, 58), "观物镜  L", Color("175356"), 20)
	_tab("practice", Rect2(1415, 241, 192, 58), "试推筹码", Color("25605a"), 20)
	_tab("fleet", Rect2(1415, 313, 192, 58), "看船模  G", Color("88391b"), 20)
	_tab("measure", Rect2(1415, 385, 192, 58), "领航练习  R", Color("83602b"), 19)
	_tab("stamp", Rect2(1415, 457, 192, 58), "木刻印匣  P", Color("2f534a"), 19)
	_tab("atlas", Rect2(1415, 529, 192, 58), "九海图册  M", Color("315163"), 19)
	_tab("try_decks", Rect2(1415, 601, 192, 58), "试翻牌  D", Color("834128"), 20)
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
	_tab("loupe", Rect2(1305, 80, 135, 45), "观物镜 L", Color("185255"), 17)
	_tab("measure", Rect2(10, 101, 116, 45), "量尺 R", Color("83602b"), 17)
	_tab("stamp", Rect2(130, 101, 116, 45), "图章 P", Color("305a4f"), 17)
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
	if hover == id or (id == "loupe" and _prop == "loupe"):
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
	if g.has_menu:
		_tab("menu", Rect2(1482, 16, 106, 51), "菜单", Color("634531"), 18)
	else:
		_tab("sound", Rect2(1482, 16, 106, 51), "声音开" if g.audio_on else "静音", Color("634531"), 16)
	_watch(Vector2(1451, 81))


func _captain() -> void:
	_header()
	_tab("trial", Rect2(-5, 184, 148, 47), "暴风试航 B", Color("953a1c"), 18)
	if v.phase == "port":
		_tab("canal", Rect2(1415, 310, 192, 58), "重游运河  C", Color("965326"), 19)
	elif v.phase == "sailing":
		_tab(
			"shore",
			Rect2(1415, 369, 192, 51),
			"登岸  S" if not g.nav.sightings.is_empty() else "岛屿线索 S",
			Color("266152"),
			19
		)
	_tab("measure", Rect2(-5, 396, 148, 49), "量海图  R", Color("83602b"), 19)
	_tab("loupe", Rect2(-5, 507, 148, 49), "观物镜  L", Color("185255"), 19)
	_tab("stamp", Rect2(-5, 451, 148, 49), "图章  P", Color("305a4f"), 19)
	if v.phase in ["port", "sailing"]:
		g.pieces.shelf(self)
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
		hits["card%d" % i] = g.hand.card_rect(i)
	if g.hand.held >= 0:
		g.hand.draw_guide(self)
	elif g.hand.show_groups():
		preload("res://ui/card_face.gd").draw_groups(self)
	tabletop.draw_footer(self)


func _tools() -> void:
	_box(Rect2(32, 150, 1119, 52), Color("102d36f7"), EDGE)
	var x := 43
	for i in [0, 1, 7, 8, 9, 10, 11, 2, 3, 6, 4, 5]:
		if i >= 8:
			var width := 76 if i == 11 else 61
			g.pieces.button(self, i - 8, Rect2(x, 153, width, 45))
			x += width + 4
			continue
		var w := 77 if i == 1 else 61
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
		x += w + 5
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
	elif v.phase == "sailing":
		_button(
			"shore",
			Rect2(955, 692, 184, 37),
			"登岸  ·  S" if not g.nav.sightings.is_empty() else "岛屿线索  S",
			true,
			"chosen",
			17
		)
	if g.chart.zoomed:
		_type(508, 717, g.story.objective(), 17, GOLD, 436)
	else:
		_button(
			"farther",
			Rect2(506, 692, 43, 37),
			"−",
			g.chart.magnification > g.chart.MIN_ZOOM,
			"paper",
			25
		)
		_type(552, 717, "%d%%" % roundi(g.chart.magnification * 100), 17, GOLD, 68, 1, true)
		_button(
			"closer",
			Rect2(624, 692, 43, 37),
			"+",
			g.chart.magnification < g.chart.MAX_ZOOM,
			"paper",
			23
		)
		_button("wide", Rect2(678, 692, 111, 37), "整页  0", true, "quiet", 17)
		_button("find", Rect2(799, 692, 141, 37), "找船  Home", true, "chosen", 16)
		if v.phase != "sailing":
			_type(947, 717, "滚轮缩放 · 右拖移图", 16, FOAM, 198, 1)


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
	_wrap(1202, 472, "往东三里是拾贝滩，六里是灯塔港。跨海图时，右键拖过图边就能接着画。", 19, WHITE, 330)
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
		var spec: Dictionary = v.loadout(i, v.large_hull, g.bonus())
		_type(
			x + 144,
			919,
			"船体%d  补给%d  货舱%d" % [spec.hull, spec.food, spec.capacity],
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
	_tab("decks", Rect2(1300, 679, 106, 47), "牌匣  D", Color("77452b"), 17)
	_tab("stores", Rect2(1414, 679, 122, 47), "交易  E", Color("21615c"), 17)
	var advice := "先出牌，再航行。"
	if g.nav.port != "":
		advice = "已靠港。卸货结算，或摆船后继续。"
	elif g.story.pending:
		advice = "红叉记目标。点图摆船。" if g.tool == 7 else "记好线索后，选上方「摆船」，点图放下船棋。"
	elif g.nav.route.is_empty():
		advice = "以船棋为起点，在虚线圈内选目标。"
	elif v.can_move():
		advice = "本段耗粮一份。"
	_wrap(1200, 765, advice, 18, GOLD, 336)
	if g.nav.port != "":
		_button("dock", Rect2(1200, 826, 336, 55), "靠 港 卸 货", true, "action", 23)
		_button("step", Rect2(1200, 897, 164, 42), "继续航行", g.can_sail(), "quiet", 17)
		_button("retire", Rect2(1375, 897, 161, 42), "放弃本轮", true, "quiet", 16)
	else:
		_move_buttons(Rect2(1200, 826, 336, 65))
		_button("retire", Rect2(1200, 905, 336, 37), "放弃本轮", true, "quiet", 16)


func _cards() -> void:
	preload("res://ui/card_face.gd").draw_cards(self)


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
	_type(75, 873, "返港前还能添笔记。", 23, WHITE, 1000)
	_type(75, 922, "航线重画，手稿保留。", 18, DIM, 1000)


func _modal() -> void:
	draw_rect(Rect2(0, 0, 1600, 1000), Color("061319ac"))
	hits.clear()
	match g.modal:
		"exchange":
			g.exchange.draw(self)
		"ship":
			g.yard.draw_case(self)
		"decks":
			g.deck.draw(self)
		"talk":
			_dialogue()
		"people":
			_panel("同行者", "船坞和星图馆在外海。")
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
			_wrap(695, 469, "货到了。港里今晚能开灶，给你留了碗鱼汤。", 22, WHITE, 516)
			_button("atlas", Rect2(928, 687, 285, 50), "查看我的海图", true, "chosen")
		"crossing", "chapter":
			var second: bool = g.modal == "chapter"
			_panel("第二章  ·  边海来信" if second else "外海  ·  两封信", g.story.objective())
			_face(3, Rect2(362, 364, 286, 286))
			_type(695, 405, "弥拉  /  星图馆", 25, GOLD, 498, 0, true)
			var lines := "白帆海正本在图册里。四角的边港缺粮，送两份货去一座。黑石港在母港东三十一里、南十七里。"
			if not second:
				lines = "鲁克的船坞收三份货或四枚银币。\n\n想要白帆海正本，去「人物」找弥拉。"
			_wrap(695, 462, lines, 21, WHITE, 533)
			_button("people", Rect2(925, 687, 288, 50), "查看人物", true, "chosen")
		"atlas", "print":
			preload("res://ui/folio_case.gd").draw(self)
		"journal":
			preload("res://ui/captains_log.gd").draw(self)
		"help":
			_panel(
				"航海手册",
				"Tab 绘图   /   M 图册   /   S 上岸   /   C 运河   /   G 船模   /   L 观物镜   /   H 净景   /   F11 全屏"
			)
			_button("rule_lesson", Rect2(727, 194, 259, 49), "领航练习  ·  不存档", true, "paper", 19)
			_button("practice", Rect2(1001, 194, 255, 49), "试推筹码  ·  不存档", true, "paper", 19)
			_button("try_decks", Rect2(512, 194, 200, 49), "试翻牌  ·  不存档", true, "paper", 19)
			_button("trial", Rect2(557, 766, 238, 56), "暴风试航 B · 不存档", true, "chosen", 19)
			_button("preview", Rect2(337, 766, 207, 56), "预览风暴与海怪", true, "chosen", 20)
			_button(
				"soft_light",
				Rect2(808, 766, 240, 56),
				"风浪与闪电  ·  " + ("柔和" if g.desk.watch.soft else "标准"),
				true,
				"quiet",
				20
			)
			var tips := [
				["学徒", "问纪伯接活。过闸后跟阿澜跑商，攒够船钱买下归燕号。"],
				["规划", "选「定向」或「画航线」。从船棋起算，超出虚线圈的部分自动截掉。"],
				["出航", "按住看牌，拖到海图松手打出。也可短按或按 1 至 5。先花行动点再按空格。"],
				["推断", "R 打开量尺。拖动量距、画线画圆，也能在 B 点摆船。渔村可按 R 练习。"],
				["落子", "若灯塔在船东一里，就从灯塔往西量一里摆船。急流中记得多留偏差。"],
				["绘图", "按 P 打开木刻印匣。图章和棋子都能从盒里拖到海图上，手稿跨航次保留。"],
				["跨页", "绘图时滚轮缩放、右拖移图。跨过图缝选点。0 看整页，Home 找船。"],
				["交易", "E 交易，D 查弃牌，S 登岸。每趟首次停靠各外港都能补粮修船。"],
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
			if marking and not g.story.inland() and g.v.phase in ["port", "sailing"]:
				_type(565, 546, "地名可改，位置由你判断。落笔后可从这里继续量。", 17, FOAM, 470)
				_button("back", Rect2(552, 552, 91, 55), "取消")
				_button("mark_continue", Rect2(653, 552, 149, 55), "落笔接着量", true, "chosen", 19)
			else:
				_button("back", Rect2(565, 552, 220, 55), "取消")
			_button(
				"mark_ok" if marking else "confirm",
				Rect2(812, 552, 220, 55),
				"落笔" if marking else "放弃航行",
				true,
				"action"
			)


func _panel(title: String, sub: String) -> void:
	_box(Rect2(290, 157, 1020, 696), INK, GOLD, 10, 2)
	_box(Rect2(299, 166, 1002, 678), Color.TRANSPARENT, EDGE, 6)
	_type(344, 235, title, 34, GOLD, 898, 0, true)
	_type(347, 279, sub, 19, FOAM, 897)
	_line(347, 303, 902)
	var back := Rect2(1061, 766, 203, 56) if g.modal == "help" else Rect2(656, 766, 288, 56)
	_button("back", back, "回到航海桌", true, "action", 21)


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
			"我头回出海，纸上的船已经靠岸了。你猜怎么着？四面全是水。",
			(
				"北有羽冰，南有金鱼，西有红树皮，东有蓝帆布。四角也能认，西北见鸦，东北闻铃，西南拾珊瑚，东南捞浮石。记在纸上吧。"
				if not g.story.inland()
				else "先看下个埠头收什么。买错了货，五格舱可经不起压。"
			),
			"先用船上的货物换。货不够，才动用你攒的银币。新船能多装四份货，船体和补给也各多两格。",
			"星图馆只认实地的航历。手挪船棋、翻看外海纸页都不算。四角边港距母港东西三十一里、南北十七里。"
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
