extends Node3D
## Gameplay coordinator: only estimated positions and observations reach the sheet.
signal menu_requested
signal preferences_changed

const Voyage = preload("res://game/voyage.gd")
const Navigation = preload("res://game/navigation.gd")
const Desk = preload("res://game/desk.gd")
const Chart = preload("res://game/chart.gd")
const Hand = preload("res://game/hand.gd")
const Hud = preload("res://ui/hud.gd")
const Sound = preload("res://game/sound.gd")
const Save = preload("res://game/save.gd")
const Story = preload("res://game/story.gd")
const Atlas = preload("res://game/atlas.gd")
const Flow = preload("res://game/sea_flow.gd")
const FIX_DRAG := -3
const PREVIEW_SECONDS := 10.
const WELCOME := "从白帆港画出第一段航向。每次最远 2.5 海里。"
# The table also runs on its own for isolated playtests.
var has_menu := false
var fast_passages := false
var invert_zoom := false
var story := Story.new()
var canal := Story.Canal.new()
var river_run := preload("res://game/canal_run.gd").new()
var shore := preload("res://ui/shore_case.gd").new()
var _panning := false
var _shift_pan := false
var _pan_origin := Vector2.ZERO
var speaker := 0
var alternate := false
var log_page := 0
var _drag := -1
var _drag_to := Vector2.ZERO
var _river_animation := false
var _last_drag := Vector2.ZERO
var _clipped := false
var v := Voyage.new()
var nav := Navigation.new()
var chart := Chart.new()
var desk := Desk.new()
var hud := Hud.new()
var hand := Hand.new()
var rack := preload("res://game/chart_rack.gd").new()
var manuscript := preload("res://ui/heirloom.gd").new()
var pilotage := preload("res://ui/pilotage.gd").new()
var folio := preload("res://game/folio.gd").new()
var printshop := preload("res://game/printshop.gd").new()
var salvage := preload("res://game/salvage.gd").new()
var ruler := preload("res://game/ruler.gd").new()
var yard := preload("res://ui/shipyard.gd").new()
var pieces := preload("res://ui/piece_box.gd").new()
var tray := preload("res://game/ship_tray.gd").new()
var exchange := preload("res://ui/exchange.gd").new()
var trial := preload("res://game/storm_trial.gd").new()
var squall := preload("res://game/squall.gd").new()
var loupe := preload("res://game/loupe.gd").new()
var deck := preload("res://ui/deck_case.gd").new()
var flight := preload("res://game/card_flight.gd").new()
var discard_page := 0
var previewing := false
var _preview_focus := false
var _thunder := false
var travelling := false
var cruising := false
var travel_progress := 0.
var travel_miles := 0.
var travel_heading := 0.
var travel_target := 0.
var _frames: Array[Dictionary] = []
var _duration := 0.
var _segment_elapsed := 0.
var _lead := 0.
var _clock := 0.
var hidden_ui := false
var _right_down := false
var _press := Vector2.ZERO
var sound := Sound.new()
var save := Save.new()
var crew := 0
var sponsor := false
var audio_on := true
var blocked_hint := ""
var _hint_for := 0.
var tool := 0
var modal := ""
var message := WELCOME
var action_result := ""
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
		desk.watch.soft = prefs.get("soft_light", false)
		message = str(prefs.get("message", WELCOME))
		story.restore(prefs.get("story", {}))
		# Old system messages named the size of the atlas. Keep personal notes intact.
		if message == "九海航约已完成 · 继续绘制九张海图":
			message = story.objective()
		const RECEIPT := "边港收到了补给，九海航约已盖印。"
		const DELIVERED := "边港收到了补给，航约已盖印。"
		if v.note == RECEIPT:
			v.note = DELIVERED
		for i in story.logbook.size():
			if story.logbook[i].ends_with(RECEIPT):
				story.logbook[i] = story.logbook[i].trim_suffix(RECEIPT) + DELIVERED
		chart.official = story.licensed and prefs.get("official") == true
		if prefs.has("view_center"):
			chart.focus_on(prefs.view_center, prefs.zoom)
		elif not story.inland():
			chart.focus_on(chart.marker)
	chart.bound = story.bound
	if story.inland():
		chart.marker = Chart.RIVER[story.river]
		chart.page = Vector2i.ZERO
		chart.zoomed = prefs.get("inset", story.briefed or story.river > 0) == true
		tool = lesson_tool()
		message = lesson_help()
	elif chart.page == Vector2i.ZERO and prefs.get("inset") == true:
		chart.zoomed = true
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
	squall.setup(self)
	desk.scenery.cabin.set_stage(story.ship)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.build(self)
	layer.add_child(flight)
	flight.setup(self)
	var art := Hud.new()
	art.as_hand = true
	art.g = self
	art.v = v
	desk.camera.add_child(hand)
	hand.setup(desk.camera, art)
	hand.guide_changed.connect(hud.queue_redraw)
	desk.camera.add_child(tray)
	tray.setup(desk.camera)
	# A camera tween advances after _process. Apply its new field of view
	# immediately so the tray cannot slide under the tools for one frame.
	desk.projection_changed.connect(tray.anchor_to_lens)
	desk.projection_changed.connect(hand.anchor_to_lens)
	desk.projection_changed.connect(_refresh_lesson)
	chart.draw.connect(_preview_fix)
	add_child(trial)
	trial.setup(self)
	add_child(loupe)
	loupe.setup(self)
	add_child(ruler)
	ruler.setup(self)
	add_child(printshop)
	printshop.setup(self)
	add_child(folio)
	folio.setup(chart, hud)
	add_child(rack)
	rack.setup(self)
	add_child(yard)
	add_child(pieces)
	pieces.setup(self)
	add_child(exchange)
	exchange.setup(self)
	if v.phase == "sailing":
		chart.route = nav.route
		tool = 7 if story.pending else 0
		if story.first_crossing:
			modal = "crossing"
			story.first_crossing = false
	desk.place(chart.pixel(chart.marker), false)
	_resting_view()
	if story.inland() and story.briefed and story.river < 3 and chart.zoomed:
		desk.set_focus(true, false)
	_refresh(false)
	if story.trading and modal == "":
		river_run.open(self, true)


func _refresh_lesson() -> void:
	if story.inland() and not travelling:
		hud.queue_redraw()


func _refresh(persist := true) -> void:
	if persist:
		blocked_hint = ""
	if modal == "canal":
		river_run._refresh(persist)
		return
	chart.show_tip = false
	chart.tutorial = story.river if story.inland() else -1
	chart.range_limit = Story.MILES[2 if story.ship == 2 else 1]
	chart.planning = (
		modal not in ["measure", "stamp"]
		and not story.inland()
		and not story.pending
		and v.phase in ["port", "sailing"]
		and tool < 2
	)
	desk.arrange(chart, _drag, _drag_to)
	if modal == "stamp":
		desk.boat.hide()
	chart.queue_redraw()
	desk.redraw()
	hud.queue_redraw()
	_sync_tray()
	hand.update_cards(
		(
			v.phase == "sailing"
			and not desk.focused
			and not hidden_ui
			and not desk.inspecting
			and modal == ""
		)
	)
	if persist:
		_checkpoint()


func _sync_tray() -> void:
	tray.visible = (
		not story.inland()
		and not hidden_ui
		and not desk.inspecting
		and not travelling
		and not previewing
		and modal == ""
		and v.phase in ["port", "sailing"]
	)
	if not tray.visible:
		return
	if v.phase == "port":
		var spec: Dictionary = v.loadout(crew, v.large_hull, bonus())
		tray.sync(spec.hull, spec.hull, spec.food, spec.food, 0, spec.capacity, v.coins, 2, 0, true)
	else:
		tray.sync(
			v.hull, v.max_hull, v.food, v.max_food, v.loot, v.capacity, v.coins, v.ap, v.reserved()
		)


