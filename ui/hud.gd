extends Control
## Canvas coordinates match the fixed camera. Hit areas are registered by
## the same functions that draw them, so keyboard and pointer share actions.
const BOOK = preload("res://art/type/NotoSerifCJK-Bold.otf")
const BODY = preload("res://art/type/NotoSansCJK-Regular.otf")
const Cards = preload("res://ui/card_face.gd")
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
const Gear = preload("res://ui/sea_fittings.gd")
const Handbook = preload("res://ui/sea_manual.gd")
const Story = preload("res://game/story.gd")
const Tales = preload("res://game/archipelago.gd")
const HEADINGS := ["东", "东南", "南", "西南", "西", "西北", "北", "东北"]
var faces := []
var tabletop := preload("res://ui/tabletop.gd").new()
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
	match g.modal:
		"wreck", "dive":
			g.salvage.draw(self)
		"canal":
			g.river_run.Face.draw(self, g.river_run)
			if not g.save_warning.is_empty():
				_box(Rect2(370, 121, 851, 42), RED, GOLD)
				_center(Rect2(370, 121, 851, 42), g.save_warning, 18, WHITE)
		"pilotage":
			g.pilotage.draw(self)
		"shore":
			g.shore.draw(self)
		"trial":
			g.trial.Face.draw(self, g.trial)
		"loupe":
			g.loupe.Frame.draw(self, g.loupe)
		"stamp":
			g.printshop.draw_case(self)
		"measure":
			g.ruler.draw_case(self)
		_:
			_table()


