extends SceneTree
## Check the drawn strip without a window or a player save.
const Ink := preload("res://game/ink.gd")
const Chart := preload("res://game/chart.gd")
const A := Vector2(240, 200)
const B := Vector2(663, 410)
var _failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		_failures += 1


func _initialize() -> void:
	_straight()
	_circle()
	_freehand()
	_clip()
	print("ink: %d failures" % _failures)
	quit(1 if _failures else 0)


func _straight() -> void:
	var source := PackedVector2Array([A, B])
	var ink := Ink.new(source, Chart.TEAL, 2.9, Chart.AREA)
	_check(source == PackedVector2Array([A, B]), "do not add points to the ruler")
	var v := ink.vertices
	for i in range(0, v.size(), 4):
		var mid := (v[i] + v[i + 3]) * .5
		_check(
			Geometry2D.get_closest_point_to_segment(mid, A, B).distance_to(mid) < .001,
			"straight ruler"
		)
	_check(((v[0] + v[3]) * .5).is_equal_approx(A), "ruler origin")
	_check(((v[-4] + v[-1]) * .5).is_equal_approx(B), "ruler end")
	_check(v[-4].distance_to(v[-1]) < v[4].distance_to(v[7]), "pen lifts")


func _circle() -> void:
	var source := PackedVector2Array()
	for i in 101:
		source.append(A + Vector2.from_angle(TAU * i / 100.) * 81.)
	var copy := source.duplicate()
	var ink := Ink.new(source, Chart.TEAL, 2.9, Chart.AREA)
	_check(source == copy, "circle inputs untouched")
	var v := ink.vertices
	_check(v.size() == 4 * source.size(), "keep ruler samples")
	_check(v.slice(0, 4) == v.slice(-4), "no seam or taper on a closed circle")
	for i in range(0, v.size(), 4):
		var mid := (v[i] + v[i + 3]) * .5
		_check(absf(mid.distance_to(A) - 81.) < .001, "unchanged radius")


func _freehand() -> void:
	var corner := Vector2(A.x, B.y)
	var run := PackedVector2Array([A, corner, B])
	var curve := Ink.smooth_run(run)
	_check(curve[0] == A and curve[-1] == B and not curve.has(corner), "round only the turn")
	_check(curve[2].distance_to(corner) < 2., "stay close to the original turn")
	var reversal := Ink.new([A, A, B, A, A], Chart.TEAL, 3.7, Chart.AREA)
	for p in reversal.vertices:
		_check(p.is_finite(), "finite on repeat samples and reversals")
	_check(Ink.new([A, A], Chart.TEAL, 3.7, Chart.AREA).indices.is_empty(), "no blot on a click")


func _clip() -> void:
	var sheet := Chart.new()
	var run := sheet._clip(Vector2(0, 65), Vector2(1100, 65))
	_check(
		(
			run.size() == 2
			and run[0].is_equal_approx(Chart.AREA.position)
			and run[1].is_equal_approx(Vector2(998, 65))
		),
		"clip across sheet"
	)
	var ink := Ink.new(run, Chart.TEAL, 3.7, Chart.AREA)
	for p in ink.vertices:
		_check(p == p.clamp(Chart.AREA.position, Chart.AREA.end), "keep feathering off the frame")
	sheet.free()
