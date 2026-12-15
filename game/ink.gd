extends RefCounted
## One continuous run on the paper, after clipping. Keep the saved samples
## untouched so an eraser or a ruler always measures the player's own line.

var size_px: float
var color: Color
var vertices := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()


# Round each corner with a short quadratic. The control polygon stays inside
# the sheet and the cut never advances farther than 40% along either edge.
static func smooth_run(run: PackedVector2Array) -> PackedVector2Array:
	if run.size() <= 2:
		return run.duplicate()
	var points := PackedVector2Array([run[0]])
	for i in range(1, run.size() - 1):
		var p := run[i]
		var left := run[i - 1] - p
		var right := run[i + 1] - p
		var cut := minf(5., .4 * minf(left.length(), right.length()))
		if cut < .5 or left.normalized().dot(right.normalized()) < -.994:
			points.append(p)
			continue
		var a := p + left.limit_length(cut)
		var b := p + right.limit_length(cut)
		points.append(a)
		points.append((a + 2. * p + b) * .25)
		points.append(b)
	points.append(run[-1])
	return points


func _init(run: PackedVector2Array, tint: Color, width: float, bounds: Rect2) -> void:
	size_px = width
	color = tint
	if run.size() < 2:
		return
	var points := smooth_run(run)
	var closed := points.size() > 3 and points[0].is_equal_approx(points[-1])
	# Insert a shoulder near each end, even on a single long ruler line.
	if closed:
		points[-1] = points[0]
	else:
		points.insert(
			1, points[0].move_toward(points[1], minf(4., points[0].distance_to(points[1]) * .32))
		)
		points.insert(
			points.size() - 1,
			points[-1].move_toward(points[-2], minf(7., points[-1].distance_to(points[-2]) * .6))
		)
	var distances := PackedFloat32Array([0.])
	for i in range(1, points.size()):
		distances.append(distances[-1] + points[i].distance_to(points[i - 1]))
	var length := distances[-1]
	var fade := minf(7., length * .41)
	if fade < .001:
		return
	# Four rails form a single strip with softly feathered edges. An angled
	# nib changes width with the tangent, with darker ink along one edge.
	var pale := Color(tint, 0.)
	var dark := tint.darkened(.42)
	for i in points.size():
		var p := points[i]
		var prev := points[i - 1] if i > 0 else (points[-2] if closed else p)
		var next := points[i + 1] if i + 1 < points.size() else (points[1] if closed else p)
		var tangent := p.direction_to(next) + prev.direction_to(p)
		if tangent.is_zero_approx():
			tangent = next - prev if next != prev else p - prev
		var normal := tangent.normalized().orthogonal()
		var pressure := .71 + .42 * absf(normal.dot(Vector2(.81, -.586)))
		if not closed:
			pressure *= .63 + .37 * smoothstep(0., fade * .6, distances[i])
			pressure *= .16 + .84 * smoothstep(0., fade, length - distances[i])
		var radius := pressure * width * .5
		var edge := normal * (radius + .82)
		var core := normal * maxf(.07, radius - .42)
		vertices.append((p - edge).clamp(bounds.position, bounds.end))
		vertices.append((p - core).clamp(bounds.position, bounds.end))
		vertices.append((p + core).clamp(bounds.position, bounds.end))
		vertices.append((p + edge).clamp(bounds.position, bounds.end))
		colors.append_array([pale, tint, dark, pale])
		if i > 0:
			for j in 3:
				var k := (i - 1) * 4 + j
				indices.append_array([k, k + 1, k + 4, k + 4, k + 1, k + 5])


func draw_on(canvas: RID) -> void:
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas, indices, vertices, colors)
