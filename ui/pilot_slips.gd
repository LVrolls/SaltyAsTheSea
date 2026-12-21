extends RefCounted
## A small index into this leaf of the player's notebook. Never resolve a name
## against the atlas. Equal names, invented names and wrong guesses all count.
const Seal = preload("res://ui/pilot_stamp.gd")
const LABELS := ["阿澜", "瞭望", "题注"]
const TABS := ["pilot_guide", "pilot_watch", "pilot_marks"]
const TINT := [Color("913c25"), Color("126562"), Color("364371")]
const DARK := Color("162e31")
const SEPIA := Color("80512e")
const LINE := Color("ae8048")
var ticket := {}
var page := 0
var tab := 0
var index: Array[Dictionary] = []


func prepare(chart, in_port: bool, directions := {}) -> void:
	ticket = directions
	tab = 0 if in_port or ticket else 1
	page = 0
	index.clear()
	for i in range(chart.marks.size() - 1, -1, -1):
		var mark: Dictionary = chart.marks[i]
		if chart.contains(mark.pos):
			index.append(mark)


func turn(r, id: String) -> void:
	if r.practice or r._held:
		return
	if id in TABS:
		tab = TABS.find(id)
	elif id == "pilot_prev" and tab == 2 and page > 0:
		page -= 1
	elif id == "pilot_next" and tab == 2 and (page + 1) * 3 < index.size():
		page += 1
	elif id == "pilot_origin" and ticket and tab == 0:
		var position := _origin(r)
		if not position.is_finite():
			return
		r._start_at(position)
		r.reply = "从「%s」起量。" % ticket.from
	elif id == "pilot_home" and not ticket and tab == 0 and r._sheet.contains(Vector2.ZERO):
		r._start_at(Vector2.ZERO)
		r.reply = "从白帆港起。按口述选尺长，再点罗盘方位。"
	elif tab == 2 and id in ["pilot_mark0", "pilot_mark1", "pilot_mark2"]:
		var row := page * 3 + int(id[-1])
		if row >= index.size():
			return
		var note := index[row]
		r._start_at(note.pos)
		r.reply = "从「%s」起。以你落笔的位置为准。" % str(note.name).left(12)
		if r._g.v.phase == "sailing":
			tab = 0 if ticket else 1
	else:
		return
	r._g.sound.play("draw")
	r._g.hud.queue_redraw()


func _marks(h) -> void:
	if index.is_empty():
		h._wrap(1228, 608, "这页还没有题注。照口信量一处地名，或在纸上点两下。", 20, DARK, 286)
		h._line(1227, 703, 286, LINE)
		h._wrap(1228, 743, "选「给 B 写题注」落笔。下次可以直接从地名起量。", 18, TINT[2], 284)
		return
	var pages := ceili(index.size() / 3.)
	for i in 3:
		var k := page * 3 + i
		if k >= index.size():
			break
		var mark := index[k]
		var rect := Rect2(1222, 574 + i * 60, 297, 53)
		var id := "pilot_mark%d" % i
		h.hits[id] = rect
		h._box(rect, Color("fbe7b5") if h.hover != id else Color("fff4cf"), LINE, 4)
		h._diamond(rect.position + Vector2(16, 27), 5, TINT[2])
		h._type(1250, rect.position.y + 34, mark.name, 21, DARK, 186, 0, true)
		h._type(1446, rect.position.y + 33, "起量", 17, TINT[2], 56, 1, true)
		h._line(1442, rect.position.y + 39, 61, TINT[2])
	if pages > 1:
		h._button("pilot_prev", Rect2(1223, 761, 89, 49), "上页", page > 0, "paper", 18)
		h._type(1314, 792, "%d / %d" % [page + 1, pages], 18, SEPIA, 111, 1)
		h._button("pilot_next", Rect2(1427, 761, 89, 49), "下页", page + 1 < pages, "paper", 18)
	else:
		h._type(1223, 792, "只从你写下的位置起量", 18, SEPIA, 295, 1)


func _watch(h) -> void:
	var g = h.g
	if g.v.phase == "port":
		h._wrap(1228, 605, "尚未出航。先按阿澜的口述，把听来的地名写在海图上。", 20, DARK, 286)
		h._line(1226, 688, 288, LINE)
		h._wrap(1228, 727, "出航后，刚才经过的水流和水手看见的陆地会记在这里。", 18, SEPIA, 286)
		return
	h._wrap(1228, 598, g.nav.hint, 19, DARK, 286)
	h._line(1226, 670, 288, LINE)
	var report: String = g.story.sight
	if report.is_empty():
		report = "红叉是上次的目标。打出测绘牌，可以再添一条线索。"
	h._wrap(1228, 701, report, 18, TINT[1], 286)
	h._type(1226, 804, "从「题注」起量时，记得反推方位。", 17, SEPIA, 290, 1, true)


func _origin(r) -> Vector2:
	if ticket.from == "白帆港" and r._sheet.contains(Vector2.ZERO):
		return Vector2.ZERO
	var guesses := index.filter(func(mark): return mark.name == ticket.from)
	return guesses[0].pos if guesses.size() == 1 else Vector2.INF


func _directions(h, r) -> void:
	h._wrap(1228, 600, ticket.line, 20, DARK, 285)
	h._line(1227, 674, 285, LINE)
	var origin := _origin(r)
	var cue := "从你写的港名起量。量到哪儿，就在哪儿写下地名。"
	if not origin.is_finite():
		cue = "自己点起点，或翻到「题注」选一个记号。"
	elif ticket.from == "白帆港":
		cue = "先选起点。量出大致去处，再给 B 写题注。"
	h._wrap(1228, 703, cue, 17, SEPIA, 286)
	h._button(
		"pilot_origin",
		Rect2(1224, 758, 292, 55),
		"从%s起" % ticket.from,
		origin.is_finite(),
		"chosen",
		19
	)


func draw(h, r) -> void:
	for i in 3:
		var active := i == tab
		var rect := Rect2(1209 + i * 109, 435 if active else 443, 103, 56)
		h._tab(
			TABS[i],
			rect,
			"口信" if i == 0 and ticket else LABELS[i],
			TINT[i] if active else TINT[i].darkened(.42),
			21
		)
		if active:
			h._line(int(rect.position.x + 29), 478, 45, Color("ffcc71"))
	h._slip(Rect2(1201, 486, 339, 350))
	var title := ["船工的口信" if ticket else "阿澜的口述", "瞭望记录", "本页题注"][tab] as String
	h._type(1228, 541, title, 24, TINT[tab], 220, 0, true)
	h._line(1225, 562, 285, LINE)
	Seal.draw(h, Vector2(1484, 529), tab)
	match tab:
		0:
			if ticket:
				_directions(h, r)
				return
			h._wrap(1228, 605, "从白帆港向东 3 海里是拾贝滩。再往东 3 海里，就到灯塔港。", 20, DARK, 285)
			h._line(1227, 677, 285, LINE)
			var home: bool = r._sheet.contains(Vector2.ZERO)
			var cue := "量好后给 B 写题注。下次翻到「题注」，就能从那里起量。" if home else "收尺后按 M，点白帆海回到母港。"
			h._wrap(1228, 707, cue, 17, SEPIA, 286)
			h._button("pilot_home", Rect2(1224, 758, 292, 55), "从白帆港起", home, "chosen", 20)
		1:
			_watch(h)
		2:
			_marks(h)