func _table() -> void:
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
		if not g.desk.focused:
			Gear.hint(self)
			var slot := Rect2(5, 814, 200, 177) if g.story.inland() else Rect2(5, 244, 200, 166)
			g.rack.draw(self, slot)
		elif g.story.inland():
			g.rack.draw(self, Rect2(1194, 140, 200, 177))
		else:
			g.rack.draw(self, Rect2(1192, 171, 200, 177))
		g.salvage.tab(self)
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
	_type(x + 182, y + 33, "累计 %.2f 海里" % g.travel_miles, 16, DIM, 124)
	_type(x + 310, y + 33, "本段余 %.2f 海里" % g.travel_target, 16, WHITE, 140, 2)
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
	_button("skip", Rect2(x + 470, y + 15, 128, 42), "跳过动画  空格", true, "quiet", 16)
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
	var planned: bool = chapter < 3 and not g.chart.route.is_empty()
	var verb: String = (
		("与%s交谈" % Story.PEOPLE[who]) if briefing else ("顺流出发" if planned else "俯身看图")
	)
	var target: String = Story.STOPS[mini(3, chapter + 1)]
	var tagline: String = [
		"纪伯想捎一筐鱼去柳堤，答应教你过闸。", "柳堤的鱼卖完了。下一站，旧水闸。", "旧水闸开了，过了浅滩就是白帆港。", "阿澜正替船行招揽脚力。"
	][chapter]
	var step: String = Story.STOPS[chapter]
	var hint: String = tagline if briefing else g.message
	var line: String = tagline if briefing else Story.LESSONS[chapter][1]
	if not briefing and chapter == 2 and not g.chart.strokes.is_empty():
		line = "下回过闸，看见这笔就知道该绕开了。走，去白帆港！"
	if planned:
		step = "航线已定  ·  " + target
		hint = "按空格或点「顺流出发」，前往%s。" % target
		line = ["趁鱼还活蹦乱跳，咱们走！", "航线画好了，跟着水走。", "过了闸，找阿澜打听买船的事。"][chapter]
	if g.desk.focused:
		_box(Rect2(0, 0, 1600, 86), INK, GOLD, 0)
		if g.has_menu:
			_button("menu", Rect2(583, 20, 139, 45), "菜单   F10", true, "quiet", 17)
		_type(47, 55, "河口    /    " + Story.STOPS[chapter], 27, WHITE, 320, 0, true)
		_button(
			"estuary",
			Rect2(949, 20, 261, 45),
			"看白帆海全图" if g.chart.zoomed else "放大河口",
			true,
			"quiet",
			18
		)
		_button("loupe", Rect2(741, 20, 193, 45), "观物镜  L", true, "quiet")
		_button("help", Rect2(1224, 20, 155, 45), "航海手册", true, "quiet")
		_button("view", Rect2(1394, 20, 171, 45), "回到座位  Tab", true, "quiet", 17)
		Gear.frame(self, Rect2(1171, 112, 394, 834))
		_face(who, Rect2(1418, 167, 115, 115))
		_tag(377, Story.PEOPLE[who] + "  ·  " + Story.JOBS[who])
		_line(1203, 409, 325)
		_type(1204, 468, Story.LESSONS[chapter][0], 28, WHITE, 333, 0, true)
		_wrap(1204, 512, line, 21, FOAM, 330)
		# Follow the river on the inset without repeating the lesson below it.
		for i in 4:
			var at := Vector2(1238 + i * 86, 664)
			var color := GOLD if i == chapter else FOAM if i < chapter else DIM
			if i > 0:
				draw_dashed_line(
					at - Vector2(76, 0), at - Vector2(10, 0), color, 1.7, 5., true, true
				)
			draw_circle(at, 7., color, false, 2., true)
			if i == chapter:
				draw_circle(at, 4., GOLD, true, -1., true)
				draw_texture_rect(EMBLEM, Rect2(at - Vector2(22, 61), Vector2(44, 44)), false)
			_type(at.x - 40, at.y + 40, Story.STOPS[i], 17, color, 80, 1, i == chapter)
		if not briefing and not planned:
			_button("talk", Rect2(1263, 823, 210, 48), "再听一次", true, "quiet", 18)
			if not g.chart.zoomed:
				step = "回到河口"
				hint = "点上方「放大河口」，继续画图。"
			elif g.modal == "":
				var cue := preload("res://ui/river_guide.gd").guide(self)
				if g.chart.draft.is_empty():
					step = cue
				else:
					step = "画航线" if chapter == 1 else "给暗桩做记号"
					hint = cue
		else:
			_button("river", Rect2(1204, 806, 328, 68), verb + "   空格", true, "action", 24)
		_center(
			Rect2(1200, 885, 335, 34), "下一站  /  " + target if chapter < 3 else "去行栈挣船钱", 17, DIM
		)
		Gear.frame(self, Rect2(49, 793, 1091, 148))
		_type(83, 849, step, 29, GOLD, 800, 0, true)
		_type(83, 900, hint, 22, WHITE, 800)
		if chapter < 3 and (planned or not g.chart.strokes.is_empty()):
			_button("tool4", Rect2(924, 833, 179, 61), "撤销  ·  右键", true, "quiet", 17)
		return
	_header(Story.STOPS[chapter], "白帆海  ·  芦叶舟")
	if chapter == 3:
		verb = "续跑运河   C" if not g.story.canal.is_empty() else "去行栈   空格"
	Gear.chest(self, true)
	Gear.pennant(self, "trial", 591, "暴风试航", "B", Gear.TEAL, Gear.STORM)
	_slip(Rect2(210, 848, 1180, 135))
	_face(who, Rect2(232, 867, 96, 96))
	_type(357, 903, Story.PEOPLE[who], 26, INK, 150, 0, true)
	_type(465, 901, Story.LESSONS[chapter][0], 19, Color("88391b"), 484, 0, true)
	_line(357, 915, 707)
	_type(357, 951, hint, 22, INK, 705)
	_tab("river", Rect2(1102, 879, 262, 74), verb + ("   空格" if chapter < 3 else ""), RED, 22)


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
	_sail_or_guide(Rect2(r.position, Vector2(w, r.size.y)), enabled, false)
	if g.can_restore_course():
		_button("restore_course", _cruise_area, "撤销挪船", true, "chosen", 18)
	elif g.can_coast():
		_button("coast", _cruise_area, "弃牌快航  F", true, "chosen", 18)
	else:
		_button("cruise", _cruise_area, "加速航行  F", enabled, "chosen", 18)


