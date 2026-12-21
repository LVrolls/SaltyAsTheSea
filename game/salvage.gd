extends RefCounted
## The case owns presentation only. Finished finds and resumable descents live
## with the captain. Each real dive pays once, on the surface, not on close.
const Wrecks = preload("res://game/wrecks.gd")
var dive := Wrecks.Dive.new()
var practice := false
var index := 0
var _case := preload("res://ui/wreck_case.gd").new()
var _bell := preload("res://ui/dive_case.gd").new()
var _brass := preload("res://ui/wreck_brass.gd").new()


func _near(g) -> int:
	return g.nav.wreck_here() if g.v.phase == "sailing" and not g.story.inland() else -1


func _live(g, site: int) -> Dictionary:
	for record in g.story.salvage.live:
		if record.site == site:
			return record
	return {}


# A name in the player's own hand is the only index to the old position.
# No site, course, sighting or real-world distance is read by this lookup.
func old_mark(chart) -> Vector2:
	for i in range(chart.marks.size() - 1, -1, -1):
		var mark: Dictionary = chart.marks[i]
		if mark.name == Wrecks.ITEMS[index].title and mark.get("caption", true):
			return mark.pos
	return Vector2.INF


func _ink(g) -> void:
	if not book(g).plot:
		return
	var name: String = Wrecks.ITEMS[index].title
	var previous := old_mark(g.chart)
	_show(g, "")
	if previous.is_finite():
		g.chart.focus_on(previous, maxf(g.chart.magnification, 1.5))
		g.message = "「%s」在你上次落笔的地方。" % name
		g.set_view(true)
		return
	if not g.chart.contains(g.chart.marker):
		g.chart.focus_on(g.chart.marker)
	g.printshop.open()
	g.printshop.cut = 6
	g.printshop.size_id = 0
	g.printshop.dye = 1
	g.printshop.label.text = name
	g.printshop.hint = "青圈是船棋原位。点图印下「%s」。" % name
	g.printshop._redraw()


func book(g) -> Dictionary:
	var near := _near(g)
	var underway: bool = g.v.phase == "sailing"
	var used: bool = underway and g.v.cards[2].used
	var inland: bool = g.story.inland()
	var resume := not _live(g, index).is_empty()
	var spent: bool = index in g.story.salvage.spent and not resume
	var can_dive := false
	var status := ""
	if inland:
		status = "在村里先试潜。买下海船，再来找这艘沉船。"
	elif not underway:
		status = "照信上的航向量海图。船到断桅旁，才好下潜。"
	elif spent:
		status = "这趟已经搜过。下次出港，潮水会冲开新舱口。"
	elif near != index:
		status = g.nav.wreck_hint(index)
		if status.is_empty():
			status = "还没见到断桅。照信上的航向再量量。"
		if resume:
			status += "回到原处能续潜，航次结束就得弃绳。"
		elif near >= 0:
			status += "船下是%s，翻到第%d封。" % [Wrecks.ITEMS[near].title, near + 1]
	elif resume:
		status = "绳还系着。接着潜，不再花行动。"
		can_dive = true
	elif used:
		status = "这回合打过机缘牌，趁水手还在甲板上，免费下潜。"
		can_dive = true
	elif g.v.ap > 0:
		status = "发现断桅。下潜花 1 行动，先打出机缘牌就能免费下潜。"
		can_dive = true
	else:
		status = "没行动了。留在附近，下回合再来。"
	return {
		"items": Wrecks.ITEMS,
		"index": index,
		"found": g.story.salvage.found,
		"near": near,
		"status": status,
		"can_dive": can_dive,
		"plot": not inland and g.v.phase in ["port", "sailing"],
		"marked": not inland and old_mark(g.chart).is_finite(),
		"practice_only": inland
	}


func _show(g, modal: String, persist := false) -> void:
	g.modal = modal
	g.hud.hits.clear()
	g.hud.clear_hover()
	g._refresh(persist)


func _open(g) -> void:
	if (
		g.modal != ""
		or g.v.phase not in ["port", "sailing"]
		or g.travelling
		or g.previewing
		or g.hidden_ui
		or g.desk.inspecting
		or g._drag != -1
		or g.hand.held >= 0
		or g._right_down
		or g.rack.dragging
		or g.pieces._kind != -1
		or not g.chart.draft.is_empty()
	):
		return
	g.flight.stop()
	var near := _near(g)
	if near >= 0:
		index = near
	_show(g, "wreck")
	g.sound.play("draw")


func _begin(g, exercise: bool) -> void:
	practice = exercise
	if practice:
		dive.relic_name = Wrecks.ITEMS[index].relic
		dive.start(randi(), Wrecks.ITEMS[index].profile)
		_show(g, "dive")
		return
	var record := _live(g, index)
	var fresh := record.is_empty()
	if fresh:
		record = {
			"site": index, "seed": hash([g.v._rng.state, g.v.runs, index, "wreck"]), "steps": []
		}
	if not Wrecks.replay(dive, record):
		return
	if fresh:
		if not g.v.cards[2].used:
			g.v.ap -= 1
		g.story.salvage.spent.append(index)
		g.story.salvage.live.append(record)
	_show(g, "dive", fresh)


func _move(g, id: String) -> void:
	if not dive.act(id):
		return
	if not practice:
		var row := _live(g, index)
		if dive.done:
			g.story.salvage.live.erase(row)
			var item: Dictionary = Wrecks.ITEMS[index]
			var result: String = "割绳脱险，空手而归。" if dive.lost else "捞回 %d 银。" % dive.loot
			if not dive.lost:
				g.v.coins = mini(100000000, g.v.coins + dive.loot)
				if dive.relic and not index in g.story.salvage.found:
					g.story.salvage.found.append(index)
					result += "收下%s。" % item.relic
				if dive.loot > 0 or dive.relic:
					g.sound.play("coin")
			if dive.posted:
				result = "交信上浮，共得 %d 银。" % dive.loot
			g.message = item.title + " · " + result
			g.story.note(g.message)
		else:
			row.steps = dive.actions.duplicate()
	_show(g, "dive", not practice)


