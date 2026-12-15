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
	focus_on(Atlas.center(id), MIN_ZOOM)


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
