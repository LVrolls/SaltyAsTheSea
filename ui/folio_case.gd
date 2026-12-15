extends RefCounted
## Nine miniature sheets on a brass-edged carrying board. Labels lie outside the prints.
const Chart = preload("res://game/chart.gd")
const Atlas = preload("res://game/atlas.gd")
const Seal = preload("res://ui/pilot_stamp.gd")
const WOOD = preload("res://art/walnut.png")
const BRASS := Color("ebb76e")
const CREAM := Color("fcecc6")
const DARK := Color("0c2d31")
const INK := Color("1a3837")
const FADED := Color("8d532c")
const TAN := Color("eac793")
const RED := Color("99331c")


static func _frame(h) -> void:
	var rect := Rect2(42, 38, 1516, 924)
	h._box(
		Rect2(rect.position + Vector2(1, 12), rect.size), Color("0f0805a3"), Color.TRANSPARENT, 13
	)
	h._box(rect, Color("472613"), BRASS, 12, 3)
	h.draw_texture_rect(WOOD, rect.grow(-5), false)
	h._box(rect.grow(-13), DARK, BRASS, 6, 2)
	h._box(rect.grow(-20), Color.TRANSPARENT, Color("8b643e"), 3)
	for p in [Vector2(61, 57), Vector2(1539, 57), Vector2(61, 943), Vector2(1539, 943)]:
		h._diamond(p, 10, Color("8b643e"))
		h.draw_circle(p, 5, BRASS)
		h.draw_line(p - Vector2(2, 2), p + Vector2(2, 2), FADED, 2.)


# Removable pieces are drawn on the case. Neither goes to the printing press.
static func _on_sheet(mini: Rect2, id: Vector2i, point: Vector2) -> Vector2:
	var local := Chart.ORIGIN + (point - Atlas.center(id)) * Chart.MILE * Chart.MIN_ZOOM
	return mini.position + mini.size * local / Vector2(1096, 605)


static func _pawn(h, at: Vector2) -> void:
	h.draw_circle(at + Vector2(2, 3), 14, Color("38200880"), true, -1., true)
	h.draw_circle(at, 14, FADED, true, -1., true)
	h.draw_circle(at, 13, BRASS, true, -1., true)
	h.draw_circle(at, 11, DARK, true, -1., true)
	h.draw_colored_polygon(
		PackedVector2Array([at + Vector2(-1, -9), at + Vector2(-1, 2), at + Vector2(-7, 2)]), CREAM
	)
	h.draw_colored_polygon(
		PackedVector2Array([at + Vector2(1, -7), at + Vector2(7, 2), at + Vector2(1, 2)]), BRASS
	)
	h.draw_line(at + Vector2(-7, 5), at + Vector2(7, 5), CREAM, 2., true)


static func _target(h, at: Vector2) -> void:
	for width in [7., 4.]:
		for arm in [Vector2(9, 9), Vector2(-9, 9)]:
			h.draw_line(at - arm, at + arm, CREAM if width > 4 else Color("b42717"), width, true)


static func _mini(h, f, i: int) -> void:
	var id: Vector2i = f.sheet(i)
	var btn := "page%d" % i
	var active: bool = id == f.selected
	var over: bool = h.hover == btn
	var p := Vector2(86 + (i % 3) * 355, 146 + floori(i / 3.) * 250)
	var panel := Rect2(p, Vector2(339, 235))
	h.hits[btn] = panel
	h._box(Rect2(p + Vector2(4, 7), panel.size), Color("0c1819"), Color.TRANSPARENT, 4)
	h._box(
		panel,
		RED if active else Color("336360") if over else Color("193e3e"),
		BRASS if active or over else Color("577571"),
		5,
		2
	)
	var mini := Rect2(p + Vector2(8, 8), Vector2(323, 178))
	h.draw_texture_rect(f.pages[i].get_texture(), mini, false)
	h._type(p.x + 15, p.y + 219, Atlas.title(id), 23, CREAM, 98, 0, true)
	h._type(
		p.x + 112,
		p.y + 218,
		"难度 " + str(Atlas.danger(id)).trim_suffix(".0"),
		16,
		CREAM if active else BRASS,
		83
	)
	var data: Vector3i = f.stats[i]
	var notes: PackedStringArray = []
	if Atlas.page(h.g.chart.marker) == id:
		_pawn(h, _on_sheet(mini, id, h.g.chart.marker))
		notes.append("船棋")
	if h.g.chart.last_target.is_finite() and Atlas.page(h.g.chart.last_target) == id:
		_target(h, _on_sheet(mini, id, h.g.chart.last_target))
		notes.append("红叉")
	if data.x + data.y + data.z > 0:
		notes.append("手记")
	h._type(p.x + 189, p.y + 217, "  ·  ".join(notes), 16, CREAM, 136, 2, true)
	if over or active:
		h._box(mini.grow(3), Color.TRANSPARENT, Color("ffdd8b"), 3, 2)


