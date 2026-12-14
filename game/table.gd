extends Node3D
## Gameplay coordinator: only estimated positions and observations reach the sheet.
const Voyage = preload("res://game/voyage.gd")
const Navigation = preload("res://game/navigation.gd")
const Desk = preload("res://game/desk.gd")
const Chart = preload("res://game/chart.gd")
const Hand = preload("res://game/hand.gd")
const Hud = preload("res://ui/hud.gd")
const Sound = preload("res://game/sound.gd")
const Save = preload("res://game/save.gd")
const WELCOME := "点选灯塔港，或自己画一条航线。"
var v := Voyage.new()
var nav := Navigation.new()
var chart := Chart.new()
var desk := Desk.new()
var hud := Hud.new()
var hand := Hand.new()
var hidden_ui := false
var _right_down := false
var _press := Vector2.ZERO
var sound := Sound.new()
var save := Save.new()
var crew := 0
var sponsor := false
var audio_on := true
var tool := 0
var modal := ""
var message := WELCOME
var save_warning := ""
var _protect_save := false
var _mark_at := Vector2.ZERO
var _undo: Array[Dictionary] = []


func _ready() -> void:
	var prefs := save.read(v, nav, chart)
	if prefs.has("error"):
		save_warning = prefs.error + " 已保护原文件，本次不覆盖存档。"
		_protect_save = true
	else:
		crew = prefs.get("crew", 0)
		sponsor = prefs.get("sponsor", false)
		audio_on = prefs.get("sound", true)
		message = str(prefs.get("message", WELCOME))
	sound.set_enabled(audio_on)
	add_child(sound)
	if DisplayServer.get_name() != "headless" and get_window().mode == Window.MODE_WINDOWED:
		var usable := DisplayServer.screen_get_usable_rect()
		if usable.size.x > 0 and usable.size.y > 0:
			var scale_factor := minf(
				1.0, minf((usable.size.x - 48) / 1280.0, (usable.size.y - 64) / 800.0)
			)
			if scale_factor < 1.0 and scale_factor >= .45:
				get_window().size = Vector2i(Vector2(1280, 800) * scale_factor)
				get_window().position = usable.get_center() - get_window().size / 2
	add_child(desk)
	desk.build(chart)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.build(self)
	var art := Hud.new()
	art.as_hand = true
	art.g = self
	art.v = v
	desk.camera.add_child(hand)
	hand.setup(desk.camera, art)
	if v.phase != "port":
		chart.marker = nav.estimated
		chart.route = nav.route
	desk.place(chart.pixel(chart.marker), false)
	_refresh(false)


func _refresh(persist := true) -> void:
	chart.show_tip = (
		v.phase == "port" and v.runs == 0 and chart.marks.is_empty() and chart.strokes.is_empty()
	)
	chart.queue_redraw()
	desk.redraw()
	hud.queue_redraw()
	hand.update_cards(
		(
			v.phase == "sailing"
			and not desk.focused
			and not hidden_ui
			and not desk.inspecting
			and modal == ""
		)
	)
	if persist and not _protect_save:
		var ok := save.write(
			v, nav, chart, {"crew": crew, "sound": audio_on, "sponsor": sponsor, "message": message}
		)
		save_warning = "" if ok else "无法写入本地存档，当前进度尚未保存。"


func remaining() -> float:
	var total := 0.0
	var previous := chart.marker
	for p in chart.route:
		total += previous.distance_to(p)
		previous = p
	return total


func ends_at_light() -> bool:
	return not chart.route.is_empty() and chart.route.back().is_equal_approx(Chart.LIGHT)


func bonus() -> int:
	return 2 if sponsor and ends_at_light() else 0


func set_view(value: bool) -> void:
	if not chart.draft.is_empty():
		_finish_stroke()
	_right_down = false
	hidden_ui = false
	desk.set_focus(value)
	hud.clear_hover()
	sound.play("draw")
	_refresh(false)


func _instrument(prop: String) -> void:
	match prop:
		"lamp":
			desk.toggle_lamp()
			sound.play("click")
		"ink":
			act("tool2")
			set_view(true)
		"journal":
			act("help")
		"compass":
			act("tool0")
			set_view(true)


