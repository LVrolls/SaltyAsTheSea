extends RefCounted
## Only the current gesture belongs on the working sheet. These cues follow
## the desk camera, and never get baked into the captain's manuscript.


static func _cue(h, at: Vector2, text: String, below: bool, radius: float, active := true) -> void:
	var ink: Color = h.RED if active else h.INK
	var direction := Vector2.DOWN if below else Vector2.UP
	var center := at + direction * (radius + 28.)
	# The tab points at the pick-up circle. Both lie inside the printed
	# settlement's hit area, so the text can be used as a handle too.
	var label := Rect2(center - Vector2(37, 18), Vector2(74, 36))
	h.draw_circle(at, radius, h.WHITE, false, 6., true)
	h.draw_circle(at, radius, ink, false, 3.5, true)
	var tip := at + direction * (radius + 1.)
	var corner := center - direction * 16.
	h._box(label, ink, h.WHITE, 5, 2)
	h.draw_colored_polygon([tip, corner - Vector2(10, 0), corner + Vector2(10, 0)], ink)
	h._center(label, text, 19, h.WHITE, true)


static func _drag(h, start: Vector2, goal: Vector2) -> String:
	var g = h.g
	var draft: PackedVector2Array = g.chart.draft
	if draft.is_empty():
		var u := start.direction_to(goal)
		var v := u.orthogonal() * 6.
		for t in [.35, .50, .65]:
			var p := start.lerp(goal, t)
			var arrow := PackedVector2Array([p - u * 5. - v, p + u * 4., p - u * 5. + v])
			h.draw_polyline(arrow, h.WHITE, 7., true)
			h.draw_polyline(arrow, h.RED, 3.5, true)
		_cue(h, start, "按住", true, 39.)
		_cue(h, goal, "松开", false, 24., false)
		return "画航线"
	if not g._near_stop(g.chart.point(draft[0]), 1):
		_cue(h, start, "从这里", true, 39.)
		return "松开左键，从船棋重新起笔"
	var ready: bool = g._near_stop(g.chart.point(draft[-1]), 2)
	_cue(h, goal, "松开" if ready else "拖到这", false, 24.)
	return "到旧水闸了，松开左键" if ready else "按住左键，继续拖到旧水闸"


static func guide(h) -> String:
	var g = h.g
	var chart = g.chart
	var stop: int = g.story.river
	var goal: Vector2 = g.desk.screen_for(chart.pixel(chart.RIVER[stop + 1]))
	if stop == 1:
		return _drag(h, g.desk.screen_for(chart.pixel(chart.RIVER[stop])), goal)
	if stop == 2 and chart.strokes.is_empty():
		# The red rag is part of the fixed 4x estuary engraving.
		var shoal: Vector2 = g.desk.screen_for(Vector2(709, 359))
		if chart.draft.size() > 1:
			return "松开左键，留下记号"
		_cue(h, shoal, "画一笔", false, 27.)
		return "给暗桩做记号" if chart.draft.is_empty() else "按住左键，拖出短短一笔。"
	_cue(h, goal, "点这里", true, 24.)
	return "定航向" if stop == 0 else "暗桩已标出"
