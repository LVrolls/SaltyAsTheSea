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
const TOOLS := ["点选航点", "手绘航线", "墨笔", "题注", "撤销", "清航线", "擦除"]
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
	if g.travelling:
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
	g.hand.set_hover("")
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func point(p: Vector2) -> void:
	var key := hit(p)
	var on_deck: bool = not g.travelling and g.modal == ""
	var hint: bool = on_deck and _cruise_area.has_point(p)
	var prop: String = g.desk.prop_at(p) if on_deck and not hint and key == "" else ""
	if hover != key or prop != _prop or hint != _cruise_hint:
		_cruise_hint = hint
		_prop = prop
		hover = key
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
	if g.desk.focused:
		_chart_view()
	else:
		_captain()
	if g.modal != "":
		_modal()
	if not g.save_warning.is_empty():
		_box(Rect2(260, 86, 660, 39), RED, GOLD)
		_center(Rect2(260, 86, 660, 39), g.save_warning, 17, WHITE)


func _travel_view() -> void:
	var width := 764 if g.cruising else 614
	var x := 800.0 - width * 0.5
	var y := 902.0
	var panel := Rect2(x, y, width, 72)
	_box(Rect2(panel.position + Vector2(0, 4), panel.size), Color("160e0877"), Color.TRANSPARENT, 9)
	_box(panel, Color("0a2024ef"), EDGE, 9)
	var center := Vector2(x + 36, y + 36)
	draw_circle(center, 22, INK, false, 3, true)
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
	var label := ("连航" if g.cruising else "航行") + " · " + heading
	_type(x + 72, y + 33, label, 19, GOLD, 106, 0, true)
	_type(x + 182, y + 33, "已航 %.2f 海里" % g.travel_miles, 16, DIM, 124)
	_type(x + 310, y + 33, "距航点 %.2f 海里" % g.travel_target, 16, WHITE, 140, 2)
	var start := Vector2(x + 72, y + 51)
	var end := Vector2(x + 450, y + 51)
	var marker := start.lerp(end, clampf(g.travel_progress, 0.0, 1.0))
	draw_line(start, end, Color("476266"), 3.0, true)
	draw_line(start, marker, GOLD, 3.0, true)
	_diamond(marker, 5, GOLD)
	_button("skip", Rect2(x + 470, y + 15, 128, 42), "跳过本段  空格", true, "quiet", 16)
	if g.cruising:
		_button("stop", Rect2(x + 607, y + 15, 141, 42), "本段后停船  Esc", true, "plain", 16)


func _move_buttons(r: Rect2) -> void:
	var enabled: bool = v.can_move() and not g.nav.route.is_empty()
	var button_size := Vector2((r.size.x - 10) * 0.5, r.size.y)
	_cruise_area = Rect2(r.end - button_size, button_size)
	_button("step", Rect2(r.position, button_size), "航行一步", enabled, "action", 20)
	_button("cruise", _cruise_area, "驶向航点  F", enabled, "chosen", 18)
	if _cruise_hint and g.modal == "":
		var tip := Rect2(r.position.x, r.position.y - 53, r.size.x, 44)
		_box(tip, Color("0a1d21fa"), GOLD)
		_center(tip, "快速通过平静回合，照扣补给，遇事停船", 16, WHITE)
		_diamond(Vector2(_cruise_area.get_center().x, tip.end.y), 4, GOLD)


func _chart_view() -> void:
	_header()
	_tools()
	_box(Rect2(1174, 113, 399, 858), Color("190e08a0"), Color.TRANSPARENT, 14)
	_box(Rect2(1169, 108, 399, 858), INK, GOLD, 11, 2)
	_box(Rect2(1177, 116, 383, 842), Color.TRANSPARENT, Color("8f7248"), 7)
	for x in [1181, 1556]:
		for y in [120, 953]:
			_diamond(Vector2(x, y), 5, GOLD)
	if v.phase == "port":
		_planning()
		_crews()
	elif v.phase == "sailing":
		_sailing()
		_cards()
	else:
		_settle()