func _checkpoint() -> void:
	if v.phase != "sailing" and not story.salvage.spent.is_empty():
		Story.Wrecks.end_voyage(story.salvage)
	if not _protect_save:
		var ok := save.write(
			v,
			nav,
			chart,
			{
				"crew": crew,
				"sound": audio_on,
				"soft_light": desk.watch.soft,
				"sponsor": sponsor,
				"message": message,
				"view_center": chart.view_center,
				"zoom": chart.magnification,
				"inset": chart.zoomed,
				"official": chart.official,
				"story": story.pack()
			}
		)
		save_warning = "" if ok else "无法写入本地存档，当前进度尚未保存。"


func remaining() -> float:
	var total := 0.0
	var previous := chart.marker
	for p in chart.route:
		total += previous.distance_to(p)
		previous = p
	return total


func bonus() -> int:
	# The merchants fund an easterly first leg. The lighthouse is a rumour.
	if (
		sponsor
		and not chart.route.is_empty()
		and chart.route[-1].x >= 1.5
		and absf(chart.route[-1].y) <= .65
	):
		return 2
	return 0


func lesson_tool() -> int:
	if story.river == 1:
		return 1
	if story.river == 2 and chart.strokes.is_empty():
		return 2
	return 0


func lesson_help() -> String:
	return [
		"点一下红圈里的柳堤。",
		"按住左键，从柳堤沿河画到旧水闸。",
		"在红布旁按住左键，拖出一笔。" if chart.strokes.is_empty() else "记号已留好。点选白帆港。",
		"找阿澜接货，沿运河挣船钱。"
	][story.river]


func can_sail() -> bool:
	return (
		v.can_move()
		and not story.pending
		and not chart.route.is_empty()
		and remaining() <= chart.range_limit + .001
	)


func can_coast() -> bool:
	return (
		v.can_coast()
		and not story.pending
		and nav.port.is_empty()
		and not chart.route.is_empty()
		and remaining() <= chart.range_limit + .001
	)


# The pawn can be moved even with a complete plan on the paper. Offer
# recovery only while the last undo would actually restore that plan.
func can_restore_course() -> bool:
	return (
		v.phase == "sailing"
		and chart.route.is_empty()
		and not _undo.is_empty()
		and _undo.back().kind == "piece"
		and not _undo.back().points.is_empty()
	)


func sail_hint() -> String:
	if _drag >= 0:
		return "挪动标记 · 右键取消"
	if _drag == -2:
		return "挪船会撤线 · 右键取消" if not chart.route.is_empty() else "只改估计船位，不开船"
	if can_restore_course():
		return "只挪了船棋，尚未开船"
	if _drag == FIX_DRAG and chart.fix_to.is_finite():
		var span := _drag_to.distance_to(chart.fix_to)
		if span > chart.range_limit + .0001:
			return "超出航程，取 %s 海里" % chart.range_limit
		return "松开定向  ·  %.1f 海里" % span
	return Flow.next(self)


func _brief_hint(text: String) -> void:
	blocked_hint = text
	_hint_for = 2.8
	hud.queue_redraw()


func _helm_help() -> void:
	if story.pending or chart.route.is_empty():
		_set_tool(7 if story.pending else 0)
		var at := (
			chart.last_target if story.pending and chart.last_target.is_finite() else chart.marker
		)
		if not chart.contains(at):
			chart.focus_on(at)
		_refresh(false)
	var tip := sail_hint()
	if can_restore_course():
		tip = "点图定向，或右键撤销挪船"
	elif story.pending and v.food > 0:
		tip = "红叉是旧目标，点图摆船"
	elif can_coast():
		tip = "按 F 弃牌快航，或先出牌"
	elif v.ap == 2 and v.food > 0 and not chart.route.is_empty():
		for i in [2, 0, 1, 3]:
			if v.can_play(i) and v.cards[i].cost > 0:
				tip = "可按 %d %s，再按空格" % [i + 1, v.cards[i].title]
				break
	_brief_hint(tip)


func set_view(value: bool, animated := true) -> void:
	_drag = -1
	if not chart.draft.is_empty():
		_finish_stroke()
	_right_down = false
	hidden_ui = false
	desk.set_focus(value, animated)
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
	return chart.contains(chart.point(location))


func _can_drop(p: Vector2) -> bool:
	return on_sheet(p) and not pieces.is_return_target(p) and hud.hit(p) == ""


func _put_back_card() -> void:
	hand.release()
	hud.clear_hover()
	hud.queue_redraw()


