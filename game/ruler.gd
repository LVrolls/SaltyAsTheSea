extends Node
## Both needles are in chart miles. The navigator never supplies a position.
const Chart = preload("res://game/chart.gd")
const Face = preload("res://ui/rule_case.gd")
const Rule = preload("res://game/parallel_rule.gd")
const INDIGO := Color("383072")
const BLUE := Color("13565c")
const PAPER := Color("ffefc3")
const RANGE := [Vector2(2, -1.5), Vector2(2, 1.5)]
const SIGHT := Vector2(3, 0)
const NAMES := ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
var a := Vector2.INF
var b := Vector2.INF
var sight_line := {}
var slips := preload("res://ui/pilot_slips.gd").new()
var practice := false
var lesson := 0
var passed := false
var reply := ""
var span := 0.
var _g
var _sheet
var _instrument := Rule.new()
var _bottle: Node3D
var _radii: Array[Vector2] = []
# The captain's two trial circles live on tracing paper, never in chart.strokes.
var dividers: Array[Vector2] = []
var _tracing := Node2D.new()
var _focus := false
var _held := false
var _second := false
var _start := Vector2.ZERO
var _prior := Vector2.INF
var _before_drag := {}
var _locked := false
var _inked := false
var _circled := false
var _own_ink := 0
var _pick_crossing := false


func setup(table) -> void:
	_g = table
	_g.desk.add_child(_instrument)
	_instrument.hide()
	_g.desk.viewport.add_child(_tracing)
	_tracing.scale = _g.chart.scale
	_tracing.z_index = 9
	_tracing.draw.connect(_draw_needles)


func open(as_lesson := false, ticket := {}) -> void:
	if (
		_g.modal != ("help" if as_lesson else "")
		or _g._drag != -1
		or _g._right_down
		or not _g.chart.draft.is_empty()
	):
		return
	_focus = _g.desk.focused
	_g.modal = "measure"
	practice = as_lesson or _g.story.inland()
	_g.set_view(true)
	_sheet = _g.chart
	if practice:
		# A separate, disposable leaf. Even a half-finished lesson is untouched.
		_g.chart.hide()
		_sheet = Chart.new()
		_sheet.scale = _g.chart.scale
		_sheet.planning = false
		_sheet.marker = Vector2.INF
		_g.desk.viewport.add_child(_sheet)
		_exercise(0)
	else:
		slips.prepare(_sheet, _g.v.phase == "port", ticket)
		_own_ink = 0
		passed = false
		reset()


func close() -> void:
	if _bottle:
		_bottle.hide()
	_held = false
	_instrument.hide()
	if practice:
		_sheet.hide()
		_sheet.queue_free()
		_g.chart.show()
	dividers.clear()
	slips.ticket = {}
	sight_line = {}
	_sheet = null
	_g.modal = ""
	# Return the paper and its picking plane together. The very next
	# pointer event may place the ship at a bearing taken before opening.
	_g.set_view(_focus, false)
	_tracing.queue_redraw()


func _exercise(number: int) -> void:
	lesson = number
	_radii.clear()
	if _bottle:
		_bottle.hide()
	passed = false
	_own_ink = 0
	_sheet.strokes.clear()
	_sheet.marks.clear()
	_sheet.pins.clear()
	_sheet.marker = Vector2.INF
	if lesson == 1:
		_sheet.marks.append({"pos": SIGHT, "name": "白礁"})
	elif lesson == 2:
		for i in 2:
			_sheet.marks.append({"pos": RANGE[i], "name": ["北浮标", "南浮标"][i]})
	_sheet.queue_redraw()
	_g.desk.arrange(_sheet)
	reset()


func reset() -> void:
	sight_line = {}
	span = 0.
	_pick_crossing = false
	a = Vector2.INF
	b = Vector2.INF
	reply = ""
	_locked = false
	_held = false
	_inked = false
	_circled = false
	_show()


func valid_pair() -> bool:
	return a.is_finite() and b.is_finite() and a.distance_to(b) >= .009


func locked() -> bool:
	return valid_pair() and _locked and not _held


func miles() -> float:
	return a.distance_to(b) if valid_pair() else 0.


func bearing() -> int:
	return posmod(roundi(rad_to_deg((b - a).angle())) + 90, 360) if valid_pair() else 0


func heading(reverse := false) -> String:
	var deg := posmod(bearing() + (180 if reverse else 0), 360)
	return "%s  %03d°" % [NAMES[posmod(roundi(deg / 45.), 8)], deg]


