extends RefCounted
## Wax squeezed around the edge of a circular die.
const WAX := [Color("9c2e25"), Color("15635b"), Color("394680")]
const DEVICES := [
	[
		[-6, 10, -3, -2, 3, -2, 6, 10, 2, 10, 1, 5, -1, 5, -2, 10],
		[-5, -5, 5, -5, 5, -3, -5, -3],
		[-5, -9, 0, -13, 5, -9],
		[-2, -8, 2, -8, 2, -6, -2, -6],
		[-5, -7, -12, -9, -13, -5],
		[5, -7, 12, -9, 13, -5],
		[-8, 12, -7, 11, 7, 11, 8, 12],
	],
	[
		[-13, 5, 13, 5, 8, 10, -7, 10],
		[-2, -12, 4, -8, 8, -3, 10, 3, -2, 3],
		[-4, -8, -4, 3, -12, 3],
		[-2, -14, -8, -12, -2, -10],
	],
	[
		[-6, 5, -6, -1, -4, -5, -3, -2, -2, -7, 3, -10, 10, -11, 4, -6],
		[10, -11, 9, -5, 6, -1, 2, 0, 5, 1, 1, 4, -4, 6, 5, -6],
		[-10, 11, -6, 4, 5, -7, -4, 6],
		[-6, 11, -2, 10, 3, 9, 8, 10, 3, 11, -1, 11],
	],
]


static func draw(h, center: Vector2, kind: int) -> void:
	center.y -= 1.0
	var wax: Color = WAX[kind]
	var shade := wax.darkened(0.58)
	var gleam := wax.lerp(Color("ffe1aa"), 0.53)
	var edge := PackedVector2Array()
	var lip := PackedVector2Array()
	var glints := PackedColorArray()
	for i in 64:
		var a := TAU * i / 64
		var r := 23.15 + 0.9 * sin(5 * a + kind) + 0.6 * cos(7 * a) + 0.35 * sin(13 * a)
		var ray := Vector2.from_angle(a)
		edge.append(center + ray * r)
		lip.append(center + ray * (r - 1.35))
		var light := maxf(0, -ray.dot(Vector2(0.6, 0.8)))
		glints.append(wax.lerp(gleam, light * light * (0.8 + 0.2 * cos(11 * a))))
	for coat in [[1.65, Color("43190380")], [1.05, shade], [0, wax]]:
		var outline := Transform2D(0, Vector2.DOWN * coat[0]) * edge
		h.draw_colored_polygon(outline, coat[1])
		outline.append(outline[0])
		h.draw_polyline(outline, coat[1], 0.9, true)
	h.draw_polyline_colors(lip, glints, 1.5, true)
	var c := center + Vector2(-0.65, 0.45)
	for ring in [
		[0.9, 20, gleam],
		[-0.5, 20, shade],
		[0.8, 18.7, wax],
		[0, 16, shade],
		[0.8, 15, wax.darkened(0.13)]
	]:
		h.draw_circle(c + Vector2.DOWN * ring[0], ring[1], ring[2], true, -1, true)
	h.draw_arc(c, 17.1, 2.6, 5.3, 26, gleam, 1.1, true)
	h.draw_arc(c, 15.6, 0.1, 2.3, 24, gleam, 0.9, true)
	for a in [-0.55, 2.45]:
		var p := c + Vector2.from_angle(a) * 17.3
		h.draw_circle(p, 1.25, shade, true, -1, true)
		h.draw_circle(p - Vector2(0.25, 0.4), 1, gleam, true, -1, true)
	for path in DEVICES[kind]:
		var points := PackedVector2Array()
		for i in range(0, path.size(), 2):
			points.append(c + Vector2(path[i], path[i + 1]))
		h.draw_colored_polygon(Transform2D(0, Vector2(-0.6, -1.1)) * points, shade)
		h.draw_colored_polygon(points, Color("f6cf86"))
		points.append(points[0])
		h.draw_polyline(points, Color("ffe8b0"), 0.65, true)
