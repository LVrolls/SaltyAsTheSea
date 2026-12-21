extends RefCounted
## The letter and compass never consult the hidden position, set a course,
## move the player's piece or spend a turn. Only a registered visit opens one.
const Pilot = preload("res://game/pilotage.gd")
const Cut = preload("res://game/seal_art.gd")
const Wax = preload("res://ui/pilot_stamp.gd")
const HUB := Vector2(467, 503)
const INK := Color("402d21")
const TEAL := Color("184d4b")
const DEEP := Color("112e32")
const RED := Color("9e351e")
const IVORY := Color("ffefbf")
const LIGHT := Color("ffdf89")
const BRASS := Color("d99b47")
const COPPER := Color("814018")
const BROWN := Color("49250f")
const DIAL := [
	"bearing0", "bearing1", "bearing2", "bearing3", "bearing4", "bearing5", "bearing6", "bearing7"
]
var selected := -1
var _dragging := false
var _misses := 0
var _pointing := -1
var _needle := 0.
var _motion: Tween


func _letters(story) -> Array:
	var pending: Array = story.oceans.filter(func(id): return Pilot.eligible(story, id))
	pending.reverse()
	return pending


func _choose(g, id: int) -> void:
	selected = id
	_dragging = false
	_pointing = -1
	_misses = 0
	_stop()
	_needle = _origin(g.story) * PI / 4.
	g.hud.clear_hover()
	g.hud.hits.clear()
	g.hud.queue_redraw()
	g.sound.play("draw")


func _origin(story) -> int:
	var count := Pilot.step(story, selected)
	return Pilot.route(selected)[count - 1] if count else Pilot.initial(selected)


func _open(g) -> void:
	if (
		g.modal not in ["", "crossing"]
		or g.story.inland()
		or not g.story.has_letters()
		or g.travelling
		or g.previewing
		or g.hidden_ui
		or g.desk.inspecting
		or g.rack.dragging
		or g._panning
		or g._right_down
		or not g.chart.draft.is_empty()
		or g._drag != -1
		or g.hand.held >= 0
	):
		return
	g.modal = "pilotage"
	g.flight.stop()
	_choose(g, _letters(g.story).front())
	g._refresh(false)


func _close(g) -> void:
	_stop()
	_dragging = false
	g.modal = ""
	g.hud.hits.clear()
	g.hud.clear_hover()
	g.sound.play("draw")
	g._refresh(false)


func action(g, id: String) -> bool:
	if g.modal != "pilotage":
		if id != "pilotage":
			return false
		_open(g)
		return true
	if id in ["back", "pilotage"]:
		_close(g)
	elif id in ["letter_prev", "letter_next"]:
		var pending := _letters(g.story)
		if not pending.is_empty():
			var i := pending.find(selected)
			var offset := -1 if id == "letter_prev" else 1
			_choose(g, pending[posmod(i + offset, pending.size())] if i >= 0 else pending[0])
	elif id == "letter_sew" and selected in g.story.rolls and selected not in g.story.bound:
		_close(g)
		g.act("scroll%d" % selected)
	elif id == "letter_trade" and Pilot.trade(g.story, selected):
		_pointing = -1
		_dragging = false
		g.message = "阿澜递来「%s」图卷。点桌上的卷轴，亲手接图。" % Pilot.title(selected)
		g.hud.hits.clear()
		g.hud.clear_hover()
		g.sound.play("press")
		g._refresh()
	elif id in DIAL and _playing(g.story):
		_set_light(g, DIAL.find(id))
	return true


func _playing(story) -> bool:
	return Pilot.eligible(story, selected) and Pilot.step(story, selected) < 3


func _stop() -> void:
	if _motion and _motion.is_valid():
		_motion.kill()


func _swing(g, angle: float) -> void:
	_stop()
	var target := _needle + angle_difference(_needle, angle)
	_motion = g.hud.create_tween()
	_motion.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_method(_tilt.bind(g.hud), _needle, target, .24)


func _tilt(angle: float, h) -> void:
	_needle = angle
	h.queue_redraw()


func _set_light(g, direction: int) -> void:
	_dragging = false
	_pointing = -1
	if Pilot.light(g.story, selected, direction):
		_misses = 0
		g.sound.play("arrive" if Pilot.step(g.story, selected) == 3 else "measure")
		g._checkpoint()
	else:
		_misses += 1
		g.sound.play("place")
		_needle = direction * PI / 4.
	_swing(g, _origin(g.story) * PI / 4.)
	g.hud.hits.clear()
	g.hud.queue_redraw()