func _hand_input(event: InputEvent) -> void:
	# A pickup owns the pointer and shortcuts until release. Only a confirmed
	# play touches the voyage or the checkpoint.
	if event is InputEventMouseMotion:
		var ship := desk.screen_for(chart.pixel(chart.marker)) if desk.boat.visible else Vector2.INF
		hand.track(event.position, _can_drop(event.position), ship)
		hud.queue_redraw()
	elif event is InputEventMouseButton:
		if event.canceled or (event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
			_put_back_card()
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			hand.track(event.position, _can_drop(event.position))
			var index := hand.held
			var play := hand.wants_play()
			_put_back_card()
			if play:
				act("card%d" % index)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_put_back_card()


func can_pause() -> bool:
	return (
		has_menu
		and not travelling
		and not previewing
		and not _panning
		and not rack.dragging
		and _drag == -1
		and chart.draft.is_empty()
		and hand.held < 0
		and not _right_down
		and pieces._kind == -1
		and (
			modal == ""
			or (
				modal == "canal"
				and river_run.holding == ""
				and not river_run.heirloom.press.is_finite()
			)
		)
	)


func _pause() -> void:
	if can_pause():
		get_viewport().set_input_as_handled()
		hud.clear_hover()
		menu_requested.emit()


func take_scroll(event: InputEvent) -> bool:
	var index := rack.input(self, event)
	if index >= 0:
		act("scroll%d" % index)
	return index != -1


func _input(event: InputEvent) -> void:
	if (
		has_menu
		and event is InputEventKey
		and event.pressed
		and not event.echo
		and event.keycode == KEY_F10
	):
		_pause()
		return
	if _drag == FIX_DRAG:
		_fix_input(event)
		return
	if modal in ["wreck", "dive"]:
		salvage.input(self, event)
		return
	if modal == "canal":
		river_run.input(event)
		return
	if modal == "atlas":
		if manuscript.input(self, event):
			_shut_charts()
		return
	if modal == "pilotage":
		pilotage.input(self, event)
		return
	if modal == "shore":
		shore.input(event)
		return
	if _panning:
		if event is InputEventMouseMotion:
			var local := desk.paper_at(event.position)
			if chart.pan_by(local - _pan_origin):
				_refresh(false)
			_pan_origin = local
		elif (
			(
				event is InputEventMouseButton
				and not event.pressed
				and event.button_index == (MOUSE_BUTTON_LEFT if _shift_pan else MOUSE_BUTTON_RIGHT)
			)
			or (event is InputEventKey and event.keycode == KEY_ESCAPE)
		):
			_panning = false
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			_checkpoint()
		return
	if modal == "trial":
		trial.input(event)
		return
	if modal == "loupe":
		loupe.input(event)
		return
	if flight.intercept(event):
		return
	if modal == "decks":
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_D, KEY_ESCAPE:
					act("back")
				KEY_LEFT:
					act("slip_older")
				KEY_RIGHT:
					act("slip_newer")
		elif event is InputEventMouseMotion:
			hud.point(event.position)
		elif event is InputEventMouseButton and event.pressed and not event.double_click:
			if event.button_index == MOUSE_BUTTON_LEFT:
				act(hud.hit(event.position))
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				act("back")
		return
	if hand.held >= 0:
		_hand_input(event)
		return
	if travelling or previewing:
		_travel_input(event)
		return
	if modal == "stamp":
		printshop.input(event)
		return
	if modal == "measure":
		ruler.input(event)
		return
	if (
		modal == ""
		and not hidden_ui
		and not _right_down
		and _drag == -1
		and pieces._kind == -1
		and chart.draft.is_empty()
		and take_scroll(event)
	):
		return
	if pieces.input(event):
		return
	if modal == "ship" and yard.handle(event, self):
		return
	if modal == "exchange" and exchange.handle(event):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (
			story.inland()
			and modal == "talk"
			and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
		):
			act("agree")
		elif event.keycode == KEY_I and modal == "crossing":
			act("pilotage")
		elif event.keycode == KEY_M and modal == "print":
			act("back")
		elif (
			modal == "journal"
			and event.keycode in [KEY_R, KEY_P]
			and v.phase in ["port", "sailing"]
		):
			act("log_measure" if event.keycode == KEY_R else "log_stamp")
		elif event.keycode == KEY_E and modal in ["exchange", "ship"]:
			act("back")
		elif event.keycode == KEY_ESCAPE:
			if _drag != -1:
				_drag = -1
				_refresh(false)
			elif modal != "" or not chart.draft.is_empty():
				act("back")
			elif not desk.focused and tool >= 8:
				act("tool7" if story.pending else "tool0")
			elif hidden_ui or desk.focused:
				set_view(false)
			else:
				_pause()
		elif modal != "" or _drag != -1 or not chart.draft.is_empty():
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
				Window.MODE_WINDOWED
				if window.mode == Window.MODE_FULLSCREEN
				else Window.MODE_FULLSCREEN
			)
			preferences_changed.emit()
		elif hidden_ui or desk.inspecting:
			return
		elif event.keycode == KEY_W:
			act("wreck")
		elif event.keycode == KEY_C:
			act("canal")
		elif event.keycode == KEY_I:
			act("pilotage")
		elif event.keycode == KEY_S:
			act("shore")
		elif (
			not story.inland()
			and (
				event.keycode
				in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT, KEY_0, KEY_HOME]
			)
		):
			match event.keycode:
				KEY_0:
					act("wide")
				KEY_HOME:
					act("find")
				KEY_MINUS, KEY_KP_SUBTRACT:
					act("farther")
				_:
					act("closer")
		elif event.keycode == KEY_B:
			act("trial")
		elif event.keycode == KEY_L:
			act("loupe")
		elif event.keycode == KEY_D and v.phase in ["port", "sailing"]:
			act("decks")
		elif event.keycode == KEY_P:
			act("stamp")
		elif event.keycode == KEY_R:
			act("measure")
		elif event.keycode == KEY_G and v.phase in ["port", "sailing"]:
			act("fleet")
		elif event.keycode == KEY_E and not story.inland():
			act("tray_cargo")
		elif event.keycode == KEY_M:
			act("atlas")
		elif event.keycode == KEY_J and not story.inland():
			act("journal")
		elif event.keycode == KEY_F and v.phase == "sailing":
			act("coast" if can_coast() else "cruise")
		elif event.keycode == KEY_SPACE:
			if story.inland():
				act("river")
				return
			match v.phase:
				"port":
					act("view" if chart.route.is_empty() and not desk.focused else "begin")
				"sailing":
					act("step")
				_:
					act("home")
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5 and not _right_down:
			if v.phase == "sailing":
				act("card%d" % (event.keycode - KEY_1))
		elif event.is_action_pressed("ui_undo"):
			act("tool4")
	elif event is InputEventMouseMotion:
		if (
			_right_down
			and desk.focused
			and modal == ""
			and not story.inland()
			and not chart.zoomed
			and chart.draft.is_empty()
			and _drag == -1
			and event.position.distance_to(_press) > 4
			and on_sheet(_press)
		):
			_start_pan(false, _press)
			_input(event)
			return
		if _drag != -1:
			if _can_drop(event.position):
				_drag_to = chart.point(desk.paper_at(event.position))
				desk.arrange(chart, _drag, _drag_to)
			else:
				desk.arrange(chart)
			return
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
			if _drag != -1:
				_drag = -1
				_refresh(false)
				return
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
			if (
				not story.inland()
				and not chart.zoomed
				and (desk.focused or event.ctrl_pressed)
				and on_sheet(event.position)
				and hud.hit(event.position) == ""
			):
				if _drag == -1 and chart.draft.is_empty() and not _right_down:
					_zoom(desk.paper_at(event.position), 1.25 if toward != invert_zoom else .8)
			elif toward != desk.focused:
				set_view(toward)
			return
		if hidden_ui or _right_down:
			return
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if (
				event.pressed
				and modal == ""
				and hud.hit(event.position) == ""
				and on_sheet(event.position)
			):
				loupe.open(desk.paper_at(event.position))
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if (
			event.pressed
			and event.shift_pressed
			and modal == ""
			and not story.inland()
			and not chart.zoomed
			and _drag == -1
			and chart.draft.is_empty()
			and hud.hit(event.position) == ""
			and on_sheet(event.position)
		):
			_start_pan(true, event.position)
			return
		if not event.pressed:
			if _drag != -1:
				var id := _drag
				_drag = -1
				if id >= 0 and pieces.is_return_target(event.position):
					_return_pin(id)
				elif _can_drop(event.position) and event.position.distance_to(_last_drag) > 4.:
					var point := chart.point(desk.paper_at(event.position))
					if id == -2:
						_move_piece(point)
					else:
						_undo.append({"kind": "move_pin", "i": id, "pos": chart.pins[id].pos})
						chart.pins[id].pos = point
						message = "棋子已挪动。"
						sound.play("place")
				elif _can_drop(event.position):
					if id == -2 and tool == 7:
						_move_piece(chart.point(desk.paper_at(event.position)))
					elif id >= 0 and tool == 0:
						_plan([chart.pins[id].pos])
				_refresh()
			elif not chart.draft.is_empty():
				_finish_stroke()
			return
		if _drag != -1 or not chart.draft.is_empty():
			return
		var id := hud.hit(event.position)
		if id.begins_with("card") and (modal != "" or v.phase != "sailing"):
			return
		if hand.visible and id == "card2" and v.cards[2].used:
			act("decks")
		elif hand.visible and id.begins_with("card"):
			hud.clear_hover()
			hand.pickup(int(id[-1]), event.position)
			hud.queue_redraw()
			sound.play("draw")
		elif id != "":
			act(id)
		elif modal == "":
			var prop := desk.prop_at(event.position)
			if prop == "loupe":
				act("loupe")
			elif story.inland() and not story.briefed:
				act("talk")
			elif prop != "":
				_instrument(prop)
			elif on_sheet(event.position):
				_on_paper(desk.paper_at(event.position), true)


func _start_pan(shift: bool, at: Vector2) -> void:
	_right_down = false
	_panning = true
	_shift_pan = shift
	_pan_origin = desk.paper_at(at)
	Input.set_default_cursor_shape(Input.CURSOR_DRAG)


func _zoom(local: Vector2, factor: float) -> void:
	if chart.zoom_at(local, factor):
		_refresh()


func _release_look() -> void:
	if not _right_down:
		return
	_right_down = false
	if desk.inspecting:
		desk.recenter()
		_refresh(false)
	elif not hidden_ui:
		if not desk.focused and tool >= 8 and modal == "":
			act("tool7" if story.pending else "tool0")
		else:
			act("tool4" if modal == "" else "back")