func _show() -> void:
	# Lift the miniature while transferring a lookout bearing. A short
	# half-mile span otherwise fits entirely beneath the hull and sails.
	if not practice:
		_g.desk.boat.visible = sight_line.is_empty() and _sheet.contains(_sheet.marker)
	if valid_pair():
		_instrument.lay(
			_g.desk._on_table(_sheet.pixel(a)), _g.desk._on_table(_sheet.pixel(b)), miles()
		)
	else:
		_instrument.hide()
	_tracing.queue_redraw()
	_g.desk.redraw()
	_g.hud.queue_redraw()


func _needle(where: Vector2, label: String, tint: Color) -> void:
	var p: Vector2 = _sheet.pixel(where)
	_tracing.draw_circle(p, 6.2, PAPER, true, -1, true)
	_tracing.draw_circle(p, 5.6, tint, false, 2., true)
	_tracing.draw_circle(p, 2., tint)
	var shift := Vector2(0, 22 if p.y < 94 else -22)
	if valid_pair():
		var along: Vector2 = (b - a).normalized()
		shift = along.orthogonal() * 22 + along * (10 if label == "B" else -10)
	if sight_line and label == "A" and not sight_line.reverse:
		_tracing.draw_arc(p, 11., 0, TAU, 40, PAPER, 4., true)
		_tracing.draw_arc(p, 11., 0, TAU, 40, tint, 1.8, true)
		shift *= 1.3
	elif not sight_line and _sheet.marker.is_finite() and where.distance_to(_sheet.marker) < .15:
		# Leave the seal visible even when the pin lies under the hull.
		_tracing.draw_arc(p, 37, 0, TAU, 64, PAPER, 5., true)
		_tracing.draw_arc(p, 37, 0, TAU, 64, tint, 2.6, true)
		shift = Vector2(
			-37 if p.x > Chart.AREA.get_center().x else 37,
			25 if p.y < Chart.AREA.get_center().y else -25
		)
		if valid_pair():
			var away: Vector2 = ((a - b) if label == "A" else (b - a)).normalized()
			shift = (away + away.orthogonal() * .55).normalized() * 46.
	# If a badge would cover a handwritten name, move it beyond the rail.
	for note in _sheet.marks:
		if _sheet.contains(note.pos) and _sheet.caption_rect(note).grow(12).has_point(p + shift):
			var side := -1. if (not valid_pair() or b.x >= a.x) == (label == "A") else 1.
			shift = Vector2(side * 17, -44 if p.y > Chart.AREA.position.y + 56 else 44)
			_tracing.draw_line(p, p + shift, Color(tint, .72), 1.45, true)
			break
	var center: Vector2 = (p + shift).clamp(
		Chart.AREA.position + Vector2.ONE * 6, Chart.AREA.end - Vector2.ONE * 6
	)
	_tracing.draw_circle(center, 12., tint, true, -1, true)
	_tracing.draw_circle(center, 12., PAPER, false, 1.2, true)
	_tracing.draw_string(
		Chart.SERIF, center + Vector2(-10, 5.6), label, HORIZONTAL_ALIGNMENT_CENTER, 20, 16, PAPER
	)


func _draw_needles() -> void:
	if _sheet == null or passed:
		return
	for i in dividers.size():
		_draw_divider(dividers[i], slips.ticket.lengths[0], slips.TINT[i])
	if valid_pair():
		var p: Vector2 = _sheet.pixel(a)
		var q: Vector2 = _sheet.pixel(b)
		_tracing.draw_dashed_line(p, q, Color("763410d0"), 1.6, 6., true, true)
	if a.is_finite():
		_needle(a, "A", BLUE)
	if valid_pair():
		_needle(b, "B", INDIGO)


func _draw_divider(center: Vector2, miles_out: float, tint: Color) -> void:
	var p: Vector2 = _sheet.pixel(center)
	var radius: float = miles_out * _sheet.pixels_per_mile()
	var ring := PackedVector2Array()
	var ticks := PackedVector2Array()
	var last := p + Vector2.RIGHT * radius
	for i in range(1, 193):
		var ray := Vector2.from_angle(TAU * i / 192.)
		var tip := p + ray * radius
		ring.append_array(_sheet._clip(last, tip))
		if i % 8 == 0:
			var d := ray * (6. if i % 48 == 0 else 3.)
			ticks.append_array(_sheet._clip(tip - d, tip + d))
		last = tip
	if not ring.is_empty():
		_tracing.draw_multiline(ring, Color(PAPER, .68), 4.3, true)
		_tracing.draw_multiline(ring, tint, 2.2, true)
	if not ticks.is_empty():
		_tracing.draw_multiline(ticks, tint, 1.6, true)
	if Chart.AREA.grow(-10).has_point(p):
		_tracing.draw_circle(p, 9, tint, false, 2., true)
		_tracing.draw_circle(p, 2, tint)


