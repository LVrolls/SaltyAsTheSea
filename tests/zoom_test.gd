extends SceneTree
## Chart projections, manuscript isolation and a seam crossing without a table.
const Chart = preload("res://game/chart.gd")
const Trial = preload("res://game/trial_sheet.gd")
const Folio = preload("res://game/folio.gd")
const Atlas = preload("res://game/atlas.gd")
const SEAM := Atlas.SIZE * .5
var checks := 0
var failures := 0


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _initialize() -> void:
	_fixed_scales()
	_wheel()
	_boundaries()
	_seam()
	_edition()
	_manuscript()
	print("zoom: %d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _fixed_scales() -> void:
	for chart: Chart in [Chart.new(), Trial.new()]:
		_check(chart.pixel(Vector2.ZERO) == Chart.ORIGIN, "initial port")
		_check(chart.point(Chart.AREA.position) == Vector2(-7.5, -4), "initial northwest")
		_check(chart.pixel(Chart.LIGHT) == Vector2(908, 305), "preserve sailing trial scale")
		_check(chart.grid_miles() == 1. and chart.pixels_per_mile() == 60., "initial ruling")
		chart.magnification = .5
		chart.zoomed = true
		chart.page = Vector2i.ZERO
		_check(chart.pixel(Vector2.ZERO) == Chart.MOUTH, "harbour on the inset")
		_check(chart.pixel(Chart.RIVER[0]) == Vector2(212, 401), "village on the inset")
		_check(chart.grid_miles() == .25 and chart.pixels_per_mile() == 240., "river ruling")
		_check(not chart.zoom_at(Chart.ORIGIN, 2.), "ignore wheel in the river lesson")
		_check(not chart.pan_by(Vector2(200, 100)), "lock the inset in place")
		chart.focus_on(chart.marker)
		_check(not chart.zoomed and chart.magnification == .5, "recover sea scale")
		chart.free()


func _wheel() -> void:
	var chart := Chart.new()
	chart.focus_on(Vector2(-34, -19))
	var cursor := Vector2(722.3, 150.8)
	var anchor := chart.point(cursor)
	for factor in [.83, 1.25, 1.9, .4, .01, 4., 200.]:
		_check(chart.zoom_at(cursor, factor), "apply a wheel step")
		_check(chart.point(cursor).distance_to(anchor) < .0001, "hold cursor on its chart point")
		_check(chart.pixel(anchor).distance_to(cursor) < .003, "cursor on paper after zoom")
		var tick := chart.grid_miles() * chart.pixels_per_mile()
		_check(tick >= 54. and tick < 108., "legible spacing at a fractional scale")
		for p in [Chart.AREA.position, cursor, Chart.ORIGIN, Chart.AREA.end]:
			var world := chart.point(p)
			_check(chart.contains(world), "include both paper boundaries")
			_check(chart.pixel(world).distance_to(p) < .003, "inverse projection")
	_check(chart.magnification == 4. and not chart.zoom_at(cursor, 2.), "maximum scale")
	_check(chart.zoom_at(cursor, .01) and not chart.zoom_at(cursor, .5), "minimum scale")
	_check(chart.magnification == .25 and chart.grid_miles() == 4., "full-page ruling")
	var center := chart.view_center
	for bad in [-1., 0., NAN, INF]:
		_check(not chart.zoom_at(cursor, bad), "reject invalid wheel factor")
	_check(not chart.zoom_at(Vector2.ZERO, 2.), "ignore wheel beyond the paper")
	_check(not chart.pan_by(Vector2.INF) and chart.view_center == center, "ignore bad drag")
	_check(not chart.contains(Vector2.INF) and not chart.contains(Vector2(NAN, 4)), "sentinels")
	chart.free()


func _boundaries() -> void:
	var chart := Chart.new()
	for zoom in [.25, .27, .33, .47, .625, .88, 1., 1.7, 2., 3.75, 4.]:
		for signum: int in [-1, 1]:
			var edge := Atlas.EXTENT * signum
			var corner := Chart.AREA.position if signum < 0 else Chart.AREA.end
			chart.focus_on(edge, zoom)
			_check(chart.contains(edge), "outermost sea is visible at %s" % zoom)
			_check(chart.point(corner).distance_to(edge) < .00001, "edge maps to corner")
			_check(Atlas.inside(chart.point(corner)), "edge is navigable")
			_check(not chart.contains(edge + Vector2.ONE * .01 * signum), "nothing beyond edge")
			_check(not chart.pan_by(Vector2.ONE * -100. * signum), "stop at world edge")
			_check(Atlas.inside(chart.snap_waypoint(edge)), "snap remains on map")
	chart.free()


func _seam() -> void:
	var chart := Chart.new()
	var start := SEAM - Vector2.ONE * .1
	var end := SEAM + Vector2.ONE * .1
	chart.marker = start
	chart.route.append(end)
	chart.pins.append({"pos": end, "kind": 2})
	chart.marks.append({"pos": start, "name": "潮线"})
	chart.focus_on(start, 2.)
	_check(chart.page == Vector2i.ZERO and chart.contains(end), "see across a four-way seam")
	var before := chart.pixel(end)
	var delta := Vector2(-24, -24)
	_check(chart.pan_by(delta) and chart.page == Vector2i.ONE, "drag into the southeast")
	_check(chart.pixel(end).distance_to(before + delta) < .001, "paper follows the drag")
	_check(chart.contains(start) and chart.contains(end), "both shores remain visible")
	_check(chart.snap_waypoint(start + Vector2(.02, .02)) == start, "snap to previous sheet")
	_check(chart.snap_waypoint(end + Vector2(.02, .02)) == end, "snap to a pin")
	_check(chart.marker == start and chart.route == [end], "leave pawn and course alone")
	var line := chart._clip(chart.pixel(end - Atlas.SIZE), chart.pixel(end + Atlas.SIZE))
	_check(line.size() == 2 and line[0].distance_to(Chart.AREA.position) < .002, "enter seam")
	_check(line.size() == 2 and line[1].distance_to(Chart.AREA.end) < .002, "exit seam")
	chart.page = Vector2i.LEFT
	_check(chart.view_center == Atlas.center(chart.page), "select a chart manually")
	chart.focus_on(chart.marker)
	_check(chart.view_center == start and chart.magnification == 2., "find the pawn")
	chart.free()


func _edition() -> void:
	var chart := Chart.new()
	var offset := Vector2(.04, -.02)
	_check(chart.snap_waypoint(Chart.LIGHT + offset, false) != Chart.LIGHT, "no printed hints")
	chart.official = true
	_check(chart.snap_waypoint(Chart.LIGHT + offset, false) == Chart.LIGHT, "light printed")
	var hidden := Vector2(-5, 2)
	_check(chart.snap_waypoint(hidden + offset, false) == hidden + offset, "no uncharted fixes")
	chart.focus_on(Vector2(31., 0.))
	var home_site := Vector2(27., .5)
	_check(chart.snap_waypoint(home_site + offset, false) == home_site, "license follows site")
	_check(chart.snap_waypoint(Vector2(31., 0.) + offset, false) != Vector2(31., 0.), "home only")
	chart.free()


func _manuscript() -> void:
	var chart := Chart.new()
	chart.official = true
	chart.focus_on(Vector2(-4, -4), 4.)
	chart.marks.append({"pos": Vector2(29, -15), "name": "边"})
	chart.marks.append({"pos": SEAM, "name": "角"})
	chart.strokes.append(PackedVector2Array([Vector2(-89, 1), Vector2(89, 1)]))
	var folio := Folio.new()
	folio.setup(chart, null)
	var counts := Vector2i.ZERO
	for i in 9:
		var page := Folio.sheet(i)
		var leaf: Chart = folio.paper(page)
		var center := Atlas.center(page)
		_check(leaf.page == page and leaf.view_center == center, "center full sheet")
		_check(leaf.point(Chart.AREA.position) == center - SEAM, "northwest ink")
		_check(leaf.point(Chart.AREA.end) == center + SEAM, "southeast ink")
		_check(not leaf.official and not leaf.marker.is_finite(), "private export")
		counts += Vector2i(leaf.marks.size(), leaf.strokes.size())
		leaf.free()
	_check(counts == Vector2i(2, 3), "one copy per mark, crossing stroke on three sheets")
	_check(chart.magnification == 4. and chart.official, "unchanged original after export")
	folio.free()
	chart.free()