func _sail_or_guide(area: Rect2, ready: bool, port: bool) -> void:
	if ready or v.food == 0:
		_button(
			"step",
			area,
			"继续航行" if port else "航行  空格",
			ready,
			"quiet" if port else "action",
			17 if port else 20
		)
		return
	var verb := "摆船" if g.story.pending else ("定向" if g.chart.route.is_empty() else "出牌")
	_button("helm_help", area, ("续航先" if port else "如何") + verb, true, "quiet", 17)


func _chart_view() -> void:
	_header()
	_tab("loupe", Rect2(1305, 80, 135, 45), "观物镜 L", Color("185255"), 17)
	_tab("measure", Rect2(10, 101, 116, 45), "量尺 R", Color("83602b"), 17)
	_tab("stamp", Rect2(130, 101, 116, 45), "印章 P", Color("305a4f"), 17)
	_tools()
	Gear.frame(self, Rect2(1169, 152, 399, 818))
	# The left side of this header holds the same rolls as the seated view.
	var title: String = "航行计划"
	var detail: String = Story.HULLS[g.story.ship]
	if v.phase == "sailing":
		title = v.event_title
		detail = g.location_label()
	elif v.phase != "port":
		title = "航次结算"
	_type(1394, 221, title, 25, WHITE, 147, 1, true)
	_line(1405, 237, 123)
	_type(1394, 267, detail, 18, GOLD, 147, 1)
	if g.modal == "" and g.story.has_letters():
		Gear.letter(self, Rect2(1398, 286, 143, 49))
	elif v.phase in ["port", "sailing"]:
		_type(1394, 317, "最远 %s 海里" % g.chart.range_limit, 17, FOAM, 147, 1)
	else:
		_type(1394, 317, "航次结束", 17, FOAM, 147, 1)
	_line(1199, 358, 337)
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
			"第 %d 回合" % v.turn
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
	if not g.desk.focused or v.phase not in ["port", "sailing"]:
		_watch(Vector2(1451, 81))


func _captain() -> void:
	_header()
	Gear.chest(self)
	if v.phase in ["port", "sailing"]:
		g.pieces.shelf(self)
	if g.modal == "" and g.story.has_letters():
		Gear.letter(self, Rect2(1410, 439, 181, 50))
	match v.phase:
		"sailing":
			Gear.pennant(self, "view", 237, "绘图盒", "Tab", Gear.TEAL, Gear.BEACON)
			Gear.pennant(self, "stores", 301, "换物资", "E", Gear.RED, Gear.PORT)
			Gear.pennant(self, "shore", 365, _shore_label(), "S", Color("28604a"), Gear.ISLAND)
			_supplies()
			_live_hand()
		"port":
			# Keep the silver well's original hit area. Both paths lead to the dockyard.
			Gear.pennant(self, "fleet", 241, "改装船只", "E", Gear.RED, Gear.PORT)
			Gear.pennant(self, "canal", 305, "重游运河", "C", Gear.TEAL, Gear.ISLAND)
			_harbour()
		_:
			_slip(Rect2(338, 838, 924, 135))
			_type(375, 889, "平安靠岸" if v.phase == "banked" else "航行失利", 27, INK, 260, 0, true)
			_type(375, 934, v.note + " 海图已保留。", 20, INK, 531)
			_tab("home", Rect2(947, 870, 283, 72), "回到白帆港", Gear.RED, 22)


