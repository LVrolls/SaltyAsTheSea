extends RefCounted
## Printed evidence is limited to the observation made when the card was dealt.
## The rehearsal uses an isolated voyage and never calls the real navigator.
const Voyage = preload("res://game/voyage.gd")
const Surface = preload("res://ui/market_surface.gd")
const Reveal = preload("res://ui/reveal_face.gd")
const Face = preload("res://ui/card_face.gd")
const Back = preload("res://ui/sea_back.gd")
const EVENTS := ["start", "fish", "storm", "ruin", "pirate", "calm", "beast", "port"]
const CLUES := [
	"白帆港出发 · 港灯渐远，身后还有海鸥跟着船。",
	"东南缓流 · 右舷的白沙滩上，贝壳被潮水冲得发亮。",
	"北急流 · 雨幕里只看见两束忽明忽暗的灯光。",
	"西缓流 · 退潮了，水面露出半截石柱。",
	"东急流 · 黑帆绕过尖礁，朝船尾追来。",
	"西南缓流 · 落日下，远处有一线低矮的陆地。",
	"南急流 · 桅顶的海鸥突然飞散，水面泛起黑沫。",
	"东缓流 · 沿着引水船驶入避风港。"
]
const GOLD := Color("ffcf79")
const IVORY := Color("ffebbc")
const INK := Color("192f33")
const RED := Color("90381d")
const TEAL := Color("14534f")
const SEA := Rect2(155, 211, 356, 458)
const CHANCE := Rect2(614, 261, 322.5, 346.5)

var g
var practice := false
var v: Voyage
var selected := -1


func open(game, lesson: bool) -> void:
	g = game
	practice = lesson
	selected = -1
	g.discard_page = 0
	if lesson:
		_reset()
	else:
		v = g.v


func _reset() -> void:
	v = Voyage.new()
	v._rng.seed = 718
	v.begin(0, true)
	v.improve_hull()
	v.draw_clue = CLUES[0]


func action(id: String) -> bool:
	var last := v.discards.size() - 1
	var old := selected
	match id:
		"older_cards", "newer_cards":
			g.discard_page = clampi(
				g.discard_page + (1 if id == "older_cards" else -1), 0, maxi(0, floori(last / 6.))
			)
			return false
		"current_hand":
			selected = -1
		"slip_older", "last_card":
			if selected != 0:
				selected = last if selected < 0 else selected - 1
		"slip_newer":
			if selected >= 0:
				selected = -1 if selected == last else selected + 1
		"try_play", "try_pass", "try_reset":
			if not _practice(id):
				return false
		_:
			if not id.begins_with("slip") or not id.substr(4).is_valid_int():
				return false
			var n := int(id.substr(4))
			if n < 0 or n > last:
				return false
			selected = n
	g.discard_page = 0 if selected == -1 else floori((last - selected) / 6.)
	return old != selected or id.begins_with("try_")


func _practice(id: String) -> bool:
	if not practice:
		return false
	if id == "try_reset":
		_reset()
		selected = -1
		return true
	if selected >= 0 or v.turn >= EVENTS.size() or not v.play(2 if id == "try_play" else 0):
		return false
	var key: String = EVENTS[v.turn]
	v.advance({"type": key, "name": "避风港" if key == "port" else "练习航道"})
	v.draw_clue = CLUES[v.turn - 1]
	return true


static func current(voyage: Voyage, hint: String) -> Dictionary:
	return {
		"turn": voyage.turn,
		"event": voyage.event_key,
		"text": voyage.event_text,
		"clue": hint,
		"card": voyage.cards[2].duplicate()
	}


func record() -> Dictionary:
	if selected < 0:
		return current(v, v.draw_clue if practice else g.nav.hint)
	var slip := v.slips[selected]
	var title := v.discards[selected]
	var key: String = slip.get("key", "")
	if key.is_empty():
		for k in Voyage.DEFINITIONS:
			if Voyage.DEFINITIONS[k][0] == title:
				key = k
				break
	var description := ""
	if slip:
		description = ("打出了「%s」。" if slip.played else "航行时换下了「%s」。") % title
	return {
		"turn": slip.get("turn", 0),
		"event": slip.get("event", ""),
		"text": description,
		"clue": slip.get("clue", ""),
		"card": v._card(key, "机缘") if key != "" else {}
	}