func _exit_tree() -> void:
	# A captain may return to the title with the reading copy still on the desk.
	manuscript.close()
	river_run.heirloom.close()


func _notification(what: int) -> void:
	if (
		what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]
		and hand.held >= 0
	):
		_put_back_card()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_panning = false
		_right_down = false
		loupe.dragging = false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		if modal == "canal":
			river_run.cancel_chip()
			river_run.heirloom.cancel()
		if modal == "atlas":
			manuscript.cancel()
		if modal == "pilotage":
			pilotage.cancel_drag(self)
		if modal == "trial":
			trial.cancel_drag()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		pieces.cancel()
		ruler.cancel_drag()
		printshop.cancel_drag()
		yard.dragging = false
	if (
		what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]
		and modal == "exchange"
	):
		exchange.cancel_drag()
	if (
		what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]
		and _drag != -1
	):
		_drag = -1
		chart.fix_to = Vector2.INF
		_refresh(false)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _right_down:
		_right_down = false
		if desk.inspecting:
			desk.recenter()
			_refresh(false)


# Both the printed village and the circle on the water are valid handles.
func _near_stop(point: Vector2, i: int) -> bool:
	var shift := -1. if i == 2 else 1.
	return (
		(
			Geometry2D
			. get_closest_point_to_segment(
				point, Chart.RIVER[i], Chart.RIVER[i] + Vector2.DOWN * .4 * shift
			)
			. distance_to(point)
		)
		< .235
	)


func _on_paper(local: Vector2, mouse_press := false) -> void:
	var point := chart.point(local)
	if story.inland():
		if not story.briefed or story.river == 3:
			act("talk")
			return
		if lesson_tool() == 1 or lesson_tool() == 2:
			tool = lesson_tool()
			chart.drafting_route = tool == 1
			chart.draft = PackedVector2Array([local])
			hud.queue_redraw()
			chart.queue_redraw()
			desk.redraw()
			return
		if _near_stop(point, story.river + 1):
			chart.route.assign([Chart.RIVER[story.river + 1]])
			message = "航向已定，顺流出发。"
		else:
			message = lesson_help()
		_refresh()
		return
	if v.phase in ["lost", "banked"] and tool < 2:
		tool = 2
	if tool in [0, 7, 8, 9, 10, 11]:
		var boat_size := clampf(chart.magnification, .48, 1.)
		# Navigation picks the hull on top. A selected counter tool can
		# still lift a flag tucked under it without moving the boat.
		if (
			v.phase == "sailing"
			and tool in [0, 7]
			and chart.contains(chart.marker)
			and desk.piece_hit(
				desk.screen_for(local), chart.pixel(chart.marker), 68. * boat_size, 25. * boat_size
			)
		):
			_drag = -2
			_drag_to = chart.marker
			_last_drag = desk.screen_for(local)
			desk.arrange(chart, _drag, _drag_to)
			blocked_hint = ""
			hud.queue_redraw()
			return
		if tool != 7:
			for i in range(chart.pins.size() - 1, -1, -1):
				if (
					chart.contains(chart.pins[i].pos)
					and desk.piece_hit(
						desk.screen_for(local), chart.pixel(chart.pins[i].pos), 43., 18.
					)
				):
					_drag = i
					_drag_to = chart.pins[i].pos
					_last_drag = desk.screen_for(local)
					desk.arrange(chart, _drag, _drag_to)
					hud.queue_redraw()
					return
	match tool:
		0:
			if story.pending:
				_set_tool(7)
			else:
				_plan([chart.snap_waypoint(point)])
		1, 2:
			chart.drafting_route = tool == 1
			chart.draft = PackedVector2Array([local])
			return
		3:
			modal = "mark"
			_mark_at = point
			hud.focus_text.clear()
			hud.focus_text.show()
			hud.focus_text.grab_focus()
		6:
			_erase(local)
		7:
			if mouse_press and story.pending:
				_drag = FIX_DRAG
				_drag_to = point
				_last_drag = desk.screen_for(local)
				chart.fix_to = Vector2.INF
				blocked_hint = ""
				return
			_move_piece(point)
		8, 9, 10, 11:
			put_pin(tool - 8, point)
			if not desk.focused:
				tool = 7 if story.pending else 0
	_refresh()


# Press to estimate the ship's position. Optional drag lays the next leg on
# the same sheet. A real pawn pickup still has its own move-only gesture.
func _preview_fix() -> void:
	if _drag != FIX_DRAG or not chart.fix_to.is_finite():
		return
	chart.fix_line(_drag_to, chart.fix_to)


func _fix_input(event: InputEvent) -> void:
	var cancel: bool = event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE
	if event is InputEventMouseButton:
		cancel = (
			cancel or event.canceled or (event.button_index == MOUSE_BUTTON_RIGHT and event.pressed)
		)
		if not cancel and (event.button_index != MOUSE_BUTTON_LEFT or event.pressed):
			return
	elif not event is InputEventMouseMotion and not cancel:
		return
	var valid: bool = not cancel and _can_drop(event.position)
	var dest := Vector2.INF
	if valid and event.position.distance_to(_last_drag) > 10.:
		var raw := chart.point(desk.paper_at(event.position))
		dest = chart.snap_waypoint(raw)
		if dest.distance_to(_drag_to) < .025:
			dest = raw
	if event is InputEventMouseMotion:
		chart.fix_to = dest
		chart.queue_redraw()
		desk.redraw()
		hud.queue_redraw()
		return
	_drag = -1
	chart.fix_to = Vector2.INF
	if valid:
		_move_piece(_drag_to)
		if dest.is_finite():
			_plan([dest], false)
	_refresh(valid)


func put_pin(kind: int, point: Vector2) -> void:
	if chart.pins.size() >= 180:
		message = "棋盒空了。可擦去不用的棋子。"
	elif kind in [0, 1, 2, 3] and chart.contains(point) and Atlas.inside(point):
		chart.pins.append({"kind": kind, "pos": point})
		_undo.append({"kind": "pin"})
		message = "棋子会保留到下次。拖动可重新摆放。"
		sound.play("place")


func _move_piece(p: Vector2) -> void:
	if v.phase != "sailing" or not Atlas.inside(p):
		return
	_undo.append(
		{
			"kind": "piece",
			"marker": chart.marker,
			"pending": story.pending,
			"points": chart.route.duplicate()
		}
	)
	chart.marker = p
	if not chart.zoomed:
		var inset := chart.AREA.grow(-minf(chart.range_limit * chart.pixels_per_mile(), 180.))
		if not inset.has_point(chart.pixel(p)) or chart.page != Atlas.page(p):
			chart.focus_on(p)
	nav.estimated = p
	chart.route.clear()
	story.pending = false
	tool = 0
	message = "航线已收起，右键撤销挪船。" if can_restore_course() else "已放下船棋，点图定向。"
	sound.play("place")


func _return_pin(index: int) -> void:
	_undo.append(
		{"kind": "restore", "group": "pins", "item": chart.pins.pop_at(index), "at": index}
	)
	message = "棋子已收回盒中，右键可撤销。"
	sound.play("place")


func _erase(local: Vector2) -> void:
	for group in ["pins", "marks"]:
		var items: Array = chart.get(group)
		for i in range(items.size() - 1, -1, -1):
			var radius := 24.
			if group == "marks" and items[i].has("cut"):
				radius = Chart.Cut.WIDTHS[items[i].size_id] * .5
			if (
				chart.contains(items[i].pos)
				and local.distance_to(chart.pixel(items[i].pos)) < radius
			):
				_undo.append({"kind": "restore", "group": group, "item": items.pop_at(i), "at": i})
				message = "已收起，右键可撤销。"
				return
	for i in range(chart.strokes.size() - 1, -1, -1):
		var line := chart.strokes[i]
		for j in range(1, line.size()):
			var p := Geometry2D.get_closest_point_to_segment(
				local, chart.pixel(line[j - 1]), chart.pixel(line[j])
			)
			if p.distance_to(local) < 12:
				_undo.append(
					{
						"kind": "restore",
						"group": "strokes",
						"item": chart.strokes.pop_at(i),
						"at": i
					}
				)
				message = "墨迹已擦除。"
				return