func _harbour() -> void:
	var planned: bool = not g.chart.route.is_empty()
	_slip(Rect2(21, 847, 439, 126))
	draw_texture_rect(ICON[["compass", "crate", "sail"][g.crew]], Rect2(28, 869, 151, 78), false)
	_type(182, 896, "随船 · " + CREW[g.crew], 23, INK, 253, 0, true)
	_line(181, 908, 248)
	_type(182, 942, SKILL[g.crew], 18, Gear.BRONZE, 251)
	# The control for taking the next step sits between the crew and the pilot's note.
	Gear.frame(self, Rect2(478, 831, 644, 151))
	_center(Rect2(492, 850, 616, 36), _port_prompt(planned), 20, WHITE, true)
	if planned:
		_tab("view", Rect2(506, 895, 274, 61), "改航线   Tab", Gear.TEAL, 21)
		_tab("begin", Rect2(793, 895, 301, 61), "扬帆出港   空格", Gear.RED, 22)
	else:
		_tab("view", Rect2(582, 895, 436, 61), "规划航线    Tab", Gear.RED, 23)
	_slip(Rect2(1140, 847, 439, 126))
	_face(1, Rect2(1165, 871, 77, 77))
	_type(1269, 896, "阿澜的口信", 22, INK, 179, 0, true)
	_button("npc1", Rect2(1462, 862, 86, 40), "问路", true, "chosen", 17)
	_line(1269, 908, 279)
	var note: String = "东行六里，可到灯塔港卸货" if v.runs == 0 else g.story.objective()
	_type(1269, 942, note, 18, Gear.BRONZE, 280)


func _port_prompt(planned: bool) -> String:
	if planned:
		var bonus: String = "  ·  商会补给 +2" if g.bonus() else ""
		var plan := "首段向%s %.2f 海里" % [g.planned_heading(), g.remaining()]
		return plan + ("  ·  点圈内改线" if g.tool == 0 else "") + bonus
	if g.tool == 0:
		return "船棋是起点，点虚线圈内选目标。"
	return g.message


func _shore_label() -> String:
	# Match the landing book. A glimpse of home at departure is not a landing.
	for sight in g.nav.sightings:
		if sight.name == "白帆港" and g.nav.port != sight.name:
			continue
		if not Tales.inspect(sight.name, g.story.islands, v).is_empty():
			return "登岸"
	return "问航路"


func _supplies() -> void:
	var x := 1273
	for i in 3:
		if v.stores[i] != 1 and not (i == 2 and v.guard):
			continue
		var key := "supply%d" % i
		var r := Rect2(x, 748, 100, 36)
		var held: String = "已系护舷索" if v.stores[i] == 2 else v.STORE_TITLES[i]
		var tint := Gear.TEAL if v.can_use_store(i) else Color("5d4935")
		hits[key] = r
		_box(r, tint.lightened(.15) if hover == key else tint, GOLD, 6)
		_center(r, held, 16, WHITE, true)
		x += 105


func _live_hand() -> void:
	for i in v.cards.size():
		hits["card%d" % i] = g.hand.card_rect(i)
	if g.hand.held >= 0:
		g.hand.draw_guide(self)
	elif g.hand.show_groups():
		Cards.draw_groups(self)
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
		var w := 74 if i == 1 else 57
		var enabled: bool = (
			(i != 7 or v.phase == "sailing")
			and (i not in [0, 1] or (not g.story.pending and v.phase in ["port", "sailing"]))
		)
		var key := "tool%d" % i
		var r := Rect2(x, 155, w, 41)
		if enabled:
			hits[key] = r
		var active: bool = g.tool == i and enabled
		if active or (enabled and hover == key):
			_box(r, PAPER if active else WATER, GOLD, 5)
		elif i in [1, 7, 3, 6, 4, 5]:
			draw_line(Vector2(x - 2, 163), Vector2(x - 2, 189), Color("a68853a1"), 1., true)
		_center(r, TOOLS[i], 18, INK if active else WHITE if enabled else Color("829b96"), active)
		x += w + 4
	_button("view", Rect2(971, 155, 165, 41), "回到座位  Tab", true, "chosen", 17)
	_type(x, 182, "航程 %.2f 海里" % g.remaining(), 17, GOLD, 966 - x, 1, true)
	_box(Rect2(36, 687, 1115, 47), Color("0b2429fa"), EDGE, 6)
	var name: String = g.chart.page_title()
	if g.chart.zoomed:
		name += " · 河口"
	elif g.chart.official and g.chart.page == Vector2i.ZERO:
		name += " · 正本"
	_center(Rect2(45, 692, 217, 37), name, 19, GOLD, true)
	_button("journal", Rect2(271, 692, 106, 37), "日志  J", true, "quiet", 16)
	_button("people", Rect2(386, 692, 105, 37), "人物", true, "quiet", 16)
	if g.chart.zoomed:
		_button("estuary", Rect2(955, 692, 184, 37), "返回白帆海全图", true, "paper", 16)
	elif v.phase == "sailing":
		_button("shore", Rect2(955, 692, 184, 37), _shore_label() + "  S", true, "chosen", 17)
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