func draw(h) -> void:
	var panel := Rect2(64, 50, 1472, 900)
	Surface.draw(h, panel, panel.grow(-22), Rect2(111, 720, 1378, 177))
	var page := record()
	var title := "试翻牌" if practice else "船长牌匣"
	h._type(135, 147, title, 38, GOLD, 214, 0, true)
	h._type(
		342, 143, "练习航道   /   不存档" if practice else "第 %d 航次   /   海上见闻" % v.runs, 22, IVORY, 337
	)
	h._button("back", Rect2(1223, 100, 243, 61), "回到航海桌   D", true, "chosen", 22)
	h._line(131, 178, 1337, Color("ce9c59"))
	h._diamond(Vector2(555, 178), 6, GOLD)
	_stack(h, SEA, false)
	_stack(h, CHANCE, true)
	h._center(
		Rect2(577, 191, 396, 55),
		"机 缘  ·  第三张手牌" if selected == -1 else "机 缘  ·  弃 牌 回 顾",
		21,
		IVORY,
		true
	)
	if g.flight.mode != "case":
		if page.event == "":
			Back.draw(h, SEA, false)
		else:
			h.draw_set_transform(SEA.position)
			Reveal.draw(h, page)
		h.draw_set_transform(CHANCE.position, 0., Vector2(1.5, 1.5))
		if page.card:
			Face._print(h, page.card, RED, false, true)
		else:
			Back.draw(h, CHANCE, true)
		h.draw_set_transform(Vector2.ZERO)
	var label := "已打出" if v.cards[2].used else "手中"
	if selected >= 0:
		label = _state(v.slips[selected])
	elif not v.cards[2].used and not v.can_play(2):
		label = "补给耗尽" if v.food == 0 else "行动不足"
	h._center(
		Rect2(564, 624, 421, 51),
		"%s   /   %s" % [label, page.card.get("title", "旧存档")],
		23,
		GOLD,
		true
	)
	_ledger(h)
	_rail(h)


func _stack(h, r: Rect2, opportunity: bool) -> void:
	h._box(
		Rect2(r.position + Vector2(5, 12), r.size).grow(6), Color("0b100e88"), Color.TRANSPARENT, 16
	)
	if g.flight.mode != "case":
		Back.draw(h, Rect2(r.position + Vector2(14, 8), r.size), opportunity)
	for k in range(4, 0, -1):
		h._box(
			Rect2(r.position + Vector2(.9 * k, 2. * k), r.size),
			Color("edc17d"),
			Color("582b1b"),
			13,
			1
		)
	if g.flight.mode == "case":
		Back.draw(h, Rect2(r.position + Vector2(3, 4), r.size), opportunity)


func _state(slip: Dictionary) -> String:
	if slip.is_empty():
		return "旧档"
	return "已打出" if slip.played else "已换下"