func _plan(points: Array, remember := true) -> void:
	if remember:
		_remember_route()
	chart.route.clear()
	var last := chart.marker
	var room := chart.range_limit
	_clipped = false
	for p: Vector2 in points:
		var len := p.distance_to(last)
		if len < .025:
			continue
		if len > room + .0001:
			_clipped = true
			if room > .001:
				chart.route.append(last.move_toward(p, room))
			break
		chart.route.append(p)
		room -= len
		last = p
	if not chart.route.is_empty() and not chart.contains(chart.route[-1]):
		chart.focus_on(chart.route[-1])
	_plan_message()
	sound.play("click")


func _finish_stroke() -> void:
	var points := chart.draft
	chart.draft = PackedVector2Array()
	if points.size() < 2:
		if story.inland():
			message = "按住左键拖到旧水闸，再松手。" if chart.drafting_route else "按住左键画一小笔。"
		_refresh(false)
		return
	if chart.drafting_route:
		if story.inland():
			var b: Vector2 = Chart.RIVER[2]
			if _near_stop(chart.point(points[0]), 1) and _near_stop(chart.point(points[-1]), 2):
				chart.route.assign([b])
				message = "航线画好了。顺流前往旧水闸。"
			else:
				message = "从柳堤附近起笔，在旧水闸的圈内松开左键。"
		else:
			var world := []
			var last := chart.pixel(chart.marker)
			for p in points:
				if p.distance_to(last) >= 10.:
					world.append(chart.point(p))
					last = p
			world.append(chart.snap_waypoint(chart.point(points[-1])))
			_plan(world)
	else:
		var line := PackedVector2Array()
		for p in points:
			line.append(chart.point(p))
		chart.strokes.append(line)
		_undo.append({"kind": "ink"})
		message = "墨迹已保留，换航次后仍在。"
		if story.inland():
			tool = 0
			message = lesson_help()
	sound.play("draw")
	_refresh()


func _remember_route() -> void:
	_undo.append({"kind": "route", "points": chart.route.duplicate()})
	if _undo.size() > 96:
		_undo.pop_front()


func _undo_last() -> void:
	if not chart.draft.is_empty():
		chart.draft.clear()
		return
	if _undo.is_empty():
		if not chart.route.is_empty():
			chart.route.clear()
		return
	var action: Dictionary = _undo.pop_back()
	match action.kind:
		"ink":
			chart.strokes.pop_back()
			if story.inland():
				chart.route.clear()
				tool = lesson_tool()
		"mark":
			chart.marks.pop_back()
		"pin":
			chart.pins.pop_back()
		"move_pin":
			chart.pins[action.i].pos = action.pos
		"restore":
			chart.get(action.group).insert(action.at, action.item)
		"piece":
			chart.marker = action.marker
			nav.estimated = chart.marker
			chart.route.assign(action.points)
			story.pending = action.pending
			tool = 7 if story.pending else 0
		"route":
			chart.route.assign(action.points)
	message = "已撤销上一步。"


# Compass words describe the first leg drawn on paper, never the hidden position.
func planned_heading() -> String:
	for point: Vector2 in chart.route:
		var leg: Vector2 = point - chart.marker
		if not leg.is_zero_approx():
			return Hud.HEADINGS[posmod(roundi(leg.angle() / (PI / 4.)), 8)]
	return ""


func _plan_message() -> void:
	if chart.route.is_empty():
		message = "从船棋画下一段航向，最远 %s 海里。" % chart.range_limit
		return
	var text := "计划向%s，航程 %.2f 海里。" % [planned_heading(), remaining()]
	if _clipped:
		text += "已在航程上限处截断。"
	elif v.phase == "port" and bonus():
		text += "符合委托，出港补给 +2。"
	elif v.phase == "sailing":
		text += "航行消耗一份补给。"
	message = text


func _play(index: int) -> void:
	if not v.can_play(index):
		return
	var survey: bool = v.cards[index].key == "survey"
	v.play(index)
	if index == 2 and v.phase == "sailing" and hand.visible:
		flight.discard(v.cards[2])
	else:
		hand.played(index)
	if survey:
		story.sight = nav.survey(crew == 0)
		story.soundings(nav.region_id())
		var added := story.record_survey(nav.sightings)
		message = "测得「%s」· 已交星图馆存证。" % added if added != "" else "观测已写入航海日志。"
		if not action_result.is_empty():
			message = action_result + (" · 存证「%s」" % added if added != "" else "")
		story.note("观测 · " + story.sight + (" · " + added if added != "" else ""))
		sound.play("measure")
	else:
		action_result = v.note
		message = v.note
		sound.play("card")


func _set_tool(i: int) -> void:
	if i == 4:
		_undo_last()
		return
	if story.inland():
		tool = lesson_tool()
		message = lesson_help()
		return
	if i == 5:
		if not chart.route.is_empty():
			_remember_route()
			chart.route.clear()
		tool = 7 if story.pending else 0
		message = "计划已擦除，旧目标与手稿保留。"
		return
	if i in [0, 1] and story.pending:
		i = 7
	if i == 7 and v.phase != "sailing":
		return
	if i in [0, 1] and v.phase not in ["port", "sailing"]:
		return
	tool = i
	message = [
		"点选目标，起点固定为船棋。",
		"从船棋拖画航线，弯路也计入航程。",
		"按住左键绘制，跨航次保留。",
		"在纸上点一下，标注地点或线索。",
		"",
		"",
		"点选收回棋子、题注或墨迹。",
		"参考水流和岸影，点击纸面摆放船棋。",
		"点选放下红旗，拖动可换位置。",
		"点选放下锚，标记泊地。",
		"点选放下礁石，标记危险。",
		"点选放下海怪棋，记下可疑的水域。"
	][i]


func _talk(who: int) -> void:
	if who < 0 or who > 3 or (who >= 2 and story.oceans.is_empty()):
		return
	speaker = who
	alternate = false
	modal = "talk"


func take_ship(silver: int) -> void:
	chart.focus_on(Vector2.ZERO, 1.)
	chart.route.clear()
	chart.marker = Chart.RIVER[-1]
	chart.last_target = Vector2.INF
	story.river = 4
	story.ship = 1
	tool = 0
	_undo.clear()
	save.import_legacy(v, chart)
	v.coins += silver
	message = "归燕号到手了。" + ("余款换了 %d 枚银币。" % silver if silver else "先选船员，再画航线。")
	story.note(message)
	desk.scenery.cabin.set_stage(1)
	desk.face(Vector2.RIGHT)
	desk.set_focus(false, false)


func _conclude() -> void:
	modal = ""
	if story.inland():
		story.briefed = true
		if story.river < 3:
			chart.zoomed = true
			tool = lesson_tool()
			message = lesson_help()
			set_view(true)
		else:
			river_run.open(self)
		return
	if speaker == 2 and story.shipyard(v):
		desk.scenery.cabin.set_stage(2)
		_resting_view()
		message = "换船完成。观潮号每次可航行 3.25 海里。"
		story.note(message)
		sound.play("coin")
		set_view(false)
	elif speaker == 3 and story.can_claim():
		story.licensed = true
		chart.official = true
		chart.whole_page(Vector2i.ZERO)
		message = "白帆海正本已送到。展开图卷可对照手稿。"
		story.note(message)
		sound.play("dock")
		set_view(true)
		modal = "chapter"