func rings_apart() -> bool:
	return (
		dividers.size() == 2 and dividers[0].distance_to(dividers[1]) > 2. * slips.ticket.lengths[0]
	)


func try_circle() -> void:
	var center := b if locked() else a
	if not center.is_finite() or dividers.size() >= 2 or center in dividers:
		return
	dividers.append(center)
	if dividers.size() == 2:
		# Fit the captain's own construction without solving for either crossing.
		var box := Rect2(dividers[0], Vector2.ZERO).expand(center).grow(slips.ticket.lengths[0])
		var scale := (Chart.AREA.size - Vector2(60, 58)) / (box.size * Chart.MILE)
		_sheet.focus_on(box.get_center(), minf(scale.x, scale.y))
		_g.desk.arrange(_sheet)
		slips.prepare(_sheet, false, slips.ticket)
	_start_at(center)
	reply = "再选另一处圆心。试圆随量尺一同收起。"
	if dividers.size() == 2:
		reply = "在纸上点出你选的交点 B，再给它写题注。"
		if rings_apart():
			reply = "两圆没有交点。擦去试圆，再核对两处圆心。"


func _at(screen: Vector2) -> Vector2:
	if _g.hud.hit(screen) != "":
		return Vector2.INF
	var p: Vector2 = _sheet.point(_g.desk.paper_at(screen))
	if not _sheet.contains(p):
		return Vector2.INF
	# Only snap to visible markings. Unprinted sites are never candidates.
	# Match the apparent size of each symbol. Limit attraction on a full
	# sheet so the ruler can still separate two neighbouring pencil marks.
	var unit: float = _sheet.pixels_per_mile()
	var pawn := .12 if _sheet.zoomed else clampf(7.2 / unit, .045, .24)
	var note := .05 if _sheet.zoomed else clampf(9.6 / unit, .05, .32)
	if _sheet.contains(_sheet.last_target) and _sheet.last_target.distance_to(p) <= pawn:
		return _sheet.last_target
	if _sheet.contains(_sheet.marker) and _sheet.marker.distance_to(p) <= pawn:
		return _sheet.marker
	var snapped: Vector2 = _sheet.snap_waypoint(p, false)
	if _sheet.contains(snapped) and p.distance_to(snapped) <= note:
		return snapped
	return p


func _start_at(point: Vector2, lead := {}) -> void:
	reset()
	sight_line = lead
	a = point
	_show()


# Preset lengths constrain only the player's chosen ray, never a sighting.
func _end_at(point: Vector2) -> void:
	if span > 0. and point.is_finite():
		point = a + a.direction_to(point) * span if not point.is_equal_approx(a) else Vector2.INF
		if not _sheet.contains(point):
			point = Vector2.INF
	if b != point:
		b = point
		_inked = false
		_circled = false
		_show()


# A short distance on a slip already has its own half-mile notch.
func notch(index: int) -> float:
	if slips.ticket and index > 6 - slips.ticket.lengths.size():
		var length: float = slips.ticket.lengths[index - 7]
		if length > 3.:
			return length
	return index * .5


func _graduation(index: int) -> void:
	if passed or not a.is_finite() or index not in range(1, 7):
		return
	var length := notch(index)
	span = 0. if is_equal_approx(span, length) else length
	_pick_crossing = false
	reply = ""
	if locked() and span > 0.:
		var dest := a + a.direction_to(b) * span
		if not _sheet.contains(dest):
			_locked = false
			b = Vector2.INF
			reply = "该方向超出纸面，换个方向或缩短尺长。"
		else:
			_end_at(dest)
	_g.sound.play("click")
	_show()


func _aim(index: int) -> void:
	if passed or not a.is_finite() or index not in range(8):
		return
	var length := span if span > 0. else miles()
	if length <= 0.:
		reply = "先点上方的海里数，再用罗盘定向。"
	else:
		var dest := a + Vector2.from_angle(PI * index / 4. - PI / 2.) * length
		if slips.ticket and not _sheet.contains(dest) and Chart.Atlas.inside(dest):
			# Reframe the two points the player chose. No bearing is supplied here.
			var distance := (dest - a).abs()
			var scale := minf(13. / maxf(distance.x, .01), 7. / maxf(distance.y, .01))
			_sheet.focus_on(a.lerp(dest, .5), minf(_sheet.magnification, scale))
			_g.desk.arrange(_sheet)
			slips.prepare(_sheet, false, slips.ticket)
		if _sheet.contains(dest):
			_end_at(dest)
			_locked = true
			_pick_crossing = false
			reply = ""
			_g.sound.play("measure")
		else:
			reply = "该方向超出纸面，换个方向或缩短尺长。"
	_show()


