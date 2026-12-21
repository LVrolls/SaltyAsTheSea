extends Node2D
## One continuous window in the captain's own chart miles. The active sheet
## supplies a title, never a clipping boundary. The river has a fixed inset.
const Atlas = preload("res://game/atlas.gd")
const AREA := Rect2(98, 65, 900, 480)
const ORIGIN := Vector2(548, 305)
const MILE := 60.0
const MIN_ZOOM := 0.25
const MAX_ZOOM := 4.0
const MOUTH := Vector2(866, 257)
const CLOSE := 4.0
const SCRAP := "航程草纸"

# Empty on an independent print or a practice chart. The working chart gets
# the captain's live list of bound sheets, never a navigation position.
var bound: Array[int] = []:
	set(value):
		bound = value
		queue_redraw()
var zoomed := false
var page: Vector2i:
	get:
		return _page
	set(id):
		view_center = Atlas.center(id)
		# Keep an explicitly assigned invalid sheet detectable by the save validator.
		_page = id
var view_center := Vector2.ZERO:
	set(world):
		if not world.is_finite():
			return
		var limit := Atlas.EXTENT - AREA.size * .5 / (MILE * magnification)
		view_center = world.clamp(-limit, limit)
		_page = Atlas.page(view_center)
		queue_redraw()
var magnification := 1.0:
	set(value):
		if is_finite(value):
			magnification = clampf(value, MIN_ZOOM, MAX_ZOOM)
			# A wider window may now meet an outer edge.
			view_center = view_center
var _page := Vector2i.ZERO


func known(id: Vector2i) -> bool:
	# Folio.index, without importing the printing table (which creates Charts).
	return (
		absi(id.x) <= 1 and absi(id.y) <= 1 and (bound.is_empty() or 4 + id.y * 3 + id.x in bound)
	)


func page_title() -> String:
	return Atlas.title(page) if known(page) else SCRAP


# Cut only the printed layer at sheet edges. A course, a stamp or a pen
# stroke can still cross any number of these rectangles in one gesture.
func _windows() -> Dictionary[Vector2i, Rect2]:
	var result: Dictionary[Vector2i, Rect2] = {}
	var first := Atlas.page(point(AREA.position))
	var last := Atlas.page(point(AREA.end))
	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			var id := Vector2i(x, y)
			var a := pixel(Atlas.center(id) - Atlas.SIZE * .5).max(AREA.position)
			var b := pixel(Atlas.center(id) + Atlas.SIZE * .5).min(AREA.end)
			var box := Rect2(a, b - a)
			if box.has_area():
				result[id] = box
	return result


func pixels_per_mile() -> float:
	return MILE * (CLOSE if zoomed else magnification)


func pixel(world: Vector2) -> Vector2:
	if zoomed:
		return MOUTH + world * MILE * CLOSE
	return (world - view_center) * pixels_per_mile() + ORIGIN


func point(local: Vector2) -> Vector2:
	if zoomed:
		return (local - MOUTH) / (MILE * CLOSE)
	return (local - ORIGIN) / pixels_per_mile() + view_center


func contains(world: Vector2) -> bool:
	if not world.is_finite():
		return false
	# Compare in miles so a mark on a fractional edge survives a round trip.
	var first := point(AREA.position)
	var last := point(AREA.end)
	return world == world.clamp(first, last)


func focus_on(world: Vector2, scale_factor := -1.) -> void:
	if not world.is_finite():
		return
	zoomed = false
	if scale_factor > 0.:
		magnification = scale_factor
	view_center = world


func whole_page(id: Vector2i) -> void:
	if known(id):
		focus_on(Atlas.center(id), MIN_ZOOM)
	elif id == page:
		# Zoom out around the estimate without locating a missing sheet's centre.
		focus_on(view_center, MIN_ZOOM)


func zoom_at(local: Vector2, factor: float) -> bool:
	if zoomed or not is_finite(factor) or factor <= 0.:
		return false
	if not local.is_finite() or local != local.clamp(AREA.position, AREA.end):
		return false
	var target := clampf(magnification * factor, MIN_ZOOM, MAX_ZOOM)
	if is_equal_approx(target, magnification):
		return false
	# Solve the inverse projection for the new centre, holding the cursor still.
	var anchor := point(local)
	focus_on(anchor - (local - ORIGIN) / (MILE * target), target)
	return true


func pan_by(delta: Vector2) -> bool:
	if zoomed or not delta.is_finite():
		return false
	var previous := view_center
	view_center -= delta / pixels_per_mile()
	return view_center != previous


func grid_miles() -> float:
	# Whole, half or quarter miles as we approach shore, two or four miles
	# offshore. Even fractional wheel events keep the printed numbers legible.
	var step := .25
	while step * pixels_per_mile() < 54.:
		step *= 2.
	return step


# Clip each segment against the four borders, including lines which enter and
# leave the sheet without either endpoint on it. Do not join separate strokes.
func _clip(a: Vector2, b: Vector2, box := AREA) -> PackedVector2Array:
	var d := b - a
	var lo := 0.0
	var hi := 1.0
	for axis in 2:
		if is_zero_approx(d[axis]):
			if a[axis] < box.position[axis] or a[axis] > box.end[axis]:
				return []
			continue
		var first := (box.position[axis] - a[axis]) / d[axis]
		var last := (box.end[axis] - a[axis]) / d[axis]
		lo = maxf(lo, minf(first, last))
		hi = minf(hi, maxf(first, last))
		if lo >= hi:
			return []
	return [a + d * lo, a + d * hi]