func _key(g, code: Key) -> void:
	match code:
		KEY_I, KEY_ESCAPE:
			action(g, "back")
		KEY_PAGEUP, KEY_PAGEDOWN:
			action(g, "letter_prev" if code == KEY_PAGEUP else "letter_next")
		KEY_LEFT, KEY_RIGHT:
			if _playing(g.story):
				if _pointing < 0:
					_pointing = _origin(g.story)
				_pointing = posmod(_pointing + (-1 if code == KEY_LEFT else 1), 8)
				_swing(g, _pointing * PI / 4.)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if selected in g.story.rolls:
				action(g, "back")
			elif _pointing >= 0:
				action(g, DIAL[_pointing])
			elif not Pilot.proof(g.story, selected).is_empty():
				action(g, "letter_trade")


static func _bearing(at: Vector2) -> int:
	return posmod(roundi((at - HUB).angle() / (PI / 4.)), 8)


func cancel_drag(g) -> void:
	if not _dragging and _pointing < 0:
		return
	_dragging = false
	_pointing = -1
	_stop()
	if g.modal == "pilotage":
		_needle = _origin(g.story) * PI / 4.
		g.hud.clear_hover()
		g.hud.queue_redraw()


func input(g, e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		_key(g, e.keycode)
	elif e is InputEventMouseMotion:
		if not (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
			cancel_drag(g)
		if _dragging:
			_needle = (e.position - HUB).angle()
			_pointing = _bearing(e.position) if e.position.distance_to(HUB) > 85 else -1
			g.hud.queue_redraw()
		else:
			g.hud.point(e.position)
	elif e is InputEventMouseButton and not e.double_click:
		if e.canceled:
			cancel_drag(g)
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			action(g, "back")
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_pointer(g, e)


func _pointer(g, e: InputEventMouseButton) -> void:
	var distance := e.position.distance_to(HUB)
	if not e.pressed:
		if _dragging:
			_dragging = false
			_pointing = -1
			if distance > 85 and distance < 345:
				action(g, DIAL[_bearing(e.position)])
			else:
				_swing(g, _origin(g.story) * PI / 4.)
	elif distance < 310 and _playing(g.story):
		if distance < 201:
			_stop()
			_dragging = true
			_pointing = -1
			g.hud.clear_hover()
		else:
			action(g, DIAL[_bearing(e.position)])
	else:
		action(g, g.hud.hit(e.position))


func draw(h) -> void:
	h.draw_rect(Rect2(0, 0, 1600, 1000), Color("0f110ed1"))
	_compass(h, h.g.story)
	_letter(h, h.g.story)
	if not h.g.save_warning.is_empty():
		h._box(Rect2(393, 20, 814, 50), h.RED, h.GOLD)
		h._center(Rect2(393, 20, 814, 50), h.g.save_warning, 19, h.WHITE)


static func _disc(h, p: Vector2, radius: float, color: Color) -> void:
	h.draw_circle(p, radius, color, true, -1., true)


static func _rim(h, p: Vector2, radius: float, color: Color, width := 1.) -> void:
	h.draw_circle(p, radius, color, false, width, true)


# Directional window light on the curved brass and enamel.
static func _glaze(h, p: Vector2, radius: float) -> void:
	var edge := PackedVector2Array()
	var colors := PackedColorArray()
	var detail := 72 if radius > 100 else 32
	for i in detail:
		var ray := Vector2.from_angle(i * TAU / detail)
		edge.append(p + ray * radius)
		var t := .5 + .5 * ray.dot(Vector2(.6, .8))
		colors.append(Color("ffebb842").lerp(Color("36100042"), t))
	h.draw_polygon(edge, colors)


# A bevel around each of the brass sockets. The light stays at the window
# even as the needle turns.
static func _bezel(h, p: Vector2, radius: float, enamel: Color) -> void:
	_disc(h, p + Vector2(1, 4), radius + 1., Color("261407ac"))
	_disc(h, p, radius, BROWN)
	_disc(h, p - Vector2(0, 2), radius - 1., BRASS)
	h.draw_arc(p - Vector2(0, 2), radius - 2., 3., 5.6, 32, LIGHT, 2., true)
	_disc(h, p - Vector2(0, 2), radius - 5., COPPER)
	_disc(h, p, radius - 7., enamel)
	_glaze(h, p, radius - 7.)
	_rim(h, p, radius - 9., Color("ffd87b75"))


func _compass(h, story) -> void:
	# Sling ring, threaded stock, lacquer and raised brass lip.
	var eye := HUB + Vector2.UP * 350
	_rim(h, eye + Vector2(3, 6), 31, Color("130900b5"), 16.)
	_rim(h, eye, 31, BROWN, 15.)
	_rim(h, eye, 31, BRASS, 10.)
	_rim(h, eye - Vector2(1, 2), 31, LIGHT, 2.)
	h._box(Rect2(HUB.x - 28, HUB.y - 353, 56, 53), COPPER, BROWN, 8, 3)
	for i in 6:
		h._line(HUB.x - 26, HUB.y - 348 + i * 5, 52, BRASS)
	for i in range(5, 0, -1):
		_disc(h, HUB + Vector2(11, 17), 330 + i * 4, Color("14090125"))
	_disc(h, HUB + Vector2(0, 10), 330, BROWN)
	_rim(h, HUB + Vector2(0, 7), 328, COPPER, 5.)
	_disc(h, HUB, 330, BRASS)
	_rim(h, HUB, 330, BROWN, 3.)
	h.draw_arc(HUB, 325, 2.7, 5.6, 128, LIGHT, 7., true)
	h.draw_arc(HUB, 325, -.15, 2.59, 128, COPPER, 7., true)
	_disc(h, HUB, 319, DEEP)
	_glaze(h, HUB, 319.)
	for radius in [319., 315., 301., 298., 220., 216.]:
		_rim(h, HUB, radius, BRASS)
	for i in 144:
		var ray := Vector2.from_angle(i * TAU / 144.)
		var strong := i % 3 == 0
		h.draw_line(
			HUB + ray * 313.,
			HUB + ray * (303. if strong else 308.),
			LIGHT if strong else BRASS,
			1.6,
			true
		)
	for i in 8:
		var ray := Vector2.from_angle((i + .5) * PI / 4.)
		for offset in [-1., 1.]:
			h.draw_line(
				HUB + ray * 232., HUB + ray * 287. + ray.orthogonal() * 7. * offset, BRASS, 1., true
			)
		h.tabletop._bolt(h, HUB + ray * 284.)
	_rose(h)
	var marks := Pilot.route(selected)
	var count := Pilot.step(story, selected)
	var start := _origin(story)
	var playing := _playing(story)
	if playing:
		h.hits["pilot_needle"] = Rect2(HUB - Vector2(139, 139), Vector2(278, 278))
	for i in 8:
		var ray := Vector2.from_angle(i * PI / 4.)
		var pos := HUB + ray * 257.
		var r := Rect2(pos - Vector2(45, 45), Vector2(90, 90))
		if playing:
			h.hits[DIAL[i]] = r
		var hover: bool = playing and (h.hover == DIAL[i] or _pointing == i)
		var color := RED if i == start else TEAL
		_bezel(h, pos, 42., color.lightened(.24) if hover else color)
		h._center(r, Pilot.WINDS[i], 25 if i % 2 == 0 else 23, IVORY, true)
		if hover:
			_rim(h, pos, 46., IVORY, 2.)
	if playing and (_misses > 0 or _aided(story)):
		_trace(h, start, Pilot.LETTERS[selected][2][count])
	_arrow(h)
	for i in count:
		_lantern(h, HUB + Vector2.from_angle(marks[i] * PI / 4.) * 174., i)


func _aided(story) -> bool:
	var count := Pilot.step(story, selected)
	return (
		(count == 0 and selected in story.reports)
		or (count == 1 and Pilot.witness(story, selected) != "")
	)


static func _rose(h) -> void:
	_disc(h, HUB, 211, Color("d7b07a"))
	_disc(h, HUB, 205, Color("efd9a6"))
	_rim(h, HUB, 201, COPPER, 1.5)
	for i in 80:
		var ray := Vector2.from_angle(i * PI / 40.)
		h.draw_line(HUB + ray * 198., HUB + ray * (185. if i % 5 == 0 else 191.), COPPER, 1.2, true)
	for radius in [184., 178., 141., 137., 101., 98.]:
		_rim(h, HUB, radius, Color("98512482"))
	for i in 16:
		var ray := Vector2.from_angle(i * PI / 8.)
		var side := ray.orthogonal()
		var main := i % 2 == 0
		var tip := HUB + ray * (161. if main else 112.)
		var span := 22. if main else 10.
		var base := HUB + ray * 49.
		var ink := TEAL if i % 4 == 0 else Color("995c33")
		h.draw_colored_polygon([HUB, tip, base + side * span], ink)
		h.draw_colored_polygon([HUB, tip, base - side * span], IVORY)
		h.draw_polyline([HUB, base - side * span, tip, base + side * span, HUB], INK, 1.2, true)
		if not main:
			h._diamond(HUB + ray * 151., 5, COPPER)
			h._diamond(HUB + ray * 163., 2, COPPER)
	_disc(h, HUB, 58., TEAL)
	_rim(h, HUB, 58., BRASS, 3.)
	_rim(h, HUB, 51., BRASS)


func _arrow(h) -> void:
	var ray := Vector2.from_angle(_needle)
	var side := ray.orthogonal()
	for end in [1, -1]:
		var shaft: Vector2 = ray * end
		var tip := HUB + shaft * (210. if end > 0 else 124.)
		var wing := HUB + shaft * 51.
		var a := wing + side * 19.
		var b := wing - side * 19.
		var shadow := Vector2(3, 7)
		h.draw_colored_polygon([a + shadow, b + shadow, tip + shadow], Color("36190765"))
		var ink := Color("c23e1c") if end > 0 else DEEP
		h.draw_colored_polygon([HUB, a, tip], ink)
		h.draw_colored_polygon([HUB, b, tip], ink.lightened(.25))
		h.draw_polyline([HUB, a, tip, b, HUB], BROWN, 1.8, true)
		h.draw_line(HUB, tip, LIGHT, 1.3, true)
	_bezel(h, HUB, 43., BRASS)
	_disc(h, HUB, 31., BROWN)
	_disc(h, HUB, 28., BRASS)
	_glaze(h, HUB, 28.)
	_rim(h, HUB, 24., LIGHT, 2.)
	h.draw_line(HUB - side * 17., HUB + side * 17., BROWN, 4., true)


static func _lantern(h, pos: Vector2, index: int) -> void:
	for i in 4:
		_disc(h, pos, 30. + 5. * i, Color("ffba321f"))
	_bezel(h, pos, 28., Color("ffce55"))
	h._center(Rect2(pos - Vector2(21, 21), Vector2(42, 42)), ["壹", "贰", "叁"][index], 20, INK, true)


func _trace(h, start: int, turn: int) -> void:
	var base := start * PI / 4.
	var sign := signi(turn)
	var sweep := turn * PI / 4.
	for i in absi(turn):
		var a := base + i * sign * PI / 4.
		var b := a + sign * PI / 4.
		var r := 183.
		h.draw_arc(HUB, r, a, b, 28, RED, 3., true)
		var pos := HUB + Vector2.from_angle((a + b) * .5) * r
		_disc(h, pos, 14., RED)
		h._center(Rect2(pos - Vector2(16, 16), Vector2(32, 32)), str(i + 1), 17, IVORY, true)
	if _misses >= 2:
		_rim(h, HUB + Vector2.from_angle(base + sweep) * 257., 46., LIGHT, 4.)


func _letter(h, story) -> void:
	var piece: Array = Pilot.LETTERS[selected]
	var paper := Rect2(830, 141, 636, 724)
	h._slip(paper)
	h.draw_texture_rect(h.tabletop.WOOD, paper.grow(-11), false, Color("fbd59011"))
	h.tabletop._wash(h, paper.grow(-12), Color("fff7db93"), Color("be70352a"))
	h._line(875, 249, 546, BRASS)
	h._line(875, 253, 546, BRASS)
	h._type(881, 220, Pilot.title(selected) + "  ·  引水笺", 34, INK, 392, 0, true)
	h._button("back", Rect2(1289, 177, 131, 48), "收笺   Esc", true, "quiet", 18)
	h._face(1, Rect2(875, 277, 109, 109))
	h._type(1007, 301, "阿澜    /    " + Pilot.SIGNS[selected], 19, RED, 408, 0, true)
	var claimed: bool = selected in story.rolls
	var reply: bool = claimed or Pilot.step(story, selected) == 3
	h._wrap(1007, 341, piece[3] if reply else piece[0], 21, INK, 411)
	h._line(875, 407, 546, Color("85562e99"))
	if claimed:
		_received(h, story)
	else:
		_request(h, story, piece)
	var pending := _letters(story)
	if pending.size() > (0 if claimed else 1):
		_nav(h, pending)
	else:
		h._line(877, 762, 542, Color("85562e8a"))
		var endnote := "图卷留在船上，随时可缝。" if claimed else "返港后仍能答笺。校灯不耗行动。"
		h._type(887, 810, endnote, 18, INK, 495, 1)
		Wax.draw(h, Vector2(1380, 797), 0)


func _nav(h, pending: Array) -> void:
	if selected not in pending:
		h._button("letter_next", Rect2(884, 772, 531, 51), "读下一封引水笺", true, "chosen")
	else:
		h._button("letter_prev", Rect2(880, 772, 151, 50), "上一封", true, "paper")
		h._type(
			1045, 804, "待复  %d / %d" % [pending.find(selected) + 1, pending.size()], 19, INK, 206, 1
		)
		h._button("letter_next", Rect2(1265, 772, 151, 50), "下一封", true, "paper")


func _received(h, story) -> void:
	h.draw_texture_rect(Cut.FILES[3], Rect2(878, 430, 155, 155), false, RED)
	h._type(1052, 477, "已收「%s」图卷" % Pilot.title(selected), 28, TEAL, 362, 0, true)
	h._wrap(1051, 524, "新图卷放在桌上了。对齐旧纸边，亲手缝起来。", 21, INK, 359)
	h._line(880, 605, 535)
	h._button(
		"letter_sew",
		Rect2(888, 646, 520, 75),
		"摊开图卷  ·  去接图",
		selected not in story.bound,
		"action",
		24
	)


func _request(h, story, piece: Array) -> void:
	var count := Pilot.step(story, selected)
	var proof := Pilot.proof(story, selected)
	var lamps: Array = piece[1]
	for i in 3:
		var active := count == i
		var tint := RED if active else (TEAL if i < count else Color("856348"))
		var x := 900. + 179. * i
		var p := Vector2(x, 454)
		_disc(h, p, 18., tint)
		h._center(Rect2(p - Vector2(20, 20), Vector2(40, 40)), ["壹", "贰", "叁"][i], 18, IVORY, true)
		h._type(x + 31, 462, lamps[i] + "灯", 21, tint, 106, 0, true)
		if active:
			h._line(x + 29, 473, 69, RED)
		if i < count:
			h.draw_polyline(
				[p + Vector2(108, -3), p + Vector2(114, 4), p + Vector2(128, -11)], TEAL, 3., true
			)
	if count < 3:
		_instructions(h, story, piece[2][count])
	else:
		h._type(888, 536, "三盏灯都亮了。", 28, TEAL, 521, 1, true)
		h._type(888, 579, "收好这份灯位笺，向阿澜换一卷图。", 21, INK, 521, 1)
	h._line(881, 609, 532, Color("85562e99"))
	if proof != "":
		h._button(
			"letter_trade", Rect2(889, 642, 517, 75), "递上%s  ·  换图卷" % proof, true, "action", 23
		)
	else:
		_alternative(h, story)


func _instructions(h, story, turn: int) -> void:
	var direction := "顺时针" if turn > 0 else "逆时针"
	var digits := ["", "一", "两", "三", "四"]
	var origin: String = Pilot.WINDS[_origin(story)]
	var clue := "从「%s」%s转%s格" % [origin, direction, digits[absi(turn)]]
	if absi(turn) == 4:
		clue = "点亮「%s」正对面的灯" % origin
	elif Pilot.step(story, selected) > 0 and absi(turn) == 2:
		clue = "船头朝%s，灯在%s舷正横" % [origin, "右" if turn > 0 else "左"]
	h._type(888, 537, clue, 30, RED, 521, 1, true)
	var help := "拖动铜针，或点盘边的方位。每个方位算一格。"
	if clue.ends_with("正横"):
		help = "正横就是从船头往那一侧转两格。"
	if _aided(story):
		help = ("测绘稿" if Pilot.step(story, selected) == 0 else "岸上口信") + "标出了红线，沿线点灯。"
	if _misses > 0:
		help = "顺着红线再试，起点不算。" if _misses == 1 else "点金圈里的方位，接上这盏灯。"
	h._type(879, 580, help, 20, INK, 539, 1)


func _alternative(h, story) -> void:
	var witness := Pilot.witness(story, selected)
	var report: bool = selected in story.reports
	h._type(887, 652, "校好三盏灯，或带来这片海的两样凭据换图。", 21, TEAL, 519, 1, true)
	h._type(887, 703, "已有测绘稿" if report else "打出「测绘」牌", 20, TEAL if report else INK, 220, 1)
	h._diamond(Vector2(1138, 695), 4, RED)
	h._type(
		1168, 703, witness + "的口信" if witness else "登岸帮一次忙", 20, TEAL if witness else INK, 233, 1
	)