func _captain() -> void:
	# Leave the entire window, parchment and physical props exposed.
	_box(Rect2(25, 23, 273, 64), Color("0a1d21e8"), EDGE, 7)
	draw_texture_rect(EMBLEM, Rect2(34, 28, 54, 54), false)
	var title: String = "白帆港" if v.phase == "port" else g.location_label()
	_type(104, 53, title, 22, WHITE, 170, 0, true)
	var nth: int = v.runs + 1 if v.phase == "port" else v.runs
	var subtitle := "第 %02d 航次" % nth
	if v.phase == "sailing":
		subtitle += "   /   第 %02d 回合" % v.turn
	_type(104, 76, subtitle, 15, GOLD, 180)
	_button("help", Rect2(1328, 25, 130, 44), "航海手册", true, "quiet", 17)
	_button("sound", Rect2(1468, 25, 107, 44), "声音 " + ("开" if g.audio_on else "关"), true, "quiet", 17)
	if v.phase == "sailing":
		_box(Rect2(442, 446, 716, 46), Color("0b1c20e8"), Color("ae865edd"))
		var stats := [
			"船体 %d/%d" % [v.hull, v.max_hull],
			"补给 %d/%d" % [v.food, v.max_food],
			"货物 %d/%d" % [v.loot, v.capacity],
			"行动点 %d/2" % v.ap,
			"银币 %d" % v.coins
		]
		for i in stats.size():
			var color := GOLD if i > 2 else WHITE
			if (i == 0 and v.hull <= 2) or (i == 1 and v.food <= 2):
				color = Color("ff9577")
			_center(Rect2(448 + 141 * i, 446, 140, 46), stats[i], 18, color)
		_live_hand()
	elif v.phase == "port":
		_box(Rect2(28, 897, 463, 79), Color("0d2022e8"), Color("946438"))
		_type(
			47,
			929,
			"第 %d 级船    /    %s    /    %d 银币" % [v.level, CREW[g.crew], v.coins],
			18,
			GOLD,
			427,
			0,
			true
		)
		_type(47, 958, "右键拖动环顾    ·    滚轮或 Tab 俯身    ·    H 隐藏界面", 16, WHITE, 427)
		_button("view", Rect2(622, 904, 356, 71), "俯身规划航线", true, "action", 25)
		_box(Rect2(1110, 897, 460, 79), Color("0d2022e8"), Color("946438"))
		if g.chart.route.is_empty():
			_type(1130, 929, "引水员的口信", 19, GOLD, 408, 0, true)
			_type(1130, 958, "灯塔港在正东六海里。点选航点或俯身画线。", 17, WHITE, 415)
		else:
			_type(1130, 928, "航线 %.1f 海里" % g.remaining(), 18, GOLD, 215, 0, true)
			_type(1130, 958, "商会补给 +2" if g.bonus() else "俯身可招募、接委托", 16, WHITE, 210)
			_button("begin", Rect2(1350, 909, 199, 55), "扬帆出港", true, "action", 20)
	else:
		_box(Rect2(338, 838, 924, 135), Color("0d2022f5"), GOLD, 7)
		_type(375, 889, "平安靠岸" if v.phase == "banked" else "航行失利", 27, GOLD, 260, 0, true)
		_type(375, 934, v.note + " 海图已保留。", 20, WHITE, 531)
		_button("home", Rect2(947, 870, 283, 72), "回到白帆港", true, "action", 22)
	if _prop != "" and g.modal == "":
		var tags := {"ink": "拿起羽毛笔", "lamp": "拨动灯芯", "journal": "翻开航海手册", "compass": "俯身规划航线"}
		var p := get_local_mouse_position()
		var r := Rect2(clampf(p.x + 13, 20, 1390), p.y - 54, 181, 40)
		_box(r, Color("0a1d21ec"), EDGE)
		_center(r, tags[_prop], 17, WHITE)


func _live_hand() -> void:
	for i in v.cards.size():
		if v.can_play(i):
			hits["card%d" % i] = g.hand.card_rect(i)
	_box(Rect2(21, 798, 358, 180), Color("0a2024ef"), EDGE)
	_type(42, 835, v.event_title, 23, GOLD, 313, 0, true)
	_wrap(42, 868, v.event_text, 17, WHITE, 320)
	_wrap(42, 934, g.nav.hint, 17, FOAM, 320)
	_box(Rect2(1224, 798, 355, 180), Color("0a2024ef"), EDGE)
	var hint: String = g.message
	if g.nav.port == "" and g.nav.route.is_empty():
		hint = "未靠港。试着测绘，再点选新航点。"
	elif v.ap == 2 and v.turn == 1:
		hint = "先打出一张消耗行动点的牌，然后航行。"
	if not _cruise_hint or g.nav.port != "":
		_wrap(1240, 831, hint, 17, WHITE, 323)
	_button("view", Rect2(1240, 921, 150, 40), "俯身看图", true, "quiet", 17)
	if g.nav.port != "":
		_button("dock", Rect2(1240, 858, 322, 55), "靠港卸货", true, "action", 21)
		_button(
			"step",
			Rect2(1401, 921, 161, 40),
			"继续航行",
			v.can_move() and not g.nav.route.is_empty(),
			"quiet",
			16
		)
	else:
		_move_buttons(Rect2(1240, 858, 322, 55))
		_button("retire", Rect2(1401, 921, 161, 40), "放弃本轮", true, "quiet", 16)