func on_sheet(p: Vector2) -> bool:
	var location := desk.paper_at(p)
	return Chart.LIMIT.has_point(chart.point(location)) and location.y > 80


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if modal != "" or not chart.draft.is_empty():
				act("back")
			elif hidden_ui or desk.focused:
				set_view(false)
		elif modal != "":
			return
		elif event.keycode == KEY_TAB:
			set_view(not desk.focused)
		elif event.keycode == KEY_H and not desk.focused:
			hidden_ui = not hidden_ui
			hud.clear_hover()
			_refresh(false)
		elif event.keycode == KEY_F11:
			var window := get_window()
			window.mode = (
				Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
			)
		elif hidden_ui or desk.inspecting:
			return
		elif event.keycode == KEY_SPACE:
			match v.phase:
				"port":
					act("begin")
				"sailing":
					act("step")
				_:
					act("home")
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5 and v.phase == "sailing":
			act("card%d" % (event.keycode - KEY_1))
		elif event.is_action_pressed("ui_undo"):
			act("tool4")
	elif event is InputEventMouseMotion:
		if _right_down and not desk.focused and modal == "" and chart.draft.is_empty():
			if desk.inspecting or event.position.distance_to(_press) > 3:
				var starting := not desk.inspecting
				desk.look(event.relative)
				if starting:
					hud.clear_hover()
					_refresh(false)
			return
		if hidden_ui:
			return
		hud.point(event.position)
		if not chart.draft.is_empty() and on_sheet(event.position):
			var local: Vector2 = desk.paper_at(event.position)
			if local.distance_to(chart.draft[-1]) > 2.0:
				chart.draft.append(local)
				_refresh(false)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_right_down = true
				_press = event.position
			else:
				_release_look()
			return
		if (
			event.pressed
			and modal == ""
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			var toward: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
			if toward != desk.focused:
				set_view(toward)
			return
		if hidden_ui or _right_down:
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if not event.pressed:
			if not chart.draft.is_empty():
				_finish_stroke()
			return
		var id := hud.hit(event.position)
		if id != "":
			act(id)
		elif modal == "":
			var prop := desk.prop_at(event.position)
			if prop != "":
				_instrument(prop)
			elif on_sheet(event.position):
				_on_paper(desk.paper_at(event.position), event.shift_pressed)


func _release_look() -> void:
	if not _right_down:
		return
	_right_down = false
	if desk.inspecting:
		desk.recenter()
		_refresh(false)
	elif not hidden_ui:
		act("tool4" if modal == "" else "back")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _right_down:
		_right_down = false
		if desk.inspecting:
			desk.recenter()
			_refresh(false)


func _on_paper(local: Vector2, insert := false) -> void:
	if v.phase in ["lost", "banked"] and tool < 2:
		tool = 2
	match tool:
		0:
			_remember_route()
			var target := chart.snap_waypoint(chart.point(local))
			if insert and not chart.route.is_empty() and chart.marker.distance_to(target) > .04:
				chart.route.push_front(target)
			else:
				_append(target)
			_plan_message()
			sound.play("click")
		1, 2:
			chart.drafting_route = tool == 1
			chart.draft = PackedVector2Array([local])
			return
		3:
			modal = "mark"
			_mark_at = chart.point(local)
			hud.focus_text.clear()
			hud.focus_text.show()
			hud.focus_text.grab_focus()
		6:
			_erase(local)
	_refresh()


func _erase(local: Vector2) -> void:
	# Erase one named pin or pen stroke without touching automatic sightings.
	for i in range(chart.marks.size() - 1, -1, -1):
		var p := chart.pixel(chart.marks[i].pos)
		if local.distance_to(p) < 26:
			_undo.append({"kind": "restore_mark", "item": chart.marks.pop_at(i), "at": i})
			message = "题注已擦除。"
			return
	for i in range(chart.strokes.size() - 1, -1, -1):
		var line := chart.strokes[i]
		for j in range(1, line.size()):
			if (
				Geometry2D.get_closest_point_to_segment(local, line[j - 1], line[j]).distance_to(local)
				< 12
			):
				_undo.append({"kind": "restore_ink", "item": chart.strokes.pop_at(i), "at": i})
				message = "墨迹已擦除。"
				return


func _append(p: Vector2) -> void:
	var previous: Vector2 = chart.marker if chart.route.is_empty() else chart.route[-1]
	if p.distance_to(previous) > .04:
		chart.route.append(p)


func _finish_stroke() -> void:
	var points := chart.draft
	chart.draft = PackedVector2Array()
	if points.size() > 1:
		if chart.drafting_route:
			_remember_route()
			# Sample a free line rather than snapping to hidden hexes.
			var last: Vector2 = chart.pixel(chart.marker if chart.route.is_empty() else chart.route[-1])
			for p in points:
				if p.distance_to(last) > 22 and p.distance_to(points[-1]) > 17:
					_append(chart.point(p))
					last = p
			_append(chart.snap_waypoint(chart.point(points[-1])))
			_plan_message()
		else:
			chart.strokes.append(points)
			_undo.append({"kind": "ink"})
			message = "墨迹已留在海图上。"
		sound.play("draw")
	_refresh()


func _remember_route() -> void:
	_undo.append({"kind": "route", "points": chart.route.duplicate()})
	if _undo.size() > 64:
		_undo.pop_front()


func _undo_last() -> void:
	if not chart.draft.is_empty():
		chart.draft.clear()
		return
	if not _undo.is_empty():
		var action: Dictionary = _undo.pop_back()
		match action.kind:
			"ink":
				chart.strokes.pop_back()
			"mark":
				chart.marks.pop_back()
			"restore_mark":
				chart.marks.insert(action.at, action.item)
			"restore_ink":
				chart.strokes.insert(action.at, action.item)
			"route":
				chart.route.assign(action.points)
	elif tool == 3 and not chart.marks.is_empty():
		chart.marks.pop_back()
	elif tool == 2 and not chart.strokes.is_empty():
		chart.strokes.pop_back()
	elif not chart.route.is_empty():
		chart.route.pop_back()
	else:
		return
	message = "已撤销上一次落笔。"


func _plan_message() -> void:
	var steps := ceili(remaining() - .0001)
	if steps <= 0:
		message = "在图上点选新的航点，就能继续航行。"
		return
	var food: int = v.food if v.phase == "sailing" else v.CREWS[crew].food + bonus()
	message = "预计航行 %d 回合。" % steps
	if steps > food:
		message += "补给偏少，请留意沿途补给。"
	elif v.phase == "sailing":
		message += "船标将沿新航线移动。"
	elif ends_at_light():
		message += ("商会已为你备好物资。" if sponsor else "接受赞助可额外获得 2 补给。")
	else:
		message += "记得为回港留些补给。"


func _observe(turn_ship := true) -> void:
	if turn_ship:
		desk.face(nav.estimated - chart.marker)
	chart.marker = nav.estimated
	chart.record(nav.sightings)
	chart.wake.append(nav.estimated)
	desk.place(chart.pixel(chart.marker))


func _play(index: int) -> void:
	if not v.can_play(index):
		return
	var survey: bool = v.cards[index].key == "survey"
	v.play(index)
	if survey:
		var previous := nav.estimated
		message = nav.survey(crew == 0)
		var delta := nav.estimated - previous
		if delta.length() > .001:
			var heading: String = ["东", "东南", "南", "西南", "西", "西北", "北", "东北"][roundi(
				delta.angle() / (PI / 4)
			)]
			message = "船标向%s修正 %.2f 海里，自动修正航向。" % [heading, delta.length()]
		_observe(false)
		sound.play("measure")
	else:
		message = v.note
		sound.play("card")


func _set_tool(i: int) -> void:
	if i == 4:
		_undo_last()
	elif i == 5:
		if not chart.route.is_empty():
			_remember_route()
			chart.route.clear()
		tool = 0
		message = "航线已擦除，推算航迹和墨迹已保留。"
	elif i == 6:
		tool = 6
		message = "点选一笔墨迹或旗标即可擦去，右键撤回。"
	elif i >= 2 or v.phase in ["port", "sailing"]:
		tool = i
		message = ["单击追加航点，Shift + 单击插到最前。", "按住左键，从上个航点开始拖画航线。", "按住左键绘制，墨迹会跨航次保留。", "点击图面，为地点题名或留下线索。"][i]


func act(id: String) -> void:
	var previous := v.phase
	match id:
		"view":
			set_view(not desk.focused)
			return
		"help":
			modal = "help"
		"back", "mark_ok":
			var text := hud.focus_text.text.strip_edges()
			if id == "mark_ok" and modal == "mark" and not text.is_empty():
				chart.marks.append({"name": text, "pos": _mark_at})
				_undo.append({"kind": "mark"})
				message = "已记下「%s」。" % text
			hud.focus_text.hide()
			modal = ""
			chart.draft.clear()
		"sound":
			audio_on = not audio_on
			sound.set_enabled(audio_on)
		"light":
			_remember_route()
			_append(Chart.LIGHT)
			_plan_message()
		"sponsor":
			sponsor = not sponsor
			_plan_message()
			if sponsor and not ends_at_light():
				message = "点选「将灯塔港加入航线」即可获得赞助。"
		"upgrade":
			if v.upgrade():
				message = v.note
				sound.play("coin")
		"begin":
			if chart.route.is_empty() or not v.begin(crew, bonus() > 0):
				return
			nav.begin(chart.route, randi())
			chart.route = nav.route
			chart.wake.assign([Vector2.ZERO])
			tool = 0
			_undo.clear()
			message = v.note
			if desk.focused:
				set_view(false)
			sound.play("sail")
		"step":
			if not v.can_move() or nav.route.is_empty():
				return
			v.advance(nav.step())
			if nav.route.is_empty() and nav.port.is_empty():
				tool = 0
			_observe()
			_undo.clear()
			message = v.note
			sound.play("sail")
		"dock":
			if nav.port != "" and v.dock():
				sound.play("dock")
		"retire":
			modal = "retire"
		"confirm":
			if modal == "retire":
				v.retire()
			modal = ""
		"home":
			if not v.home():
				return
			nav.begin([], 0)
			chart.route.clear()
			chart.wake.clear()
			chart.marker = Vector2.ZERO
			desk.place(chart.pixel(Vector2.ZERO), false)
			desk.face(Vector2.RIGHT)
			_undo.clear()
			sponsor = false
			tool = 0
			message = WELCOME
		_:
			if id.begins_with("tool"):
				_set_tool(int(id[-1]))
			elif id.begins_with("crew"):
				crew = int(id[-1])
				_plan_message()
				if chart.route.is_empty():
					message = WELCOME
			elif id.begins_with("card"):
				_play(int(id[-1]))
	if not id.begins_with("card") and id not in ["step", "begin", "dock", "upgrade"]:
		sound.play("click")
	if previous != v.phase and v.phase in ["banked", "lost"]:
		_undo.clear()
		tool = 2
		if v.phase == "lost":
			sound.play("lost")
	_refresh()