func _press(point: Vector2, screen: Vector2) -> void:
	_before_drag.clear()
	if locked():
		# Hit-test before snapping. At short lengths, let the nearer needle win.
		var tip: Vector2 = _g.desk.screen_for(_sheet.pixel(b))
		var origin: Vector2 = _g.desk.screen_for(_sheet.pixel(a))
		var d := screen.distance_to(tip)
		_before_drag = {
			"a": a,
			"b": b,
			"span": span,
			"reply": reply,
			"inked": _inked,
			"circled": _circled,
			"crossing": _pick_crossing,
			"tip": d <= 12. and d < screen.distance_to(origin)
		}
		if _before_drag.tip or _pick_crossing:
			if not _before_drag.tip:
				_pick_crossing = false
				span = 0.
			_locked = false
			reply = ""
	_second = a.is_finite() and not _locked
	if not _second:
		_start_at(point)
	_prior = b
	_held = true
	_start = screen
	_g.hud.queue_redraw()
	_g.sound.play("click")


func _drop(point: Vector2, screen: Vector2) -> void:
	if not point.is_finite():
		if not _before_drag.is_empty():
			cancel_drag()
			return
		_held = false
		if _second:
			_end_at(_prior)
		else:
			reset()
		return
	if _second or screen.distance_to(_start) > 4.:
		_end_at(point)
		if _second and not _before_drag.is_empty():
			if (
				not valid_pair()
				or b.distance_to(_prior) < .0001
				or (_before_drag.tip and screen.distance_to(_start) < 2.)
			):
				cancel_drag()
				return
			# Pivoting a fixed ruler changes the line but keeps the same circle.
			_circled = _before_drag.circled and absf(miles() - a.distance_to(_prior)) < .0001
		_locked = valid_pair()
		if _locked:
			reply = ""
			_g.sound.play("measure")
		elif span > 0.:
			reply = "针尖超出纸面，换个方向或缩短尺长。"
	else:
		_end_at(Vector2.INF)
	_held = false
	_before_drag.clear()
	_show()


func cancel_drag() -> void:
	if not _held:
		return
	if _before_drag.is_empty():
		reset()
		return
	a = _before_drag.a
	b = _before_drag.b
	span = _before_drag.span
	reply = _before_drag.reply
	_inked = _before_drag.inked
	_circled = _before_drag.circled
	_pick_crossing = _before_drag.crossing
	_locked = true
	_held = false
	_before_drag.clear()
	_show()


func input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_R, KEY_ESCAPE]:
			close()
		elif event.keycode == KEY_Z and event.ctrl_pressed and not _held:
			action("rule_undo")
		return
	if event is InputEventMouseMotion:
		_g.hud.point(event.position)
		if a.is_finite() and not _locked and not passed:
			var p := _at(event.position)
			if p.is_finite():
				_end_at(p)
			elif not _held:
				_end_at(Vector2.INF)
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if a.is_finite() and not passed:
			reset()
		else:
			close()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p := _at(event.position)
	if not event.pressed:
		if _held:
			_drop(p, event.position)
	elif not _held:
		var key: String = _g.hud.hit(event.position)
		if key != "":
			action(key)
		elif p.is_finite() and not passed:
			_press(p, event.position)


func _circles_ready() -> bool:
	return _radii.has(RANGE[0]) and _radii.has(RANGE[1])


func _trace(circle: bool) -> void:
	if not locked() or (_circled if circle else _inked):
		return
	var path := PackedVector2Array([a, b])
	if circle:
		# Store one closed path in miles. The normal page clipper handles seams.
		path.clear()
		var steps := clampi(ceili(miles() * TAU * 8.), 64, 512)
		for i in steps:
			path.append(a + Vector2.from_angle(TAU * i / steps) * miles())
		path.append(path[0])
		_circled = true
	else:
		_inked = true
	_sheet.strokes.append(path)
	_own_ink += 1
	if not practice:
		_g._undo.append({"kind": "ink"})
		_g._checkpoint()
	reply = "圆心在 A，半径 %.2f 海里。" % miles() if circle else "两点之间已落墨。"
	if not practice and not circle:
		if not _sheet.route.is_empty():
			reply = "青线已落墨，原航线保留。收尺后点图改线。"
		elif _g.story.pending:
			reply = "青线已落墨。收尺后点图摆船。"
		else:
			reply = "青线已落墨。收尺后点图定向。"
	if practice and lesson == 2:
		var buoy := Vector2.INF
		if circle and absf(miles() - 2.5) <= .18:
			for point: Vector2 in RANGE:
				if point.distance_to(a) <= .13:
					buoy = point
		_radii.append(buoy)
		if _circles_ready():
			_pick_crossing = true
			reply = "直接点两圆东侧的交点作为 B，再核对。"
		elif circle and buoy.is_finite():
			reply = "一个圆画好了。换另一座浮标，画同样大小的圆。"
		elif circle:
			reply = "以浮标为 A，定距 2.5 海里，再画圆。可以撤回重试。"
	_g.sound.play("draw")
	_sheet.queue_redraw()
	_show()