func _header() -> void:
	draw_rect(Rect2(0, 0, 1600, 86), INK)
	_line(0, 83, 1600, GOLD)
	draw_texture_rect(EMBLEM, Rect2(24, 8, 66, 66), false)
	_type(103, 48, "咸得要死", 35, WHITE, 215, 0, true)
	_type(105, 70, "S A L T Y   A S   T H E   S E A", 12, GOLD, 205)
	var planning: bool = v.phase == "port"
	var base: Dictionary = v.CREWS[g.crew]
	var stats := [
		["船体", str(base.hull) if planning else "%s / %s" % [v.hull, v.max_hull]],
		["补给", str(base.food + g.bonus()) if planning else "%s / %s" % [v.food, v.max_food]],
		[
			"货物",
			"0 / %d" % (base.capacity + 2 * v.level) if planning else "%s / %s" % [v.loot, v.capacity]
		],
		["船桨", str(base.oars + v.level) if planning else str(v.oars)],
		["银币", str(v.coins)]
	]
	for i in stats.size():
		var x := 327 + i * 176
		draw_line(Vector2(x, 24), Vector2(x, 61), Color("62817a"), 1.2)
		_type(x + 20, 49, stats[i][0], 18, DIM, 54)
		var col := GOLD if i == 4 else WHITE
		if not planning and ((i == 0 and v.hull <= 2) or (i == 1 and v.food <= 2)):
			col = Color("ff8961")
		_type(x + 75, 51, stats[i][1], 25, col, 96, 0, true)
	_button("help", Rect2(1255, 20, 148, 43), "航海手册", true, "quiet")
	_button("sound", Rect2(1415, 20, 151, 43), "声音  " + ("开" if g.audio_on else "关"), true, "quiet")


func _tools() -> void:
	_box(Rect2(41, 96, 1110, 62), Color("102d36eb"), EDGE)
	var x := 51
	for i in [0, 1, 2, 3, 6, 4, 5]:
		var w := 104 if i < 2 else (87 if i == 5 else 70)
		_button(
			"tool%d" % i, Rect2(x, 106, w, 42), TOOLS[i], true, "chosen" if g.tool == i else "paper", 18
		)
		x += w + 8
	_type(720, 134, "航线  %.1f 海里" % g.remaining(), 18, WHITE, 197, 0, true)
	_button("view", Rect2(933, 106, 202, 42), "回到座位   Tab", true, "chosen", 17)


func _tag(y: int, caption: String) -> void:
	_diamond(Vector2(1211, y - 6), 5, GOLD)
	_type(1229, y, caption, 18, GOLD, 305, 0, true)


func _postcard() -> void:
	_box(Rect2(1197, 142, 343, 183), PAPER, EDGE, 2, 2)
	draw_texture_rect_region(HARBOR, Rect2(1203, 148, 331, 171), Rect2(0, 0, 1672, 864))


func _planning() -> void:
	_postcard()
	_type(1200, 377, "航行计划", 35, WHITE, 205, 0, true)
	_type(1401, 373, "第 %02d 航次" % (v.runs + 1), 18, GOLD, 134, 2)
	_tag(425, "白帆港  ·  引水员的口信")
	_wrap(1202, 462, "“灯塔港就在正东六海里。\n留心横流，别忘了看星星。”", 20, WHITE, 330)
	_button("light", Rect2(1200, 512, 337, 48), "将灯塔港加入航线", not g.ends_at_light(), "chosen")
	_line(1202, 584, 333)
	_tag(623, "商会赞助")
	_type(1200, 658, "以灯塔港为终点，出港补给 +2", 19, WHITE, 337)
	var offer := (
		"接受委托" if not g.sponsor else ("已接受  ·  补给 +2" if g.ends_at_light() else "已接受  ·  等待规划至灯塔港")
	)
	_button("sponsor", Rect2(1200, 682, 337, 45), offer, true, "chosen" if g.sponsor else "quiet", 17)
	_line(1202, 751, 333)
	_wrap(1201, 788, g.message, 18, FOAM, 335)
	_button("begin", Rect2(1199, 852, 339, 77), "扬 帆 出 港", not g.chart.route.is_empty(), "action", 26)


func _crews() -> void:
	_box(Rect2(35, 744, 1120, 224), Color("102d36f7"), EDGE, 8)
	_type(56, 781, "招募船员", 22, GOLD, 127, 0, true)
	_type(192, 780, "三选一  ·  基础手牌与船型随之改变", 17, DIM, 470)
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
			"船体 %d  /  补给 %d" % [v.CREWS[i].hull, v.CREWS[i].food],
			15,
			RED if selected else FOAM,
			199
		)
		draw_circle(Vector2(x + 322, 834), 9, RED if selected else DIM, false, 1.5, true)
		if selected:
			draw_circle(Vector2(x + 322, 834), 5, RED)