func act(id: String) -> void:
	if modal in ["wreck", "dive"] or id == "wreck":
		salvage.action(self, id)
		return
	if id == "menu":
		_pause()
		return
	if modal == "canal":
		river_run.action(id)
		return
	if modal in ["atlas", "print"]:
		_folio_action(id)
		return
	if modal == "pilotage" or (id == "pilotage" and modal in ["", "crossing"]):
		pilotage.action(self, id)
		return
	if modal == "shore":
		shore.action(id)
		return
	if id == "canal" and modal in ["", "help"]:
		if story.river < 3:
			if not travelling and not previewing:
				_talk(0)
				_refresh(false)
		else:
			river_run.open(self)
		return
	if (
		id == "shore"
		and modal == ""
		and not story.inland()
		and v.phase == "sailing"
		and not (travelling or previewing or hidden_ui)
		and chart.draft.is_empty()
		and _drag == -1
		and hand.held < 0
	):
		shore.open(self)
		return
	if modal == "trial":
		trial.action(id)
		return
	if id == "trial":
		trial.open()
		return
	if previewing:
		if id in ["stop", "skip"]:
			_finish_preview()
		return
	if travelling:
		if id == "skip":
			_lead = 0.
			_tick(_duration, true)
		elif id == "stop" and cruising:
			cruising = false
			_segment_elapsed *= 2.5
			_duration *= 2.5
			hud.queue_redraw()
		return
	if id == "":
		return
	if modal == "loupe":
		loupe.action(id)
		return
	if id == "loupe":
		loupe.open()
		return
	if modal == "decks":
		_deck_action(id)
		return
	flight.stop()
	if id == "atlas" and modal in ["crossing", "charter"]:
		modal = ""
	if id == "atlas" or id.match("scroll?"):
		_open_charts(id)
		return
	if modal == "stamp":
		printshop.action(id)
		return
	if id in ["log_measure", "log_stamp"] and modal == "journal":
		modal = ""
		act("measure" if id == "log_measure" else "stamp")
		return
	if modal == "measure":
		ruler.action(id)
		return
	if id == "stamp":
		printshop.open()
		return
	if id in ["measure", "measure_card", "rule_lesson"]:
		ruler.open(id == "rule_lesson")
		if id == "measure_card" and modal == "measure":
			ruler.action("pilot_sight")
		return
	if modal == "" and v.phase == "sailing":
		if id == "restore_course":
			if can_restore_course() and _drag == -1:
				_undo_last()
				message = "已还原船棋和航线。"
				sound.play("place")
				_refresh()
			return
		if id.match("card?") and not v.can_play(int(id[-1])):
			_brief_hint(Flow.card_reason(v, int(id[-1])))
			return
		if id == "helm_help" or (id in ["step", "cruise"] and not can_sail()):
			_helm_help()
			return
		if id == "coast":
			if can_coast():
				_depart(true, true)
			return
	var previous := v.phase
	match id:
		"fleet":
			if modal == "" and v.phase in ["port", "sailing"]:
				_open_yard()
			return
		"model0", "model1", "model2":
			if modal == "ship":
				yard.show_model(int(id[-1]))
				hud.queue_redraw()
				sound.play("place")
			return
		"tray_hull", "tray_food", "tray_cargo", "tray_coins", "tray_ap", "stores", "supply0", "supply1", "supply2":
			if story.inland() or v.phase not in ["port", "sailing"]:
				return
			if id == "tray_coins" or v.phase == "port":
				_open_yard()
				return
			elif id == "tray_ap":
				act("decks")
				return
			else:
				exchange.open()
				modal = "exchange"
			hud.clear_hover()
			_refresh(false)
			sound.play("draw")
			return
		"practice":
			if modal == "help" or (story.inland() and modal in ["", "ship"]):
				exchange.open(true)
				modal = "exchange"
				hud.clear_hover()
				_refresh(false)
				sound.play("draw")
			return
		"resize_sample":
			exchange.resize_sample()
			return
		"ship_plan":
			modal = ""
			set_view(true)
			return
		"decks", "try_decks":
			if _drag != -1 or hand.held >= 0 or not chart.draft.is_empty() or _right_down:
				return
			if modal != "" and not (modal == "help" and id == "try_decks"):
				return
			if v.phase not in ["sailing", "port"] and modal != "help":
				return
			modal = "decks"
			deck.open(self, id == "try_decks" or v.phase == "port")
			hud.hits.clear()
			hud.clear_hover()
			_refresh(false)
			flight.turn_over(deck.record())
			sound.play("draw")
			return
		"store0", "store1", "store2":
			if modal == "exchange":
				exchange.choose(int(id[-1]))
			return
		"view":
			if not desk.focused and story.pending:
				tool = 7
			set_view(not desk.focused)
			return
		"help":
			modal = "help"
		"preview":
			if modal == "help":
				_begin_preview()
			return
		"soft_light":
			desk.watch.soft = not desk.watch.soft
			preferences_changed.emit()
		"talk":
			_talk(1 if story.river == 3 else 0)
		"ask":
			alternate = not alternate
		"agree":
			if modal == "talk":
				_conclude()
		"river":
			if story.river == 3 and not story.canal.is_empty():
				river_run.open(self)
				return
			if not story.inland():
				return
			if not story.briefed or story.river == 3:
				_talk(1 if story.river == 3 else 0)
			elif chart.route.is_empty():
				chart.zoomed = true
				message = lesson_help()
				set_view(true)
			else:
				_take_river()
				return
		"journal", "people":
			if story.inland():
				return
			log_page = 0
			modal = id
		"older", "newer":
			log_page = clampi(
				log_page + (1 if id == "older" else -1),
				0,
				maxi(0, ceili(story.logbook.size() / 6.) - 1)
			)
		"estuary":
			chart.page = Vector2i.ZERO
			chart.zoomed = not chart.zoomed
			modal = ""
			set_view(true)
		"closer", "farther", "wide":
			if not story.inland() and _drag == -1 and chart.draft.is_empty():
				if id == "wide":
					chart.whole_page(chart.page)
				else:
					_zoom(Chart.ORIGIN, 1.25 if id == "closer" else .8)
		"official":
			if story.licensed:
				chart.zoomed = false
				chart.official = not chart.official
				chart.whole_page(Vector2i.ZERO)
				modal = ""
				set_view(true)
		"find":
			chart.focus_on(chart.marker, clampf(chart.magnification, 1., 1.5))
			modal = ""
			set_view(true)
		"mark_continue":
			if modal != "mark" or story.inland() or v.phase not in ["port", "sailing"]:
				return
			if hud.focus_text.text.strip_edges().is_empty():
				hud.focus_text.placeholder_text = "先写下地名，再从这里起量"
				hud.focus_text.grab_focus()
				return
			act("mark_ok")
			ruler.open()
			if modal == "measure":
				ruler._start_at(_mark_at)
				ruler.reply = "从刚写的题注起，选尺长和方位。"
			return
		"back", "mark_ok":
			if modal == "ship":
				yard.dragging = false
				modal = ""
				hud.clear_hover()
				_refresh(false)
				sound.play("click")
				return
			if modal == "exchange":
				exchange.close()
				modal = ""
				hud.clear_hover()
				_refresh(false)
				sound.play("click")
				return
			if id == "mark_ok" and modal == "mark":
				var text := hud.focus_text.text.strip_edges()
				if not text.is_empty():
					chart.marks.append({"name": text, "pos": _mark_at})
					_undo.append({"kind": "mark"})
					message = "已记下「%s」。" % text
			hud.focus_text.hide()
			hud.focus_text.placeholder_text = "输入地名或提示，最多 10 个字"
			modal = ""
			chart.draft.clear()
		"sound":
			audio_on = not audio_on
			sound.set_enabled(audio_on)
			preferences_changed.emit()
		"sponsor":
			sponsor = not sponsor
			_plan_message()
			if sponsor and not bonus():
				message = "向东至少 1.5 海里、南北偏差不超过 0.65。"
		"upgrade":
			if not story.inland() and (modal != "ship" or yard.stage == story.ship) and v.upgrade():
				message = v.note
				sound.play("coin")
		"begin":
			if (
				story.inland()
				or chart.route.is_empty()
				or remaining() > chart.range_limit + .001
				or not v.begin(crew, bonus() > 0)
			):
				return
			# Draw from the saved career state, independent of menu and sound RNG.
			nav.begin(chart.route, hash([v._rng.state, v.runs, "sea"]))
			story.supplied.clear()
			Story.Wrecks.end_voyage(story.salvage)
			v.draw_clue = nav.hint
			chart.route = nav.route
			tool = 0
			_undo.clear()
			story.sight = ""
			action_result = ""
			story.note("第 %d 航次 · %s自白帆港出发" % [v.runs, Story.HULLS[story.ship]])
			message = "可按 3 捞起浮箱。航行不耗行动点。"
			if desk.focused:
				set_view(false)
			sound.play("sail")
			_resting_view()
		"step", "cruise":
			_depart(id == "cruise" or fast_passages)
			return
		"dock":
			var cargo := v.loot
			if nav.port != "" and v.dock():
				var was_complete := story.final_delivery
				var seal := story.unload(nav.region_id(), cargo)
				if not was_complete and story.final_delivery:
					modal = "charter"
				v.note += seal
				story.note(v.note)
				sound.play("dock")
		"retire":
			if v.phase == "sailing":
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
			chart.marker = Vector2.ZERO
			chart.focus_on(Vector2.ZERO, 1.)
			chart.last_target = Vector2.INF
			chart.zoomed = false
			chart.official = false
			story.pending = false
			story.sight = ""
			desk.face(Vector2.RIGHT)
			_resting_view()
			_undo.clear()
			sponsor = false
			tool = 0
			message = story.objective()
		_:
			if id.begins_with("npc"):
				_talk(int(id[-1]))
			elif id.begins_with("tool"):
				_set_tool(int(id.substr(4)))
			elif id.begins_with("crew"):
				crew = int(id[-1])
				_plan_message()
			elif id.begins_with("card"):
				_play(int(id[-1]))
	if not id.begins_with("card") and id not in ["begin", "dock", "upgrade", "agree"]:
		sound.play("click")
	if previous != v.phase and v.phase in ["banked", "lost"]:
		_undo.clear()
		story.pending = false
		tool = 2
		if v.phase == "lost":
			sound.play("lost")
	_refresh()