func _check_answer() -> void:
	if passed or not locked():
		return
	match lesson:
		0:
			passed = absf(b.y) < .26 and absf(b.x - 2.) < .26
			reply = "从白帆港向东量两海里，留意左下方读数。"
		1:
			passed = absf(b.x - SIGHT.x) < .24 and absf(b.y + 1.) < .24
			reply = "白礁在船南边。从白礁往北量一海里。"
		2:
			passed = (
				b.x > RANGE[0].x
				and absf(b.distance_to(RANGE[0]) - 2.5) < .21
				and absf(b.distance_to(RANGE[1]) - 2.5) < .21
			)
			reply = "两圆有两个交点。船在浮标东边，选右边那个。"
	if passed:
		if lesson == 0:
			if not _bottle:
				_bottle = preload("res://game/bottle.gd").new()
				_g.desk.add_child(_bottle)
			_bottle.position = _g.desk._on_table(_sheet.pixel(b))
			_bottle.show()
		else:
			_sheet.marker = b
			_g.desk.arrange(_sheet)
			# An alternate valid solution still earns the demonstration.
			if lesson == 2 and not _circles_ready():
				for center: Vector2 in RANGE:
					var example := PackedVector2Array()
					for j in 129:
						example.append(center + Vector2.from_angle(TAU * j / 128.) * 2.5)
					_sheet.strokes.append(example)
				_sheet.queue_redraw()
		_instrument.hide()
		reply = ["捞到了！东西方向沿海图的横线量。", "从陆标反推船位，记得把方向倒过来。", "两条线索吻合。你已学会用两个距离定船位。"][lesson]
		_g.sound.play("dock")
	else:
		_g.sound.play("click")
	_tracing.queue_redraw()
	_g.desk.redraw()
	_g.hud.queue_redraw()


func action(id: String) -> void:
	if id.begins_with("pilot_"):
		slips.turn(self, id)
		return
	if id.begins_with("length"):
		_graduation(int(id[-1]))
		return
	if id.begins_with("bearing"):
		_aim(int(id[-1]))
		return
	match id:
		"back", "measure":
			close()
		"rule_reset":
			reset()
		"rule_base":
			var start: Vector2 = (
				[Vector2.ZERO, SIGHT, RANGE[0]][lesson] if practice else _sheet.marker
			)
			if _sheet.contains(start) and not passed:
				_start_at(start)
		"rule_relay":
			if locked() and slips.ticket:
				_start_at(b)
				reply = "从这里接着量。"
		"rule_target":
			var x: Vector2 = RANGE[1] if practice else _sheet.last_target
			if _sheet.contains(x) and not passed:
				_start_at(x)
		"rule_ink", "rule_circle":
			_trace(id == "rule_circle")
		"rule_undo":
			if _own_ink > 0 and not passed:
				if practice:
					_sheet.strokes.pop_back()
					if lesson == 2:
						_radii.pop_back()
				else:
					_g._undo_last()
					_g._checkpoint()
				_own_ink -= 1
				_sheet.queue_redraw()
				reset()
		"rule_trial":
			_check_answer()
		"rule_next":
			if passed:
				_exercise((lesson + 1) % 3)
		"rule_place":
			if locked() and not practice and _g.v.phase == "sailing":
				var guess := b
				close()
				_g._move_piece(guess)
				_g._refresh()
		"rule_stamp":
			if locked() and not practice:
				var target := b
				close()
				_g.printshop.open(target)
		"rule_label":
			if locked() and not practice:
				var point := b
				var suggested: String = slips.ticket.get("to", "")
				close()
				_g._mark_at = point
				_g.modal = "mark"
				var box: LineEdit = _g.hud.focus_text
				box.text = (
					""
					if _g.nav.sightings.is_empty() or _g.v.phase != "sailing"
					else _g.nav.sightings[0].name
				)
				if suggested:
					box.text = suggested
				box.show()
				box.grab_focus()
				box.select_all()
				_g.hud.queue_redraw()


func draw_case(h) -> void:
	Face.draw(h, self)