func action(g, id: String) -> void:
	if g.modal == "dive":
		if id in ["dive_back", "back"]:
			_show(g, "wreck")
		elif id == "dive_retry" and dive.done and practice:
			_begin(g, true)
		elif id.begins_with("dive_"):
			_move(g, id.trim_prefix("dive_"))
		return
	if g.modal != "wreck":
		if id == "wreck":
			_open(g)
		return
	match id:
		"back", "wreck":
			_show(g, "")
		"wreck_practice":
			_begin(g, true)
		"wreck_start":
			if book(g).can_dive:
				_begin(g, false)
		"wreck_ink":
			_ink(g)
		"wreck_plot":
			if book(g).plot:
				var item: Dictionary = Wrecks.ITEMS[index]
				_show(g, "")
				g.ruler.open(
					false,
					{
						"from": item.origin,
						"to": item.title,
						"line": item.clue,
						"lengths": item.lengths,
						"wreck": index
					}
				)
		_:
			for i in Wrecks.ITEMS.size():
				if id == "wreck_%d" % i:
					index = i
					_show(g, "wreck")
					return


func input(g, event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		g.hud.point(event.position)
	elif event is InputEventMouseButton and event.pressed and not event.double_click:
		if event.button_index == MOUSE_BUTTON_LEFT:
			action(g, g.hud.hit(event.position))
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			action(g, "back")
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_ESCAPE:
			action(g, "back")
		elif g.modal == "wreck":
			if k >= KEY_1 and k <= KEY_6:
				action(g, "wreck_%d" % (k - KEY_1))
			else:
				action(
					g,
					(
						{
							KEY_W: "back",
							KEY_P: "wreck_practice",
							KEY_SPACE: "wreck_start",
							KEY_G: "wreck_ink",
							KEY_R: "wreck_plot"
						}
						. get(k, "")
					)
				)
		elif k in [KEY_ENTER, KEY_KP_ENTER] and dive.done:
			action(g, "dive_retry" if practice else "dive_back")
		else:
			action(
				g,
				(
					{
						KEY_1: "dive_0",
						KEY_2: "dive_1",
						KEY_3: "dive_2",
						KEY_Q: "dive_lamp",
						KEY_E: "dive_tool",
						KEY_SPACE: "dive_surface"
					}
					. get(k, "")
				)
			)


func draw(h) -> void:
	if h.g.modal == "dive":
		_bell.draw(h, dive, Wrecks.ITEMS[index], practice)
	else:
		_case.draw(h, book(h.g))


func tab(h) -> void:
	var g = h.g
	if g.v.phase not in ["sailing", "port"]:
		return
	var near := _near(g)
	var seen: bool = near >= 0 and not near in g.story.salvage.spent
	var below := near >= 0 and not _live(g, near).is_empty()
	var title := "接着潜" if below else ("发现断桅" if seen else "沉船寻宝")
	var color := Color("9c361c") if seen or below else Color("25494c")
	if g.desk.focused:
		var r := Rect2(380, 20, 181, 45) if g.story.inland() else Rect2(1449, 80, 139, 45)
		h._tab("wreck", r, title + "  W", color, 18)
		return
	# A silk bookmark follows the edge of the pilot's blue almanac. Only
	# raise the vermilion side when a line has actually caught on timber.
	var hot: bool = h.hover == "wreck"
	var x := 1338 if hot or below or seen else 1380
	var r := Rect2(x, 190, 1600 - x, 42)
	var y := r.position.y
	var cloth := Color("993219") if seen or below else Color("14333d")
	if hot:
		cloth = cloth.lightened(.09)
	var end := Vector2(x + 30, y + 21)
	var corners := PackedVector2Array(
		[
			Vector2(x + 30, y),
			Vector2(1600, y),
			Vector2(1600, y + 42),
			Vector2(x + 30, y + 42),
			Vector2(x + 7, y + 21)
		]
	)
	h.draw_colored_polygon(Transform2D(0., Vector2(1, 6)) * corners, Color("13080399"))
	h.draw_colored_polygon(corners, cloth)
	for offset in [0, 41]:
		h.draw_line(Vector2(x + 30, y + offset), Vector2(1600, y + offset), Color("bd8644"), 2.)
		h.draw_dashed_line(
			Vector2(x + 30, y + 4 + offset * .8),
			Vector2(1600, y + 4 + offset * .8),
			Color("efce827c"),
			1.,
			6.
		)
	var gold := Color("edc783")
	h.draw_circle(end + Vector2(1, 4), 27, Color("1b0906b2"), true, -1., true)
	h.draw_circle(end, 26, Color("623512"), true, -1., true)
	h.draw_circle(end, 24, Color("162e30"), true, -1., true)
	h.draw_circle(end, 23, gold, false, 1.8, true)
	_brass.helmet(h, end, .252)
	if hot:
		title = (
			Wrecks.ITEMS[near].title
			if seen or below
			else ("翻手记 · 试潜" if g.story.inland() else "翻手记 · 量图")
		)
	h._type(x + 65, y + 29, title, 22, h.WHITE, 1600 - x - 116, 0, true)
	h._center(Rect2(1552, y + 3, 31, 36), "W", 19, gold, true)
	h.hits["wreck"] = r