func _deck_action(id: String) -> void:
	if id == "back":
		flight.stop()
		modal = ""
		hud.hits.clear()
		hud.clear_hover()
		_refresh(false)
		sound.play("click")
		return
	if deck.action(id):
		flight.turn_over(deck.record())
		sound.play("draw")
	hud.clear_hover()
	hud.queue_redraw()


func _open_yard() -> void:
	modal = "ship"
	yard.show_model(story.ship)
	hud.clear_hover()
	_refresh(false)
	sound.play("draw")


func location_label() -> String:
	if story.inland():
		return Story.STOPS[story.river]
	if v.phase == "port":
		return "白帆港"
	if nav.port != "":
		return nav.port
	var shore: String = nav.vista().site
	return shore + "在望" if shore != "" else "海上 · 待辨位"


func _view() -> Dictionary:
	if story.inland():
		return desk.scenery.profile(
			{"site": Story.STOPS[story.river], "proximity": 1., "bearing": 0.}, "内河", "calm"
		)
	return desk.scenery.profile(nav.vista(), _area(), v.event_key)


func _area() -> String:
	var region := nav.region_id()
	return nav.sea_area() if region == Vector2i.ZERO else Atlas.title(region)


func _resting_view() -> void:
	squall.settle()
	var scene := _view()
	var travel := _river_miles(story.river) if story.inland() else nav.distance
	desk.scenery.blend(scene, scene, 1., travel, nav.course, 0.)
	desk.watch.show_hour(_hour())
	sound.set_passage(0., desk.scenery.storm)


func _hour() -> float:
	if story.inland():
		return 7. + story.river / 3.
	return desk.watch.START + (0 if v.phase == "port" else maxi(0, v.turn - 1)) * desk.watch.HOURS


func _expose(when: float, surge: float, rain := 0.) -> void:
	desk.watch.show_hour(when, surge, rain)
	if not _thunder and surge >= .44 and surge < .9:
		_thunder = true
		sound.play("thunder")


# Rehearse the lighting without advancing the voyage or touching the save.
func _begin_preview() -> void:
	modal = ""
	previewing = true
	_preview_focus = desk.focused
	_thunder = false
	_clock = 0.
	desk.set_focus(false)
	tray.visible = false
	hand.update_cards(false)
	hud.clear_hover()
	hud.queue_redraw()


func _preview_tick(dt: float) -> void:
	_clock += dt
	var t := clampf(_clock / PREVIEW_SECONDS, 0., 1.)
	if t >= 1.:
		_finish_preview()
		return
	var h := lerpf(fposmod(_hour(), 24.), 11., smoothstep(0., .14, t))
	h += 11. * smoothstep(.14, .56, t)
	h += fposmod(_hour() - 22., 24.) * smoothstep(.82, 1., t)
	var surge := clampf((t - .51) / .34, 0., 1.)
	if t >= .055:
		var tilt := smoothstep(.06, .26, t) * (1. - smoothstep(.87, 1., t))
		var rain := smoothstep(.34, .57, t) * (1. - smoothstep(.76, .95, t))
		squall.expose(h, _clock, tilt, 0., rain, surge)
	else:
		_expose(h, surge)
	hud.queue_redraw()


func _finish_preview() -> void:
	previewing = false
	hidden_ui = false
	desk.set_focus(_preview_focus, false)
	_resting_view()
	hud.clear_hover()
	_refresh(false)