func _sailing() -> void:
	_tag(169, "第 %02d 回合    /    %s" % [v.turn, g.location_label()])
	_type(1200, 234, v.event_title, 34, WHITE, 334, 0, true)
	_wrap(1200, 279, v.event_text, 20, WHITE, 334)
	_line(1200, 348, 336)
	_tag(390, "瞭望记录")
	_wrap(1200, 430, g.nav.hint, 19, WHITE, 333)
	_tag(531, "行动记录")
	_wrap(1200, 572, g.message, 19, FOAM, 333)
	_line(1200, 646, 336)
	_type(1200, 693, "行动点", 21, WHITE, 110, 0, true)
	for i in 2:
		_diamond(Vector2(1310 + i * 32, 685), 11, GOLD if i < v.ap else Color("4d6660"))
	_type(1380, 692, "%s / 2" % v.ap, 20, GOLD, 150, 2)
	_type(1200, 739, CREW[g.crew] + "  ·  " + ("晴朗" if g.nav.weather_clear else "阴云遮蔽"), 18, DIM, 334)
	var advice := "请先打出一张消耗行动点的牌"
	if g.nav.port != "":
		advice = "卸货将结束航次，1 货物兑 1 银币"
	elif g.nav.route.is_empty():
		advice = "航线已尽，尚未靠港。可先测绘，再点选新航点。"
	elif v.can_move():
		advice = "结束回合，沿航线前进并消耗 1 补给"
	if not _cruise_hint or g.nav.port != "":
		_wrap(1200, 783, advice, 18, GOLD, 336)
	if g.nav.port != "":
		_button("dock", Rect2(1200, 830, 336, 60), "靠 港 卸 货", true, "action", 24)
		_button(
			"step",
			Rect2(1200, 901, 336, 39),
			"继续航行",
			v.can_move() and not g.nav.route.is_empty(),
			"quiet",
			17
		)
	else:
		_move_buttons(Rect2(1200, 833, 336, 65))
		_button("retire", Rect2(1200, 910, 336, 32), "放弃本轮", true, "quiet", 15)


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
	_type(1200, 606, "%.1f 海里    /    %d 回合" % [g.nav.distance, maxi(1, v.turn - 1)], 20, WHITE, 334)
	_type(1200, 657, "银币  +%d    /    现有 %d" % ([v.last_gain, v.coins]), 20, WHITE, 334)
	_wrap(1200, 730, "海图、题注与发现的地标都已保留。下轮从白帆港重新规划。", 18, FOAM, 333)
	_button("home", Rect2(1200, 850, 337, 76), "回 到 白 帆 港", true, "action", 23)
	_box(Rect2(35, 744, 1120, 224), INK, EDGE)
	_type(75, 817, "航海札记", 28, GOLD, 680, 0, true)
	_type(75, 873, "趁记忆还清楚，用墨笔勾出海岸，或给陌生的海域起个名字。", 23, WHITE, 1000)
	_type(75, 922, "红色航线会在下轮擦去，墨迹将一直留在纸上。", 18, DIM, 1000)


func _modal() -> void:
	draw_rect(Rect2(0, 0, 1600, 1000), Color("061319ba"))
	hits.clear()
	if g.modal == "help":
		_box(Rect2(355, 174, 890, 652), INK, GOLD, 9, 2)
		_type(408, 248, "航海手册", 34, GOLD, 600, 0, true)
		var tips := [
			["航线", "点选或拖画航线，Shift + 单击插入下一航点。首航可去灯塔港，领商会赞助。"],
			["纸笔", "墨笔和题注跨局保留。右键撤销，清航线只擦除未走的路线。"],
			["船标", "它显示推算位置。洋流会使船偏航，明显地标进入视野后会自动记下。"],
			["测绘", "晴天测纬，沿岸测经。校正船标后，船会重新朝下一个航点驶去。"],
			["出牌", "每回合有 2 点。基础牌会冷却，机缘牌每回合换新，港口牌每轮补发。"],
			["连航", "按 F 驶向航点，逐回合扣补给，遇事停船。空格跳过本段动画，Esc 在本段后停船。"],
			["成长", "船长手记可保留常驻增益，或本轮消耗。银币可升级船舱、船桨与港口。"],
			["撤离", "进入港口后卸货换钱。船体归零或在海上耗尽补给会失去本轮货物。"],
			["视角", "右键拖动环顾。滚轮或 Tab 切换视角，H 隐藏界面。1 至 5 出牌，F11 全屏。"]
		]
		for i in tips.size():
			_type(410, 304 + 48 * i, tips[i][0], 19, GOLD, 90, 0, true)
			_type(502, 304 + 48 * i, tips[i][1], 19, WHITE, 694)
		_button("back", Rect2(655, 731, 290, 60), "返回航海桌", true, "action", 21)
	else:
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