func _planning() -> void:
	_face(1, Rect2(1205, 392, 74, 74))
	_type(1300, 415, "领航员 · 阿澜", 22, GOLD, 235, 0, true)
	_type(1300, 451, "东行三里，拾贝滩。", 18, WHITE, 236)
	_type(1300, 481, "再走三里，灯塔港。", 18, WHITE, 236)
	_button("npc1", Rect2(1200, 509, 337, 45), "向阿澜问路", true, "quiet", 17)
	_line(1200, 581, 337)
	_tag(621, "商会委托 · 补给 +2")
	_type(1200, 657, "首段向东至少 1.5 里，南北偏差 ≤ 0.65", 17, WHITE, 339)
	var offer := "接下东行委托" if not g.sponsor else ("已接 · 航向相符" if g.bonus() else "已接 · 请调整航向")
	_button(
		"sponsor", Rect2(1200, 681, 337, 48), offer, true, "chosen" if g.sponsor else "quiet", 18
	)
	_line(1200, 755, 337)
	var ready: bool = not g.chart.route.is_empty()
	var hint: String = g.message
	if not ready and g.tool == 0:
		hint = "点虚线圈内定航向，再出港。"
	_wrap(1200, 797, hint, 18, FOAM, 337)
	_button(
		"begin", Rect2(1200, 851, 337, 76), "扬帆出港   空格" if ready else "待定航向", ready, "action", 25
	)