func _ledger(h) -> void:
	h._slip(Rect2(1026, 204, 441, 486))
	h._type(1063, 258, "弃牌簿", 29, INK, 166, 0, true)
	if v.discards.is_empty():
		h._type(1249, 257, "本航次  0 张", 20, RED, 181, 2, true)
	else:
		h._type(1182, 256, "点牌名回看  ·  共 %d 张" % v.discards.size(), 19, RED, 248, 2, true)
	h._line(1053, 274, 385, Color("845539"))
	for j in 6:
		var n: int = v.discards.size() - 1 - 6 * g.discard_page - j
		var r := Rect2(1051, 286 + j * 52, 391, 50)
		h._line(1056, r.end.y, 377, Color("a179485c"))
		if n < 0:
			continue
		var id := "slip%d" % n
		h.hits[id] = r
		var slip := v.slips[n]
		var active := selected == n
		if active or h.hover == id:
			h._box(r, TEAL if active else Color("fff1c8"))
		var ink := IVORY if active else INK
		h._type(1067, r.position.y + 33, "第 %02d 回合" % slip.turn if slip else "旧档", 18, ink, 94)
		h._type(1171, r.position.y + 34, v.discards[n], 22, ink, 162, 0, true)
		var seal := GOLD if active else (RED if slip.get("played", false) else TEAL)
		h._box(Rect2(1341, r.position.y + 8, 82, 34), Color.TRANSPARENT, seal, 3, 2)
		h._center(Rect2(1341, r.position.y + 8, 82, 34), _state(slip), 18, seal, true)
	if v.discards.is_empty():
		h._center(Rect2(1050, 360, 390, 52), "尚无弃牌", 23, RED, true)
		h._center(Rect2(1050, 422, 390, 38), "打出或换下的机缘牌会留在这里", 19, INK)
		h._center(Rect2(1050, 474, 390, 38), "点牌名，重看当时的瞭望线索", 19, INK)
	h._button("newer_cards", Rect2(1054, 618, 113, 46), "较新", g.discard_page > 0, "plain", 18)
	h._center(
		Rect2(1167, 618, 153, 46),
		"%d  /  %d" % [g.discard_page + 1, maxi(1, ceili(v.discards.size() / 6.))],
		19,
		INK,
		true
	)
	h._button(
		"older_cards",
		Rect2(1321, 618, 114, 46),
		"较早",
		(g.discard_page + 1) * 6 < v.discards.size(),
		"plain",
		18
	)


func _rail(h) -> void:
	var detail := "下一段航程结束时，按沿途遭遇换一张机缘牌。"
	var foot := "基础牌冷却后回手  ·  机缘牌用完即弃  ·  左右方向键翻看"
	if selected >= 0:
		var slip := v.slips[selected]
		detail = "旧存档只记下了牌名，未保留遭遇和结果。"
		if slip:
			detail = slip.detail if slip.played else "这张牌没打出，下一段航行时换成了新牌。"
		foot = "第 %d 回合的记录  ·  左右方向键翻看" % slip.turn if slip else "仅供翻阅  ·  左右方向键翻看"
		h._button(
			"current_hand", Rect2(1120, 773, 315, 68), "回到第 %d 回合" % v.turn, true, "action", 22
		)
	elif practice:
		if v.turn == 1:
			detail = "试着打出这张牌，或用测绘代替它，再航行一段。"
		else:
			var slip := v.slips.back() as Dictionary
			detail = (
				"上回合  ·  " + (slip.detail if slip.played else "用了测绘，换下「%s」" % v.discards.back())
			)
		foot = (
			"练习 %d / 8     船体 %d    补给 %d    货物 %d / %d"
			% [v.turn, v.hull, v.food, v.loot, v.capacity]
		)
		if v.turn < EVENTS.size():
			h._button("try_pass", Rect2(837, 775, 203, 67), "测绘后航行", true, "paper", 21)
			h._button("try_play", Rect2(1056, 775, 222, 67), "出牌后航行", true, "action", 22)
		else:
			foot += "   ·   练习靠港"
		h._button("try_reset", Rect2(1295, 775, 144, 67), "重开一局", true, "chosen", 20)
	else:
		if v.cards[2].used:
			detail = "机缘牌已打出，下一段航行后再补牌。"
			if v.slips and v.slips.back().get("turn", 0) == v.turn:
				detail = v.slips.back().detail
		elif v.slips:
			var latest := v.slips.back() as Dictionary
			if latest:
				detail = (
					"上回合  ·  "
					+ (latest.detail if latest.played else "换下「%s」，没有打出" % v.discards.back())
				)
		if g.discard_page > 0:
			h._button("current_hand", Rect2(1120, 773, 315, 68), "回到最新一页", true, "chosen", 21)
		elif v.slips:
			h._button("last_card", Rect2(1120, 773, 315, 68), "翻看最近的弃牌", true, "action", 21)
		else:
			h._center(Rect2(1120, 773, 315, 68), "每回合两枚行动宝石", 21, GOLD, true)
	h._type(163, 795, detail, 24, IVORY, 642 if practice else 900, 0, true)
	h._type(163, 850, foot, 20, GOLD, 839)