static func _overview(h, f) -> void:
	var s = h.g.story
	h._type(91, 113, "九 海 图 册", 34, BRASS, 286, 0, true)
	h._type(368, 109, "点海图查看大图" if s.inland() else "点图翻页   ·   绘图时右拖移图，滚轮缩放", 19, CREAM, 760, 2)
	for i in 9:
		_mini(h, f, i)
	h._slip(Rect2(1158, 85, 356, 550))
	Seal.draw(h, Vector2(1457, 133), 2)
	h._type(1189, 144, "船长手稿", 27, RED, 218, 0, true)
	h._line(1189, 166, 291, FADED)
	var counts: Vector3i = f.stats[f.index(f.selected)]
	h._type(1188, 207, Atlas.title(f.selected) + "  ·  当前页", 23, INK, 290, 0, true)
	h._type(1189, 247, "墨线 %d    题注与图章 %d    棋子 %d" % [counts.x, counts.y, counts.z], 17, INK, 293)
	h._button("folio_view", Rect2(1186, 270, 299, 55), "展开手稿  ·  保存图片", true, "action", 19)
	h._line(1189, 350, 291, FADED)
	h._type(1189, 390, "白帆海正本", 23, INK, 282, 0, true)
	var cue := "正本只在航海桌上展开。保存的图片只收录自己的手稿。" if s.licensed else "星图馆需要两片外海航历、三处海岸测绘和一张外港卸货凭据。"
	h._wrap(1189, 428, cue, 18, INK, 283)
	h._button(
		"official",
		Rect2(1186, 525, 298, 57),
		("切回手稿" if h.g.chart.official else "展开正本") if s.licensed else "尚未获得",
		s.licensed,
		"chosen",
		19
	)
	if s.final_delivery:
		h._type(1188, 614, "九海航约  ·  已盖印", 18, RED, 291, 1, true)
	if not s.inland():
		h._button("find", Rect2(1168, 655, 333, 54), "翻到船棋所在页", true, "paper", 19)
		h._button(
			"estuary",
			Rect2(1168, 722, 333, 54),
			"白帆海全图" if h.g.chart.zoomed else "放大白帆海河口",
			true,
			"chosen",
			19
		)
	else:
		h._wrap(1186, 688, "这里能查手稿。跑完运河买下海船，再去外海。", 19, CREAM, 301)
	h._button("back", Rect2(1167, 820, 334, 65), "回到航海桌   M", true, "action", 21)


static func _large(h, f) -> void:
	var title := Atlas.title(f.selected)
	h._type(103, 116, "船长手稿   /   " + title, 29, BRASS, 496, 0, true)
	h._type(582, 115, "只印手稿    ·    不含棋子、红叉、计划航线和正本", 18, CREAM, 666, 2)
	h._type(1273, 116, "第 %02d / 09 张" % (f.index(f.selected) + 1), 20, BRASS, 219, 2, true)
	var r := Rect2(202, 137, 1196, 660)
	h._box(r.grow(4), Color("171510"), BRASS, 2)
	h.draw_texture_rect(f.details.get_texture(), r, false)
	for i in 2:
		h._button(
			"leaf_prev" if i == 0 else "leaf_next",
			Rect2(81 + i * 1339, 401, 98, 116),
			"前页" if i == 0 else "后页",
			true,
			"paper",
			20
		)
	h._button("back", Rect2(91, 831, 215, 57), "返回图册   Esc", true, "quiet", 19)
	h._button(
		"leaf_open",
		Rect2(320, 831, 205, 57),
		"回到渔村" if h.g.story.inland() else "翻到这一页",
		true,
		"chosen",
		19
	)
	h._button("leaf_save", Rect2(552, 831, 293, 57), "保存本页  ·  PNG", not f.busy, "action", 20)
	h._button("leaf_all", Rect2(859, 831, 311, 57), "保存九海合页  ·  PNG", not f.busy, "paper", 19)
	h._button(
		"leaf_folder",
		Rect2(1184, 831, 323, 57),
		"查看已保存的图片",
		not f.last_file.is_empty() and not f.busy,
		"quiet",
		19
	)
	var hint: String = (
		f.notice
		if f.notice != ""
		else "单页 2192 × 1210    /    合页 3352 × 1879    ·    图片保存在「图片」目录的 SaltyAsTheSea 文件夹"
	)
	h._type(128, 922, hint, 17, CREAM, 1344, 1)


static func draw(h) -> void:
	var f = h.g.folio
	_frame(h)
	if h.g.modal == "print" and f.details:
		_large(h, f)
	elif f.pages.size() == 9:
		_overview(h, f)