func _crews() -> void:
	Gear.frame(self, Rect2(29, 740, 1129, 230))
	_type(56, 781, "招募船员", 22, GOLD, 127, 0, true)
	_type(192, 780, "挑一位同行", 17, DIM, 470)
	var title := "改装 %d 级   /   花 %d 银币升级" % [v.level, v.upgrade_cost()] if v.level < 3 else "船只已满级"
	_button(
		"upgrade",
		Rect2(836, 757, 296, 39),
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
	_wrap(1200, 392, v.event_text, 18, WHITE, 337)
	_tag(460, "水流与岸影")
	_wrap(1200, 493, g.nav.hint, 18, WHITE, 337)
	var observation: String = g.story.sight if g.story.sight != "" else "打出「测绘」可辨方位。"
	_wrap(1200, 547, observation, 18, FOAM, 337)
	_line(1200, 594, 337)
	_wrap(1200, 627, g.message, 18, WHITE, 337)
	_type(1200, 711, CREW[g.crew], 19, DIM, 121, 0, true)
	_tab("decks", Rect2(1300, 679, 106, 47), "牌匣  D", Color("77452b"), 17)
	_tab("stores", Rect2(1414, 679, 122, 47), "交易  E", Color("21615c"), 17)
	var lead: Dictionary = g.ruler.slips.sight_line(g)
	if lead:
		var tip := "只挪船棋" if lead.reverse else "落笔不改航线"
		_button(
			"measure_card", Rect2(1200, 734, 337, 41), lead.label + "  ·  " + tip, true, "paper", 18
		)
		_type(1200, 806, _advice(), 18, GOLD, 337)
	else:
		_wrap(1200, 767, _advice(), 18, GOLD, 337)
	if g.nav.port != "":
		_button(
			"dock",
			Rect2(1200, 826, 336, 55),
			"靠港卸货   +%d 银" % v.loot if v.loot else "空舱靠港",
			true,
			"action",
			23
		)
		_sail_or_guide(Rect2(1200, 897, 164, 42), g.can_sail(), true)
		_button("retire", Rect2(1375, 897, 161, 42), "放弃航次", true, "quiet", 16)
	else:
		_move_buttons(Rect2(1200, 826, 336, 65))
		_button("retire", Rect2(1200, 905, 336, 37), "放弃航次", true, "quiet", 16)


func _advice() -> String:
	if g.blocked_hint != "":
		return g.blocked_hint
	if _cruise_hint and g.can_coast():
		return "放弃本回合出牌，补给 −1。"
	return g.sail_hint()


func _cards() -> void:
	Cards.draw_cards(self)


func _settle() -> void:
	_type(1200, 411, "平安靠岸" if v.phase == "banked" else "航行失利", 34, WHITE, 334, 0, true)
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
		"charter", "crossing", "chapter":
			Handbook.dispatch(self)
		"atlas":
			g.manuscript.draw(self)
		"print":
			preload("res://ui/folio_case.gd").draw(self)
		"journal":
			preload("res://ui/captains_log.gd").draw(self)
		"help":
			Handbook.draw(self)
		_:
			_box(Rect2(508, 365, 584, 278), INK, GOLD, 9, 2)
			var marking: bool = g.modal == "mark"
			_type(564, 434, "给这里起个名字" if marking else "确定放弃这次航程？", 27, GOLD, 468, 0, true)
			if not marking:
				_type(
					564,
					498,
					"将失去 %d 份货物。海图和银币保留。" % v.loot if v.loot else "返回母港。海图和银币保留。",
					20,
					WHITE,
					470
				)
			if marking and not g.story.inland() and g.v.phase in ["port", "sailing"]:
				_type(565, 546, "地名可改，位置由你判断。落笔后可从这里继续量。", 17, FOAM, 470)
				_button("back", Rect2(552, 552, 91, 55), "取消")
				_button("mark_continue", Rect2(653, 552, 149, 55), "落笔接着量", true, "chosen", 19)
			else:
				_button(
					"back",
					Rect2(565, 552, 220, 55),
					"取消" if marking else "继续本航次",
					true,
					"plain" if marking else "chosen"
				)
			_button(
				"mark_ok" if marking else "confirm",
				Rect2(812, 552, 220, 55),
				"落笔" if marking else "放弃航次",
				true,
				"action" if marking else "quiet"
			)


func _panel(title: String, sub: String) -> void:
	_box(Rect2(290, 157, 1020, 696), INK, GOLD, 10, 2)
	_box(Rect2(299, 166, 1002, 678), Color.TRANSPARENT, EDGE, 6)
	_type(344, 235, title, 34, GOLD, 898, 0, true)
	_type(347, 279, sub, 19, FOAM, 897)
	_line(347, 303, 902)
	var back := Rect2(656, 766, 288, 56)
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
				"听到钟声，望见岸影，都在图上记一笔。再看上一程的水流，把船棋放到你估的位置。"
				if not g.story.inland()
				else "先看下个埠头收什么。买错了货，五格舱可经不起压。"
			),
			"先用船上的货物换。货不够，才动用你攒的银币。新船能多装四份货，船体和补给也各多两格。",
			"星图馆认船上的航历。只挪船棋可换不来海图。"
		][i]
	_wrap(662, 708, copy, 23 if g.story.inland() else 21, WHITE, 616)
	var accept: String = data[2] + ("   空格" if g.story.inland() else "")
	var enabled: bool = i != 2 or g.story.ship == 2 or g.story.can_build(v)
	_button("ask", Rect2(662, 824, 180, 57), "回到正题" if g.alternate else "再问一句", true, "quiet", 18)
	_button("back", Rect2(853, 824, 134, 57), "稍后", true, "quiet", 18)
	_button(
		"agree",
		Rect2(1000, 824, 296, 57),
		accept if enabled else "需要 3 货或 4 银币",
		enabled,
		"action",
		20
	)