func _travel_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				act("skip")
			KEY_ESCAPE:
				act("stop")
			KEY_H:
				hidden_ui = not hidden_ui
				hud.queue_redraw()
	elif not hidden_ui and event is InputEventMouseMotion:
		hud.point(event.position)
	elif (
		not hidden_ui
		and event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		act(hud.hit(event.position))


func _river_miles(station: int) -> float:
	var total := 0.
	for i in station:
		total += Chart.RIVER[i].distance_to(Chart.RIVER[i + 1])
	return total


func _take_river() -> void:
	var start := _river_miles(story.river)
	_frames = [{"distance": start, "course": 0., "estimated": chart.marker, "view": _view()}]
	story.river += 1
	# The next short instruction is printed beside the river. The full
	# conversation remains available, including on a mid-passage reload.
	story.briefed = story.river < 3
	chart.zoomed = true
	chart.marker = Chart.RIVER[story.river]
	chart.route.clear()
	_undo.clear()
	_frames.append(
		{
			"distance": _river_miles(story.river),
			"course": 0.,
			"estimated": chart.marker,
			"view": _view()
		}
	)
	message = lesson_help()
	_animate(true, fast_passages, .85 if fast_passages else 2.35)


func _depart(fast: bool, coast := false) -> void:
	if not (can_coast() if coast else can_sail()) or not chart.draft.is_empty() or _drag != -1:
		return
	var start := nav.distance
	var planned: Vector2 = chart.route[-1]
	var heading := planned - chart.marker
	_frames = [
		{"distance": start, "course": nav.course, "estimated": chart.marker, "view": _view()}
	]
	nav.estimated = chart.marker
	var draft_course := chart.route.duplicate()
	var encounter := nav.step()
	if nav.legs.is_empty():
		message = nav.hint
		_refresh()
		return
	if not v.cards[2].used and hand.visible:
		flight.discard(v.cards[2])
	v.advance(encounter, coast)
	if story.restock(nav.port, v):
		nav.hint = nav.hint.trim_suffix("，可以卸货。") + " · 已补满粮。"
	if v.phase == "sailing":
		v.draw_clue = nav.hint
	action_result = ""
	# This transient line is the player's exact drawing, including turns.
	# Neither true coordinates nor the travelled wake are passed to the chart.
	chart.passage = draft_course
	chart.last_target = planned
	if not chart.contains(planned) or Atlas.page(planned) != chart.page:
		chart.focus_on(planned)
	for i in nav.legs.size():
		var frame: Dictionary = nav.legs[i].duplicate()
		var key: String = encounter.type if i == nav.legs.size() - 1 else "calm"
		frame.view = desk.scenery.profile(frame.vista, _area(), key)
		_frames.append(frame)
	story.sight = ""
	story.pending = v.phase == "sailing"
	var direction: String = Hud.HEADINGS[posmod(roundi(heading.angle() / (PI / 4.)), 8)]
	story.note(
		(
			"第%d航次 · %s %.1f里 · %s ｜ %s"
			% [v.runs, direction, nav.distance - start, v.event_title, nav.hint]
		)
	)
	for i in range(1, nav.sightings.size()):
		story.note("沿途 · " + str(nav.sightings[i].clue))
	var new_sea := story.reach(nav.region_id())
	if new_sea:
		story.note("船头捞起一只信筒。封蜡上印着一座灯塔。")
	_undo.clear()
	tool = 7 if story.pending else 2
	message = "红叉是原目标。根据线索点图摆船。" if story.pending else v.note
	if new_sea and story.pending:
		message = "驶入陌生海域。拆开引水笺  I"
	_animate(
		false, fast, clampf(1.65 + (nav.distance - start) * 1.05, 2., 5.) * (.40 if fast else 1.)
	)


func _animate(river: bool, fast: bool, duration: float) -> void:
	blocked_hint = ""
	_right_down = false
	hidden_ui = false
	_lead = 0.
	_clock = 0.
	_river_animation = river
	_thunder = false
	chart.planning = false
	chart.queue_redraw()
	desk.redraw()
	if desk.focused or desk.leaning():
		desk.set_focus(false)
		_lead = .38
	hud.clear_hover()
	travelling = true
	cruising = fast
	_segment_elapsed = 0.
	_duration = duration
	travel_progress = 0.
	travel_miles = _frames[0].distance
	travel_target = _frames[-1].distance - travel_miles
	travel_heading = (_frames[1].estimated - _frames[0].estimated).angle()
	tray.visible = false
	hand.update_cards(false)
	hud.queue_redraw()
	_checkpoint()
	sound.play("sail")


func _process(delta: float) -> void:
	if not blocked_hint.is_empty():
		_hint_for -= delta
		if _hint_for <= 0.:
			blocked_hint = ""
			hud.queue_redraw()
	if modal == "canal":
		river_run.tick(minf(delta, .125))
		return
	if modal == "trial":
		trial.tick(minf(delta, .125))
		return
	if previewing:
		_preview_tick(minf(delta, .125))
		return
	if not travelling:
		return
	if _lead > 0.:
		_lead -= delta
		return
	_tick(minf(delta, .125))


func _tick(dt: float, skipped := false) -> void:
	_clock += dt
	_segment_elapsed += dt
	var t := clampf(_segment_elapsed / _duration, 0., 1.)
	var speed := smoothstep(0., .27, t) * (1. - smoothstep(.72, 1., t))
	travel_progress = smoothstep(0., 1., t)
	travel_miles = lerpf(_frames[0].distance, _frames[-1].distance, travel_progress)
	var i := 1
	while i < _frames.size() - 1 and travel_miles > _frames[i].distance:
		i += 1
	var a: Dictionary = _frames[i - 1]
	var b: Dictionary = _frames[i]
	var f := clampf(inverse_lerp(a.distance, b.distance, travel_miles), 0., 1.)
	var heading := lerp_angle(a.course, b.course, smoothstep(0., .48, f))
	travel_heading = (b.estimated - a.estimated).angle()
	travel_target = maxf(0., _frames[-1].distance - travel_miles)
	if _river_animation:
		desk.place(chart.pixel(a.estimated.lerp(b.estimated, f)), false)
		desk.face(b.estimated - a.estimated)
	desk.scenery.blend(a.view, b.view, f, travel_miles, heading, speed)
	var span: float = 1. / 3. if _river_animation else desk.watch.HOURS
	var bank := sin(angle_difference(a.course, b.course)) * sin(PI * f)
	var when := _hour() - span * (1. - travel_progress)
	squall.passage(t, _clock, when, speed, bank, v.event_key, _river_animation)
	sound.set_passage(speed, desk.scenery.storm)
	hud.queue_redraw()
	if t < 1.:
		return
	travelling = false
	chart.passage.clear()
	var fast_arrival := cruising
	cruising = false
	hud.clear_hover()
	hidden_ui = false
	desk.sailing_pose(0., 0., 0.)
	_resting_view()
	if _river_animation:
		tool = lesson_tool()
		if story.river < 3:
			desk.set_focus(true)
	elif story.first_crossing and v.phase == "sailing":
		story.first_crossing = false
		modal = "crossing"
		_checkpoint()
	_refresh(false)
	sound.play("lost" if v.phase == "lost" else "arrive")
	if not skipped and not _river_animation and v.phase == "sailing" and modal == "":
		flight.arrive(deck.current(v, nav.hint), fast_arrival)


func _open_charts(id: String) -> void:
	if (
		modal != ""
		or _drag != -1
		or _panning
		or _right_down
		or hidden_ui
		or hand.held >= 0
		or not chart.draft.is_empty()
		or rack.dragging
	):
		return
	var index := -1
	if id != "atlas":
		if id[-1] not in "012345678" or int(id[-1]) not in story.rolls:
			return
		index = int(id[-1])
	modal = "atlas"
	rack.animate(index if index >= 0 else 4)
	manuscript.open(self, index)
	hud.clear_hover()
	_refresh(false)


func _shut_charts() -> void:
	var working := manuscript.use_id
	var printing := manuscript.print_id
	manuscript.close()
	rack.cancel()
	hud.clear_hover()
	modal = ""
	if printing in story.bound and folio.open_print(printing):
		modal = "print"
	elif not story.inland() and working in story.bound:
		# Move the paper under the lens, never the pawn or the planned route.
		chart.whole_page(folio.sheet(working))
		set_view(true)
		_checkpoint()
		return
	_refresh(false)
	sound.play("draw")


func _folio_action(id: String) -> void:
	if modal == "print":
		match id:
			"back":
				var index := folio.index(folio.selected)
				folio.clear()
				modal = ""
				_open_charts("scroll%d" % index)
			"leaf_save", "leaf_all":
				folio.save_print(id == "leaf_all")
			"leaf_folder":
				folio.reveal()
	elif (
		not story.inland() and (id in ["find", "estuary"] or (id == "official" and story.licensed))
	):
		manuscript.close()
		rack.cancel()
		modal = ""
		hud.clear_hover()
		act(id)
	elif manuscript.action(self, id):
		_shut_charts()
